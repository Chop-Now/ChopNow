const crypto = require('crypto');
const mongoose = require('mongoose');
const Order = require('../models/Order');
const Listing = require('../models/Listing');
const Business = require('../models/Business');
const User = require('../models/User');
const PlatformSettings = require('../models/PlatformSettings');
const { impactForItems } = require('../config/impactFactors');
const courier = require('./movingManService');
const { normalizeRwandaMobile } = require('../utils/phone');
const { cashPaymentsAvailable } = require('../utils/cashPayments');

/**
 * Multi-vendor checkout.
 *
 * A cart may hold listings from several vendors. The customer pays ONCE for
 * the whole cart, but each vendor gets its own Order (own notification,
 * pickup code, status, delivery and payout credit). The orders share a
 * `checkoutGroup` id and are paid by a single Payment (see paymentController).
 *
 * Every price is computed here from the stored listings and platform
 * settings - the client only says what it wants and how many.
 */

const MAX_VENDORS_PER_CHECKOUT = 10;
const MAX_LINES_PER_CHECKOUT = 50;

class CheckoutError extends Error {
  constructor(message, { status = 400, details } = {}) {
    super(message);
    this.status = status;
    this.details = details;
  }
}

/**
 * Both clients send deliveryDetails as `{ address: "<string>", location: { lat,
 * lng } }`, but the Order schema stores `address` as an object with a GeoJSON
 * `location`. Accept either shape and convert to the schema's, dropping
 * coordinates that aren't a valid lat/lng pair rather than storing garbage.
 */
const normalizeDeliveryDetails = (deliveryDetails) => {
  if (!deliveryDetails) return deliveryDetails;
  const { address, location, ...rest } = deliveryDetails;
  const addressObj =
    typeof address === 'string' ? { street: address.trim() } : { ...(address || {}) };

  const loc = location || addressObj.location;
  let coords;
  if (Array.isArray(loc?.coordinates)) {
    coords = loc.coordinates.map(Number);
  } else if (loc && loc.lat !== undefined && loc.lng !== undefined) {
    coords = [Number(loc.lng), Number(loc.lat)];
  }
  const [lng, lat] = coords || [];
  const validCoords =
    Number.isFinite(lng) && Number.isFinite(lat) && Math.abs(lat) <= 90 && Math.abs(lng) <= 180;

  if (validCoords) {
    addressObj.location = { type: 'Point', coordinates: [lng, lat] };
  } else {
    delete addressObj.location;
  }
  return { ...rest, address: addressObj };
};

const percentOf = (amount, percent) => Math.round((amount * (percent || 0)) / 100);

/**
 * Merges duplicate lines and validates shape. Returns [{ listingId, quantity }].
 */
const normalizeLines = (items) => {
  if (!Array.isArray(items) || items.length === 0) {
    throw new CheckoutError('Your cart is empty');
  }
  const byListing = new Map();
  for (const item of items) {
    const listingId = String(item?.listing || item?.listingId || '');
    const quantity = Number(item?.quantity);
    if (!mongoose.isValidObjectId(listingId)) {
      throw new CheckoutError('Each item needs a valid listing');
    }
    if (!Number.isInteger(quantity) || quantity < 1 || quantity > 1000) {
      throw new CheckoutError('Each item needs a whole-number quantity of at least 1');
    }
    byListing.set(listingId, (byListing.get(listingId) || 0) + quantity);
  }
  if (byListing.size > MAX_LINES_PER_CHECKOUT) {
    throw new CheckoutError(`A checkout can hold at most ${MAX_LINES_PER_CHECKOUT} items`);
  }
  return [...byListing.entries()].map(([listingId, quantity]) => ({ listingId, quantity }));
};

/**
 * Prices a cart without touching stock. Throws CheckoutError for anything the
 * customer must fix (unavailable listing, not enough stock, delivery not
 * offered, cash disabled...).
 *
 * @returns {Promise<{vendors: Array, totals: object, options: object}>}
 */
/**
 * How many of each limited listing this person already has in orders that are
 * not cancelled (unpaid ones count: their stock is held for them).
 * Returns Map<listingId, quantity>.
 */
const quantitiesAlreadyBought = async (customerId, listings, session) => {
  const limitedIds = listings.filter((l) => l.limitPerCustomer).map((l) => l._id);
  if (!customerId || limitedIds.length === 0) return new Map();
  const aggregate = Order.aggregate([
    {
      $match: {
        customer: new mongoose.Types.ObjectId(String(customerId)),
        status: { $ne: 'cancelled' },
        'items.listing': { $in: limitedIds },
      },
    },
    { $unwind: '$items' },
    { $match: { 'items.listing': { $in: limitedIds } } },
    { $group: { _id: '$items.listing', quantity: { $sum: '$items.quantity' } } },
  ]);
  if (session) aggregate.session(session);
  const rows = await aggregate;
  return new Map(rows.map((r) => [String(r._id), r.quantity]));
};

