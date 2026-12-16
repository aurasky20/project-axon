import kpiStrip from './kpiStrip.js';
import ordersByYear from './ordersByYear.js';
import monthlyOrders from './monthlyOrders.js';
import paymentsByYear from './paymentsByYear.js';
import orderStatus from './orderStatus.js';
import topProducts from './topProducts.js';
import productLines from './productLines.js';
import vendors from './vendors.js';
import unorderedProducts from './unorderedProducts.js';
import customersByCountry from './customersByCountry.js';
import topCustomers from './topCustomers.js';
import salesReps from './salesReps.js';
import orderReview from './orderReview.js';
import statusHistory from './statusHistory.js';
import slowestShipping from './slowestShipping.js';
import insights from './insights.js';
import systemStatus from './systemStatus.js';
import logPipeline from './logPipeline.js';

export const widgets = [
  kpiStrip, ordersByYear, monthlyOrders, paymentsByYear, orderStatus,
  topProducts, productLines, vendors, unorderedProducts,
  customersByCountry, topCustomers, salesReps,
  orderReview, statusHistory, slowestShipping, insights, systemStatus, logPipeline,
];
