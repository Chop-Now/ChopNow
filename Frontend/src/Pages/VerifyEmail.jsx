import React, { useEffect, useRef, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { CheckCircle2, XCircle, Loader2 } from 'lucide-react';
import toast from 'react-hot-toast';
import AuthShell, { authField, authInput, authPrimaryBtn } from '../Components/brand/AuthShell';
import { authService } from '../services';

const VerifyEmail = () => {
  const [searchParams] = useSearchParams();
  const token = searchParams.get('token');
  const [status, setStatus] = useState(token ? 'loading' : 'error');
  const [errorMessage, setErrorMessage] = useState(
    token ? '' : 'This verification link is missing its token.'
  );
  const [email, setEmail] = useState('');
  const [resending, setResending] = useState(false);
  // The token is single-use: React StrictMode runs effects twice in dev, and a
  // second call would consume nothing and flip the page to "invalid".
  const requested = useRef(false);

  useEffect(() => {
    if (!token || requested.current) return;
    requested.current = true;
    authService
      .verifyEmail(token)
      .then(() => setStatus('success'))
      .catch((err) => {
        setErrorMessage(err.message || 'This verification link is invalid or has expired.');
        setStatus('error');
      });
  }, [token]);

  const handleResend = async (e) => {
    e.preventDefault();
    if (!email) {
      toast.error('Enter the email you signed up with');
      return;
    }
    setResending(true);
    try {
      const res = await authService.resendVerificationEmail(email);
      toast.success(res.message || 'Verification email sent');
    } catch (err) {
      toast.error(err.message || 'Could not resend the email');
    } finally {
      setResending(false);
    }
  };

  return (
    <AuthShell>
      <div className="text-center">
        {status === 'loading' && (
          <>
            <Loader2 className="mx-auto mb-4 h-10 w-10 animate-spin text-moringa" />
            <p className="text-char">Verifying your email…</p>
          </>
        )}

        {status === 'success' && (
          <>
            <CheckCircle2 className="mx-auto mb-4 h-12 w-12 text-green-700" />
            <h1 className="mb-3 font-display text-3xl uppercase leading-none text-moringa">
              Email verified
            </h1>
            <p className="mb-6 text-sm text-moringa-muted">
              Your account is ready. You can log in now.
            </p>
            <Link to="/login" className={authPrimaryBtn}>
              Go to login
            </Link>
          </>
        )}

        {status === 'error' && (
          <>
            <XCircle className="mx-auto mb-4 h-12 w-12 text-red-600" />
            <h1 className="mb-3 font-display text-3xl uppercase leading-none text-moringa">
              We couldn't verify your email
            </h1>
            <p className="mb-6 text-sm text-moringa-muted">
              {errorMessage} Links expire after 24 hours — request a new one below.
            </p>
            <form onSubmit={handleResend} className="flex flex-col gap-3 text-left">
              <label htmlFor="resend-email" className="text-sm font-medium text-moringa">
                Email address
              </label>
              <div className={authField}>
                <input
                  id="resend-email"
                  type="email"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder="you@example.com"
                  className={authInput}
                />
              </div>
              <button type="submit" disabled={resending} className={authPrimaryBtn}>
                {resending ? 'Sending…' : 'Send a new verification link'}
              </button>
            </form>
          </>
        )}
      </div>
    </AuthShell>
  );
};

export default VerifyEmail;