const buildQuote = async (
  {
    items,
    fulfillmentType,
    paymentMethod,
    deliveryDetails,
    requireDeliveryLocation = false,
    customerId,
  },
  settings
) => {
  if (!['pickup', 'delivery'].includes(fulfillmentType)) {
    throw new CheckoutError('Fulfillment type must be pickup or delivery');
  }
  settings = settings || (await PlatformSettings.getSettings());
  if (paymentMethod && !['mobile_money', 'cash'].includes(paymentMethod)) {
    throw new CheckoutError('Payment method must be mobile_money or cash');
  }
  if (paymentMethod === 'cash' && !cashPaymentsAvailable(settings)) {
    throw new CheckoutError('Cash payments are not available. Please pay with mobile money.');
  }

  const lines = normalizeLines(items);
  const listings = await Listing.find({ _id: { $in: lines.map((l) => l.listingId) } }).populate(
    'business',
    'name status address location acceptingOrders'
  );
  const listingById = new Map(listings.map((l) => [String(l._id), l]));
  const alreadyBought = await quantitiesAlreadyBought(customerId, listings);

  const problems = [];
  const vendorsById = new Map();
  for (const { listingId, quantity } of lines) {
    const listing = listingById.get(listingId);
    if (!listing || !listing.business) {
      problems.push({ listing: listingId, message: 'This item no longer exists' });
      continue;
    }
    const title = listing.title;
    if (!listing.isAvailable() || listing.business.status !== 'active') {
      problems.push({ listing: listingId, message: `"${title}" is no longer available` });
      continue;
    }
    if (listing.business.acceptingOrders === false) {
      problems.push({
        listing: listingId,
        message: `${listing.business.name || 'This shop'} is not taking new orders right now`,
      });
      continue;
    }
    if (listing.inventory.quantity < quantity) {
      problems.push({
        listing: listingId,
        message: `Only ${listing.inventory.quantity} of "${title}" left`,
      });
      continue;
    }
    // A shop may cap how many one person can buy: counted across all their orders for it.
    if (listing.limitPerCustomer) {
      const already = alreadyBought.get(listingId) || 0;
      if (already + quantity > listing.limitPerCustomer) {
        problems.push({
          listing: listingId,
          message:
            already > 0
              ? `You can buy at most ${listing.limitPerCustomer} of "${title}" and you already have ${already}`
              : `You can buy at most ${listing.limitPerCustomer} of "${title}" per person`,
        });
        continue;
      }
    }
    if (fulfillmentType === 'delivery' && listing.fulfillment !== 'delivery') {
      problems.push({ listing: listingId, message: `"${title}" is pickup only` });
      continue;
    }

    const businessId = String(listing.business._id);
    if (!vendorsById.has(businessId)) {
      vendorsById.set(businessId, { business: listing.business, items: [] });
    }
    const unitPrice = listing.pricing.price;
    vendorsById.get(businessId).items.push({
      listing: listing._id,
      title,
      quantity,
      unitPrice,
      subtotal: unitPrice * quantity,
      currency: listing.pricing.currency || 'RWF',
    });
  }

  if (problems.length) {
    throw new CheckoutError(problems[0].message, { details: problems });
  }
  if (vendorsById.size > MAX_VENDORS_PER_CHECKOUT) {
    throw new CheckoutError(
      `A checkout can include at most ${MAX_VENDORS_PER_CHECKOUT} different vendors`
    );
  }

  const platformFeePercent = settings.platformFeePercent ?? 10;
  const taxPercent = settings.taxPercent || 0;
  const deliveryCommissionPercent = settings.deliveryCommissionPercent ?? 10;

  // With the outside courier set up, a delivery costs what the courier charges for that shop and
  // that spot, and the customer pays exactly that. Without it, the flat platform fee applies.
  const useCourier = fulfillmentType === 'delivery' && courier.isConfigured();
  const dropoff = useCourier ? normalizeDeliveryDetails(deliveryDetails)?.address : undefined;
  const dropoffCoordinates = dropoff?.location?.coordinates;
  const deliveryNeedsLocation = useCourier && !courier.pinFromCoordinates(dropoffCoordinates);
  if (deliveryNeedsLocation && requireDeliveryLocation) {
    throw new CheckoutError('Please set your delivery location on the map');
  }
  const courierQuotes = new Map();
  if (useCourier && !deliveryNeedsLocation) {
    const entries = [...vendorsById.entries()];
    try {
      const quotes = await Promise.all(
        entries.map(([, { business }]) =>
          courier.quoteDelivery(
            {
              name: business.name,
              address: business.address,
              coordinates: business.location?.coordinates,
            },
            { address: dropoff, coordinates: dropoffCoordinates }
          )
        )
      );
      entries.forEach(([businessId], i) => courierQuotes.set(businessId, quotes[i]));
    } catch (err) {
      if (err instanceof courier.CourierError) {
        throw new CheckoutError(err.userMessage, { status: err.status === 503 ? 503 : 422 });
      }
      throw err;
    }
  }

  const vendors = [...vendorsById.values()].map(({ business, items: vendorItems }) => {
    const currency = vendorItems[0].currency;
    const subtotal = vendorItems.reduce((sum, i) => sum + i.subtotal, 0);
    const courierQuote = courierQuotes.get(String(business._id));
    const deliveryFee =
      fulfillmentType !== 'delivery'
        ? 0
        : useCourier
          ? courierQuote?.amountRwf || 0
          : settings.deliveryFee || 0;
    const deliveryCommission = percentOf(deliveryFee, deliveryCommissionPercent);
    const platformFee = percentOf(subtotal, platformFeePercent);
    const tax = percentOf(subtotal + deliveryFee, taxPercent);
    return {
      business: {
        _id: business._id,
        name: business.name,
        address: business.address,
        location: business.location,
      },
      items: vendorItems.map(({ currency: _c, ...i }) => i),
      pricing: {
        subtotal,
        deliveryFee,
        deliveryCommission,
        riderAmount: deliveryFee - deliveryCommission,
        platformFee,
        platformFeePercent,
        vendorAmount: subtotal - platformFee,
        tax,
        taxPercent,
        total: subtotal + deliveryFee + tax,
        currency,
      },
      // What the courier quoted, kept on the order so what it later bills can be compared.
      courier: courierQuote
        ? {
            provider: 'moving_man',
            quotedRwf: courierQuote.amountRwf,
            distanceKm: courierQuote.distanceKm,
            estMinutes: courierQuote.estMinutes,
          }
        : undefined,
    };
  });

  const sum = (key) => vendors.reduce((acc, v) => acc + v.pricing[key], 0);

  // Estimated impact of buying this cart, from the same function that records it
  // when an order completes - so the cart preview never disagrees with My Impact.
  const impactItems = vendors.flatMap((v) => v.items);
  const impactListings = new Map(
    listings.map((l) => [String(l._id), { category: l.category, unit: l.inventory?.unit }])
  );
  const { totals: impact } = impactForItems(impactItems, impactListings);

  return {
    vendors,
    impact,
    totals: {
      subtotal: sum('subtotal'),
      deliveryFee: sum('deliveryFee'),
      tax: sum('tax'),
      total: sum('total'),
      currency: vendors[0]?.pricing.currency || 'RWF',
    },
    options: {
      cashPaymentsEnabled: cashPaymentsAvailable(settings),
      deliveryFeePerVendor: settings.deliveryFee || 0,
      // True when delivery is priced by the courier per address, so the cart knows to ask for
      // the delivery location before it can show a delivery price.
      courierDelivery: useCourier,
      deliveryNeedsLocation,
      taxPercent,
      taxLabel: settings.taxLabel || 'VAT',
    },
  };
};

