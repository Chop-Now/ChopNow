import React, { useState, useEffect, useRef } from 'react';
import AuthShell, { authField, authInput, authPrimaryBtn } from '../Components/brand/AuthShell';
import {
  Eye,
  EyeOff,
  Lock,
  Mail,
  ArrowLeft,
  KeyRound,
  CheckCircle2,
  XCircle,
  RefreshCw,
} from 'lucide-react';
import { Link, useNavigate } from 'react-router-dom';
import toast from 'react-hot-toast';
import authService from '../services/authService';

const ForgotPassword = () => {
  const navigate = useNavigate();
  const [step, setStep] = useState(1); // 1 = Email, 2 = OTP, 3 = New Password, 4 = Success
  const [email, setEmail] = useState('');
  const [otp, setOtp] = useState(['', '', '', '', '', '']);
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [showConfirmPassword, setShowConfirmPassword] = useState(false);
  const [isLoading, setIsLoading] = useState(false);

  // Resend cooldown timer
  const [cooldown, setCooldown] = useState(0);
  const timerRef = useRef(null);

  // Refs for 6-digit OTP input focusing
  const otpRefs = [
    useRef(null),
    useRef(null),
    useRef(null),
    useRef(null),
    useRef(null),
    useRef(null),
  ];

  // Clean timer on unmount
  useEffect(() => {
    return () => {
      if (timerRef.current) clearInterval(timerRef.current);
    };
  }, []);

  const startCooldown = () => {
    setCooldown(60);
    if (timerRef.current) clearInterval(timerRef.current);
    timerRef.current = setInterval(() => {
      setCooldown((prev) => {
        if (prev <= 1) {
          clearInterval(timerRef.current);
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
  };

  // Password criteria validator
  const getPasswordCriteria = () => {
    return {
      minLength: password.length >= 8,
      hasUpper: /[A-Z]/.test(password),
      hasLower: /[a-z]/.test(password),
      hasNumber: /\d/.test(password),
    };
  };

  const isPasswordValid = () => {
    const criteria = getPasswordCriteria();
    return Object.values(criteria).every(Boolean);
  };

  // Step 1: Send Reset Code
  const handleRequestOtp = async (e) => {
    e.preventDefault();
    if (!email) {
      toast.error('Please enter your email address');
      return;
    }

    setIsLoading(true);
    try {
      const response = await authService.forgotPassword(email);
      toast.success(response.message || 'Verification code sent to your email.');
      setStep(2);
      startCooldown();
    } catch (err) {
      console.error(err);
      toast.error(err.message || 'Failed to send verification code. Please try again.');
    } finally {
      setIsLoading(false);
    }
  };

  // Resend OTP Code
  const handleResendOtp = async () => {
    if (cooldown > 0) return;
    setIsLoading(true);
    try {
      const response = await authService.forgotPassword(email);
      toast.success(response.message || 'Verification code resent successfully.');
      startCooldown();
      // Clear OTP input
      setOtp(['', '', '', '', '', '']);
      if (otpRefs[0].current) otpRefs[0].current.focus();
    } catch (err) {
      console.error(err);
      toast.error(err.message || 'Failed to resend code.');
    } finally {
      setIsLoading(false);
    }
  };

  // Step 2: Verify OTP
  const handleVerifyOtp = async (e) => {
    e.preventDefault();
    const otpCode = otp.join('');
    if (otpCode.length !== 6) {
      toast.error('Please enter the full 6-digit code');
      return;
    }

    setIsLoading(true);
    try {
      await authService.verifyResetOTP(email, otpCode);
      toast.success('Code verified successfully.');
      setStep(3);
    } catch (err) {
      console.error(err);
      toast.error(err.message || 'Invalid or expired verification code');
    } finally {
      setIsLoading(false);
    }
  };

  // Step 3: Reset Password
  const handleResetPassword = async (e) => {
    e.preventDefault();
    if (!isPasswordValid()) {
      toast.error('Password does not meet all criteria');
      return;
    }
    if (password !== confirmPassword) {
      toast.error('Passwords do not match');
      return;
    }

    setIsLoading(true);
    try {
      const otpCode = otp.join('');
      await authService.resetPassword(email, otpCode, password);
      setStep(4);
    } catch (err) {
      console.error(err);
      toast.error(err.message || 'Failed to reset password. Please try again.');
    } finally {
      setIsLoading(false);
    }
  };

  // Handle digit inputs inside separate blocks
  const handleOtpChange = (index, value) => {
    if (/[^0-9]/.test(value)) return; // Only numbers allowed

    if (value.length > 1) {
      // A full code (SMS/email autofill or paste) - spread it across the boxes.
      const digits = value.slice(0, 6 - index).split('');
      const next = [...otp];
      digits.forEach((digit, offset) => {
        next[index + offset] = digit;
      });
      setOtp(next);
      otpRefs[Math.min(index + digits.length, 5)].current.focus();
      return;
    }

    const newOtp = [...otp];
    newOtp[index] = value;
    setOtp(newOtp);

    // Auto focus next box
    if (value !== '' && index < 5) {
      otpRefs[index + 1].current.focus();
    }
  };

  const handleOtpKeyDown = (index, e) => {
    // Handle backspace back-focus
    if (e.key === 'Backspace' && otp[index] === '' && index > 0) {
      otpRefs[index - 1].current.focus();
    }
  };

  const handleOtpPaste = (e) => {
    e.preventDefault();
    const pastedData = e.clipboardData.getData('Text').trim();
    if (pastedData.length === 6 && /^[0-9]+$/.test(pastedData)) {
      const pasteArray = pastedData.split('');
      setOtp(pasteArray);
      otpRefs[5].current.focus();
    }
  };

  const criteria = getPasswordCriteria();

  return (
    <AuthShell>
      {/* Step 1: Email Request */}
      {step === 1 && (
        <form onSubmit={handleRequestOtp} className="flex flex-col">
          <h1 className="font-display text-3xl uppercase leading-none text-moringa mb-3">
            Reset Password
          </h1>
          <p className="text-sm text-moringa-muted mb-8">
            Enter your email address below. We'll send you a 6-digit verification code to reset your
            password.
          </p>

          <div className={`${authField} mb-6`}>
            <Mail className="w-5 h-5 text-moringa-muted" />
            <input
              type="email"
              autoComplete="email"
              placeholder="Email address"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              className={`${authInput}`}
              required
            />
          </div>

          <button type="submit" disabled={isLoading} className={`${authPrimaryBtn}`}>
            {isLoading ? (
              <div className="flex items-center justify-center gap-2">
                <div className="w-5 h-5 border-2 border-fufu border-t-transparent rounded-full animate-spin"></div>
                <span>Sending code...</span>
              </div>
            ) : (
              'Send Reset Code'
            )}
          </button>

          <div className="mt-8 text-center">
            <Link
              to="/login"
              className="text-sm font-medium text-moringa-muted hover:text-moringa transition-colors inline-flex min-h-11 items-center gap-2"
            >
              <ArrowLeft className="w-4 h-4" />
              Back to Sign In
            </Link>
          </div>
        </form>
      )}

      {/* Step 2: Verification Code Entry */}
      {step === 2 && (
        <form onSubmit={handleVerifyOtp} className="flex flex-col">
          <h1 className="font-display text-3xl uppercase leading-none text-moringa mb-3">
            Verify OTP
          </h1>
          <p className="text-sm text-moringa-muted mb-8">
            We've sent a 6-digit verification code to{' '}
            <span className="font-semibold text-moringa">{email}</span>.
          </p>

          <div className="flex justify-between gap-2 mb-6" onPaste={handleOtpPaste}>
            {otp.map((digit, i) => (
              <input
                key={i}
                ref={otpRefs[i]}
                type="text"
                inputMode="numeric"
                pattern="[0-9]*"
                autoComplete={i === 0 ? 'one-time-code' : 'off'}
                aria-label={`Digit ${i + 1} of 6`}
                maxLength={i === 0 ? 6 : 1}
                value={digit}
                onChange={(e) => handleOtpChange(i, e.target.value)}
                onKeyDown={(e) => handleOtpKeyDown(i, e)}
                className="h-14 w-12 rounded-xl border border-surface-border bg-white text-center text-xl font-bold text-moringa transition-colors focus:border-moringa focus:outline-none focus:ring-2 focus:ring-moringa/20 md:h-16 md:w-14"
              />
            ))}
          </div>

          <button type="submit" disabled={isLoading} className={`${authPrimaryBtn}`}>
            {isLoading ? (
              <div className="flex items-center justify-center gap-2">
                <div className="w-5 h-5 border-2 border-fufu border-t-transparent rounded-full animate-spin"></div>
                <span>Verifying...</span>
              </div>
            ) : (
              'Verify Code'
            )}
          </button>

          {/* Cooldown Timer */}
          <div className="mt-6 text-center">
            {cooldown > 0 ? (
              <p className="text-sm text-moringa-muted">
                Resend code in <span className="font-semibold text-moringa">{cooldown}s</span>
              </p>
            ) : (
              <button
                type="button"
                onClick={handleResendOtp}
                disabled={isLoading}
                className="text-sm text-moringa font-semibold hover:underline inline-flex items-center gap-1.5 cursor-pointer disabled:opacity-50"
              >
                <RefreshCw className="w-4 h-4" />
                Resend Code
              </button>
            )}
          </div>

          <div className="mt-8 text-center">
            <button
              type="button"
              onClick={() => setStep(1)}
              className="text-sm font-medium text-moringa-muted hover:text-moringa transition-colors inline-flex min-h-11 items-center gap-2"
            >
              <ArrowLeft className="w-4 h-4" />
              Change Email
            </button>
          </div>
        </form>
      )}

      {/* Step 3: Enter New Password */}
      {step === 3 && (
        <form onSubmit={handleResetPassword} className="flex flex-col">
          <h1 className="font-display text-3xl uppercase leading-none text-moringa mb-3">
            New Password
          </h1>
          <p className="text-sm text-moringa-muted mb-8">
            Choose a strong, unique password to secure your account.
          </p>

          {/* New Password Field */}
          <div className={`${authField} mb-4`}>
            <Lock className="w-5 h-5 text-moringa-muted" />
            <input
              type={showPassword ? 'text' : 'password'}
              autoComplete="new-password"
              placeholder="New Password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              className={`${authInput}`}
              required
            />
            <button
              type="button"
              onClick={() => setShowPassword(!showPassword)}
              className="text-moringa-muted hover:text-moringa"
            >
              {showPassword ? <EyeOff className="w-5 h-5" /> : <Eye className="w-5 h-5" />}
            </button>
          </div>

          {/* Confirm Password Field */}
          <div className={`${authField} mb-6`}>
            <Lock className="w-5 h-5 text-moringa-muted" />
            <input
              type={showConfirmPassword ? 'text' : 'password'}
              autoComplete="new-password"
              placeholder="Confirm New Password"
              value={confirmPassword}
              onChange={(e) => setConfirmPassword(e.target.value)}
              className={`${authInput}`}
              required
            />
            <button
              type="button"
              onClick={() => setShowConfirmPassword(!showConfirmPassword)}
              className="text-moringa-muted hover:text-moringa"
            >
              {showConfirmPassword ? <EyeOff className="w-5 h-5" /> : <Eye className="w-5 h-5" />}
            </button>
          </div>

          {/* Password Criteria Checklist */}
          <div className="mb-6 space-y-2.5 rounded-xl border border-surface-border bg-scaffold p-4">
            <p className="mb-1 font-mono text-xs font-medium uppercase tracking-[0.14em] text-moringa-muted">
              Password Requirements:
            </p>
            <div className="flex items-center gap-2 text-sm">
              {criteria.minLength ? (
                <CheckCircle2 className="w-4 h-4 text-green-600" />
              ) : (
                <XCircle className="w-4 h-4 text-gray-400" />
              )}
              <span className={criteria.minLength ? 'text-green-700' : 'text-moringa-muted'}>
                At least 8 characters long
              </span>
            </div>
            <div className="flex items-center gap-2 text-sm">
              {criteria.hasUpper ? (
                <CheckCircle2 className="w-4 h-4 text-green-600" />
              ) : (
                <XCircle className="w-4 h-4 text-gray-400" />
              )}
              <span className={criteria.hasUpper ? 'text-green-700' : 'text-moringa-muted'}>
                Contains an uppercase letter (A-Z)
              </span>
            </div>
            <div className="flex items-center gap-2 text-sm">
              {criteria.hasLower ? (
                <CheckCircle2 className="w-4 h-4 text-green-600" />
              ) : (
                <XCircle className="w-4 h-4 text-gray-400" />
              )}
              <span className={criteria.hasLower ? 'text-green-700' : 'text-moringa-muted'}>
                Contains a lowercase letter (a-z)
              </span>
            </div>
            <div className="flex items-center gap-2 text-sm">
              {criteria.hasNumber ? (
                <CheckCircle2 className="w-4 h-4 text-green-600" />
              ) : (
                <XCircle className="w-4 h-4 text-gray-400" />
              )}
              <span className={criteria.hasNumber ? 'text-green-700' : 'text-moringa-muted'}>
                Contains a number (0-9)
              </span>
            </div>
          </div>

          <button
            type="submit"
            disabled={isLoading || !isPasswordValid() || password !== confirmPassword}
            className={`${authPrimaryBtn}`}
          >
            {isLoading ? (
              <div className="flex items-center justify-center gap-2">
                <div className="w-5 h-5 border-2 border-fufu border-t-transparent rounded-full animate-spin"></div>
                <span>Updating password...</span>
              </div>
            ) : (
              'Reset Password'
            )}
          </button>
        </form>
      )}

      {/* Step 4: Success Screen */}
      {step === 4 && (
        <div className="flex flex-col items-center text-center">
          <div className="mb-6 flex h-20 w-20 items-center justify-center rounded-full bg-yellow text-moringa">
            <KeyRound className="w-10 h-10" />
          </div>

          <h1 className="font-display text-3xl uppercase leading-none text-moringa mb-3">
            Password Reset!
          </h1>
          <p className="text-sm text-moringa-muted mb-8">
            Your password has been successfully updated. You can now log in using your new
            credentials.
          </p>

          <Link to="/login" className={`${authPrimaryBtn}`}>
            Back to Sign In
          </Link>
        </div>
      )}
    </AuthShell>
  );
};

export default ForgotPassword;
