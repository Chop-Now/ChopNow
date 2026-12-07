import React, { useEffect, useState } from 'react';
import toast from 'react-hot-toast';
import {
  CheckIcon,
  XIcon,
  TrashIcon,
  ProhibitIcon,
  ArrowCounterClockwiseIcon,
  ImageIcon,
  FileTextIcon,
} from '@phosphor-icons/react';
import { api, userService, payoutService } from '../../../services';
import { confirmAction } from '../../../utils/confirm';
import { Card } from '../../ui/ui';
import { money, dateTime, longDate } from '../../ui/format';
import DocumentViewer, { isImageUrl } from '../DocumentViewer';
import {
  ProfileShell,
  ProfileHeader,
  Badge,
  Facts,
  Stat,
  MiniTable,
  actionBtn,
} from './ProfileKit';

const RIDER_STATUS = {
  approved: ['Approved', 'green'],
  pending: ['Waiting for review', 'yellow'],
  rejected: ['Rejected', 'red'],
};
const VEHICLE = { bicycle: 'Bicycle', motorcycle: 'Motorcycle', car: 'Car', walking: 'On foot' };

/**
 * Everything about one rider, as a full page in the admin (same layout as a vendor):
 * details, documents, deliveries, payouts, and approve / reject / suspend / delete.
 */
