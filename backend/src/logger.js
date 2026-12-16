'use strict';

// Log terstruktur: satu baris JSON per kejadian (dikumpulkan Fluent Bit ke PostgreSQL)
function log(level, fields) {
  console.log(JSON.stringify({ ts: new Date().toISOString(), level, service: 'axon-api', ...fields }));
}

module.exports = { log };
