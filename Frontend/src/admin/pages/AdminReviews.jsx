import React, { useCallback, useEffect, useState } from 'react';
import { Star, Loader2, EyeOff, Eye, Trash2, Search } from 'lucide-react';
import toast from 'react-hot-toast';
import { reviewService } from '../../services';

const Stars = ({ rating }) => (
  <span className="flex items-center gap-0.5" role="img" aria-label={`${rating} out of 5 stars`}>
    {[1, 2, 3, 4, 5].map((n) => (
      <Star
        key={n}
        className={`h-4 w-4 ${n <= rating ? 'fill-amber-400 text-amber-400' : 'text-slate-300 dark:text-slate-600'}`}
        aria-hidden="true"
      />
    ))}
  </span>
);

const STATUS_TABS = [
  { id: '', label: 'All' },
  { id: 'active', label: 'Showing' },
  { id: 'hidden', label: 'Hidden' },
];

const RATING_OPTIONS = [
  { id: '', label: 'Any rating' },
  { id: 'low', label: '1-2 stars' },
  { id: '5', label: '5 stars' },
  { id: '4', label: '4 stars' },
  { id: '3', label: '3 stars' },
  { id: '2', label: '2 stars' },
  { id: '1', label: '1 star' },
];

const REPLY_OPTIONS = [
  { id: '', label: 'Replied or not' },
  { id: 'no', label: 'No reply yet' },
  { id: 'yes', label: 'Has a reply' },
];

const fullName = (c) =>
  c ? [c.firstName, c.lastName].filter(Boolean).join(' ') || 'Customer' : 'Deleted account';

const field =
  'rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm text-slate-700 dark:border-slate-600 dark:bg-slate-900 dark:text-slate-200';

/**
 * Platform-wide review moderation. Every review customers leave, with the shop
 * it is about and the shop's public reply. Hiding one removes it from the shop
 * page, the apps and the shop's rating (it can be restored); deleting is final.
 * Both are written to the audit log.
 */
