const mongoose = require('mongoose');
const Dispute = require('../models/Dispute');
const Order = require('../models/Order');
const Business = require('../models/Business');
const Payment = require('../models/Payment');
const RefundRequest = require('../models/RefundRequest');
const logger = require('../utils/logger');
const Payout = require('../models/Payout');
const { recordEntry, notifyPayee } = require('../services/ledgerService');
const { syncOrderImpactWithRefunds } = require('../services/impactService');
const Notification = require('../models/Notification');
const User = require('../models/User');
const {
  sendRefundCompletedEmail,
  sendVendorComplaintOpenedEmail,
  sendVendorComplaintResolvedEmail,
} = require('../utils/emailService');
const { uploadMultipleToCloudinary } = require('../utils/cloudinaryUpload');

// Maps the mobile app's "what went wrong?" reason labels (dispute_screen.dart)
// to the Dispute model's `type` enum, since the client never sends `type`.
const REASON_TYPE_MAP = {
  'Wrong item received': 'other',
  'Missing items': 'missing_item',
  'Food quality issue': 'poor_quality',
  'Order never arrived': 'delivery_issue',
  Overcharged: 'refund',
  Other: 'other',
};

// Tell the vendor a customer reported a problem, so they hear it from us first.
const personName = (u) => `${u?.firstName || ''} ${u?.lastName || ''}`.trim() || 'A customer';

// The shop owner's email, or null when they switched email notifications off
// (`respectPreference`) or have no address.
const shopOwnerEmail = async (businessId, { respectPreference } = {}) => {
  const business = await Business.findById(businessId).select('owner name').lean();
  if (!business?.owner) return null;
  const owner = await User.findById(business.owner).select('email preferences').lean();
  if (!owner?.email) return null;
  if (respectPreference && owner.preferences?.notifications?.email === false) return null;
  return { email: owner.email, businessName: business.name };
};

const emailVendorDisputeOpened = async (order, dispute) => {
  const to = await shopOwnerEmail(order.business, { respectPreference: true });
  if (!to) return;
  const customer = await User.findById(dispute.customer).select('firstName lastName').lean();
  await sendVendorComplaintOpenedEmail(to.email, to.businessName, {
    order,
    dispute,
    customerName: personName(customer),
  });
};

// Money and decisions are transactional, so this ignores the marketing-email preference.
const emailVendorDisputeResolved = async (dispute, settlement) => {
  const to = await shopOwnerEmail(dispute.business);
  if (!to) return;
  const [order, customer] = await Promise.all([
    Order.findById(dispute.order).select('orderNumber pricing').lean(),
    User.findById(dispute.customer).select('firstName lastName').lean(),
  ]);
  if (!order) return;
  await sendVendorComplaintResolvedEmail(to.email, to.businessName, {
    order,
    dispute,
    customerName: personName(customer),
    ...(settlement || {}),
  });
};

const notifyDisputeOpened = async (order, dispute) => {
  const business = await Business.findById(order.business).select('owner name');
  if (!business?.owner) return;
  emailVendorDisputeOpened(order, dispute).catch((err) =>
    logger.error({ err, disputeId: dispute._id }, 'Vendor dispute opened email failed')
  );
  await Notification.createNotification({
    user: business.owner,
    title: 'A customer reported a problem',
    message: `A customer reported a problem with order #${order.orderNumber}: ${dispute.title}. Our team will review it.`,
    type: 'dispute_opened',
    relatedOrder: order._id,
    relatedBusiness: business._id,
    link: '/dashboard',
  });
};