/**
 * Reserves stock for every line and creates one pending_payment Order per
 * vendor, all in one transaction - either the whole checkout is placed or
 * nothing is (no half-reserved carts).
 *
 * @returns {Promise<{checkoutGroup: ObjectId, orders: Order[], quote: object}>}
 */
const placeCheckout = async ({
  customerId,
  items,
  fulfillmentType,
  deliveryDetails,
  pickupDetails,
  paymentMethod,
}) => {
  if (!paymentMethod) {
    throw new CheckoutError('Payment method must be mobile_money or cash');
  }
  if (fulfillmentType === 'delivery') {
    const address = deliveryDetails?.address;
    const hasAddress =
      typeof address === 'string' ? address.trim().length > 0 : !!(address && address.street);
    if (!hasAddress) {
      throw new CheckoutError('Delivery address required for delivery orders');
    }
  }

  const quote = await buildQuote({
    items,
    fulfillmentType,
    paymentMethod,
    deliveryDetails,
    requireDeliveryLocation: true,
    customerId,
  });
  const normalizedDelivery =
    fulfillmentType === 'delivery' ? normalizeDeliveryDetails(deliveryDetails) : undefined;

  // The rider has to be able to call the person receiving the food: the number typed at checkout,
  // else the one on their profile. A number that is there but is not a Rwandan mobile is refused
  // so the mistake is fixed now, not by a rider who can't get through. With the courier on, a
  // delivery with no number at all is refused too.
  if (normalizedDelivery) {
    const customer = await User.findById(customerId).select('firstName lastName phone');
    const given = deliveryDetails?.recipientPhone || customer?.phone;
    const canonical = normalizeRwandaMobile(given);
    if (given && !canonical) {
      throw new CheckoutError(
        'Please enter a Rwandan mobile number the rider can call, for example 0788 123 456'
      );
    }
    if (!given && courier.isConfigured()) {
      throw new CheckoutError('Please add a phone number the rider can call');
    }
    if (canonical) normalizedDelivery.recipientPhone = `+${canonical}`;
    if (!normalizedDelivery.recipientName) {
      normalizedDelivery.recipientName =
        `${customer?.firstName || ''} ${customer?.lastName || ''}`.trim() || undefined;
    }
  }
  const checkoutGroup = new mongoose.Types.ObjectId();

  let orders = [];
  const session = await mongoose.startSession();
  try {
    await session.withTransaction(async () => {
      orders = [];

      // The per-person limit was checked when the quote was built, outside this transaction, so
      // two checkouts fired at the same instant could both pass it. Writing to the customer's own
      // record first makes any second checkout by the same person wait (a write conflict, which
      // the transaction retries), and the limit is then counted again on the latest data.
      await User.updateOne(
        { _id: customerId },
        { $inc: { 'stats.ordersCount': quote.vendors.length } },
        { session }
      );
      const boughtItems = quote.vendors.flatMap((v) => v.items);
      const limited = await Listing.find({
        _id: { $in: boughtItems.map((i) => i.listing) },
        limitPerCustomer: { $gt: 0 },
      })
        .select('limitPerCustomer title')
        .session(session);
      if (limited.length) {
        const already = await quantitiesAlreadyBought(customerId, limited, session);
        for (const listing of limited) {
          const item = boughtItems.find((i) => String(i.listing) === String(listing._id));
          const have = already.get(String(listing._id)) || 0;
          if (item && have + item.quantity > listing.limitPerCustomer) {
            throw new CheckoutError(
              have > 0
                ? `You can buy at most ${listing.limitPerCustomer} of "${listing.title}" and you already have ${have}`
                : `You can buy at most ${listing.limitPerCustomer} of "${listing.title}" per person`
            );
          }
        }
      }

      for (const vendor of quote.vendors) {
        for (const item of vendor.items) {
          const updated = await Listing.findOneAndUpdate(
            {
              _id: item.listing,
              status: 'active',
              'inventory.quantity': { $gte: item.quantity },
            },
            {
              $inc: {
                'inventory.quantity': -item.quantity,
                'inventory.reserved': item.quantity,
                'stats.orders': 1,
              },
            },
            { session, new: true }
          );
          if (!updated) {
            throw new CheckoutError(`Not enough stock left for "${item.title}"`);
          }
          if (updated.inventory.quantity === 0) {
            updated.status = 'sold_out';
            await updated.save({ session });
          }
        }

        const [order] = await Order.create(
          [
            {
              customer: customerId,
              business: vendor.business._id,
              listing: vendor.items[0].listing,
              checkoutGroup,
              items: vendor.items,
              pricing: vendor.pricing,
              fulfillmentType,
              deliveryDetails: normalizedDelivery,
              ...(vendor.courier ? { courier: vendor.courier } : {}),
              pickupDetails:
                fulfillmentType === 'pickup'
                  ? {
                      ...(pickupDetails || {}),
                      pickupCode: crypto
                        .randomBytes(4)
                        .toString('hex')
                        .substring(0, 6)
                        .toUpperCase(),
                    }
                  : undefined,
              status: 'pending_payment',
              // Never taken from the client: a client-sent 'completed' would
              // make an unpaid order look paid (and refundable).
              payment: { paymentMethod, paymentStatus: 'pending' },
            },
          ],
          { session }
        );
        orders.push(order);

        await Business.findByIdAndUpdate(
          vendor.business._id,
          { $inc: { 'stats.totalOrders': 1 } },
          { session }
        );
      }
    });
  } finally {
    session.endSession();
  }

  return { checkoutGroup, orders, quote };
};

module.exports = {
  CheckoutError,
  buildQuote,
  placeCheckout,
  normalizeDeliveryDetails,
};
