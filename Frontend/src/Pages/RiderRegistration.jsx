import React, { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Bike,
  Car,
  Footprints,
  Loader2,
  CheckCircle2,
  ShieldCheck,
  Upload,
  FileText,
  Clock,
  RefreshCw,
  X,
  CircleAlert,
  Wallet,
  Leaf,
  CalendarClock,
} from 'lucide-react';
import PhoneField from '../Components/ui/PhoneField';
import { useAppContext } from '../context/AppContext';
import userService from '../services/userService';
import toast from 'react-hot-toast';
import { compressImage } from '../utils/compressImage';
import UploadProgress from '../Components/ui/UploadProgress';
import { OnboardingShell, Section, Note } from '../Components/onboarding/OnboardingShell';
import {
  fieldLabel,
  fieldInput,
  primaryBtn,
  secondaryBtn,
  RIDER_STEPS,
} from '../Components/onboarding/styles';

const VEHICLES = [
  { key: 'bicycle', label: 'Bicycle', icon: Bike, description: 'Best for short urban trips' },
  {
    key: 'motorcycle',
    label: 'Motorcycle',
    icon: Bike,
    description: 'Fastest for standard delivery',
  },
  { key: 'car', label: 'Car', icon: Car, description: 'Ideal for bulk orders/weather' },
  { key: 'walking', label: 'Walking', icon: Footprints, description: 'Eco-friendly hyper-local' },
];

