import React, { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Bike,
  Smartphone,
  Loader2,
  ArrowRight,
  Wallet,
  History,
  X,
  ShoppingBag,
  CalendarDays,
  Coins,
} from 'lucide-react';
import { useAppContext } from '../context/AppContext';
import { api, payoutService } from '../services';
import toast from 'react-hot-toast';
import { OnboardingShell, Section, Note } from '../Components/onboarding/OnboardingShell';
import { fieldLabel, fieldInput, primaryBtn } from '../Components/onboarding/styles';

const RiderDashboard = () => {
  const navigate = useNavigate();
  const { user, refreshUser, switchRole } = useAppContext();

  // States for API data
  const [stats, setStats] = useState(null);
  const [payouts, setPayouts] = useState([]);
  const [loadingStats, setLoadingStats] = useState(true);
  const [loadingPayouts, setLoadingPayouts] = useState(true);

  // Payout request modal states
  const [showPayoutModal, setShowPayoutModal] = useState(false);
  const [payoutAmount, setPayoutAmount] = useState('');
  const [payoutMethod, setPayoutMethod] = useState('mobile');
  const [requestingPayout, setRequestingPayout] = useState(false);

  useEffect(() => {
    fetchRiderStats();
    fetchPayoutHistory();
  }, []);

  const fetchRiderStats = async () => {
    try {
      setLoadingStats(true);
      const response = await api.get('/api/v1/deliveries/rider-stats');
      if (response.data?.success) {
        setStats(response.data.stats);
      }
    } catch (err) {
      console.error('Error fetching rider stats:', err);
      toast.error('Failed to load rider statistics');
    } finally {
      setLoadingStats(false);
    }
  };

  const fetchPayoutHistory = async () => {
    try {
      setLoadingPayouts(true);
      const data = await payoutService.getMyPayouts();
      if (data?.payouts) {
        setPayouts(data.payouts);
      }
    } catch (err) {
      console.error('Error fetching payouts:', err);
      toast.error('Failed to load payout history');
    } finally {
      setLoadingPayouts(false);
    }
  };

  const handleSwitchToBuyer = async () => {
    try {
      await switchRole('consumer');
      navigate('/');
    } catch (err) {
      console.error(err);
      toast.error(err.message || 'Failed to switch roles.');
    }
  };

  const handleRequestPayoutSubmit = async (e) => {
    e.preventDefault();
    const amountNum = parseFloat(payoutAmount);
    const balance = user?.stats?.riderBalance || 0;

    if (isNaN(amountNum) || amountNum <= 0) {
      toast.error('Please enter a valid payout amount');
      return;
    }

    if (amountNum > balance) {
      toast.error('Requested amount exceeds available balance');
      return;
    }

    if (amountNum < 5000) {
      toast.error('Minimum payout amount is 5,000 RWF');
      return;
    }

    setRequestingPayout(true);
    try {
      await payoutService.requestPayout({
        amount: amountNum,
        method: payoutMethod,
      });
      toast.success('Payout requested successfully!');
      setShowPayoutModal(false);
      setPayoutAmount('');
      // Refresh user balance and history
      await refreshUser();
      fetchPayoutHistory();
    } catch (err) {
      console.error(err);
      toast.error(err.message || 'Failed to request payout. Try again.');
    } finally {
      setRequestingPayout(false);
    }
  };

  // Helper to format currency
  const formatCurrency = (val) => {
    return 'RWF ' + new Intl.NumberFormat('en-US').format(Math.round(val || 0));
  };

  const STATUS = {
    completed: ['Paid', 'bg-mint text-moringa'],
    requested: ['Pending', 'bg-yellow/30 text-char'],
    processing: ['Pending', 'bg-yellow/30 text-char'],
    failed: ['Failed', 'bg-red-50 text-red-800'],
    cancelled: ['Cancelled', 'bg-red-50 text-red-800'],
  };
  const statusBadge = (status) => {
    const [label, cls] = STATUS[status] || [status, 'bg-scaffold text-moringa-muted'];
    return (
      <span className={`rounded-full px-2 py-0.5 text-[11px] font-semibold ${cls}`}>{label}</span>
    );
  };

  const balance = user?.stats?.riderBalance || 0;
  const weekly = stats?.weeklyData || [];
  const maxDay = Math.max(...weekly.map((b) => b.amount), 1);
  const spinner = <Loader2 className="h-5 w-5 animate-spin text-moringa" aria-label="Loading" />;

  return (
    <OnboardingShell
      wide
      actions={
        <button
          type="button"
          onClick={handleSwitchToBuyer}
          className="flex h-9 cursor-pointer items-center gap-1.5 rounded-lg bg-yellow px-3 text-[13px] font-semibold text-char transition hover:bg-yellow-dark"
        >
          <ShoppingBag className="h-4 w-4" aria-hidden="true" />
          <span className="hidden sm:inline">Switch to buying</span>
        </button>
      }
      eyebrow="Rider dashboard"
      title={`Hello, ${user?.firstName || 'rider'}`}
      intro="Your earnings and payouts. Deliveries themselves happen in the ChopNow app."
    >
      <div className="space-y-4">
        <Note tone="info" icon={Smartphone} title="Deliveries are in the mobile app">
          To accept orders, follow the map and confirm drop-offs, use the ChopNow app on your phone.{' '}
          <a href="/#getTheApp" className="font-semibold underline underline-offset-2">
            Get the app
          </a>
        </Note>

        {/* Balance */}
        <div className="flex flex-col gap-4 rounded-xl bg-moringa p-5 text-fufu sm:flex-row sm:items-center sm:justify-between sm:p-6">
          <div className="flex items-center gap-4">
            <span className="flex h-11 w-11 items-center justify-center rounded-lg bg-yellow text-char">
              <Wallet className="h-5 w-5" aria-hidden="true" />
            </span>
            <div>
              <p className="font-mono text-[11px] uppercase tracking-[0.2em] text-yellow">
                Ready to cash out
              </p>
              <p className="mt-0.5 text-2xl font-semibold">{formatCurrency(balance)}</p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => setShowPayoutModal(true)}
            className="flex h-11 cursor-pointer items-center justify-center gap-2 rounded-lg bg-yellow px-5 text-[13px] font-semibold text-char transition hover:bg-yellow-dark"
          >
            Cash out
            <ArrowRight className="h-4 w-4" aria-hidden="true" />
          </button>
        </div>

        {/* Stats */}
        <div className="grid gap-4 sm:grid-cols-3">
          {[
            [Coins, 'All-time earnings', formatCurrency(stats?.totalEarnings), null],
            [
              Bike,
              'Deliveries done',
              `${stats?.totalTrips || 0}`,
              stats?.activeTrips > 0 ? `${stats.activeTrips} in progress` : 'None in progress',
            ],
            [CalendarDays, 'This week', formatCurrency(stats?.weeklyEarningsSum), 'Last 7 days'],
          ].map(([Icon, label, value, sub]) => (
            <Section key={label}>
              {loadingStats ? (
                <div className="flex h-14 items-center justify-center">{spinner}</div>
              ) : (
                <div className="flex items-start justify-between gap-3">
                  <div>
                    <p className="text-xs font-medium text-moringa-muted">{label}</p>
                    <p className="mt-1 text-xl font-semibold text-moringa">{value}</p>
                    {sub && <p className="mt-1 text-[11px] text-moringa-muted">{sub}</p>}
                  </div>
                  <span className="flex h-9 w-9 items-center justify-center rounded-lg bg-mint text-moringa">
                    <Icon className="h-4 w-4" aria-hidden="true" />
                  </span>
                </div>
              )}
            </Section>
          ))}
        </div>

        <div className="grid gap-4 lg:grid-cols-3">
          {/* Weekly earnings */}
          <Section
            className="lg:col-span-2"
            title="Earnings this week"
            hint="Delivery fees per day, last 7 days"
          >
            {loadingStats ? (
              <div className="flex h-56 items-center justify-center">{spinner}</div>
            ) : (
              <>
                <div className="flex h-56 items-end gap-2 border-b border-surface-border pb-2 sm:gap-4">
                  {weekly.map((bar) => (
                    <div
                      key={bar.day}
                      className="group flex h-full flex-1 flex-col items-center justify-end gap-2"
                    >
                      <span className="text-[11px] font-semibold text-moringa opacity-0 transition group-hover:opacity-100">
                        {bar.amount > 0 ? formatCurrency(bar.amount) : ''}
                      </span>
                      <div
                        className={`w-full max-w-[32px] rounded-t-md ${bar.amount > 0 ? 'bg-moringa' : 'bg-moringa/10'}`}
                        style={{
                          height: `${bar.amount > 0 ? Math.max((bar.amount / maxDay) * 85, 4) : 3}%`,
                        }}
                        title={`${bar.day}: ${formatCurrency(bar.amount)}`}
                      />
                      <span className="text-[11px] text-moringa-muted">{bar.day}</span>
                    </div>
                  ))}
                </div>
                <p className="mt-2 flex justify-between text-xs">
                  <span className="text-moringa-muted">Total this week</span>
                  <span className="font-semibold text-moringa">
                    {formatCurrency(stats?.weeklyEarningsSum)}
                  </span>
                </p>
              </>
            )}
          </Section>

          {/* Payouts */}
          <Section title="Cash-outs" hint="Your recent payout requests">
            {loadingPayouts ? (
              <div className="flex justify-center py-10">{spinner}</div>
            ) : payouts.length === 0 ? (
              <div className="py-10 text-center text-xs text-moringa-muted">
                <History className="mx-auto mb-2 h-6 w-6 opacity-50" aria-hidden="true" />
                No cash-outs yet
              </div>
            ) : (
              <ul className="max-h-72 divide-y divide-surface-border overflow-y-auto">
                {payouts.map((pay) => (
                  <li key={pay._id} className="flex items-center justify-between gap-3 py-2.5">
                    <div>
                      <p className="text-[13px] font-semibold text-char">
                        {formatCurrency(pay.amount)}
                      </p>
                      <p className="text-[11px] text-moringa-muted">
                        {new Date(pay.createdAt).toLocaleDateString(undefined, {
                          month: 'short',
                          day: 'numeric',
                          year: 'numeric',
                        })}{' '}
                        · {pay.method === 'mobile' ? 'Mobile Money' : 'Bank transfer'}
                      </p>
                    </div>
                    {statusBadge(pay.status)}
                  </li>
                ))}
              </ul>
            )}
          </Section>
        </div>
      </div>

      {/* Payout request */}
      {showPayoutModal && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-char/50 p-4"
          role="dialog"
          aria-modal="true"
          aria-labelledby="payout-title"
        >
          <div className="w-full max-w-md overflow-hidden rounded-xl bg-surface shadow-2xl">
            <div className="flex items-center justify-between border-b border-surface-border px-5 py-4">
              <h2 id="payout-title" className="text-[15px] font-semibold text-moringa">
                Cash out your earnings
              </h2>
              <button
                type="button"
                onClick={() => setShowPayoutModal(false)}
                aria-label="Close"
                className="cursor-pointer rounded-full p-1.5 text-moringa-muted hover:bg-scaffold"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <form onSubmit={handleRequestPayoutSubmit} className="space-y-4 p-5">
              <div className="rounded-lg bg-scaffold px-4 py-3 text-center">
                <p className="text-xs text-moringa-muted">Ready to cash out</p>
                <p className="mt-0.5 text-xl font-semibold text-moringa">
                  {formatCurrency(balance)}
                </p>
              </div>

              <div>
                <label className={fieldLabel} htmlFor="payout-amount">
                  Amount (RWF)
                </label>
                <input
                  id="payout-amount"
                  type="number"
                  required
                  min="5000"
                  max={balance}
                  placeholder="At least 5,000"
                  value={payoutAmount}
                  onChange={(e) => setPayoutAmount(e.target.value)}
                  className={fieldInput}
                />
                <p className="mt-1 text-[11px] text-moringa-muted">The minimum is RWF 5,000.</p>
              </div>

              <div>
                <p className={fieldLabel}>Send it to</p>
                <div
                  className="grid grid-cols-2 gap-2"
                  role="radiogroup"
                  aria-label="Payment method"
                >
                  {[
                    ['mobile', 'Mobile Money'],
                    ['bank', 'Bank transfer'],
                  ].map(([key, label]) => (
                    <button
                      key={key}
                      type="button"
                      role="radio"
                      aria-checked={payoutMethod === key}
                      onClick={() => setPayoutMethod(key)}
                      className={`h-11 cursor-pointer rounded-lg border text-[13px] font-semibold transition ${
                        payoutMethod === key
                          ? 'border-moringa bg-mint/50 text-moringa ring-2 ring-moringa/15'
                          : 'border-surface-border text-moringa-muted hover:border-moringa/40'
                      }`}
                    >
                      {label}
                    </button>
                  ))}
                </div>
              </div>

              <button type="submit" disabled={requestingPayout} className={primaryBtn}>
                {requestingPayout ? (
                  <>
                    <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" />
                    Sending request...
                  </>
                ) : (
                  'Request cash-out'
                )}
              </button>
            </form>
          </div>
        </div>
      )}
    </OnboardingShell>
  );
};

export default RiderDashboard;
