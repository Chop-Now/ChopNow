import { Eye, EyeOff, Lock, Mail } from 'lucide-react';
import React, { useState, useEffect, useCallback } from 'react';
import toast from 'react-hot-toast';
import { useAppContext } from '../context/AppContext';
import { useNavigate, Link } from 'react-router-dom';
import { GoogleLogin } from '@react-oauth/google';
import { userService } from '../services';
import { clearAccessToken } from '../services/api';
import useContainerWidth from '../utils/useContainerWidth';
import BrandLogo from '../Components/brand/BrandLogo';
import { Bag, Fork, Leaf, Bread } from '../Components/brand/Illustrations';
import { kigaliDay, quoteForDay } from '../utils/dailyQuote';

// Today's quote; checks once a minute so a page left open rolls over at midnight.
function useDailyQuote() {
  const [day, setDay] = useState(kigaliDay);
  useEffect(() => {
    const t = setInterval(() => setDay(kigaliDay()), 60 * 1000);
    return () => clearInterval(t);
  }, []);
  return quoteForDay(day);
}

const QuoteMark = ({ className }) => (
  <svg viewBox="0 0 48 36" className={className} aria-hidden="true" fill="currentColor">
    <path d="M0 36V22C0 9 7 2 19 0l2 6c-7 2-10 6-10 12h9v18H0Zm27 0V22C27 9 34 2 46 0l2 6c-7 2-10 6-10 12h9v18H27Z" />
  </svg>
);

const field =
  'h-12 w-full rounded-full border border-moringa/10 bg-white pl-11 pr-4 text-[13px] text-char shadow-[0_1px_2px_rgba(15,61,46,0.05)] outline-none transition placeholder:text-moringa-muted/70 focus:border-moringa/40 focus:ring-2 focus:ring-moringa/15';

