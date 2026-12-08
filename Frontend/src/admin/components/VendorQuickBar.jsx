import React, { useState } from 'react';
import toast from 'react-hot-toast';
import { Plus, ClipboardList } from '../icons';
import { businessService } from '../../services';

/**
 * Top of the vendor home: which shop this is, whether it is live, the
 * "taking new orders" switch (pause the shop when it is busy or closing early),
 * and on phones the two jobs a vendor does all day (add a listing, check orders).
 */
export default function VendorQuickBar({ business, onNavigate }) {
  const [accepting, setAccepting] = useState(business?.acceptingOrders !== false);
  const [saving, setSaving] = useState(false);
  if (!business) return null;
  const live = business.status === 'active';

  const toggle = async () => {
    const next = !accepting;
    setSaving(true);
    setAccepting(next); // show it straight away; undone below if the save fails
    try {
      await businessService.updateBusiness(business._id, { acceptingOrders: next });
      toast.success(
        next ? 'Your shop is taking orders again' : 'Paused: customers cannot order for now'
      );
    } catch (err) {
      setAccepting(!next);
      toast.error(err?.message || 'Could not change this. Please try again.');
    } finally {
      setSaving(false);
    }
  };

  return (
    <section
      aria-label="Your shop"
      className="rounded-xl border border-black/[0.06] bg-white p-3 dark:border-white/[0.08] dark:bg-slate-900"
    >
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex min-w-0 items-center gap-2">
          <p className="min-w-0 truncate text-sm font-semibold text-slate-800 dark:text-white">
            {business.name}
          </p>
          <span
            className={`shrink-0 rounded-full px-2.5 py-1 text-xs font-semibold ${
              live && accepting
                ? 'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/40 dark:text-emerald-300'
                : 'bg-amber-100 text-amber-800 dark:bg-amber-900/40 dark:text-amber-300'
            }`}
          >
            {!live ? 'Not live' : accepting ? 'Live' : 'Paused'}
          </span>
        </div>

        <label className="flex cursor-pointer items-center gap-2.5 text-xs font-medium text-slate-700 dark:text-slate-200">
          Taking new orders
          <button
            type="button"
            role="switch"
            aria-checked={accepting}
            aria-label="Taking new orders"
            onClick={toggle}
            disabled={saving}
            className={`relative h-6 w-11 shrink-0 cursor-pointer rounded-full transition-colors disabled:opacity-60 ${accepting ? 'bg-moringa' : 'bg-slate-300 dark:bg-slate-600'}`}
          >
            <span
              className={`absolute top-0.5 h-5 w-5 rounded-full bg-white shadow transition-[left] ${accepting ? 'left-[22px]' : 'left-0.5'}`}
            />
          </button>
        </label>
      </div>

      {!accepting && (
        <p className="mt-2 text-xs text-slate-600 dark:text-slate-400">
          Your listings stay visible, but customers cannot place new orders until you switch this
          back on. Orders already placed are not affected.
        </p>
      )}

      <div className="mt-3 grid grid-cols-2 gap-2 lg:hidden">
        <button
          type="button"
          onClick={() => onNavigate('new-listing')}
          className="flex min-h-10 items-center justify-center gap-2 rounded-lg bg-moringa px-3 text-sm font-semibold text-white"
        >
          <Plus className="h-4 w-4" aria-hidden="true" />
          New listing
        </button>
        <button
          type="button"
          onClick={() => onNavigate('all-orders')}
          className="flex min-h-10 items-center justify-center gap-2 rounded-lg border border-slate-300 px-3 text-sm font-semibold text-slate-700 dark:border-slate-600 dark:text-slate-200"
        >
          <ClipboardList className="h-4 w-4" aria-hidden="true" />
          Orders
        </button>
      </div>
    </section>
  );
}
