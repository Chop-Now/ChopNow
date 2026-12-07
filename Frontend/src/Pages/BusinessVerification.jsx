import {
  MapPin,
  LocateFixed,
  CloudUpload,
  X,
  ShieldCheck,
  Loader2,
  Tractor,
  Store,
  Croissant,
  UtensilsCrossed,
  FileText,
  Search,
  CircleAlert,
} from 'lucide-react';
import React, { useState, useEffect, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import PhoneField from '../Components/ui/PhoneField';
import LocationPicker from '../Components/maps/LocationPicker';
import { useGeolocation } from '../Components/maps/useGeolocation';
import { reverseGeocode, searchAddress } from '../services/geocoding';
import { businessService } from '../services';
import { useAppContext } from '../context/AppContext';
import toast from 'react-hot-toast';
import { compressImages } from '../utils/compressImage';
import UploadProgress from '../Components/ui/UploadProgress';
import { OnboardingShell, Section, Note } from '../Components/onboarding/OnboardingShell';
import {
  fieldLabel,
  fieldInput,
  primaryBtn,
  secondaryBtn,
  BUSINESS_STEPS,
} from '../Components/onboarding/styles';

const PHONE_OK = /^(250)?7[2389]\d{7}$/;

// Document requirements by business category
const CATEGORY_REQUIREMENTS = {
  farmer: {
    label: 'Farmer',
    icon: Tractor,
    requiredDocs: 'Farm registration or land ownership document',
    examples: ['Farm registration certificate', 'Land ownership document', 'Agricultural permit'],
  },
  supermarket: {
    label: 'Supermarket',
    icon: Store,
    requiredDocs: 'Business license and tax registration',
    examples: ['Business license', 'Tax registration certificate', 'Trading license'],
  },
  bakery: {
    label: 'Bakery',
    icon: Croissant,
    requiredDocs: 'Food handling permit and business license',
    examples: ['Food handling permit', 'Business license', 'Health department approval'],
  },
  restaurant: {
    label: 'Restaurant',
    icon: UtensilsCrossed,
    requiredDocs: 'Health certificate and food handling permit',
    examples: ['Health certificate', 'Food handler permit', 'Restaurant operating license'],
  },
};

const BusinessVerification = () => {
  const navigate = useNavigate();
  const { user } = useAppContext();
  const [phone, setPhone] = useState('');
  const [location, setLocation] = useState(null);
  const [address, setAddress] = useState('');
  const [manualAddress, setManualAddress] = useState('');
  const [isLoadingLocation, setIsLoadingLocation] = useState(false);
  const [isSearching, setIsSearching] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [uploadPercent, setUploadPercent] = useState(null);
  const [uploadedFiles, setUploadedFiles] = useState([]);
  const [errors, setErrors] = useState({
    phone: false,
    location: false,
    files: false,
  });
  const { getCurrentLocation } = useGeolocation();

  const [businessId, setBusinessId] = useState(null);
  const [businessType, setBusinessType] = useState(null);
  const [review, setReview] = useState(null);

  useEffect(() => {
    let isMounted = true;
    const fetchBusiness = async () => {
      // Check if user is authenticated
      if (!user) {
        toast.error('Please log in to access business verification.');
        navigate('/login');
        return;
      }

      try {
        // Always read the live record: the review outcome may have changed since login
        const response = await businessService.getMyBusinesses();
        if (!isMounted) return;
        const businesses = response?.businesses || response;

        if (businesses && businesses.length > 0) {
          setBusinessId(businesses[0]._id);
          setBusinessType(businesses[0].type);
          setReview(businesses[0].verification || null);
          // They already gave a number when signing up: start from it.
          const known = String(businesses[0].phone || businesses[0].contact?.phone || '').replace(
            /\D/g,
            ''
          );
          if (known) setPhone((current) => current || known);
        } else {
          // User has no business - show helpful message
          toast.error('Please create a business profile first before verification.');
          setTimeout(() => {
            if (isMounted) navigate('/dashboard');
          }, 2000);
        }
      } catch (err) {
        if (!isMounted) return;
        console.error('Failed to fetch business', err);

        // Logged in, but not as a business (the API says "not authorized to access this route")
        if (
          err?.code === 'WRONG_ACTIVE_ROLE' ||
          err?.message?.includes('is not authorized to access')
        ) {
          toast.error('Switch to Business Mode (or add a business) to verify a business.');
          navigate('/');
        } else if (
          // Check if it's an authentication error
          err?.message?.includes('401') ||
          err?.message?.includes('Not authenticated') ||
          err?.message?.includes('token')
        ) {
          toast.error('Session expired. Please log in again.');
          navigate('/login');
        } else {
          toast.error('Unable to load business information. Please try again.');
        }
      }
    };

    fetchBusiness();
    return () => {
      isMounted = false;
    };
  }, [user, navigate]);

  // Finds the shop's real position from the device. Used by the button, and once on its own when
  // the page opens so most vendors only have to confirm. `quiet` hides the error when it is the
  // automatic try (the vendor can still tap the button or use the map).
  const detectLocation = ({ quiet = false } = {}) => {
    setIsLoadingLocation(true);
    getCurrentLocation(
      async (coords) => {
        setLocation(coords);
        setErrors((prev) => ({ ...prev, location: false }));
        try {
          const result = await reverseGeocode(coords.lat, coords.lng);
          setAddress(result.display_name || 'Location detected');
        } catch {
          setAddress(`${coords.lat.toFixed(5)}, ${coords.lng.toFixed(5)}`);
        }
        if (!quiet) toast.success('Location detected - drag the pin if it is not exactly right');
        setIsLoadingLocation(false);
      },
      (error) => {
        if (!quiet) toast.error(error);
        setIsLoadingLocation(false);
      }
    );
  };

  const triedAutoLocation = useRef(false);
  useEffect(() => {
    if (!businessId || location || triedAutoLocation.current) return;
    triedAutoLocation.current = true;
    detectLocation({ quiet: true });
    // runs once when the shop has loaded
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [businessId]);

  const handleSubmit = async (e) => {
    e.preventDefault();

    // Validate all fields
    const newErrors = {
      phone: !PHONE_OK.test(String(phone || '').replace(/\D/g, '')),
      location: !location || !address,
      files: uploadedFiles.length === 0,
    };

    setErrors(newErrors);

    // Check if there are any errors
    if (Object.values(newErrors).some((error) => error)) {
      if (newErrors.phone)
        toast.error(
          'Please enter a Rwandan mobile number (for example 0788 123 456) so customers and riders can call you'
        );
      if (newErrors.location) toast.error('Please select your business location');
      if (newErrors.files) toast.error('Please upload at least one certificate document');
      return;
    }

    if (!businessId) {
      toast.error('Business profile not found. Please ensure you have created a business.');
      return;
    }

    // Handle form submission
    setIsSubmitting(true);
    try {
      const formData = new FormData();
      formData.append('phone', phone);
      formData.append('address', address);
      formData.append('location', JSON.stringify(location));

      uploadedFiles.forEach((file) => {
        formData.append('documents', file);
      });

      await businessService.submitVerification(businessId, formData, setUploadPercent);

      toast.success('Verification submitted! Our team will review your submission.');
      navigate('/pending-review');
    } catch (error) {
      console.error(error);
      toast.error(error.message || 'Failed to submit verification');
    } finally {
      setIsSubmitting(false);
      setUploadPercent(null);
    }
  };

  const handleFileUpload = async (e) => {
    const picked = Array.from(e.target.files);
    // Let the same file be picked again after removing it.
    e.target.value = '';
    if (picked.length > 0) {
      const files = await compressImages(picked);
      setUploadedFiles((prev) => [...prev, ...files]);
      setErrors((prev) => ({ ...prev, files: false }));
    }
  };

  const removeFile = (indexToRemove) => {
    setUploadedFiles((prev) => prev.filter((_, index) => index !== indexToRemove));
  };

  // One address search, used by the Search button and the Enter key.
  const findAddress = async () => {
    if (!manualAddress.trim()) return;
    setIsSearching(true);
    try {
      const results = await searchAddress(manualAddress);
      if (results && results.length > 0) {
        const result = results[0];
        setLocation({ lat: parseFloat(result.lat), lng: parseFloat(result.lon) });
        setAddress(result.display_name);
        setErrors((prev) => ({ ...prev, location: false }));
        toast.success('Address found. Check the pin on the map.');
      } else {
        toast.error('Address not found. Try a nearby landmark or street.');
      }
    } catch {
      toast.error('Could not search address');
    } finally {
      setIsSearching(false);
    }
  };

  const req = businessType && CATEGORY_REQUIREMENTS[businessType];
  const TypeIcon = req?.icon;
  const phoneDone = PHONE_OK.test(String(phone || '').replace(/\D/g, ''));
  const locationDone = Boolean(location && address);
  const filesDone = uploadedFiles.length > 0;
  const doneCount = [phoneDone, locationDone, filesDone].filter(Boolean).length;

  return (
    <OnboardingShell
      steps={BUSINESS_STEPS}
      current={1}
      eyebrow="Step 2 of 4"
      title="Tell us about your shop"
      intro="Three quick things so we can check your business and put it on ChopNow. It takes about 5 minutes."
    >
      <div className="space-y-4">
        {/* Outcome of the last admin review, so the vendor knows what to fix */}
        {(review?.status === 'info_requested' || review?.status === 'rejected') && (
          <div data-testid="review-feedback">
            <Note
              tone="warn"
              icon={CircleAlert}
              title={
                review.status === 'rejected'
                  ? 'Your application was not approved'
                  : 'We need a little more information'
              }
            >
              <p>
                {(review.status === 'rejected'
                  ? review.rejectionReason
                  : review.infoRequestMessage) || 'Please review your details and documents.'}
              </p>
              <p className="mt-1 opacity-80">
                Fix the details below and submit again; our team will review it right away.
              </p>
            </Note>
          </div>
        )}

        <Note tone="info" icon={ShieldCheck} title="Why we ask">
          We check every business so customers can trust the food they buy. Your documents are only
          seen by the ChopNow team.
        </Note>

        <form onSubmit={handleSubmit} className="space-y-4" noValidate>
          {/* 1. Phone */}
          <Section
            number={1}
            done={phoneDone}
            title="Your shop's phone number"
            hint="Customers and riders call this number about orders. Use a Rwandan mobile number."
            error={errors.phone ? 'Enter a Rwandan mobile number, for example 0788 123 456.' : null}
          >
            <label className={fieldLabel} htmlFor="business-phone">
              Phone number
            </label>
            <PhoneField
              inputProps={{ id: 'business-phone' }}
              country={'rw'}
              disableCountryGuess={true}
              value={phone}
              onChange={(value) => {
                setPhone(value);
                if (value && value.length >= 10) {
                  setErrors((prev) => ({ ...prev, phone: false }));
                }
              }}
              enableSearch={true}
              searchPlaceholder="Search country"
              placeholder="0788 123 456"
              containerClass="w-full"
              inputClass={`!w-full !h-11 !rounded-lg !text-[13px] !bg-white ${errors.phone ? '!border-red-400' : '!border-surface-border'}`}
              buttonClass={`!rounded-l-lg !bg-white !h-11 ${errors.phone ? '!border-red-400' : '!border-surface-border'}`}
              dropdownClass="!text-sm !bg-white !border !border-gray-300 !rounded-lg !shadow-lg"
              searchClass="!text-sm !p-2 !border-gray-300 !m-2 !rounded-md"
            />
          </Section>

          {/* 2. Location */}
          <Section
            number={2}
            done={locationDone}
            title="Where is your shop?"
            hint="Customers come here to pick up, and riders collect deliveries here. Drag the pin if it is not exactly right."
            error={
              errors.location
                ? 'Choose your shop location: use your location, search, or tap the map.'
                : null
            }
          >
            <div className="flex flex-col gap-2 sm:flex-row">
              <button
                type="button"
                onClick={() => detectLocation()}
                disabled={isLoadingLocation}
                className={`${secondaryBtn} h-11 shrink-0 disabled:opacity-60`}
              >
                {isLoadingLocation ? (
                  <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" />
                ) : (
                  <LocateFixed className="h-4 w-4" aria-hidden="true" />
                )}
                {isLoadingLocation ? 'Finding you...' : 'Use my location'}
              </button>
              <div className="relative flex-1">
                <MapPin
                  className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-moringa-muted"
                  aria-hidden="true"
                />
                <input
                  type="text"
                  aria-label="Search for your shop's address"
                  placeholder="Or search an address or landmark"
                  value={manualAddress}
                  onChange={(e) => setManualAddress(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') {
                      e.preventDefault();
                      findAddress();
                    }
                  }}
                  className={`${fieldInput} pl-9 pr-24`}
                />
                <button
                  type="button"
                  onClick={findAddress}
                  disabled={!manualAddress.trim() || isSearching}
                  className="absolute right-1.5 top-1/2 flex h-8 -translate-y-1/2 cursor-pointer items-center gap-1 rounded-md bg-moringa px-3 text-xs font-semibold text-fufu disabled:opacity-40"
                >
                  {isSearching ? (
                    <Loader2 className="h-3.5 w-3.5 animate-spin" aria-hidden="true" />
                  ) : (
                    <Search className="h-3.5 w-3.5" aria-hidden="true" />
                  )}
                  Search
                </button>
              </div>
            </div>

            {address && (
              <p className="mt-3 flex items-start gap-2 rounded-lg bg-mint/50 px-3 py-2 text-xs text-moringa">
                <MapPin className="mt-0.5 h-3.5 w-3.5 shrink-0" aria-hidden="true" />
                <span>
                  <span className="font-semibold">Pin is at: </span>
                  {address}
                </span>
              </p>
            )}

            <div className="mt-3 overflow-hidden rounded-lg border border-surface-border">
              <LocationPicker
                selectedLocation={location}
                onLocationSelect={async (latlng) => {
                  setLocation({ lat: latlng.lat, lng: latlng.lng });
                  setErrors((prev) => ({ ...prev, location: false }));
                  try {
                    const result = await reverseGeocode(latlng.lat, latlng.lng);
                    setAddress(result.display_name || 'Location selected');
                  } catch {
                    setAddress(`${latlng.lat.toFixed(4)}, ${latlng.lng.toFixed(4)}`);
                  }
                }}
              />
            </div>
          </Section>

          {/* 3. Documents */}
          <Section
            number={3}
            done={filesDone}
            title="Upload a business document"
            hint={
              req
                ? `As a ${req.label.toLowerCase()}, upload your ${req.requiredDocs.toLowerCase()}. A clear phone photo is fine.`
                : 'Upload a valid business document or certificate. A clear phone photo is fine.'
            }
            error={errors.files ? 'Upload at least one document.' : null}
          >
            {req && (
              <div className="mb-3 flex gap-3 rounded-lg border border-surface-border bg-scaffold px-3 py-2.5 text-xs">
                {TypeIcon && (
                  <TypeIcon className="mt-0.5 h-4 w-4 shrink-0 text-moringa" aria-hidden="true" />
                )}
                <div>
                  <p className="font-semibold text-moringa">Any one of these works:</p>
                  <ul className="mt-1 list-inside list-disc space-y-0.5 text-moringa-muted">
                    {req.examples.map((doc) => (
                      <li key={doc}>{doc}</li>
                    ))}
                  </ul>
                </div>
              </div>
            )}

            <label
              htmlFor="fileInput"
              className={`flex cursor-pointer flex-col items-center gap-2 rounded-lg border-2 border-dashed px-4 py-7 text-center transition-colors hover:border-moringa hover:bg-mint/30 ${errors.files ? 'border-red-300' : 'border-moringa/25'}`}
            >
              <span className="flex h-10 w-10 items-center justify-center rounded-full bg-mint text-moringa">
                <CloudUpload className="h-5 w-5" aria-hidden="true" />
              </span>
              <span className="text-[13px] font-semibold text-moringa">
                {filesDone ? 'Add another document' : 'Choose a file or take a photo'}
              </span>
              <span className="text-xs text-moringa-muted">PDF, JPG or PNG, up to 10 MB</span>
              <input
                id="fileInput"
                type="file"
                className="sr-only"
                accept=".pdf,.jpg,.jpeg,.png"
                onChange={handleFileUpload}
              />
            </label>

            {filesDone && (
              <ul className="mt-3 space-y-2">
                {uploadedFiles.map((file, index) => (
                  <li
                    key={`${file.name}-${index}`}
                    className="flex items-center justify-between gap-3 rounded-lg border border-surface-border px-3 py-2"
                  >
                    <span className="flex min-w-0 items-center gap-2.5">
                      <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded bg-mint text-moringa">
                        <FileText className="h-4 w-4" aria-hidden="true" />
                      </span>
                      <span className="min-w-0">
                        <span className="block truncate text-xs font-semibold text-char">
                          {file.name}
                        </span>
                        <span className="block text-[11px] text-moringa-muted">
                          {(file.size / 1024 / 1024).toFixed(2)} MB
                        </span>
                      </span>
                    </span>
                    <button
                      type="button"
                      onClick={() => removeFile(index)}
                      aria-label={`Remove ${file.name}`}
                      className="cursor-pointer rounded-full p-1.5 text-moringa-muted transition hover:bg-red-50 hover:text-red-700"
                    >
                      <X className="h-4 w-4" />
                    </button>
                  </li>
                ))}
              </ul>
            )}
          </Section>

          {/* Submit */}
          <Section>
            <div className="mb-4 flex items-center justify-between gap-3 text-xs">
              <span className="font-semibold text-moringa">
                {doneCount === 3 ? 'All set, ready to send' : `${doneCount} of 3 done`}
              </span>
              <span
                className="h-1.5 w-32 overflow-hidden rounded-full bg-moringa/10"
                aria-hidden="true"
              >
                <span
                  className="block h-full rounded-full bg-moringa transition-[width] duration-300"
                  style={{ width: `${(doneCount / 3) * 100}%` }}
                />
              </span>
            </div>
            <button type="submit" disabled={isSubmitting} className={primaryBtn}>
              {isSubmitting ? (
                <>
                  <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" />
                  Sending...
                </>
              ) : (
                'Send for review'
              )}
            </button>
            <UploadProgress percent={isSubmitting ? uploadPercent : null} />
            <p className="mt-3 text-center text-xs text-moringa-muted">
              We usually review within 1 to 3 business days and email you the result.
            </p>
          </Section>
        </form>
      </div>
    </OnboardingShell>
  );
};

export default BusinessVerification;
