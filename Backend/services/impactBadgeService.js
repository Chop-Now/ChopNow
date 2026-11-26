/**
 * A person's impact badges, worked out from their counted orders.
 *
 * Counted orders are the same ones the impact totals use (completed, impact
 * recorded), each worth its net meals and CO2e (what a refund took back is
 * already off). Walking them oldest first gives, for every badge, the order on
 * which the running total reached the target: that order's completion time is
 * the day the badge was earned.
 */
const Order = require('../models/Order');
const { BADGES } = require('../config/badges');

// Same definitions as controllers/analyticsController.js (the impact totals).
const COUNTED = { status: 'completed', 'impact.countedAt': { $exists: true } };
const COMPLETED_AT = { $ifNull: ['$statusTimestamps.completedAt', '$createdAt'] };
const NET = { $subtract: [1, { $ifNull: ['$impact.reversedFraction', 0] }] };

const round1 = (n) => Math.round((n || 0) * 10) / 10;

/** Pure: standings for [{ doneAt, meals, co2e }] sorted oldest first. */
function standingsFor(orders, badges = BADGES) {
  const totals = { meals: 0, co2: 0 };
  const reached = new Map();
  for (const o of orders) {
    totals.meals += o.meals || 0;
    totals.co2 += o.co2e || 0;
    for (const b of badges) {
      if (!reached.has(b.id) && totals[b.metric] >= b.target) reached.set(b.id, o.doneAt);
    }
  }
  return badges.map((b) => {
    const value = b.metric === 'meals' ? Math.round(totals.meals) : round1(totals.co2);
    const earned = totals[b.metric] >= b.target;
    return {
      id: b.id,
      name: b.name,
      goal: b.goal,
      about: b.about,
      metric: b.metric,
      target: b.target,
      value,
      earned,
      earnedAt: earned ? (reached.get(b.id) ?? null) : null,
      percent: earned ? 100 : Math.min(99, Math.floor((totals[b.metric] / b.target) * 100)),
    };
  });
}

async function badgesFor(userId) {
  const orders = await Order.aggregate([
    { $match: { ...COUNTED, customer: userId } },
    { $addFields: { doneAt: COMPLETED_AT } },
    { $sort: { doneAt: 1, _id: 1 } },
    {
      $project: {
        _id: 0,
        doneAt: 1,
        meals: { $multiply: [{ $ifNull: ['$impact.meals', 0] }, NET] },
        co2e: { $multiply: [{ $ifNull: ['$impact.co2e', 0] }, NET] },
      },
    },
  ]);
  return standingsFor(orders);
}

module.exports = { badgesFor, standingsFor };