const AdminReviews = () => {
  const [filters, setFilters] = useState({ status: '', rating: '', replied: '', q: '' });
  const [query, setQuery] = useState('');
  const [page, setPage] = useState(1);
  const [data, setData] = useState({ reviews: [], total: 0, totalPages: 1, counts: {} });
  const [loading, setLoading] = useState(true);
  const [busyId, setBusyId] = useState(null);
  const [confirmDelete, setConfirmDelete] = useState(null);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      setData(await reviewService.getAdminReviews({ ...filters, page, limit: 20 }));
    } catch (error) {
      toast.error(error.message || 'Could not load reviews');
    } finally {
      setLoading(false);
    }
  }, [filters, page]);

  useEffect(() => {
    load();
  }, [load]);

  const setFilter = (key, value) => {
    setPage(1);
    setFilters((f) => ({ ...f, [key]: value }));
  };

  const submitSearch = (e) => {
    e.preventDefault();
    setFilter('q', query.trim());
  };

  const toggleHidden = async (review) => {
    const hide = review.status !== 'hidden';
    setBusyId(review._id);
    try {
      await reviewService.moderateReview(review._id, hide ? 'hidden' : 'active');
      toast.success(hide ? 'Review hidden' : 'Review restored');
      await load();
    } catch (error) {
      toast.error(error.message || 'Could not update the review');
    } finally {
      setBusyId(null);
    }
  };

  const remove = async (review) => {
    setBusyId(review._id);
    try {
      await reviewService.deleteReview(review._id);
      toast.success('Review deleted');
      setConfirmDelete(null);
      await load();
    } catch (error) {
      toast.error(error.message || 'Could not delete the review');
    } finally {
      setBusyId(null);
    }
  };

  const { counts = {} } = data;

  return (
    <div className="space-y-4">
      <div>
        <h2 className="text-2xl font-bold text-slate-800 dark:text-slate-100">Reviews</h2>
        <p className="mt-0.5 text-sm text-slate-600 dark:text-slate-400">
          Everything customers say about shops. Hide a review to take it off the shop page and out
          of its rating; you can restore it later.
        </p>
      </div>

      <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
        {[
          ['Low ratings (1-2 stars)', counts.lowRated],
          ['Waiting for a shop reply', counts.unanswered],
          ['Hidden', counts.hidden],
        ].map(([label, n]) => (
          <div
            key={label}
            className="rounded-2xl border border-slate-200/50 bg-white/80 p-4 dark:border-slate-700/50 dark:bg-slate-900/80"
          >
            <p className="text-2xl font-bold text-slate-800 dark:text-slate-100">{n ?? '-'}</p>
            <p className="text-xs text-slate-500 dark:text-slate-400">{label}</p>
          </div>
        ))}
      </div>

      <div className="flex flex-wrap items-center gap-2">
        <div
          className="flex rounded-lg border border-slate-300 p-0.5 dark:border-slate-600"
          role="tablist"
          aria-label="Review status"
        >
          {STATUS_TABS.map((t) => (
            <button
              key={t.id}
              type="button"
              role="tab"
              aria-selected={filters.status === t.id}
              onClick={() => setFilter('status', t.id)}
              className={`rounded-md px-3 py-1.5 text-sm font-semibold ${
                filters.status === t.id
                  ? 'bg-moringa text-white'
                  : 'text-slate-600 dark:text-slate-300'
              }`}
            >
              {t.label}
            </button>
          ))}
        </div>
        <select
          aria-label="Rating"
          value={filters.rating}
          onChange={(e) => setFilter('rating', e.target.value)}
          className={field}
        >
          {RATING_OPTIONS.map((o) => (
            <option key={o.id} value={o.id}>
              {o.label}
            </option>
          ))}
        </select>
        <select
          aria-label="Shop reply"
          value={filters.replied}
          onChange={(e) => setFilter('replied', e.target.value)}
          className={field}
        >
          {REPLY_OPTIONS.map((o) => (
            <option key={o.id} value={o.id}>
              {o.label}
            </option>
          ))}
        </select>
        <form onSubmit={submitSearch} className="flex min-w-48 flex-1 items-center gap-2">
          <div className="relative flex-1">
            <Search
              className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400"
              aria-hidden="true"
            />
            <input
              type="search"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Search what was written"
              aria-label="Search reviews"
              maxLength={100}
              className={`${field} w-full pl-9`}
            />
          </div>
        </form>
      </div>

      {loading ? (
        <div className="flex justify-center py-12" role="status" aria-label="Loading reviews">
          <Loader2 className="h-8 w-8 animate-spin text-slate-400" />
        </div>
      ) : data.reviews.length === 0 ? (
        <div className="rounded-2xl border border-slate-200/50 bg-white/80 p-8 text-center text-sm text-slate-600 dark:border-slate-700/50 dark:bg-slate-900/80 dark:text-slate-400">
          No reviews match these filters.
        </div>
      ) : (
        <ul className="space-y-3">
          {data.reviews.map((review) => {
            const hidden = review.status === 'hidden';
            const busy = busyId === review._id;
            return (
              <li
                key={review._id}
                className={`rounded-2xl border p-4 ${
                  hidden
                    ? 'border-slate-300 bg-slate-100/80 dark:border-slate-600 dark:bg-slate-800/60'
                    : 'border-slate-200/50 bg-white/80 dark:border-slate-700/50 dark:bg-slate-900/80'
                }`}
              >
                <div className="flex items-start justify-between gap-3">
                  <div className="min-w-0">
                    <p className="truncate text-sm font-semibold text-slate-800 dark:text-white">
                      {review.business?.name || 'Removed shop'}
                      {hidden && (
                        <span className="ml-2 rounded-full bg-slate-200 px-2 py-0.5 text-xs font-semibold text-slate-700 dark:bg-slate-700 dark:text-slate-200">
                          Hidden
                        </span>
                      )}
                    </p>
                    <p className="text-xs text-slate-500 dark:text-slate-400">
                      {fullName(review.customer)}
                      {review.order?.orderNumber ? ` · Order ${review.order.orderNumber}` : ''}
                      {' · '}
                      {new Date(review.createdAt).toLocaleDateString()}
                    </p>
                  </div>
                  <Stars rating={review.rating} />
                </div>

                {review.comment ? (
                  <p className="mt-3 whitespace-pre-wrap break-words text-sm text-slate-700 dark:text-slate-200">
                    {review.comment}
                  </p>
                ) : (
                  <p className="mt-3 text-sm italic text-slate-500 dark:text-slate-400">
                    Rating only, no comment.
                  </p>
                )}

                {review.businessResponse?.comment && (
                  <div className="mt-3 rounded-lg bg-slate-100 p-3 text-sm text-slate-700 dark:bg-slate-800 dark:text-slate-200">
                    <p className="mb-1 text-xs font-semibold uppercase tracking-wide text-slate-500 dark:text-slate-400">
                      Shop reply
                    </p>
                    {review.businessResponse.comment}
                  </div>
                )}

                <div className="mt-3 flex flex-wrap items-center gap-2">
                  <button
                    type="button"
                    disabled={busy}
                    onClick={() => toggleHidden(review)}
                    className="flex items-center gap-2 rounded-lg border border-slate-300 px-3 py-1.5 text-sm font-semibold text-slate-700 disabled:opacity-50 dark:border-slate-600 dark:text-slate-200"
                  >
                    {hidden ? (
                      <Eye className="h-4 w-4" aria-hidden="true" />
                    ) : (
                      <EyeOff className="h-4 w-4" aria-hidden="true" />
                    )}
                    {hidden ? 'Restore' : 'Hide'}
                  </button>

                  {confirmDelete === review._id ? (
                    <>
                      <span className="text-sm text-slate-600 dark:text-slate-300">
                        Delete for good?
                      </span>
                      <button
                        type="button"
                        disabled={busy}
                        onClick={() => remove(review)}
                        className="rounded-lg bg-red-700 px-3 py-1.5 text-sm font-semibold text-white disabled:opacity-50"
                      >
                        Yes, delete
                      </button>
                      <button
                        type="button"
                        onClick={() => setConfirmDelete(null)}
                        className="rounded-lg px-3 py-1.5 text-sm font-semibold text-slate-600 dark:text-slate-300"
                      >
                        Keep
                      </button>
                    </>
                  ) : (
                    <button
                      type="button"
                      disabled={busy}
                      onClick={() => setConfirmDelete(review._id)}
                      className="flex items-center gap-2 rounded-lg px-3 py-1.5 text-sm font-semibold text-red-700 disabled:opacity-50 dark:text-red-400"
                    >
                      <Trash2 className="h-4 w-4" aria-hidden="true" />
                      Delete
                    </button>
                  )}
                  {busy && <Loader2 className="h-4 w-4 animate-spin text-slate-400" />}
                </div>
              </li>
            );
          })}
        </ul>
      )}

      {data.totalPages > 1 && (
        <div className="flex items-center justify-between text-sm text-slate-600 dark:text-slate-300">
          <span>
            Page {data.currentPage || page} of {data.totalPages} · {data.total} reviews
          </span>
          <div className="flex gap-2">
            <button
              type="button"
              disabled={page <= 1}
              onClick={() => setPage((p) => p - 1)}
              className="rounded-lg border border-slate-300 px-3 py-1.5 font-semibold disabled:opacity-40 dark:border-slate-600"
            >
              Previous
            </button>
            <button
              type="button"
              disabled={page >= data.totalPages}
              onClick={() => setPage((p) => p + 1)}
              className="rounded-lg border border-slate-300 px-3 py-1.5 font-semibold disabled:opacity-40 dark:border-slate-600"
            >
              Next
            </button>
          </div>
        </div>
      )}
    </div>
  );
};

export default AdminReviews;
