/**
 * The refresh token is returned in the JSON body only for the mobile app. Browsers get it as
 * an httpOnly cookie, so a script on the page can never read it.
 */
const request = require('supertest');
const app = require('./app');
const { createConsumer } = require('./fixtures');

describe('refresh token in the response body', () => {
  it('is left out for a browser (it has the httpOnly cookie) and kept for the app', async () => {
    const email = `body-token-${Date.now()}@example.com`;
    await createConsumer({ email });
    const browser = await request(app)
      .post('/api/v1/users/login')
      .set('Origin', 'http://localhost:5173')
      .send({ email, password: 'Password1' });
    expect(browser.status).toBe(200);
    expect(browser.body.token).toBeTruthy();
    expect(browser.body.refreshToken).toBeUndefined();
    expect(String(browser.headers['set-cookie'])).toMatch(/refreshToken=/);

    const app_ = await request(app)
      .post('/api/v1/users/login')
      .send({ email, password: 'Password1' });
    expect(app_.body.refreshToken).toBeTruthy();
  });
});