const AdminLogin = () => {
  const { login, googleAuth, user, isAuthenticated } = useAppContext();
  const navigate = useNavigate();
  const [showPassword, setShowPassword] = useState(false);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const [isGoogleLoading, setIsGoogleLoading] = useState(false);
  const quote = useDailyQuote();

  // Check if already logged in as admin
  useEffect(() => {
    if (isAuthenticated && user) {
      const userRoles = user.roles || [user.role];
      if (userRoles.includes('admin')) {
        navigate('/admin');
      }
    }
  }, [isAuthenticated, user, navigate]);

  // Google Login for Admin - H5 fix: see Login.jsx, ID-token credential flow.
  // Stable references (useCallback): @react-oauth/google re-renders Google's
  // button whenever onSuccess/onError change identity, which stacked duplicate
  // buttons in production (2026-09-26 E2E pass).
  const handleGoogleSuccess = useCallback(
    async (credentialResponse) => {
      setIsGoogleLoading(true);
      try {
        const result = await googleAuth(credentialResponse.credential);
        const loggedInUser = result.user;
        const userRoles = loggedInUser.roles || [loggedInUser.role];

        if (!userRoles.includes('admin')) {
          toast.error('Access denied. This Google account does not have admin privileges.');
          clearAccessToken();
          localStorage.removeItem('user');
          setIsGoogleLoading(false);
          return;
        }

        if (loggedInUser.activeRole !== 'admin') {
          try {
            await userService.switchRole('admin');
          } catch (switchError) {
            console.warn('Could not switch to admin role:', switchError);
          }
        }

        toast.success('Admin login successful!');
        navigate('/admin');
      } catch (err) {
        console.error('Google Login error:', err);
        toast.error(err.message || 'Google login failed');
        setIsGoogleLoading(false);
      }
    },
    [googleAuth, navigate]
  );

  const handleGoogleError = useCallback((error) => {
    console.error('Google Login Failed:', error);
    toast.error('Google login failed. Please try again.');
    setIsGoogleLoading(false);
  }, []);

  const handleLogin = async (e) => {
    e.preventDefault();

    if (!email || !password) {
      toast.error('Please enter email and password');
      return;
    }

    setIsLoading(true);

    try {
      const result = await login(email, password, 'admin');
      const loggedInUser = result.user;
      const userRoles = loggedInUser.roles || [loggedInUser.role];

      if (!userRoles.includes('admin')) {
        toast.error('Access denied. This account does not have admin privileges.');
        clearAccessToken();
        localStorage.removeItem('user');
        setIsLoading(false);
        return;
      }

      toast.success('Admin login successful!');
      navigate('/admin');
    } catch (error) {
      console.error('Login error:', error);
      toast.error(error.message || 'Login failed. Please check your credentials.');
      setIsLoading(false);
    }
  };

  // Google renders a fixed-width button; size it to the form so it isn't clipped on phones
  const [googleRef, googleWidth] = useContainerWidth(200, 400);

  return (
    <div className="flex min-h-screen w-full bg-[#F1EFE6]">
      {/* ── Sign-in form ── */}
      <div className="flex w-full flex-col px-6 py-6 sm:px-10 lg:w-1/2">
        <Link to="/" aria-label="ChopNow home" className="self-start">
          <BrandLogo height={32} />
        </Link>

        <div className="flex flex-1 items-center justify-center py-10">
          <div className="w-full max-w-[400px]">
            <div className="text-center">
              <p className="font-mono text-[11px] font-medium uppercase tracking-[0.2em] text-pepper-text">
                Admin
              </p>
              <h1 className="mt-2 font-display text-[2.25rem] uppercase leading-none text-moringa">
                Sign in
              </h1>
              <p className="mt-1.5 text-[13px] text-moringa-muted">
                Welcome back! Enter your details to open the admin dashboard.
              </p>
            </div>

            <form onSubmit={handleLogin} className="mt-8 space-y-4" noValidate>
              <div
                ref={googleRef}
                className="relative flex h-11 w-full justify-center [&>div]:w-full [&_iframe]:!w-full"
              >
                <GoogleLogin
                  onSuccess={handleGoogleSuccess}
                  onError={handleGoogleError}
                  theme="outline"
                  size="large"
                  text="signin_with"
                  shape="pill"
                  locale="en"
                  width={String(googleWidth)}
                />
                {(isGoogleLoading || isLoading) && (
                  <div className="absolute inset-0 flex items-center justify-center gap-2 rounded-full bg-white text-[13px] font-medium text-char">
                    <span className="h-4 w-4 animate-spin rounded-full border-2 border-moringa border-t-transparent" />
                    Signing in...
                  </div>
                )}
              </div>

              <div className="flex items-center gap-4 py-1 text-[11px] text-moringa-muted">
                <span className="h-px flex-1 bg-moringa/10" />
                OR
                <span className="h-px flex-1 bg-moringa/10" />
              </div>

              <div>
                <label
                  htmlFor="admin-email"
                  className="mb-1.5 block text-xs font-semibold text-char"
                >
                  Email <span className="text-pepper-text">*</span>
                </label>
                <div className="relative">
                  <Mail
                    className="pointer-events-none absolute left-4 top-1/2 h-4 w-4 -translate-y-1/2 text-moringa-muted"
                    aria-hidden="true"
                  />
                  <input
                    id="admin-email"
                    type="email"
                    autoComplete="email"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    className={field}
                    placeholder="admin@chopnow.com"
                    required
                  />
                </div>
              </div>

              <div>
                <div className="mb-1.5 flex items-center justify-between">
                  <label htmlFor="admin-password" className="block text-xs font-semibold text-char">
                    Password <span className="text-pepper-text">*</span>
                  </label>
                  <Link
                    to="/forgot-password"
                    className="text-xs font-semibold text-moringa hover:underline"
                  >
                    Forgot password?
                  </Link>
                </div>
                <div className="relative">
                  <Lock
                    className="pointer-events-none absolute left-4 top-1/2 h-4 w-4 -translate-y-1/2 text-moringa-muted"
                    aria-hidden="true"
                  />
                  <input
                    id="admin-password"
                    type={showPassword ? 'text' : 'password'}
                    autoComplete="current-password"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    className={`${field} pr-12`}
                    placeholder="Enter your password"
                    required
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword(!showPassword)}
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                    className="absolute right-3 top-1/2 -translate-y-1/2 cursor-pointer rounded-full p-1.5 text-moringa-muted transition hover:text-moringa"
                  >
                    {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                  </button>
                </div>
              </div>

              <button
                type="submit"
                disabled={isLoading || isGoogleLoading}
                className="!mt-6 flex h-12 w-full cursor-pointer items-center justify-center gap-2 rounded-full bg-moringa text-[13px] font-semibold text-yellow transition hover:bg-moringa-dark active:scale-[0.98] disabled:cursor-not-allowed disabled:opacity-60"
              >
                {isLoading ? (
                  <>
                    <span className="h-4 w-4 animate-spin rounded-full border-2 border-yellow border-t-transparent" />
                    Signing in...
                  </>
                ) : (
                  'Sign in'
                )}
              </button>
            </form>

            <p className="mt-6 text-center text-[13px] text-moringa-muted">
              Not an admin?{' '}
              <Link to="/login" className="font-semibold text-moringa underline underline-offset-2">
                Go to the regular sign in
              </Link>
            </p>
          </div>
        </div>

        <p className="text-center text-[11px] text-moringa-muted/80 lg:text-left">
          © {new Date().getFullYear()} ChopNow. Admin access only.
        </p>
      </div>

      {/* ── Quote of the day ── */}
      <div className="relative hidden overflow-hidden rounded-l-[28px] bg-[#FDFCF6] lg:flex lg:w-1/2 lg:flex-col">
        <figure className="relative z-10 mx-auto mt-[14vh] w-full max-w-[520px] px-12">
          <QuoteMark className="h-8 w-10 text-pepper" />
          <blockquote className="mt-5 text-[26px] font-semibold leading-[1.3] tracking-[-0.01em] text-char xl:text-[30px]">
            {quote.text}
          </blockquote>
          <div className="mt-4 flex justify-end">
            <QuoteMark className="h-8 w-10 rotate-180 text-pepper" />
          </div>
          <figcaption className="mt-4 flex items-center gap-3">
            <span className="flex h-12 w-12 items-center justify-center rounded-full bg-moringa text-[15px] font-semibold text-yellow">
              {quote.author
                .split(/\s+/)
                .map((w) => w[0])
                .filter(Boolean)
                .slice(0, 2)
                .join('')
                .toUpperCase()}
            </span>
            <span>
              <span className="block text-[15px] font-semibold text-char">{quote.author}</span>
              <span className="block text-xs text-moringa-muted">Quote of the day</span>
            </span>
          </figcaption>
        </figure>

        {/* Cut-paper food shapes along the bottom, in place of the reference's city */}
        <div className="pointer-events-none absolute inset-x-0 bottom-0 h-[42%]" aria-hidden="true">
          <Leaf
            fill="var(--color-mint)"
            detail="var(--color-moringa)"
            rotate={-8}
            className="absolute -bottom-16 -left-10 w-[300px]"
          />
          <Bag
            fill="var(--color-moringa)"
            detail="var(--color-lime)"
            mark="var(--color-yellow)"
            rotate={-6}
            className="absolute -bottom-10 left-[30%] w-[230px]"
          />
          <Bread
            fill="var(--color-yellow)"
            detail="var(--color-moringa)"
            rotate={12}
            className="absolute -bottom-6 right-[18%] w-[150px]"
          />
          <Fork
            fill="var(--color-pepper)"
            detail="var(--color-fufu)"
            rotate={24}
            className="absolute -bottom-24 right-[4%] w-[90px]"
          />
        </div>
      </div>
    </div>
  );
};

export default AdminLogin;
