/**
 * Impact milestone badges.
 *
 * A badge is not stored anywhere: it is worked out from a person's counted
 * orders (see services/impactBadgeService.js), so it can never disagree with
 * the impact figures, and a refunded order takes its share back automatically.
 * Change a target here and every person's badges follow.
 *
 * `metric` is the running total the badge is measured on:
 *   meals - meals rescued, co2 - kilograms of CO2e avoided.
 */
const BADGES = [
  {
    id: 'first_rescue',
    name: 'First Rescue',
    goal: 'Rescue your first meal',
    about: 'Your first meal kept good food out of the bin. Every rescue starts here.',
    metric: 'meals',
    target: 1,
  },
  {
    id: 'food_waste_warrior',
    name: 'Food Waste Warrior',
    goal: '20+ meals rescued',
    about:
      'You have actively prevented good food from being discarded in Kigali by rescuing 20 or more meals.',
    metric: 'meals',
    target: 20,
  },
  {
    id: 'carbon_crusader',
    name: 'Carbon Crusader',
    goal: 'Avoid 50 kg CO2e',
    about: 'Avoid 50 kg of greenhouse gas emissions through the meals you rescue.',
    metric: 'co2',
    target: 50,
  },
  {
    id: 'kigali_legend',
    name: 'Kigali Legend',
    goal: '100+ meals rescued',
    about:
      'A hundred meals rescued. You are one of the people keeping good food out of the bin in Kigali.',
    metric: 'meals',
    target: 100,
  },
];

module.exports = { BADGES };