const RiderRegistration = () => {
  const navigate = useNavigate();
  const { user, refreshUser, switchRole } = useAppContext();

  const [phone, setPhone] = useState('');
  const [selectedVehicle, setSelectedVehicle] = useState('bicycle');
  const [nationalId, setNationalId] = useState('');
  const [licensePlate, setLicensePlate] = useState('');
  const [vehiclePhoto, setVehiclePhoto] = useState(null);
  const [nationalIdPhoto, setNationalIdPhoto] = useState(null);
  const [agreedToTerms, setAgreedToTerms] = useState(false);

  const [isSubmitting, setIsSubmitting] = useState(false);
  const [uploadPercent, setUploadPercent] = useState(null);
  const [errors, setErrors] = useState({});

  useEffect(() => {
    if (!user) {
      toast.error('Please login to register as a rider.');
      navigate('/login');
      return;
    }
    if (user.phone) {
      setPhone(user.phone);
    }
    if (user.riderDetails) {
      setPhone(user.riderDetails.phone || user.phone || '');
      setSelectedVehicle(user.riderDetails.vehicleType || 'bicycle');
      setNationalId(user.riderDetails.nationalId || '');
      setLicensePlate(user.riderDetails.licensePlate || '');
    }
  }, [user, navigate]);

  // Handle Switch to Rider Mode directly if already approved
  const handleSwitchToRider = async () => {
    try {
      await switchRole('rider');
      navigate('/rider-dashboard');
    } catch (err) {
      toast.error(err.message || 'Failed to switch to Rider Mode.');
    }
  };

  const handleFileChange = async (e, setFile, fieldName) => {
    const picked = e.target.files[0];
    if (!picked) return;
    const file = await compressImage(picked);

    // Check size limit (max 5MB)
    if (file.size > 5 * 1024 * 1024) {
      toast.error('File size must be less than 5MB');
      return;
    }

    setFile(file);
    setErrors((prev) => ({ ...prev, [fieldName]: null }));
  };

  const handleSubmit = async (e) => {
    e.preventDefault();

    // Validations
    const newErrors = {};
    if (!phone || phone.length < 10) newErrors.phone = 'Valid phone number is required';
    if (!nationalId.trim()) newErrors.nationalId = 'National ID is required for verification';
    if (['motorcycle', 'car'].includes(selectedVehicle) && !licensePlate.trim()) {
      newErrors.licensePlate = 'License plate is required for motor vehicles';
    }
    if (!vehiclePhoto) newErrors.vehiclePhoto = 'Vehicle photo or proof is required';
    if (!nationalIdPhoto) newErrors.nationalIdPhoto = 'National ID or Passport photo is required';
    if (!agreedToTerms) newErrors.terms = 'You must agree to the terms';

    setErrors(newErrors);
    if (Object.keys(newErrors).length > 0) {
      const firstError = Object.values(newErrors)[0];
      toast.error(firstError);
      return;
    }

    setIsSubmitting(true);
    try {
      const formData = new FormData();
      formData.append('phone', phone);
      formData.append('vehicleType', selectedVehicle);
      formData.append('nationalId', nationalId);
      if (['motorcycle', 'car'].includes(selectedVehicle)) {
        formData.append('licensePlate', licensePlate);
      }
      formData.append('vehiclePhoto', vehiclePhoto);
      formData.append('nationalIdPhoto', nationalIdPhoto);

      await userService.applyRider(formData, setUploadPercent);
      await refreshUser();
      toast.success('Rider application submitted successfully! 🚴');
    } catch (err) {
      console.error(err);
      toast.error(err.message || 'Failed to submit application. Try again.');
    } finally {
      setIsSubmitting(false);
      setUploadPercent(null);
    }
  };

  const renderFilePreview = (file, setFile, label) => {
    if (!file) return null;
    const isImage = file.type.startsWith('image/');
    return (
      <div className="mt-2 flex items-center justify-between gap-3 rounded-lg border border-surface-border px-3 py-2">
        <span className="flex min-w-0 items-center gap-2.5">
          {isImage ? (
            <img
              loading="lazy"
              decoding="async"
              src={URL.createObjectURL(file)}
              alt={label}
              className="h-9 w-9 shrink-0 rounded object-cover"
            />
          ) : (
            <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded bg-mint text-moringa">
              <FileText className="h-4 w-4" aria-hidden="true" />
            </span>
          )}
          <span className="min-w-0">
            <span className="block truncate text-xs font-semibold text-char">{file.name}</span>
            <span className="block text-[11px] text-moringa-muted">
              {(file.size / (1024 * 1024)).toFixed(2)} MB
            </span>
          </span>
        </span>
        <button
          type="button"
          onClick={() => setFile(null)}
          aria-label={`Remove ${label}`}
          className="cursor-pointer rounded-full p-1.5 text-moringa-muted transition hover:bg-red-50 hover:text-red-700"
        >
          <X className="h-4 w-4" />
        </button>
      </div>
    );
  };

  const uploadBox = (id, label, help, file, setFile, field) => (
    <div>
      <p className={fieldLabel} id={`${id}-label`}>
        {label}
      </p>
      {file ? (
        renderFilePreview(file, setFile, label)
      ) : (
        <label
          htmlFor={id}
          className={`flex cursor-pointer flex-col items-center gap-1.5 rounded-lg border-2 border-dashed px-3 py-5 text-center transition-colors hover:border-moringa hover:bg-mint/30 ${errors[field] ? 'border-red-300' : 'border-moringa/25'}`}
        >
          <span className="flex h-9 w-9 items-center justify-center rounded-full bg-mint text-moringa">
            <Upload className="h-4 w-4" aria-hidden="true" />
          </span>
          <span className="text-xs font-semibold text-moringa">Choose a file or take a photo</span>
          <span className="text-[11px] text-moringa-muted">{help}</span>
          <input
            id={id}
            aria-labelledby={`${id}-label`}
            type="file"
            accept=".png,.jpg,.jpeg,.webp,.pdf,.doc,.docx,.txt"
            onChange={(e) => handleFileChange(e, setFile, field)}
            className="sr-only"
          />
        </label>
      )}
      {errors[field] && <p className="mt-1 text-xs font-medium text-red-700">{errors[field]}</p>}
    </div>
  );

  const showPlateField = ['motorcycle', 'car'].includes(selectedVehicle);

  if (user?.riderStatus === 'approved') {
    return (
      <OnboardingShell steps={RIDER_STEPS} current={3}>
        <Section className="mt-8">
          <div className="flex flex-col items-center text-center">
            <span className="flex h-14 w-14 items-center justify-center rounded-full bg-mint text-moringa">
              <CheckCircle2 className="h-7 w-7" aria-hidden="true" />
            </span>
            <h1 className="mt-4 text-2xl font-semibold text-moringa">You're approved!</h1>
            <p className="mt-2 max-w-sm text-[13px] leading-relaxed text-moringa-muted">
              Welcome to the ChopNow rider team. Open your rider dashboard to see your earnings and
              get the app to start delivering.
            </p>
            <button
              type="button"
              onClick={handleSwitchToRider}
              className={`${primaryBtn} mt-5 max-w-sm`}
            >
              Go to my rider dashboard
            </button>
          </div>
        </Section>
      </OnboardingShell>
    );
  }

  if (user?.riderStatus === 'pending') {
    return (
      <OnboardingShell steps={RIDER_STEPS} current={2}>
        <div className="mt-8 space-y-4">
          <Section>
            <div className="flex flex-col items-center text-center">
              <span className="flex h-14 w-14 items-center justify-center rounded-full bg-yellow/25 text-moringa">
                <Clock className="h-7 w-7" aria-hidden="true" />
              </span>
              <p className="mt-4 font-mono text-[11px] font-medium uppercase tracking-[0.2em] text-pepper-text">
                Step 3 of 4
              </p>
              <h1 className="mt-1 text-2xl font-semibold text-moringa">
                Thanks! We're checking your details
              </h1>
              <p className="mt-2 max-w-md text-[13px] leading-relaxed text-moringa-muted">
                Approval usually takes 12 to 24 hours. You don't need to keep this page open.
              </p>
              <div className="mt-5 flex w-full max-w-sm flex-col gap-2">
                <button
                  type="button"
                  onClick={async () => {
                    const toastId = toast.loading('Checking your status...');
                    try {
                      await refreshUser();
                      toast.success('Status updated', { id: toastId });
                    } catch {
                      toast.error('Could not check your status.', { id: toastId });
                    }
                  }}
                  className={primaryBtn}
                >
                  <RefreshCw className="h-4 w-4" aria-hidden="true" />
                  Check my status
                </button>
                <button
                  type="button"
                  onClick={() => navigate('/')}
                  className={`${secondaryBtn} h-11`}
                >
                  Back to the ChopNow home page
                </button>
              </div>
            </div>
          </Section>
          <Section title="What happens next">
            <ol className="space-y-3 text-xs leading-relaxed text-moringa-muted">
              <li>
                <span className="font-semibold text-char">
                  1. We check your ID and vehicle photo.
                </span>
              </li>
              <li>
                <span className="font-semibold text-char">2. You're approved,</span> usually within
                24 hours.
              </li>
              <li>
                <span className="font-semibold text-char">3. You start delivering</span> from the
                ChopNow app and earn on every trip.
              </li>
            </ol>
          </Section>
        </div>
      </OnboardingShell>
    );
  }

  const detailsDone =
    phone.replace(/\D/g, '').length >= 10 &&
    nationalId.trim() &&
    (!showPlateField || licensePlate.trim());
  const photosDone = Boolean(nationalIdPhoto && vehiclePhoto);
  const doneCount = [true, Boolean(detailsDone), photosDone, agreedToTerms].filter(Boolean).length;

  return (
    <OnboardingShell
      steps={RIDER_STEPS}
      current={1}
      eyebrow="Step 2 of 4"
      title="Become a ChopNow rider"
      intro="Deliver rescued food from local shops to customers and get paid for every trip. Fill in the four parts below; it takes about 5 minutes."
    >
      <div className="space-y-4">
        <div className="grid gap-2 sm:grid-cols-3">
          {[
            [Wallet, 'Paid per delivery', 'Cash out to Mobile Money'],
            [CalendarClock, 'Your own hours', 'Deliver when it suits you'],
            [Leaf, 'Less food wasted', 'Good food reaches people'],
          ].map(([Icon, t, d]) => (
            <div
              key={t}
              className="flex items-center gap-3 rounded-xl border border-surface-border bg-surface px-3 py-2.5"
            >
              <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-yellow/25 text-moringa">
                <Icon className="h-4 w-4" aria-hidden="true" />
              </span>
              <span>
                <span className="block text-xs font-semibold text-char">{t}</span>
                <span className="block text-[11px] text-moringa-muted">{d}</span>
              </span>
            </div>
          ))}
        </div>

        {user?.riderStatus === 'rejected' && (
          <Note tone="warn" icon={CircleAlert} title="Your last application was not approved">
            <p>Reason: {user.riderDetails?.rejectedReason || 'No reason given.'}</p>
            <p className="mt-1 opacity-80">
              Correct the details or upload clearer photos below, then send it again.
            </p>
          </Note>
        )}

        <form onSubmit={handleSubmit} className="space-y-4" noValidate>
          {/* 1. Vehicle */}
          <Section
            number={1}
            done
            title="How will you deliver?"
            hint="Pick one. You can change it later."
          >
            <div
              className="grid grid-cols-2 gap-2"
              role="radiogroup"
              aria-label="How you will deliver"
            >
              {VEHICLES.map((vehicle) => {
                const isSelected = selectedVehicle === vehicle.key;
                const Icon = vehicle.icon;
                return (
                  <button
                    key={vehicle.key}
                    type="button"
                    role="radio"
                    aria-checked={isSelected}
                    onClick={() => setSelectedVehicle(vehicle.key)}
                    className={`flex cursor-pointer items-start gap-2.5 rounded-lg border p-3 text-left transition ${
                      isSelected
                        ? 'border-moringa bg-mint/50 ring-2 ring-moringa/15'
                        : 'border-surface-border bg-white hover:border-moringa/40'
                    }`}
                  >
                    <span
                      className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-lg ${isSelected ? 'bg-moringa text-fufu' : 'bg-scaffold text-moringa'}`}
                    >
                      <Icon className="h-4 w-4" aria-hidden="true" />
                    </span>
                    <span className="min-w-0">
                      <span className="block text-[13px] font-semibold text-char">
                        {vehicle.label}
                      </span>
                      <span className="block text-[11px] leading-snug text-moringa-muted">
                        {vehicle.description}
                      </span>
                    </span>
                  </button>
                );
              })}
            </div>
          </Section>

          {/* 2. Details */}
          <Section
            number={2}
            done={Boolean(detailsDone)}
            title="Your details"
            hint="We use your phone number to reach you about deliveries."
          >
            <div className="space-y-4">
              <div>
                <label className={fieldLabel} htmlFor="rider-phone">
                  Mobile phone number
                </label>
                <PhoneField
                  inputProps={{ id: 'rider-phone' }}
                  country={'rw'}
                  disableCountryGuess={true}
                  value={phone}
                  onChange={(val) => {
                    setPhone(val);
                    if (val.length >= 10) setErrors((prev) => ({ ...prev, phone: null }));
                  }}
                  placeholder="0788 123 456"
                  containerClass="w-full"
                  inputClass={`!w-full !h-11 !rounded-lg !text-[13px] !bg-white ${errors.phone ? '!border-red-400' : '!border-surface-border'}`}
                  buttonClass={`!bg-white !rounded-l-lg ${errors.phone ? '!border-red-400' : '!border-surface-border'}`}
                />
                {errors.phone && (
                  <p className="mt-1 text-xs font-medium text-red-700">{errors.phone}</p>
                )}
              </div>

              <div className="grid gap-4 sm:grid-cols-2">
                <div>
                  <label className={fieldLabel} htmlFor="rider-id">
                    National ID or passport number
                  </label>
                  <input
                    id="rider-id"
                    type="text"
                    placeholder="e.g. 1 1990 8 0012345 0 12"
                    value={nationalId}
                    onChange={(e) => {
                      setNationalId(e.target.value);
                      setErrors((prev) => ({ ...prev, nationalId: null }));
                    }}
                    className={`${fieldInput} ${errors.nationalId ? '!border-red-400' : ''}`}
                  />
                  {errors.nationalId && (
                    <p className="mt-1 text-xs font-medium text-red-700">{errors.nationalId}</p>
                  )}
                </div>
                {showPlateField && (
                  <div>
                    <label className={fieldLabel} htmlFor="rider-plate">
                      Number plate
                    </label>
                    <input
                      id="rider-plate"
                      type="text"
                      placeholder="e.g. RA 123 A"
                      value={licensePlate}
                      onChange={(e) => {
                        setLicensePlate(e.target.value);
                        setErrors((prev) => ({ ...prev, licensePlate: null }));
                      }}
                      className={`${fieldInput} ${errors.licensePlate ? '!border-red-400' : ''}`}
                    />
                    {errors.licensePlate && (
                      <p className="mt-1 text-xs font-medium text-red-700">{errors.licensePlate}</p>
                    )}
                  </div>
                )}
              </div>
            </div>
          </Section>

          {/* 3. Photos */}
          <Section
            number={3}
            done={photosDone}
            title="Two photos"
            hint="Clear phone photos are fine. Only the ChopNow team sees them."
          >
            <div className="grid gap-4 sm:grid-cols-2">
              {uploadBox(
                'rider-id-photo',
                'Your national ID or passport',
                'Photo or PDF, up to 5 MB',
                nationalIdPhoto,
                setNationalIdPhoto,
                'nationalIdPhoto'
              )}
              {uploadBox(
                'rider-vehicle-photo',
                selectedVehicle === 'walking'
                  ? 'A photo of you'
                  : 'Your vehicle, or proof you own it',
                'Photo or PDF, up to 5 MB',
                vehiclePhoto,
                setVehiclePhoto,
                'vehiclePhoto'
              )}
            </div>
          </Section>

          {/* 4. Agree + send */}
          <Section number={4} done={agreedToTerms} title="Agree and send">
            <label
              htmlFor="terms"
              className={`flex cursor-pointer items-start gap-3 rounded-lg border px-3 py-3 ${errors.terms && !agreedToTerms ? 'border-red-300' : 'border-surface-border'}`}
            >
              <input
                id="terms"
                type="checkbox"
                checked={agreedToTerms}
                onChange={(e) => setAgreedToTerms(e.target.checked)}
                className="mt-0.5 h-4 w-4 shrink-0 accent-moringa"
              />
              <span className="text-xs leading-relaxed text-moringa-muted">
                <span className="font-semibold text-char">
                  I agree to the ChopNow{' '}
                  <a
                    href="/terms-of-service"
                    target="_blank"
                    rel="noreferrer"
                    className="underline"
                  >
                    Terms of Service
                  </a>
                  .
                </span>{' '}
                I'm allowed to work in Rwanda, have any licence my vehicle needs, and will handle
                food safely.
              </span>
            </label>

            <div className="mb-4 mt-5 flex items-center justify-between gap-3 text-xs">
              <span className="font-semibold text-moringa">
                {doneCount === 4 ? 'All set, ready to send' : `${doneCount} of 4 done`}
              </span>
              <span
                className="h-1.5 w-32 overflow-hidden rounded-full bg-moringa/10"
                aria-hidden="true"
              >
                <span
                  className="block h-full rounded-full bg-moringa transition-[width] duration-300"
                  style={{ width: `${(doneCount / 4) * 100}%` }}
                />
              </span>
            </div>
            <button type="submit" disabled={isSubmitting} className={primaryBtn}>
              {isSubmitting ? (
                <>
                  <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" />
                  Uploading and sending...
                </>
              ) : (
                'Send my application'
              )}
            </button>
            <UploadProgress percent={isSubmitting ? uploadPercent : null} />
            <p className="mt-3 flex items-center justify-center gap-1.5 text-center text-xs text-moringa-muted">
              <ShieldCheck className="h-3.5 w-3.5" aria-hidden="true" />
              We review every application and email you the result.
            </p>
          </Section>
        </form>
      </div>
    </OnboardingShell>
  );
};

export default RiderRegistration;
