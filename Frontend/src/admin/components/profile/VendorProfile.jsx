import React, { useCallback, useEffect, useState } from 'react';
import toast from 'react-hot-toast';
import {
  ArrowSquareOutIcon,
  CheckIcon,
  FileTextIcon,
  ImageIcon,
  QuestionIcon,
  TrashIcon,
  XIcon,
  ArrowCounterClockwiseIcon,
} from '@phosphor-icons/react';
import {
  businessService,
  listingService,
  orderService,
  reviewService,
  payoutService,
} from '../../../services';
import { formatAddress } from '../../../utils/address';
import { confirmAction } from '../../../utils/confirm';
import { optimizedImage } from '../../../utils/imageUrl';
import { Card } from '../../ui/ui';
import { money, dateTime, longDate } from '../../ui/format';
import DocumentViewer from '../DocumentViewer';
import {
  ProfileShell,
  ProfileHeader,
  Badge,
  Facts,
  Stat,
  MiniTable,
  actionBtn,
} from './ProfileKit';

const VERIFICATION = {
  approved: ['Approved', 'green'],
  verified: ['Approved', 'green'],
  pending: ['Waiting for review', 'yellow'],
  info_requested: ['More info requested', 'blue'],
  rejected: ['Rejected', 'red'],
  unverified: ['Not submitted yet', 'grey'],
};
const OP_STATUS = {
  active: ['Live', 'green'],
  inactive: ['Offline', 'grey'],
  suspended: ['Suspended', 'red'],
};
const DOC_LABELS = {
  license: 'Business licence',
  health_cert: 'Health certificate',
  id_card: 'ID card',
  other: 'Document',
};
const DAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

const name = (u) => [u?.firstName, u?.lastName].filter(Boolean).join(' ');

/**
 * Everything about one vendor, as a full page in the admin (website admin only):
 * details, documents, listings, orders, reviews, payouts, and the review / delete actions.
 */
