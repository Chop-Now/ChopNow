/**
 * Newsletter sign-ups, kept in Brevo (the provider the app already sends mail
 * through). Brevo owns the list, the double opt-in "confirm your
 * subscription" email, the unsubscribe link in every newsletter and the
 * campaign sending; ChopNow stores no subscriber data of its own.
 *
 * Needs, besides BREVO_API_KEY:
 *  - BREVO_NEWSLETTER_LIST_ID          the Brevo list to add confirmed contacts to
 *  - BREVO_NEWSLETTER_DOI_TEMPLATE_ID  the Brevo double opt-in template to send
 */
const axios = require('axios');

const APP_URL = () => process.env.FRONTEND_URL || 'https://www.chopnow.app';

const config = () => ({
  apiKey: process.env.BREVO_API_KEY,
  listId: Number(process.env.BREVO_NEWSLETTER_LIST_ID),
  templateId: Number(process.env.BREVO_NEWSLETTER_DOI_TEMPLATE_ID),
});

const isConfigured = () => {
  const { apiKey, listId, templateId } = config();
  return (
    Boolean(apiKey) &&
    Number.isInteger(listId) &&
    listId > 0 &&
    Number.isInteger(templateId) &&
    templateId > 0
  );
};

/**
 * Ask Brevo to send the confirmation email. The address only joins the list
 * once its owner clicks the link in that email (proof of consent).
 * Resolves when Brevo accepted the request; throws on any other answer.
 */
const requestSubscription = async (email) => {
  const { apiKey, listId, templateId } = config();
  try {
    await axios.post(
      'https://api.brevo.com/v3/contacts/doubleOptinConfirmation',
      {
        email,
        includeListIds: [listId],
        templateId,
        // Where the confirm link lands. A hash, not a query string: HomeRoute
        // keeps signed-in visitors on the page for "/#..." links.
        redirectionUrl: `${APP_URL()}/#subscribed`,
      },
      { headers: { 'api-key': apiKey, 'content-type': 'application/json' }, timeout: 10000 }
    );
  } catch (error) {
    // Already a contact: Brevo says so with a 400 "duplicate_parameter". For
    // the person signing up that is a success, and treating it as one means
    // the response never reveals who is already on the list.
    if (error?.response?.status === 400 && error.response.data?.code === 'duplicate_parameter') {
      return;
    }
    throw error;
  }
};

module.exports = { isConfigured, requestSubscription };
