/**
 * The one-at-a-time guard for money-moving requests (DB-free).
 */
jest.mock('../config/redis', () => ({ isAvailable: () => false, getClient: () => null }));
const { EventEmitter } = require('events');
const { singleFlight } = require('../middleware/singleFlight');

const makeRes = () => {
  const res = new EventEmitter();
  res.statusCode = 200;
  res.status = (c) => {
    res.statusCode = c;
    return res;
  };
  res.body = undefined;
  res.json = (b) => {
    res.body = b;
    return res;
  };
  return res;
};
const run = async (guard, userId) => {
  const req = { user: { _id: userId }, ip: '1.1.1.1' };
  const res = makeRes();
  let passed = false;
  await guard(req, res, () => {
    passed = true;
  });
  return { res, passed };
};

describe('singleFlight', () => {
  it('lets the first request through and turns a simultaneous second one away with 409', async () => {
    const guard = singleFlight('t-first');
    const a = await run(guard, 'u1');
    const b = await run(guard, 'u1');
    expect(a.passed).toBe(true);
    expect(b.passed).toBe(false);
    expect(b.res.statusCode).toBe(409);
    expect(b.res.body.code).toBe('REQUEST_IN_PROGRESS');
  });

  it('frees the person again once the first request has finished', async () => {
    const guard = singleFlight('t-free');
    const a = await run(guard, 'u1');
    a.res.emit('finish');
    a.res.emit('close'); // both events fire in real life: releasing twice is harmless
    const b = await run(guard, 'u1');
    expect(b.passed).toBe(true);
  });

  it('frees the person if the connection drops before a response', async () => {
    const guard = singleFlight('t-drop');
    const a = await run(guard, 'u1');
    a.res.emit('close');
    expect((await run(guard, 'u1')).passed).toBe(true);
  });

  it('is per person: someone else is not blocked', async () => {
    const guard = singleFlight('t-person');
    await run(guard, 'u1');
    expect((await run(guard, 'u2')).passed).toBe(true);
  });

  it('is per action: a different action by the same person is not blocked', async () => {
    await run(singleFlight('t-act-a'), 'u1');
    expect((await run(singleFlight('t-act-b'), 'u1')).passed).toBe(true);
  });
});
