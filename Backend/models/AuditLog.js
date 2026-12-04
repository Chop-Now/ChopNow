const mongoose = require('mongoose');

/**
 * Records sensitive admin actions (granting the admin role to an account,
 * hiding / restoring / deleting a review) so there's a durable, queryable trail of who did what and when -
 * separate from the operational logger, which rotates/isn't queryable by
 * actor/target the way a DB collection is.
 */
const auditLogSchema = new mongoose.Schema(
  {
    action: {
      type: String,
      required: true,
      enum: ['grant_admin_role', 'hide_review', 'unhide_review', 'delete_review'],
    },
    actor: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    targetUser: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      // Always present for granting a role; a review action may only know the
      // review (its customer is kept here when there is one).
      required: function () {
        return this.action === 'grant_admin_role';
      },
    },
    // Review moderation: which review, and the admin's reason.
    targetReview: { type: mongoose.Schema.Types.ObjectId, ref: 'Review' },
    note: { type: String, trim: true, maxlength: 300 },
    rolesBefore: [{ type: String }],
    rolesAfter: [{ type: String }],
  },
  { timestamps: true }
);

auditLogSchema.index({ targetUser: 1, createdAt: -1 });
auditLogSchema.index({ actor: 1, createdAt: -1 });
auditLogSchema.index({ targetReview: 1, createdAt: -1 }, { sparse: true });

module.exports = mongoose.model('AuditLog', auditLogSchema);