export default function RiderProfile({ rider: initial, onBack, onChanged, backLabel = 'Riders' }) {
  const [rider, setRider] = useState(initial);
  const [tab, setTab] = useState('overview');
  const [extra, setExtra] = useState({});
  const [viewing, setViewing] = useState(null);
  const [busy, setBusy] = useState(false);
  const [rejecting, setRejecting] = useState(false);
  const [reason, setReason] = useState('');

  useEffect(() => {
    if (tab === 'overview' || tab === 'documents' || extra[tab]) return;
    const loaders = {
      deliveries: () =>
        api
          .get('/api/deliveries', { params: { riderId: rider._id, limit: 50 } })
          .then((r) => r.data?.deliveries || []),
      payouts: () => payoutService.getPayoutsFor({ user: rider._id }).then((r) => r.payouts || []),
    };
    loaders[tab]?.()
      .then((rows) => setExtra((x) => ({ ...x, [tab]: rows })))
      .catch(() => setExtra((x) => ({ ...x, [tab]: [] })));
  }, [tab, rider._id, extra]);

  const d = rider.riderDetails || {};
  const fullName = [rider.firstName, rider.lastName].filter(Boolean).join(' ') || 'Rider';
  const [sLabel, sTone] = RIDER_STATUS[rider.riderStatus] || [
    rider.riderStatus || 'Unknown',
    'grey',
  ];
  const suspended = rider.status === 'suspended';
  const docs = [
    d.nationalIdPhoto && { label: 'National ID or passport', url: d.nationalIdPhoto },
    d.vehiclePhoto && {
      label:
        d.vehicleType === 'walking' ? 'Photo of the rider' : 'Vehicle photo or ownership proof',
      url: d.vehiclePhoto,
    },
  ].filter(Boolean);

  const act = async (fn, success, patch) => {
    setBusy(true);
    try {
      await fn();
      toast.success(success);
      if (patch) setRider((r) => ({ ...r, ...patch }));
      onChanged?.();
      return true;
    } catch (e) {
      toast.error(e?.message || 'That did not work. Please try again.');
      return false;
    } finally {
      setBusy(false);
    }
  };

  const approve = () =>
    act(() => userService.reviewRider(rider._id, 'approved'), 'Rider approved', {
      riderStatus: 'approved',
    });
  const reject = async () => {
    if (!reason.trim()) return toast.error('Write the reason, so the rider knows what to fix');
    const ok = await act(
      () => userService.reviewRider(rider._id, 'rejected', reason),
      'Application rejected',
      { riderStatus: 'rejected', riderDetails: { ...d, rejectedReason: reason } }
    );
    if (ok) {
      setRejecting(false);
      setReason('');
    }
    return undefined;
  };
  const toggleSuspend = async () => {
    if (!suspended) {
      const ok = await confirmAction({
        title: `Suspend ${fullName}?`,
        message: 'They are signed out and cannot use ChopNow until you reactivate the account.',
        confirmLabel: 'Suspend',
        danger: true,
      });
      if (!ok) return;
      await act(() => userService.suspendUser(rider._id), 'Account suspended', {
        status: 'suspended',
      });
    } else {
      await act(() => userService.activateUser(rider._id), 'Account reactivated', {
        status: 'active',
      });
    }
  };
  const remove = async () => {
    const ok = await confirmAction({
      title: `Delete ${fullName}'s account?`,
      message: 'The whole ChopNow account is removed (rider and customer). This cannot be undone.',
      confirmLabel: 'Delete account',
      danger: true,
    });
    if (!ok) return;
    const done = await act(() => userService.deleteUser(rider._id), `${fullName} was deleted`);
    if (done) onBack();
  };

  const header = (
    <ProfileHeader
      image={rider.avatar || null}
      initials={`${rider.firstName?.[0] || ''}${rider.lastName?.[0] || ''}`.toUpperCase() || 'R'}
      title={fullName}
      subtitle={[VEHICLE[d.vehicleType], d.phone || rider.phone].filter(Boolean).join(' · ')}
      badges={
        <>
          <Badge tone={sTone}>{sLabel}</Badge>
          {suspended && <Badge tone="red">Account suspended</Badge>}
        </>
      }
      actions={
        <>
          {rider.riderStatus !== 'approved' && (
            <button
              type="button"
              onClick={approve}
              disabled={busy}
              className={actionBtn('primary')}
            >
              <CheckIcon size={14} weight="bold" /> Approve
            </button>
          )}
          {rider.riderStatus === 'pending' && (
            <button
              type="button"
              onClick={() => setRejecting(true)}
              disabled={busy}
              className={actionBtn('danger')}
            >
              <XIcon size={14} /> Reject
            </button>
          )}
          <button
            type="button"
            onClick={toggleSuspend}
            disabled={busy}
            className={actionBtn('neutral')}
          >
            {suspended ? (
              <>
                <ArrowCounterClockwiseIcon size={14} /> Reactivate
              </>
            ) : (
              <>
                <ProhibitIcon size={14} /> Suspend
              </>
            )}
          </button>
          <button type="button" onClick={remove} disabled={busy} className={actionBtn('danger')}>
            <TrashIcon size={14} /> Delete account
          </button>
        </>
      }
    />
  );

  return (
    <ProfileShell
      backLabel={backLabel}
      onBack={onBack}
      header={header}
      tabs={[
        { value: 'overview', label: 'Overview' },
        { value: 'documents', label: 'Documents', count: docs.length },
        { value: 'deliveries', label: 'Deliveries', count: extra.deliveries?.length },
        { value: 'payouts', label: 'Payouts', count: extra.payouts?.length },
      ]}
      tab={tab}
      onTab={setTab}
    >
      {viewing && (
        <DocumentViewer url={viewing.url} label={viewing.label} onClose={() => setViewing(null)} />
      )}

      {rejecting && (
        <Card title="Reject this application">
          <label className="mb-1.5 block text-[12px] font-medium" htmlFor="rider-reject-reason">
            Reason (the rider sees this)
          </label>
          <textarea
            id="rider-reject-reason"
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            rows={3}
            className="w-full rounded-lg border border-black/10 bg-white p-2.5 text-[13px] dark:border-white/10 dark:bg-[#0b1210]"
          />
          <div className="mt-3 flex gap-2">
            <button type="button" onClick={reject} disabled={busy} className={actionBtn('danger')}>
              {busy ? 'Working…' : 'Reject'}
            </button>
            <button
              type="button"
              onClick={() => setRejecting(false)}
              className={actionBtn('neutral')}
            >
              Cancel
            </button>
          </div>
        </Card>
      )}

      {tab === 'overview' && (
        <>
          <div className="grid gap-4 sm:grid-cols-3">
            <Stat label="Balance to cash out" value={money(rider.stats?.riderBalance || 0)} />
            <Stat label="Vehicle" value={VEHICLE[d.vehicleType] || '–'} />
            <Stat label="Online now" value={d.isOnline ? 'Yes' : 'No'} />
          </div>
          <div className="grid gap-4 lg:grid-cols-2">
            <Card title="Contact">
              <Facts
                rows={[
                  ['Name', fullName],
                  ['Email', rider.email],
                  ['Account phone', rider.phone],
                  ['Rider phone', d.phone],
                  ['Joined ChopNow', rider.createdAt ? longDate(rider.createdAt) : null],
                  ['Account', suspended ? 'Suspended' : 'Active'],
                ]}
              />
            </Card>
            <Card title="Application">
              <Facts
                rows={[
                  ['Status', sLabel],
                  ['Applied', d.appliedAt ? dateTime(d.appliedAt) : null],
                  ['Reviewed', d.reviewedAt ? dateTime(d.reviewedAt) : null],
                  ['National ID / passport no.', d.nationalId],
                  ['Number plate', d.licensePlate],
                  ['Rejection reason', d.rejectedReason, true],
                ]}
              />
            </Card>
          </div>
        </>
      )}

      {tab === 'documents' && (
        <Card title="Documents">
          {docs.length === 0 ? (
            <p className="py-8 text-center text-black/50 dark:text-white/50">
              This rider has not uploaded any documents.
            </p>
          ) : (
            <ul className="grid gap-3 sm:grid-cols-2">
              {docs.map((doc) => (
                <li key={doc.label}>
                  <button
                    type="button"
                    onClick={() => setViewing({ url: doc.url, label: `${fullName}: ${doc.label}` })}
                    className="flex w-full cursor-pointer items-center gap-3 rounded-lg border border-black/[0.08] p-3 text-left hover:bg-black/[0.02] dark:border-white/[0.1] dark:hover:bg-white/[0.04]"
                  >
                    {isImageUrl(doc.url) ? (
                      <img
                        src={doc.url}
                        alt=""
                        className="h-12 w-12 shrink-0 rounded-lg object-cover"
                      />
                    ) : (
                      <span className="flex h-12 w-12 shrink-0 items-center justify-center rounded-lg bg-mint text-moringa">
                        <FileTextIcon size={18} />
                      </span>
                    )}
                    <span className="min-w-0">
                      <span className="block truncate text-[13px] font-medium">{doc.label}</span>
                      <span className="flex items-center gap-1 text-[11px] text-black/50 dark:text-white/50">
                        <ImageIcon size={12} /> Click to view
                      </span>
                    </span>
                  </button>
                </li>
              ))}
            </ul>
          )}
        </Card>
      )}

      {tab === 'deliveries' && (
        <Card title="Deliveries">
          <MiniTable
            loading={!extra.deliveries}
            empty="No deliveries yet."
            rows={extra.deliveries}
            columns={[
              {
                label: 'Order',
                get: (x) => <span className="font-medium">{x.order?.orderNumber || '–'}</span>,
              },
              { label: 'Status', get: (x) => x.status?.replace(/_/g, ' ') },
              { label: 'Date', get: (x) => dateTime(x.createdAt) },
              { label: 'Fee', get: (x) => money(x.deliveryFee), right: true },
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