// Tell the customer how their report was settled.
const RESOLUTION_MESSAGES = {
  full_refund: 'You will be refunded in full.',
  partial_refund: 'You will receive a partial refund.',
};
const notifyDisputeResolved = async (dispute) => {
  const order = await Order.findById(dispute.order).select('orderNumber');
  const action = dispute.resolution?.action;
  const refundAmount = Number(dispute.resolution?.amount);
  // Say how much is coming back when the admin recorded an amount.
  const outcome =
    action === 'partial_refund' && refundAmount > 0
      ? `You will receive a partial refund of RWF ${refundAmount.toLocaleString('en-US')}.`
      : action === 'full_refund' && refundAmount > 0
        ? `You will be refunded in full (RWF ${refundAmount.toLocaleString('en-US')}).`
        : RESOLUTION_MESSAGES[action] || 'Our team has reviewed your report and closed it.';
  const comment = dispute.resolution?.comment ? ` ${dispute.resolution.comment}` : '';
  await Notification.createNotification({
    user: dispute.customer,
    title: 'Your report was resolved',
    message: `Your report about order #${order?.orderNumber}: ${outcome}${comment}`,
    type: 'dispute_resolved',
    relatedOrder: dispute.order,
    relatedBusiness: dispute.business,
    link: '/my-orders',
  });
};

/**
 * @desc    Create a dispute/refund request
 * @route   POST /api/disputes
 * @access  Private (Customer)
 */
