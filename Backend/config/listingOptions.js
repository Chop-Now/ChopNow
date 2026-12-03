/**
 * Allowed values for the optional listing fields the mobile app uses.
 * Shared by the Listing model, the request validators and the list filters.
 */
const DIETARY_TAGS = ['vegetarian', 'vegan', 'halal', 'gluten-free'];
const FULFILLMENT_VALUES = ['pickup', 'delivery'];

module.exports = { DIETARY_TAGS, FULFILLMENT_VALUES };
