const { total } = require('./cart');

function charge(order) {
  return { amount: total(order.items), currency: order.currency };
}

module.exports = { charge };