const createDispute = async (req, res) => {
  const { order: orderId, type, title, description, reason, evidence } = req.body;

  try {
    const order = await Order.findById(orderId);
    if (!order) {
      return res.status(404).json({ message: 'Order not found' });
    }

    // Ensure user owns the order
    if (order.customer.toString() !== req.user._id.toString()) {
      return res.status(403).json({ message: 'Not authorized to dispute this order' });
    }

    if (order.status === 'pending_payment' || !(await isOrderPaid(order))) {
      return res.status(400).json({
        message: 'You can only report a problem on an order you have paid for',
      });
    }

    const alreadyOpen = await Dispute.exists({
      order: orderId,
      customer: req.user._id,
      status: { $in: ['open', 'under_review', 'escalated'] },
    });
    if (alreadyOpen) {
      return res.status(409).json({
        message:
          'You have already reported a problem with this order. Our team is looking into it.',
      });
    }

    const dispute = await Dispute.create({
      order: orderId,
      customer: req.user._id,
      business: order.business,
      type: type || REASON_TYPE_MAP[reason] || 'other',
      title: title || reason || 'Dispute reported',
      description,
      evidence,
      timeline: [{ event: 'Dispute created' }],
    });

    notifyDisputeOpened(order, dispute).catch((err) =>
      logger.error({ err, disputeId: dispute._id }, 'Dispute opened notification failed')
    );

    res.status(201).json(dispute);
  } catch (error) {
    logger.error({ err: error }, 'Dispute error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get my disputes
 * @route   GET /api/disputes/me
 * @access  Private (Customer)
 */
const getMyDisputes = async (req, res) => {
  try {
    const disputes = await Dispute.find({ customer: req.user._id })
      .populate('business', 'name')
      .sort({ createdAt: -1 });
    res.json(disputes);
  } catch (error) {
    logger.error({ err: error }, 'Dispute error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get disputes for my business
 * @route   GET /api/disputes/business
 * @access  Private (Admin/Business Owner/Manager)
 */
const getBusinessDisputes = async (req, res) => {
  try {
    // If admin, return all disputes
    if (req.user.activeRole === 'admin' || req.user.roles?.includes('admin')) {
      const disputes = await Dispute.find({})
        .populate('customer', 'firstName lastName email phone')
        .populate('business', 'name')
        .populate('order', 'orderNumber pricing status payment')
        .sort({ createdAt: -1 });
      return res.json({ disputes });
    }

    // For business owner, find their business first
    const business = await Business.findOne({ owner: req.user._id });
    if (!business) {
      return res.json({ disputes: [] });
    }

    // A shop sees who complained, not their email address (ChopNow handles the contact).
    const disputes = await Dispute.find({ business: business._id })
      .populate('customer', 'firstName lastName')
      .populate('order', 'orderNumber pricing.total pricing.currency pricing.vendorAmount')
      .sort({ createdAt: -1 });
    res.json({ disputes });
  } catch (error) {
    logger.error({ err: error }, 'Dispute error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get all disputes (Admin/Support)
 * @route   GET /api/disputes/admin
 * @access  Private (Admin/Support)
 */
const getAdminDisputes = async (req, res) => {
  try {
    const disputes = await Dispute.find({})
      .populate('customer', 'firstName lastName email phone')
      .populate('business', 'name')
      .populate('order', 'orderNumber pricing status payment')
      .sort({ priority: -1, createdAt: -1 });
    res.json({ disputes });
  } catch (error) {
    logger.error({ err: error }, 'Dispute error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get dispute by ID
 * @route   GET /api/disputes/:id
 * @access  Private
 */
const getDisputeById = async (req, res) => {
  try {
    const dispute = await Dispute.findById(req.params.id)
      .populate('customer', 'firstName lastName email phone')
      .populate('business', 'name contact')
      .populate('order');

    if (!dispute) {
      return res.status(404).json({ message: 'Dispute not found' });
    }

    // Check authorization - user must be customer, business owner, or admin
    const isCustomer = dispute.customer._id.toString() === req.user._id.toString();
    const isAdmin = req.user.roles?.includes('admin');

    if (!isCustomer && !isAdmin) {
      return res.status(403).json({ message: 'Not authorized to view this dispute' });
    }

    res.json(dispute);
  } catch (error) {
    logger.error({ err: error }, 'Dispute error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get dispute statistics
 * @route   GET /api/disputes/stats
 * @access  Private (Admin/Support)
 */
const getDisputeStats = async (req, res) => {
  try {
    // Get today's date range
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const tomorrow = new Date(today);
    tomorrow.setDate(tomorrow.getDate() + 1);

    // Count resolved today
    const resolvedToday = await Dispute.countDocuments({
      status: 'resolved',
      'resolution.resolvedAt': { $gte: today, $lt: tomorrow },
    });

    // Count by priority
    const critical = await Dispute.countDocuments({
      status: { $ne: 'resolved' },
      priority: 'critical',
    });
    const high = await Dispute.countDocuments({ status: { $ne: 'resolved' }, priority: 'high' });
    const medium = await Dispute.countDocuments({
      status: { $ne: 'resolved' },
      priority: 'medium',
    });
    const low = await Dispute.countDocuments({ status: { $ne: 'resolved' }, priority: 'low' });

    // Total active (not resolved/closed)
    const totalActive = await Dispute.countDocuments({ status: { $nin: ['resolved', 'closed'] } });

    // Calculate average resolution time (for disputes resolved today)
    const resolvedDisputes = await Dispute.find({
      status: 'resolved',
      'resolution.resolvedAt': { $gte: today, $lt: tomorrow },
    });

    let avgResolutionMinutes = 0;
    if (resolvedDisputes.length > 0) {
      const totalMinutes = resolvedDisputes.reduce((sum, d) => {
        const created = new Date(d.createdAt).getTime();
        const resolved = new Date(d.resolution.resolvedAt).getTime();
        return sum + (resolved - created) / (1000 * 60);
      }, 0);
      avgResolutionMinutes = Math.round(totalMinutes / resolvedDisputes.length);
    }

    res.json({
      resolvedToday,
      totalActive,
      byPriority: { critical, high, medium, low },
      avgResolutionMinutes,
    });
  } catch (error) {
    logger.error({ err: error }, 'Dispute error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

const REFUND_ACTIONS = ['full_refund', 'partial_refund'];

// Money actually reached us: cash, a settled MoMo payment on the order (or one already
// being refunded), or a completed pawaPay deposit recorded for it.
const isOrderPaid = async (order, session = null) => {
  if (order.payment?.paymentMethod === 'cash') return true;
  if (['completed', 'refund_pending', 'refunded'].includes(order.payment?.paymentStatus)) {
    return true;
  }
  return Boolean(await Payment.exists({ order: order._id, status: 'completed' }).session(session));
};

// Thrown inside resolveDispute's transaction to abort it (undoing the claim)
// and answer with a 4xx.
class ResolveRejection extends Error {
  constructor(code, message) {
    super(message);
    this.code = code;
  }
}

/**
 * @desc    Resolve a dispute
 * @route   PATCH /api/disputes/:id/resolve
 * @access  Private (Admin/Support)
 */
const resolveDispute = async (req, res) => {
  const { action, amount, comment, refundFundedBy } = req.body;

  const session = await mongoose.startSession();
  try {
    let resolved = null;
    let vendorNotice = null;
    let noticeBusiness = null;
    // What the refund cost the shop, for the shop's email and dispute record.
    let settlement = null;

    // Everything below commits together, and the dispute is claimed with a
    // status-filtered update first: two concurrent resolve calls can no longer
    // both pass an in-memory "already resolved?" check and each queue a refund.
    await session.withTransaction(async () => {
      resolved = null;
      vendorNotice = null;
      settlement = null;

      const dispute = await Dispute.findOneAndUpdate(
        { _id: req.params.id, status: { $ne: 'resolved' } },
        { $set: { status: 'resolved' } },
        { new: true, session }
      );
      if (!dispute) {
        const exists = await Dispute.exists({ _id: req.params.id }).session(session);
        throw exists
          ? new ResolveRejection(400, 'Dispute is already resolved')
          : new ResolveRejection(404, 'Dispute not found');
      }

      let resolutionAmount = amount;

      // C8 fix: previously this endpoint just flipped dispute.status to
      // 'resolved' regardless of `action` - a 'full_refund'/'partial_refund'
      // never actually moved money or touched the order/payment at all. There is
      // no real pawaPay refund/reversal API integrated in this codebase, so
      // rather than silently claim success, this creates a tracked
      // RefundRequest (status 'pending_manual') the ops team can see and action,
      // and marks the order's payment as refund-pending.
      if (REFUND_ACTIONS.includes(action)) {
        const order = await Order.findById(dispute.order).session(session);
        if (!order) {
          throw new ResolveRejection(404, 'Associated order not found');
        }

        // Never queue a refund of money that was never received
        if (!(await isOrderPaid(order, session))) {
          throw new ResolveRejection(
            400,
            'This order was never paid, so there is nothing to refund'
          );
        }

        resolutionAmount = action === 'full_refund' ? order.pricing.total : Number(amount);

        if (!resolutionAmount || resolutionAmount <= 0) {
          throw new ResolveRejection(400, 'A positive refund amount is required');
        }

        // Refunds already queued for this order (e.g. from cancelling it after
        // payment, or an earlier dispute) count against the order total.
        const [{ refunded = 0 } = {}] = await RefundRequest.aggregate([
          { $match: { order: order._id, status: { $ne: 'failed' } } },
          { $group: { _id: null, refunded: { $sum: '$amount' } } },
        ]).session(session);
        if (resolutionAmount + refunded > order.pricing.total) {
          throw new ResolveRejection(
            400,
            refunded
              ? `Refund amount exceeds what is left to refund (${order.pricing.total - refunded} ${order.pricing.currency})`
              : 'Refund amount cannot exceed the order total'
          );
        }

        const payment = await Payment.findOne({
          $or: [{ order: order._id }, { orders: order._id }],
          status: 'completed',
        }).session(session);

        // Vendor's fault: their proportional share of the refund comes back
        // out of what they earn for this order. Platform goodwill: ChopNow
        // absorbs it and the vendor keeps their earnings.
        const fundedBy = refundFundedBy === 'platform' ? 'platform' : 'vendor';
        let vendorDeduction = 0;
        let balanceAfter;
        if (fundedBy === 'vendor' && order.pricing.total > 0) {
          const alreadyDeducted = order.pricing.vendorRefunded || 0;
          vendorDeduction = Math.min(
            Math.round((resolutionAmount * order.pricing.vendorAmount) / order.pricing.total),
            Math.max(0, order.pricing.vendorAmount - alreadyDeducted)
          );
          if (vendorDeduction > 0) {
            // Record it on the order either way (so completion never credits it
            // again); if the vendor was already credited, take it back now. The
            // balance may go negative - payouts then wait until it recovers.
            order.pricing.vendorRefunded = alreadyDeducted + vendorDeduction;
            const currency = order.pricing.currency || 'RWF';
            if (order.status === 'completed') {
              const biz = await Business.findOneAndUpdate(
                { _id: order.business },
                { $inc: { 'stats.balance': -vendorDeduction } },
                { new: true, session }
              );
              balanceAfter = biz?.stats?.balance;
              await recordEntry(
                {
                  business: order.business,
                  type: 'refund_deduction',
                  amount: -vendorDeduction,
                  balanceAfter: biz?.stats?.balance,
                  currency,
                  order: order._id,
                  dispute: dispute._id,
                  createdBy: req.user._id,
                  description: `Refund on order ${order.orderNumber} (vendor's fault): your share ${vendorDeduction} deducted`,
                },
                session
              );
              vendorNotice = `A customer refund on order ${order.orderNumber} was resolved as the vendor's fault. ${vendorDeduction} ${currency} was deducted from your balance.`;

              // Not enough balance left to cover it, and a payout request is
              // still waiting (not yet being paid)? Take the shortfall out of
              // that request instead of paying out money that's owed back.
              if ((biz?.stats?.balance || 0) < 0) {
                const waiting = await Payout.findOne({
                  business: order.business,
                  status: 'requested',
                })
                  .sort({ createdAt: -1 })
                  .session(session);
                if (waiting) {
                  const cut = Math.min(waiting.amount, -biz.stats.balance);
                  waiting.amount -= cut;
                  waiting.adjustments.push({
                    amount: -cut,
                    reason: `Refund on order ${order.orderNumber}`,
                    dispute: dispute._id,
                    by: req.user._id,
                  });
                  if (waiting.amount === 0) {
                    waiting.status = 'cancelled';
                    waiting.failureReason = 'The whole amount went to cover a customer refund';
                  }
                  await waiting.save({ session });
                  const after = await Business.findOneAndUpdate(
                    { _id: order.business },
                    { $inc: { 'stats.balance': cut } },
                    { new: true, session }
                  );
                  balanceAfter = after?.stats?.balance;
                  await recordEntry(
                    {
                      business: order.business,
                      type: 'payout_adjustment',
                      amount: cut,
                      balanceAfter: after?.stats?.balance,
                      currency,
                      payout: waiting._id,
                      order: order._id,
                      dispute: dispute._id,
                      createdBy: req.user._id,
                      description: `Payout request reduced by ${cut} to cover the refund on order ${order.orderNumber}`,
                    },
                    session
                  );
                  vendorNotice +=
                    ` Your pending payout request was reduced by ${cut} ${currency} to cover it` +
                    (waiting.status === 'cancelled'
                      ? ' (the whole request was used, so it was cancelled).'
                      : ` - it is now ${waiting.amount} ${currency}.`);
                }
              }
            } else {
              vendorNotice = `A customer refund on order ${order.orderNumber} was resolved as the vendor's fault. Your earnings from this order will be ${vendorDeduction} ${currency} lower.`;
            }
          }
        }

        await RefundRequest.create(
          [
            {
              order: order._id,
              dispute: dispute._id,
              payment: payment?._id,
              business: dispute.business,
              customer: dispute.customer,
              amount: resolutionAmount,
              currency: order.pricing.currency,
              reason: comment,
              fundedBy,
              vendorDeduction,
              requestedBy: req.user._id,
            },
          ],
          { session }
        );

        order.payment.paymentStatus = 'refund_pending';
        await order.save({ session });

        settlement = {
          refundAmount: resolutionAmount,
          fundedBy,
          vendorDeduction,
          balanceAfter,
          orderCompleted: order.status === 'completed',
        };

        // A refunded meal was not rescued: take the same share of the order's
        // environmental impact back (no-op until the order completes, at which
        // point completion nets it off).
        await syncOrderImpactWithRefunds(order._id, session);

        dispute.timeline.push({
          event: `Refund of ${resolutionAmount} ${order.pricing.currency} queued for manual processing (${
            fundedBy === 'vendor'
              ? `vendor's fault - ${vendorDeduction} deducted from vendor earnings`
              : 'platform goodwill'
          })`,
        });
      }

      dispute.resolution = {
        action,
        amount: resolutionAmount,
        comment,
        ...(settlement
          ? { fundedBy: settlement.fundedBy, vendorDeduction: settlement.vendorDeduction }
          : {}),
        resolvedBy: req.user._id,
        resolvedAt: Date.now(),
      };
      dispute.timeline.push({ event: `Resolved with action: ${action}` });

      await dispute.save({ session });
      resolved = dispute;
    });

    if (vendorNotice) {
      noticeBusiness = resolved.business;
      notifyPayee(
        { business: noticeBusiness },
        {
          title: 'Refund deducted',
          message: `${vendorNotice} Reference ${resolved.ticketNumber || ''}.${
            resolved.resolution?.comment ? ` Reason: ${resolved.resolution.comment}` : ''
          }`.replace(/\s+\./g, '.'),
        }
      );
    }
    // The shop is always emailed the outcome, whether or not money was taken, with the
    // order, the customer, the reason and the maths.
    emailVendorDisputeResolved(resolved, settlement).catch((err) =>
      logger.error({ err, disputeId: resolved._id }, 'Vendor dispute resolved email failed')
    );
    notifyDisputeResolved(resolved).catch((err) =>
      logger.error({ err, disputeId: resolved._id }, 'Dispute resolved notification failed')
    );
    res.json(resolved);
  } catch (error) {
    // A rejection thrown inside withTransaction aborted it, undoing the claim.
    if (error instanceof ResolveRejection) {
      return res.status(error.code).json({ message: error.message });
    }
    logger.error({ err: error }, 'Dispute error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  } finally {
    session.endSession();
  }
};

/**
 * @desc    Get refund requests queued for manual processing (ops queue)
 * @route   GET /api/disputes/refund-requests
 * @access  Private (Admin/Support)
 */
const getRefundRequests = async (req, res) => {
  try {
    const filter = {};
    if (req.query.status) {
      filter.status = req.query.status;
    }

    const refundRequests = await RefundRequest.find(filter)
      .populate('order', 'orderNumber pricing')
      .populate('business', 'name')
      .populate('customer', 'firstName lastName email phone')
      .populate('payment', 'payerPhoneNumber correspondent providerTransactionId')
      .sort({ createdAt: -1 });

    res.json({ refundRequests });
  } catch (error) {
    logger.error({ err: error }, 'Get refund requests error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/** In-app notice (and, when it was sent, an email) for the customer owed a refund. */
async function notifyRefundOutcome(refund, status) {
  const [order, customer] = await Promise.all([
    Order.findById(refund.order).select('orderNumber pricing.currency business'),
    User.findById(refund.customer).select('email firstName lastName'),
  ]);
  if (!order || !customer) return;
  const currency = order.pricing?.currency || 'RWF';
  const amount = `${currency} ${(refund.amount || 0).toLocaleString()}`;
  const sent = status === 'completed';
  await Notification.createNotification({
    user: customer._id,
    title: sent ? 'Refund Sent' : 'Refund Problem',
    message: sent
      ? `Your refund of ${amount} for order #${order.orderNumber} has been sent to your mobile money number.`
      : `We could not send your refund of ${amount} for order #${order.orderNumber}. Please contact us from the Contact page so we can sort it out.`,
    type: sent ? 'refund_completed' : 'refund_failed',
    relatedOrder: order._id,
    relatedBusiness: order.business,
    link: '/my-orders',
    metadata: { orderNumber: order.orderNumber, amount: refund.amount, currency },
  });
  if (sent && customer.email) {
    const name = `${customer.firstName || ''} ${customer.lastName || ''}`.trim() || 'Customer';
    await sendRefundCompletedEmail(customer.email, name, order, refund.amount);
  }
}

/**
 * @desc    Record the outcome of a queued refund once ops has sent the money
 *          back (or could not)
 * @route   PATCH /api/disputes/refund-requests/:id
 * @access  Private (Admin/Support)
 */
const updateRefundRequest = async (req, res) => {
  try {
    const { status, notes } = req.body;
    if (!mongoose.isValidObjectId(req.params.id)) {
      return res.status(400).json({ message: 'Invalid refund request id' });
    }

    // A note alone (no status) corrects the free-text record on an already settled refund,
    // e.g. a mistyped mobile-money reference. It never changes the money or the status.
    if (status === undefined) {
      if (typeof notes !== 'string' || notes.length > 500) {
        return res.status(400).json({ message: 'Provide a note of up to 500 characters' });
      }
      const edited = await RefundRequest.findOneAndUpdate(
        { _id: req.params.id, status: { $in: ['completed', 'failed'] } },
        { $set: { notes: notes.trim() } },
        { new: true }
      );
      if (!edited) {
        return res
          .status(400)
          .json({ message: 'Only a settled refund can have its note edited here' });
      }
      return res.json({ message: 'Note updated', refundRequest: edited });
    }

    if (!['completed', 'failed'].includes(status)) {
      return res.status(400).json({ message: "Status must be 'completed' or 'failed'" });
    }

    // Only a pending refund can be settled, and only once - two admins clicking
    // at the same time can't both record it.
    const refund = await RefundRequest.findOneAndUpdate(
      { _id: req.params.id, status: 'pending_manual' },
      {
        $set: {
          status,
          completedBy: req.user._id,
          completedAt: new Date(),
          ...(typeof notes === 'string' && notes.trim() ? { notes: notes.trim() } : {}),
        },
      },
      { new: true }
    );
    if (!refund) {
      const exists = await RefundRequest.exists({ _id: req.params.id });
      return exists
        ? res.status(400).json({ message: 'This refund has already been processed' })
        : res.status(404).json({ message: 'Refund request not found' });
    }

    // A refund that fell through means the customer keeps the food: give back
    // the impact that was taken off when it was queued.
    if (status === 'failed') {
      const impactSession = await mongoose.startSession();
      try {
        await impactSession.withTransaction(() =>
          syncOrderImpactWithRefunds(refund.order, impactSession)
        );
      } finally {
        impactSession.endSession();
      }
    }

    // Once nothing is left waiting, say how the order's payment ended up:
    // paid back in full -> refunded; paid back in part (or the refund fell
    // through) -> back to "completed" with the amount actually returned, so it
    // never keeps reading "refund being sent".
    {
      const [{ outstanding = 0, paidBack = 0 } = {}] = await RefundRequest.aggregate([
        { $match: { order: refund.order } },
        {
          $group: {
            _id: null,
            outstanding: {
              $sum: { $cond: [{ $eq: ['$status', 'pending_manual'] }, 1, 0] },
            },
            paidBack: { $sum: { $cond: [{ $eq: ['$status', 'completed'] }, '$amount', 0] } },
          },
        },
      ]);
      const order = await Order.findById(refund.order).select('pricing.total');
      if (order && outstanding === 0) {
        if (paidBack >= order.pricing.total) {
          // Only an order that was waiting on a refund becomes "refunded". A refund for a
          // duplicate payment leaves the order (paid once, rightly) as it was.
          await Order.updateOne(
            { _id: refund.order, 'payment.paymentStatus': 'refund_pending' },
            { $set: { 'payment.paymentStatus': 'refunded', 'payment.refundedAmount': paidBack } }
          );
        } else {
          await Order.updateOne(
            { _id: refund.order, 'payment.paymentStatus': 'refund_pending' },
            { $set: { 'payment.paymentStatus': 'completed', 'payment.refundedAmount': paidBack } }
          );
        }
      }
    }

    // The customer was told "your payment will be refunded"; now tell them how it ended.
    // Best effort: a failed notice must never undo the refund that was just recorded.
    await notifyRefundOutcome(refund, status).catch((err) =>
      logger.error({ err }, 'Refund outcome notice failed')
    );

    res.json(refund);
  } catch (error) {
    logger.error({ err: error }, 'Refund request update error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Upload photos to attach to a dispute (they come back as links to send as `evidence`)
 * @route   POST /api/disputes/evidence
 * @access  Private (customer)
 */
const uploadEvidence = async (req, res) => {
  try {
    if (!req.files || req.files.length === 0) {
      return res.status(400).json({ message: 'Please add at least one photo' });
    }
    const urls = await uploadMultipleToCloudinary(req.files, 'chopnow/disputes');
    res.json({ urls });
  } catch (error) {
    logger.error({ err: error }, 'Dispute evidence upload error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

// One resend per dispute per minute, so a double click cannot send the same email twice.
const lastShopResend = new Map();

/**
 * @desc    Email the shop owner a fresh copy of a complaint (and, when it is settled and the
 *          settlement was recorded, how it ended). For a shop that never received the
 *          original, or lost it.
 * @route   POST /api/disputes/:id/resend-shop-email
 * @access  Private (Admin, or the owner of the shop the complaint is about)
 */
const resendShopEmail = async (req, res) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) {
      return res.status(400).json({ message: 'Invalid dispute id' });
    }
    const dispute = await Dispute.findById(req.params.id);
    if (!dispute) return res.status(404).json({ message: 'Dispute not found' });

    if (req.user.role !== 'admin') {
      const business = await Business.findById(dispute.business).select('owner').lean();
      if (!business || String(business.owner) !== String(req.user._id)) {
        return res.status(403).json({ message: 'Not authorized to access this dispute' });
      }
    }

    const key = String(dispute._id);
    const last = lastShopResend.get(key);
    if (last && Date.now() - last < 60 * 1000) {
      return res
        .status(429)
        .json({ message: 'Already sent a moment ago. Please check your inbox.' });
    }
    lastShopResend.set(key, Date.now());

    const order = await Order.findById(dispute.order).lean();
    const to = await shopOwnerEmail(dispute.business);
    if (!order || !to) {
      return res.status(409).json({ message: 'There is no email address on file for this shop.' });
    }
    const customer = await User.findById(dispute.customer).select('firstName lastName').lean();
    const customerName = personName(customer);

    const sent = [];
    const opened = await sendVendorComplaintOpenedEmail(to.email, to.businessName, {
      order,
      dispute,
      customerName,
    });
    if (opened) sent.push('complaint');

    // Only describe the outcome when we know it. A refund settled before we recorded who paid
    // would otherwise be described as "ChopNow covered it", which we cannot know.
    const r = dispute.resolution;
    const isRefund = r?.action === 'full_refund' || r?.action === 'partial_refund';
    if (r?.action && (!isRefund || r.fundedBy)) {
      const resolved = await sendVendorComplaintResolvedEmail(to.email, to.businessName, {
        order,
        dispute,
        customerName,
        refundAmount: isRefund ? r.amount : 0,
        fundedBy: r.fundedBy,
        vendorDeduction: r.vendorDeduction || 0,
        orderCompleted: order.status === 'completed',
      });
      if (resolved) sent.push('outcome');
    }

    if (sent.length === 0) {
      lastShopResend.delete(key);
      return res
        .status(502)
        .json({ message: 'The email could not be sent. Please try again later.' });
    }
    res.json({ sent, message: `Sent ${sent.join(' and ')} email to the shop owner.` });
  } catch (error) {
    logger.error({ err: error }, 'Resend shop email error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

module.exports = {
  uploadEvidence,
  createDispute,
  getMyDisputes,
  getBusinessDisputes,
  getAdminDisputes,
  getDisputeById,
  resolveDispute,
  getDisputeStats,
  getRefundRequests,
  updateRefundRequest,
  resendShopEmail,
};
