import api from './api';

/**
 * Sends the /vendors sign-up form to the team.
 *
 * TEMPORARY FALLBACK. The form posts to /api/contact/vendor-interest. If the server answers 404
 * ("route not found": the backend running is older than that route), the same details are sent
 * through the Contact route instead, so a business that fills in the form is never lost. Every
 * other error (validation, rate limiting, mail trouble) is NOT a missing route, so it is thrown as
 * it is. Delete the fallback once the live backend serves /api/contact/vendor-interest.
 */
export const vendorInterestAsContact = (form) => {
  const line = (label, value) => `${label}: ${String(value || '').trim() || '-'}`;
  return {
    name: String(form.contactName || '').trim(),
    email: String(form.email || '').trim(),
    message: [
      '[Vendor sign-up from chopnow.app/vendors]',
      line('Business', form.businessName),
      line('Contact person', form.contactName),
      line('Phone', form.phone),
      line('Email', form.email),
      line('Location', form.location),
      line('Type of food', form.foodType),
    ].join('\n'),
  };
};

export const sendVendorInterest = async (form) => {
  try {
    await api.post('/api/contact/vendor-interest', form, { silent: true });
  } catch (error) {
    if (error?.response?.status !== 404) throw error;
    // A bot that filled the hidden field is dropped here exactly as the real route drops it.
    if (typeof form.website === 'string' && form.website.trim()) return;
    await api.post('/api/contact', vendorInterestAsContact(form), { silent: true });
  }
};
