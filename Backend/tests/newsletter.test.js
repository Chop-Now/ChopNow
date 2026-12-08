/**
 * Footer newsletter sign-up: a valid address makes Brevo send its double
 * opt-in email; nothing else does. Brevo is never really called (axios is
 * mocked).
 */
jest.mock('axios');
const axios = require('axios');
const request = require('supertest');
const app = require('./app');

const send = (body) => request(app).post('/api/v1/newsletter').send(body);
const CHECK_INBOX = /check your inbox/i;

const ENV = {
  BREVO_API_KEY: 'test-brevo-key',
  BREVO_NEWSLETTER_LIST_ID: '7',
  BREVO_NEWSLETTER_DOI_TEMPLATE_ID: '12',
  FRONTEND_URL: 'https://www.chopnow.app',
};
const saved = {};

beforeEach(() => {
  for (const [k, v] of Object.entries(ENV)) {
    saved[k] = process.env[k];
    process.env[k] = v;
  }
  axios.post.mockReset();
  axios.post.mockResolvedValue({ status: 201, data: {} });
});

afterEach(() => {
  for (const k of Object.keys(ENV)) {
    if (saved[k] === undefined) delete process.env[k];
    else process.env[k] = saved[k];
  }
});

describe('POST /api/v1/newsletter', () => {
  it('asks Brevo to send the confirmation email for the list', async () => {
    const res = await send({ email: '  Aline@Example.org ' });

    expect(res.status).toBe(202);
    expect(res.body.message).toMatch(CHECK_INBOX);
    expect(axios.post).toHaveBeenCalledTimes(1);
    const [url, body, options] = axios.post.mock.calls[0];
    expect(url).toBe('https://api.brevo.com/v3/contacts/doubleOptinConfirmation');
    expect(body).toEqual({
      email: 'aline@example.org',
      includeListIds: [7],
      templateId: 12,
      redirectionUrl: 'https://www.chopnow.app/#subscribed',
    });
    expect(options.headers['api-key']).toBe('test-brevo-key');
  });

  it('answers the same for an address that is already a contact', async () => {
    axios.post.mockRejectedValue({
      response: { status: 400, data: { code: 'duplicate_parameter' } },
    });
    const res = await send({ email: 'aline@example.org' });
    expect(res.status).toBe(202);
    expect(res.body.message).toMatch(CHECK_INBOX);
  });

  it.each([
    [{}],
    [{ email: '' }],
    [{ email: 'nope' }],
    [{ email: 'a@b' }],
    [{ email: ['a@b.co'] }],
    [{ email: { $gt: '' } }],
    [{ email: `${'a'.repeat(200)}@example.org` }],
  ])('refuses an invalid address %#', async (body) => {
    const res = await send(body);
    expect(res.status).toBe(400);
    expect(res.body.message).toMatch(/valid email/i);
    expect(axios.post).not.toHaveBeenCalled();
  });

  it('pretends to accept a bot that fills the hidden field, and calls nobody', async () => {
    const res = await send({ email: 'bot@example.org', website: 'http://spam.example' });
    expect(res.status).toBe(202);
    expect(axios.post).not.toHaveBeenCalled();
  });

  it.each(['BREVO_API_KEY', 'BREVO_NEWSLETTER_LIST_ID', 'BREVO_NEWSLETTER_DOI_TEMPLATE_ID'])(
    'is unavailable (503) when %s is not set',
    async (name) => {
      delete process.env[name];
      const res = await send({ email: 'aline@example.org' });
      expect(res.status).toBe(503);
      expect(axios.post).not.toHaveBeenCalled();
    }
  );

  it('reports a Brevo failure as unavailable, not as success', async () => {
    axios.post.mockRejectedValue({ response: { status: 401, data: { code: 'unauthorized' } } });
    const res = await send({ email: 'aline@example.org' });
    expect(res.status).toBe(503);
    expect(res.body.message).not.toMatch(CHECK_INBOX);
  });

  it('is also served at /api/newsletter, where the web app calls it', async () => {
    // tests/app.js mounts /api/v1 only; server.js mounts both. Guard the
    // mount list itself so the web path cannot silently go missing.
    const fs = require('fs');
    const path = require('path');
    const server = fs.readFileSync(path.join(__dirname, '..', 'server.js'), 'utf8');
    expect(server).toMatch(/\['newsletter', newsletterLimiter, newsletterRoutes\]/);
    expect(server).toMatch(/for \(const base of \['\/api\/v1', '\/api'\]\)/);
  });
});
