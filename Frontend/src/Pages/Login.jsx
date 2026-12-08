import AuthShell, {
  authField,
  authInput,
  authLink,
  authPrimaryBtn,
} from '../Components/brand/AuthShell';
import { Eye, EyeOff, Lock, Mail, PersonStanding, Handshake } from 'lucide-react';
import React, { useState, useCallback } from 'react';

import toast from 'react-hot-toast';
import { useAppContext } from '../context/AppContext';
import { useNavigate, Link } from 'react-router-dom';
import { GoogleLogin } from '@react-oauth/google';
import { businessService, authService } from '../services';
import useContainerWidth from '../utils/useContainerWidth';

const Login = () => {
  const { login, googleAuth } = useAppContext();
  const navigate = useNavigate();
  const [userType, setUserType] = useState(null); // null, 'buyer', or 'business'
  const [showPassword, setShowPassword] = useState(false);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [unverifiedEmail, setUnverifiedEmail] = useState(null);
  const [resending, setResending] = useState(false);
  // H16: the login button had no in-flight guard at all - a double-click or
  // slow network could fire two concurrent login attempts.
  const [isLoggingIn, setIsLoggingIn] = useState(false);

  // H5 fix: use the ID-token credential flow (GoogleLogin), not the
  // access-token flow (useGoogleLogin) - Google's Identity Services only
  // issues an audience-bound ID token through this flow, and the backend now
  // requires one to verify the login is actually for this app (see
  // Backend/controllers/userController.js googleLogin).
  // Stable references (useCallback), not inline arrows: @react-oauth/google's
  // GoogleLogin re-invokes Google's renderButton whenever onSuccess/onError
  // change identity, and Google's script appends a fresh button into the
  // container each time rather than replacing it - an inline arrow recreated
  // every render was rendering two stacked "Sign in with Google" buttons in
  // production (found during the 2026-09-26 E2E pass, same bug as SignUp.jsx).
  const handleGoogleSuccess = useCallback(
    async (credentialResponse) => {
      try {
        await googleAuth(credentialResponse.credential);
        // Redirect consumers to shop
        navigate('/shop');
      } catch (err) {
        console.error(err);
      }
    },
    [googleAuth, navigate]
  );
  const handleGoogleError = useCallback(() => toast.error('Google Login Failed'), []);

  const [googleRef, googleWidth] = useContainerWidth(200, 400);

  return (
    <AuthShell>
      {/* User Type Selection */}
      {!userType ? (
        <div className="flex flex-col">
          <h1 className="text-center font-display text-4xl uppercase leading-none text-moringa">
            Sign in
          </h1>
          <p className="mt-3 text-center text-sm text-moringa-muted">
            Choose how you want to sign in
          </p>

          {/* Sign in as Buyer Button */}
          <button
            type="button"
            onClick={() => setUserType('buyer')}
            className="mt-8 flex h-14 w-full cursor-pointer items-center justify-center rounded-xl border border-surface-border bg-scaffold transition-colors hover:border-moringa focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-moringa"
          >
            <span className="mr-3 flex h-9 w-9 items-center justify-center rounded-full bg-yellow">
              <PersonStanding className="h-5 w-5 text-moringa" />
            </span>
            <span className="text-sm font-semibold text-moringa">Sign in as Buyer</span>
          </button>

          {/* Sign in as Business Button */}
          <button
            type="button"
            onClick={() => setUserType('business')}
            className="mt-4 flex h-14 w-full cursor-pointer items-center justify-center rounded-xl border border-surface-border bg-scaffold transition-colors hover:border-moringa focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-moringa"
          >
            <span className="mr-3 flex h-9 w-9 items-center justify-center rounded-full bg-yellow">
              <Handshake className="h-5 w-5 text-moringa" />
            </span>
            <span className="text-sm font-semibold text-moringa">Sign in as Business</span>
          </button>

          {/* Sign up link */}
          <p className="mt-8 text-center text-sm text-moringa-muted">
            Don't have an account?{' '}
            <Link to="/signup" className={authLink}>
              Sign up
            </Link>
          </p>
        </div>
      ) : (
        <form className="flex flex-col">
          <div className="relative mb-4">
            <h1 className="text-center font-display text-3xl uppercase leading-none text-moringa">
              {userType === 'buyer' ? 'Sign in as Buyer' : 'Sign in as Business'}
            </h1>
            <button
              type="button"
              onClick={() => setUserType(null)}
              className="absolute -top-1 right-0 min-h-8 rounded text-sm font-semibold text-moringa hover:underline focus-visible:underline focus-visible:outline-none"
            >
              Back
            </button>
          </div>
          <p className="mb-6 text-center text-sm text-moringa-muted">
            Welcome back! Please sign in to continue
          </p>

          {userType === 'buyer' && (
            <>
              {/* Google Button */}
              <div ref={googleRef} className="w-full flex justify-center">
                <GoogleLogin
                  onSuccess={handleGoogleSuccess}
                  onError={handleGoogleError}
                  theme="outline"
                  size="large"
                  text="continue_with"
                  shape="rectangular"
                  locale="en"
                  width={String(googleWidth)}
                />
              </div>

              {/* Divider */}
              <div className="my-6 flex w-full items-center gap-4">
                <div className="h-px w-full bg-surface-border"></div>
                <p className="text-nowrap text-sm text-moringa-muted">or sign in with email</p>
                <div className="h-px w-full bg-surface-border"></div>
              </div>
            </>
          )}

          {/* Email Input */}
          <div className={authField}>
            <Mail className="h-5 w-5 text-moringa-muted" />
            <input
              type="email"
              autoComplete="email"
              placeholder="Email address"
              aria-label="Email address"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              className={authInput}
              required
            />
          </div>

          {/* Password Input */}
          <div className={`${authField} mt-4`}>
            <Lock className="h-5 w-5 text-moringa-muted" />
            <input
              type={showPassword ? 'text' : 'password'}
              autoComplete="current-password"
              placeholder="Password"
              aria-label="Password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              className={authInput}
              required
            />
            <button
              type="button"
              onClick={() => setShowPassword(!showPassword)}
              aria-label={showPassword ? 'Hide password' : 'Show password'}
              className="shrink-0 rounded text-moringa-muted transition-colors hover:text-moringa focus-visible:outline-2 focus-visible:outline-moringa"
            >
              {showPassword ? (
                <EyeOff className="h-5 w-5 cursor-pointer" />
              ) : (
                <Eye className="h-5 w-5 cursor-pointer" />
              )}
            </button>
          </div>

          {/* Remember me & Forgot password */}
          <div className="w-full flex items-center justify-between mt-6">
            <div className="flex items-center gap-2">
              <input
                className="h-4 w-4 cursor-pointer rounded accent-moringa"
                type="checkbox"
                id="checkbox"
              />
              <label className="cursor-pointer text-sm text-moringa-muted" htmlFor="checkbox">
                Remember me
              </label>
            </div>
            <Link
              className="text-sm font-semibold text-moringa hover:underline"
              to="/forgot-password"
            >
              Forgot password?
            </Link>
          </div>

          {/* Login Button */}
          <button
            type="submit"
            disabled={isLoggingIn}
            onClick={async (e) => {
              e.preventDefault();
              if (isLoggingIn) return;
              if (!email || !password) {
                toast.error('Please enter email and password');
                return;
              }

              setIsLoggingIn(true);
              try {
                // Map userType to role for the login function
                const preferredRole = userType === 'business' ? 'business_owner' : 'consumer';
                const result = await login(email, password, preferredRole);
                const loggedInUser = result.user;

                // Get roles from response
                const userRoles = loggedInUser.roles || [loggedInUser.role];
                const currentActiveRole = loggedInUser.activeRole || loggedInUser.role;

                // Handle business owner login
                if (userType === 'business' || currentActiveRole === 'business_owner') {
                  // Check if user has business_owner role
                  if (!userRoles.includes('business_owner')) {
                    toast.error(
                      'This account is not registered as a business. You can add a business from your profile.'
                    );
                    // Redirect to shop instead since they're a consumer
                    navigate('/shop');
                    return;
                  }

                  toast.success('Login successful!');

                  // Fetch the business to check verification status
                  try {
                    const businessResponse = await businessService.getMyBusinesses();
                    const businesses = businessResponse.businesses || businessResponse || [];

                    if (businesses.length === 0) {
                      // No business created yet, redirect to verification
                      navigate('/business-verification');
                      return;
                    }

                    const business = businesses[0]; // Get the first business
                    const verificationStatus = business.verification?.status;

                    // Check business verification/approval status
                    // Business is approved if status is 'active' and verification.status is 'verified' or 'approved'
                    const isApproved =
                      business.status === 'active' &&
                      (verificationStatus === 'verified' || verificationStatus === 'approved');

                    if (isApproved) {
                      // Approved/auto-verified business - go to dashboard
                      navigate('/dashboard');
                    } else if (verificationStatus === 'pending') {
                      // Documents submitted, waiting for review
                      navigate('/pending-review');
                    } else if (verificationStatus === 'unverified') {
                      // Restaurant/cafe that needs to submit documents
                      navigate('/business-verification');
                    } else {
                      // Any other state - go to verification page
                      navigate('/business-verification');
                    }
                  } catch (bizError) {
                    console.error('Error fetching business:', bizError);
                    // If we can't fetch business, redirect to verification
                    navigate('/business-verification');
                  }
                } else {
                  // Consumer login - redirect to shop
                  toast.success('Login successful!');
                  navigate('/shop');
                }
              } catch (error) {
                console.error('Login error:', error);
                if (error.code === 'EMAIL_NOT_VERIFIED') {
                  setUnverifiedEmail(error.email || email);
                  return;
                }
                toast.error(error.message || 'Login failed');
              } finally {
                setIsLoggingIn(false);
              }
            }}
            className={`${authPrimaryBtn} mt-8`}
          >
            {isLoggingIn ? 'Signing in...' : 'Login'}
          </button>

          {unverifiedEmail && (
            <div className="mt-4 rounded-xl border border-yellow bg-yellow/15 p-4 text-sm text-char">
              <p className="mb-2">
                Please verify your email first. We sent a link to <strong>{unverifiedEmail}</strong>{' '}
                when you signed up.
              </p>
              <button
                type="button"
                disabled={resending}
                onClick={async () => {
                  setResending(true);
                  try {
                    const res = await authService.resendVerificationEmail(unverifiedEmail);
                    toast.success(res.message || 'Verification email sent');
                  } catch (err) {
                    toast.error(err.message || 'Could not resend the email');
                  } finally {
                    setResending(false);
                  }
                }}
                className="rounded font-semibold text-moringa underline hover:opacity-75 focus-visible:outline-2 focus-visible:outline-moringa disabled:opacity-50"
              >
                {resending ? 'Sending…' : 'Resend verification email'}
              </button>
            </div>
          )}

          {/* Sign up link */}
          <p className="mt-4 text-center text-sm text-moringa-muted">
            Don't have an account?{' '}
            <Link to="/signup" className={authLink}>
              Sign up
            </Link>
          </p>
        </form>
      )}
    </AuthShell>
  );
};

export default Login;
