#!/usr/bin/env python3
"""Konversi dump MySQL classicmodels -> INSERT PostgreSQL (db/init/02-data.sql).

Pemakaian:
  python3 scripts/convert_mysql_dump.py "Axon_sales_-_Mysql_Database.sql" db/init/02-data.sql
"""
import re
import sys

TABLE_MAP = {
    "offices": "offices", "employees": "employees", "customers": "customers",
    "productlines": "product_lines", "products": "products", "orders": "orders",
    "orderdetails": "order_details", "payments": "payments",
}
ORDER = ["offices", "employees", "customers", "productlines", "products",
         "orders", "orderdetails", "payments"]
DROP_COLS = {"productlines": {"htmlDescription", "image"}}
ESC = {"n": "\n", "r": "\r", "t": "\t", "0": "\0", "Z": "\x1a", "b": "\b"}
NUM = re.compile(r"[-+]?\d+(\.\d+)?([eE][-+]?\d+)?")


def snake(name):
    return re.sub(r"(?<=[a-z0-9])([A-Z])", r"_\1", name).lower()


def parse_values(text, pos):
    """Baca tuple-tuple setelah kata 'values' sampai ';' di luar string."""
    rows, row, i, n = [], None, pos, len(text)
    while i < n:
        c = text[i]
        if c == "(" and row is None:
            row = []
            i += 1
        elif c == ")" and row is not None:
            rows.append(row)
            row = None
            i += 1
        elif c == ";" and row is None:
            return rows, i + 1
        elif c == "'" and row is not None:
            buf, i = [], i + 1
            while True:
                ch = text[i]
                if ch == "\\":
                    nxt = text[i + 1]
                    buf.append(ESC.get(nxt, nxt))
                    i += 2
                elif ch == "'":
                    if text[i + 1] == "'":
                        buf.append("'")
                        i += 2
                    else:
                        i += 1
                        break
                else:
                    buf.append(ch)
                    i += 1
            row.append(("s", "".join(buf)))
        elif row is not None and text.startswith("NULL", i):
            row.append(("null", None))
            i += 4
        elif row is not None and (c.isdigit() or c in "+-."):
            m = NUM.match(text, i)
            row.append(("n", m.group(0)))
            i = m.end()
        else:
            i += 1
    raise ValueError("Statement INSERT tidak selesai")


def lit(token):
    kind, val = token
    if kind == "null":
        return "NULL"
    if kind == "n":
        return val
    if any(ch in val for ch in "\\\n\r\t\0"):
        v = (val.replace("\\", "\\\\").replace("'", "''")
                .replace("\n", "\\n").replace("\r", "\\r")
                .replace("\t", "\\t").replace("\0", ""))
        return "E'" + v + "'"
    return "'" + val.replace("'", "''") + "'"


def main(src, dst):
    text = open(src, encoding="utf-8", errors="replace").read()
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    found = {}
    pattern = r"insert\s+into\s+`(\w+)`\s*\(([^)]*)\)\s*values\s*"
    for m in re.finditer(pattern, text, re.I):
        table = m.group(1)
        cols = [c.strip().strip("`") for c in m.group(2).split(",")]
        rows, _ = parse_values(text, m.end())
        found[table] = (cols, rows)

    out = ["-- Dibuat oleh scripts/convert_mysql_dump.py dari dump MySQL classicmodels.",
           "-- Jangan diedit manual; jalankan ulang skrip konversi bila sumber berubah.",
           "BEGIN;"]
    for table in ORDER:
        cols, rows = found[table]
        drop = DROP_COLS.get(table, set())
        keep = [i for i, c in enumerate(cols) if c not in drop]
        for r in rows:
            for i, c in enumerate(cols):
                if c in drop and r[i][0] != "null":
                    raise ValueError(f"Kolom {table}.{c} berisi data, tidak boleh dibuang")
        head = "INSERT INTO %s (%s) VALUES" % (
            TABLE_MAP[table], ", ".join(snake(cols[i]) for i in keep))
        for start in range(0, len(rows), 500):
            chunk = rows[start:start + 500]
            body = ",\n".join(
                "(" + ", ".join(lit(r[i]) for i in keep) + ")" for r in chunk)
            out.append(head + "\n" + body + ";")
        print(f"{table}: {len(rows)} baris")
    out.append("COMMIT;")
    open(dst, "w", encoding="utf-8").write("\n".join(out) + "\n")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
