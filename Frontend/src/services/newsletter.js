import api from './api';

/**
 * Footer newsletter sign-up. The backend asks Brevo to send a "confirm your
 * subscription" email; the address only joins the list once confirmed.
 * Resolves with the message to show; throws with `.message` set for the UI.
 */
export const subscribeToNewsletter = async (email, website = '') => {
  try {
    const { data } = await api.post('/api/newsletter', { email, website }, { silent: true });
    return data?.message || 'Check your inbox and click the link to confirm your subscription.';
  } catch (error) {
    throw new Error(
      error?.response?.data?.message ||
        'We could not sign you up right now. Please try again later.',
      { cause: error }
    );
  }
};