export default function VendorProfile({ vendorId, onBack, onChanged, backLabel = 'All vendors' }) {
  const [shop, setShop] = useState(null);
  const [error, setError] = useState(null);
  const [stats, setStats] = useState(null);
  const [tab, setTab] = useState('overview');
  const [extra, setExtra] = useState({}); // listings / orders / reviews / payouts, loaded per tab
  const [viewing, setViewing] = useState(null);
  const [busy, setBusy] = useState(false);
  const [note, setNote] = useState('');
  const [dialog, setDialog] = useState(null); // 'approve' | 'reject' | 'requestInfo' | 'rescind'

  const load = useCallback(async () => {
    try {
      const b = await businessService.getBusinessById(vendorId);
      setShop(b?.business || b);
      setError(null);
    } catch (e) {
      setError(e?.message || 'Could not load this vendor');
    }
    businessService
      .getBusinessStats(vendorId)
      .then(setStats)
      .catch(() => setStats(null));
  }, [vendorId]);

  useEffect(() => {
    load();
  }, [load]);

  // Each list loads the first time its tab opens.
  useEffect(() => {
    if (tab === 'overview' || tab === 'documents' || extra[tab]) return;
    const loaders = {
      listings: () =>
        listingService
          .getListings({ business: vendorId, status: 'all', limit: 100 })
          .then((r) => r.listings || []),
      orders: () =>
        orderService.getAdminOrders({ business: vendorId, limit: 50 }).then((r) => r.orders || []),
      reviews: () =>
        reviewService
          .getAdminReviews({ business: vendorId, limit: 50 })
          .then((r) => r.reviews || []),
      payouts: () =>
        payoutService.getPayoutsFor({ business: vendorId }).then((r) => r.payouts || []),
    };
    loaders[tab]?.()
      .then((rows) => setExtra((x) => ({ ...x, [tab]: rows })))
      .catch(() => setExtra((x) => ({ ...x, [tab]: [] })));
  }, [tab, vendorId, extra]);

  if (error) {
    return (
      <ProfileShell backLabel={backLabel} onBack={onBack}>
        <Card>
          <p className="text-[#8a1c13] dark:text-[#ffb4a8]">{error}</p>
        </Card>
      </ProfileShell>
    );
  }
  if (!shop) {
    return (
      <ProfileShell backLabel={backLabel} onBack={onBack}>
        <Card>
          <p className="py-10 text-center text-black/50 dark:text-white/50">Loading vendor…</p>
        </Card>
      </ProfileShell>
    );
  }

  const v = shop.verification || {};
  const vStatus = v.status || 'unverified';
  const [vLabel, vTone] = VERIFICATION[vStatus] || [vStatus, 'grey'];
  const [opLabel, opTone] = OP_STATUS[shop.status] || [shop.status, 'grey'];
  const owner = shop.owner && typeof shop.owner === 'object' ? shop.owner : null;
  const docs = v.documents || [];
  const address = formatAddress(shop.address, '');
  const [lng, lat] = shop.location?.coordinates || [];
  const hasPin = Number.isFinite(lat) && Number.isFinite(lng) && !(lat === 0 && lng === 0);
  const payout = shop.payoutInfo || {};
  const canReview = ['pending', 'info_requested', 'unverified', 'rejected'].includes(vStatus);
  const isApproved = ['approved', 'verified'].includes(vStatus);

  const run = async (fn, success) => {
    setBusy(true);
    try {
      await fn();
      toast.success(success);
      setDialog(null);
      setNote('');
      await load();
      onChanged?.();
    } catch (e) {
      toast.error(e?.message || 'That did not work. Please try again.');
    } finally {
      setBusy(false);
    }
  };

  const doAction = () => {
    const id = shop._id;
    if (dialog === 'approve')
      return run(() => businessService.approveBusiness(id, note), 'Vendor approved');
    if (dialog === 'reject') {
      if (!note.trim()) return toast.error('Write the reason, so the vendor knows what to fix');
      return run(() => businessService.rejectBusiness(id, note), 'Vendor rejected');
    }
    if (dialog === 'requestInfo') {
      if (!note.trim()) return toast.error('Write what you need from the vendor');
      return run(() => businessService.requestMoreInfo(id, note), 'Request sent to the vendor');
    }
    if (dialog === 'rescind')
      return run(() => businessService.rescindBusiness(id, note), 'Approval rescinded');
    return undefined;
  };

  const remove = async () => {
    const ok = await confirmAction({
      title: `Delete ${shop.name}?`,
      message:
        'The shop, its profile and its listings are removed from ChopNow. This cannot be undone. Shops with orders in progress or money still owed cannot be deleted.',
      confirmLabel: 'Delete vendor',
      danger: true,
    });
    if (!ok) return;
    setBusy(true);
    try {
      await businessService.deleteBusiness(shop._id);
      toast.success(`${shop.name} was deleted`);
      onChanged?.();
      onBack();
    } catch (e) {
      toast.error(e?.message || 'Could not delete this vendor');
      setBusy(false);
    }
  };

  const DIALOG = {
    approve: ['Approve this vendor', 'Message to the vendor (optional)', 'Approve', 'primary'],
    reject: ['Reject this application', 'Reason (the vendor sees this)', 'Reject', 'danger'],
    requestInfo: [
      'Ask for more information',
      'What do you need from them?',
      'Send request',
      'primary',
    ],
    rescind: ['Rescind approval', 'Reason (the vendor sees this)', 'Rescind', 'danger'],
  };

  const header = (
    <ProfileHeader
      image={shop.media?.logo ? optimizedImage(shop.media.logo, 128) : null}
      initials={(shop.name || '?').slice(0, 2).toUpperCase()}
      title={shop.name}
      subtitle={[shop.type && shop.type[0].toUpperCase() + shop.type.slice(1), address]
        .filter(Boolean)
        .join(' · ')}
      badges={
        <>
          <Badge tone={vTone}>{vLabel}</Badge>
          <Badge tone={opTone}>{opLabel}</Badge>
          {shop.acceptingOrders === false && <Badge tone="yellow">Orders paused</Badge>}
        </>
      }
      actions={
        <>
          {shop.status === 'active' && (
            <a
              href={`/store/${shop._id}`}
              target="_blank"
              rel="noreferrer"
              className={actionBtn('neutral')}
            >
              <ArrowSquareOutIcon size={14} /> View shop page
            </a>
          )}
          {canReview && (
            <>
              <button
                type="button"
                onClick={() => setDialog('approve')}
                className={actionBtn('primary')}
              >
                <CheckIcon size={14} weight="bold" /> Approve
              </button>
              <button
                type="button"
                onClick={() => setDialog('requestInfo')}
                className={actionBtn('neutral')}
              >
                <QuestionIcon size={14} /> Request info
              </button>
              {vStatus !== 'rejected' && (
                <button
                  type="button"
                  onClick={() => setDialog('reject')}
                  className={actionBtn('danger')}
                >
                  <XIcon size={14} /> Reject
                </button>
              )}
            </>
          )}
          {isApproved && (
            <button
              type="button"
              onClick={() => setDialog('rescind')}
              className={actionBtn('neutral')}
            >
              <ArrowCounterClockwiseIcon size={14} /> Rescind approval
            </button>
          )}
          <button type="button" onClick={remove} disabled={busy} className={actionBtn('danger')}>
            <TrashIcon size={14} /> Delete vendor
          </button>
        </>
      }
    />
  );

  const tabs = [
    { value: 'overview', label: 'Overview' },
    { value: 'documents', label: 'Documents', count: docs.length },
    { value: 'listings', label: 'Listings', count: extra.listings?.length },
    { value: 'orders', label: 'Orders', count: extra.orders?.length },
    { value: 'reviews', label: 'Reviews', count: extra.reviews?.length },
    { value: 'payouts', label: 'Payouts', count: extra.payouts?.length },
  ];

  return (
    <ProfileShell
      backLabel={backLabel}
      onBack={onBack}
      header={header}
      tabs={tabs}
      tab={tab}
      onTab={setTab}
    >
      {viewing && (
        <DocumentViewer
          url={viewing.url}
          kind={viewing.kind}
          label={viewing.label}
          onClose={() => setViewing(null)}
        />
      )}

      {dialog && (
        <Card title={DIALOG[dialog][0]}>
          <label className="mb-1.5 block text-[12px] font-medium" htmlFor="vendor-action-note">
            {DIALOG[dialog][1]}
          </label>
          <textarea
            id="vendor-action-note"
            value={note}
            onChange={(e) => setNote(e.target.value)}
            rows={3}
            className="w-full rounded-lg border border-black/10 bg-white p-2.5 text-[13px] dark:border-white/10 dark:bg-[#0b1210]"
          />
          <div className="mt-3 flex gap-2">
            <button
              type="button"
              onClick={doAction}
              disabled={busy}
              className={actionBtn(DIALOG[dialog][3])}
            >
              {busy ? 'Working…' : DIALOG[dialog][2]}
            </button>
            <button
              type="button"
              onClick={() => {
                setDialog(null);
                setNote('');
              }}
              className={actionBtn('neutral')}
            >
              Cancel
            </button>
          </div>
        </Card>
      )}

      {tab === 'overview' && (
        <>
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
            <Stat label="Active listings" value={stats?.activeListings} />
            <Stat label="Orders today" value={stats?.ordersToday} />
            <Stat label="All orders" value={stats?.totalOrders} />
            <Stat label="Sales" value={stats ? money(stats.totalRevenue) : null} />
            <Stat
              label="Rating"
              value={
                shop.rating?.count > 0
                  ? `${shop.rating.average.toFixed(1)} (${shop.rating.count})`
                  : 'No reviews'
              }
            />
          </div>

          <div className="grid gap-4 lg:grid-cols-2">
            <Card title="Shop details">
              <Facts
                rows={[
                  ['Name', shop.name],
                  ['Type', shop.type],
                  ['Tagline', shop.tagline],
                  ['Description', shop.description, true],
                  ['Phone', shop.phone || shop.contact?.phone],
                  ['Email', shop.email || shop.contact?.email],
                  ['WhatsApp', shop.contact?.whatsapp],
                  [
                    'Website',
                    shop.website ? (
                      <a href={shop.website} target="_blank" rel="noreferrer" className="underline">
                        {shop.website}
                      </a>
                    ) : null,
                  ],
                  ['Joined', shop.createdAt ? longDate(shop.createdAt) : null],
                  ['Taking new orders', shop.acceptingOrders === false ? 'Paused' : 'Yes'],
                ]}
              />
            </Card>

            <Card title="Owner">
              <Facts
                rows={[
                  ['Name', name(owner) || shop.contactPerson?.name],
                  ['Email', owner?.email],
                  ['Phone', owner?.phone],
                  ['Contact person', shop.contactPerson?.name || shop.contactPerson],
                ]}
              />
            </Card>

            <Card title="Location">
              <Facts
                rows={[
                  ['Address', address, true],
                  [
                    'Map',
                    hasPin ? (
                      <a
                        href={`https://www.google.com/maps?q=${lat},${lng}`}
                        target="_blank"
                        rel="noreferrer"
                        className="underline"
                      >
                        {lat.toFixed(5)}, {lng.toFixed(5)} (open in Maps)
                      </a>
                    ) : null,
                    true,
                  ],
                ]}
              />
            </Card>

            <Card title="Opening hours">
              {shop.businessHours?.length ? (
                <dl className="grid grid-cols-2 gap-y-1 text-[13px]">
                  {DAYS.map((d) => {
                    const h = shop.businessHours.find((x) => x.day === d);
                    return (
                      <React.Fragment key={d}>
                        <dt className="text-black/55 dark:text-white/55">{d}</dt>
                        <dd>{!h || h.closed || !h.from ? 'Closed' : `${h.from} – ${h.to}`}</dd>
                      </React.Fragment>
                    );
                  })}
                </dl>
              ) : (
                <p className="text-black/50 dark:text-white/50">Not set yet</p>
              )}
            </Card>

            <Card title="Payout details">
              <Facts
                rows={[
                  ['Method', payout.preferredMethod],
                  [
                    'Mobile money',
                    [payout.mobileProvider, payout.mobilePhone].filter(Boolean).join(' · '),
                  ],
                  ['Mobile account name', payout.mobileAccountName],
                  ['Bank', payout.bankName],
                  ['Account holder', payout.accountHolder],
                  ['Account number', payout.accountNumber],
                ]}
              />
            </Card>

            <Card title="Verification">
              <Facts
                rows={[
                  ['Status', vLabel],
                  ['Reviewed', v.reviewedAt ? dateTime(v.reviewedAt) : null],
                  ['Message to vendor', v.approvalMessage, true],
                  ['Information requested', v.infoRequestMessage, true],
                  ['Rejection reason', v.rejectionReason, true],
                  ['Rescind reason', v.rescindReason, true],
                  ['Reviewer notes', v.notes, true],
                ]}
              />
            </Card>
          </div>
        </>
      )}

      {tab === 'documents' && (
        <Card title="Verification documents">
          {docs.length === 0 ? (
            <p className="py-8 text-center text-black/50 dark:text-white/50">
              This vendor has not uploaded any documents.
            </p>
          ) : (
            <ul className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
              {docs.map((d, i) => {
                const label =
                  `${DOC_LABELS[d.type] || DOC_LABELS.other} ${docs.length > 1 ? i + 1 : ''}`.trim();
                return (
                  <li key={i}>
                    <button
                      type="button"
                      disabled={!d.url}
                      onClick={() =>
                        setViewing({ url: d.url, kind: d.kind, label: `${shop.name}: ${label}` })
                      }
                      className="flex w-full cursor-pointer items-center gap-3 rounded-lg border border-black/[0.08] p-3 text-left hover:bg-black/[0.02] disabled:cursor-not-allowed disabled:opacity-50 dark:border-white/[0.1] dark:hover:bg-white/[0.04]"
                    >
                      <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-mint text-moringa dark:bg-white/[0.08] dark:text-white">
                        {d.kind === 'image' ? <ImageIcon size={18} /> : <FileTextIcon size={18} />}
                      </span>
                      <span className="min-w-0">
                        <span className="block truncate text-[13px] font-medium">{label}</span>
                        <span className="block text-[11px] text-black/50 dark:text-white/50">
                          {!d.url
                            ? 'Link unavailable'
                            : d.kind === 'pdf'
                              ? 'PDF · click to view'
                              : d.kind === 'image'
                                ? 'Photo · click to view'
                                : 'File · click to open'}
                        </span>
                      </span>
                    </button>
                  </li>
                );
              })}
            </ul>
          )}
        </Card>
      )}

      {tab === 'listings' && (
        <Card title="Listings">
          <MiniTable
            loading={!extra.listings}
            empty="No listings yet."
            rows={extra.listings}
            columns={[
              { label: 'Listing', get: (l) => <span className="font-medium">{l.title}</span> },
              { label: 'Status', get: (l) => l.status },
              { label: 'Left', get: (l) => l.inventory?.quantity ?? '–', right: true },
              { label: 'Price', get: (l) => money(l.pricing?.price), right: true },
              {
                label: 'Pickup ends',
                get: (l) =>
                  l.timeWindow?.availableUntil ? dateTime(l.timeWindow.availableUntil) : '–',
              },
            ]}
          />
        </Card>
      )}

      {tab === 'orders' && (
        <Card title="Recent orders">
          <MiniTable
            loading={!extra.orders}
            empty="No orders yet."
            rows={extra.orders}
            columns={[
              { label: 'Order', get: (o) => <span className="font-medium">{o.orderNumber}</span> },
              { label: 'Customer', get: (o) => name(o.customer) || '–' },
              { label: 'Status', get: (o) => o.status?.replace(/_/g, ' ') },
              { label: 'Placed', get: (o) => dateTime(o.createdAt) },
              { label: 'Items total', get: (o) => money(o.pricing?.subtotal), right: true },
            ]}
          />
        </Card>
      )}

      {tab === 'reviews' && (
        <Card title="Reviews">
          <MiniTable
            loading={!extra.reviews}
            empty="No reviews yet."
            rows={extra.reviews}
            columns={[
              { label: 'Rating', get: (r) => `${r.rating} / 5` },
              { label: 'Comment', get: (r) => r.comment || '–' },
              { label: 'Customer', get: (r) => name(r.customer) || '–' },
              { label: 'Shop replied', get: (r) => (r.businessResponse?.text ? 'Yes' : 'No') },
              { label: 'Date', get: (r) => dateTime(r.createdAt) },
            ]}
          />
        </Card>
      )}

      {tab === 'payouts' && (
        <Card title="Payouts">
          <MiniTable
            loading={!extra.payouts}
            empty="No payouts yet."
            rows={extra.payouts}
            columns={[
              { label: 'Requested', get: (p) => dateTime(p.createdAt) },
              { label: 'Method', get: (p) => p.method },
              { label: 'Status', get: (p) => p.status },
              { label: 'Amount', get: (p) => money(p.amount), right: true },
            ]}
          />
        </Card>
      )}
    </ProfileShell>
  );
}
