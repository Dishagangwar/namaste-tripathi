import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { requestOtp, verifyOtp } from '../src/auth/otp.js';
import { createSmsSender } from '../src/auth/sms.js';
import { loadConfig } from '../src/config.js';
import { openDatabase } from '../src/db.js';
import { startServer } from './helpers.js';

const PHONE = '+919876543210';

describe('phone sign-in', () => {
  let s;
  before(async () => { s = await startServer(); });
  after(() => s.close());

  it('rejects a malformed phone number the way the app expects (422 + message)', async () => {
    for (const phone of ['9876543210', '+12', 'abc', '']) {
      const res = await s.request('POST', '/auth/otp', { body: { phone } });
      assert.equal(res.status, 422, phone);
      assert.ok(res.body.message);
    }
  });

  it('refuses a wrong code with 401', async () => {
    await s.request('POST', '/auth/otp', { body: { phone: PHONE } });
    const res = await s.request('POST', '/auth/verify', { body: { phone: PHONE, token: '000000' } });
    assert.equal(res.status, 401);
    assert.equal(res.body.message, 'That code is not right');
  });

  it('refuses verification when no code was requested', async () => {
    const res = await s.request('POST', '/auth/verify', {
      body: { phone: '+919000000001', token: '123456' },
    });
    assert.equal(res.status, 401);
  });

  it('signs in with the right code and returns tokens', async () => {
    await s.request('POST', '/auth/otp', { body: { phone: PHONE } });
    const res = await s.request('POST', '/auth/verify', { body: { phone: PHONE, token: '123456' } });
    assert.equal(res.status, 200);
    assert.equal(res.body.user.phone, PHONE);
    assert.equal(res.body.token_type, 'Bearer');
    assert.ok(res.body.access_token && res.body.refresh_token);
    assert.equal(res.body.user.role, 'user');
  });

  it('a code works once', async () => {
    await s.request('POST', '/auth/otp', { body: { phone: PHONE } });
    assert.equal((await s.request('POST', '/auth/verify', { body: { phone: PHONE, token: '123456' } })).status, 200);
    assert.equal((await s.request('POST', '/auth/verify', { body: { phone: PHONE, token: '123456' } })).status, 401);
  });

  it('signing in again returns the same account', async () => {
    const a = await s.signIn('+919111111111');
    const b = await s.signIn('+919111111111');
    assert.equal(a.user.id, b.user.id);
  });

  it('protected routes need a valid token', async () => {
    assert.equal((await s.request('GET', '/profile')).status, 401);
    assert.equal((await s.request('GET', '/profile', { token: 'garbage' })).status, 401);
    const { access_token } = await s.signIn('+919222222222');
    assert.equal((await s.request('GET', '/profile', { token: access_token })).status, 200);
  });

  it('a token for a deleted account stops working', async () => {
    const session = await s.signIn('+919333333333');
    s.db.prepare('DELETE FROM users WHERE id = ?').run(session.user.id);
    assert.equal((await s.request('GET', '/profile', { token: session.access_token })).status, 401);
  });
});

describe('code limits (unit)', () => {
  const config = loadConfig({
    NODE_ENV: 'test', JWT_SECRET: 'x'.repeat(40), OTP_MODE: 'console',
    OTP_RESEND_SECONDS: '30', OTP_MAX_ATTEMPTS: '3', OTP_TTL_SECONDS: '300',
  });
  const make = () => {
    const sent = [];
    const db = openDatabase(':memory:');
    return { db, sent, config, sms: { send: async (to, body) => sent.push({ to, body }) } };
  };
  const codeFrom = (sent) => sent.at(-1).body.match(/\d{6}/)[0];

  it('delivers a random 6-digit code and stores only a hash of it', async () => {
    const ctx = make();
    await requestOtp(ctx, PHONE, 1_000_000);
    const code = codeFrom(ctx.sent);
    assert.match(code, /^\d{6}$/);
    const stored = ctx.db.prepare('SELECT * FROM otp_codes').get();
    assert.ok(!stored.code_hash.includes(code));
    verifyOtp(ctx, PHONE, code, 1_000_500);
  });

  it('refuses a second request inside the resend window', async () => {
    const ctx = make();
    await requestOtp(ctx, PHONE, 1_000_000);
    await assert.rejects(requestOtp(ctx, PHONE, 1_010_000), (e) => e.status === 429);
    await requestOtp(ctx, PHONE, 1_031_000); // after 30s
  });

  it('expires a code', async () => {
    const ctx = make();
    await requestOtp(ctx, PHONE, 1_000_000);
    const code = codeFrom(ctx.sent);
    assert.throws(() => verifyOtp(ctx, PHONE, code, 1_000_000 + 301_000), (e) => /expired/.test(e.message));
  });

  it('locks after too many wrong tries, even for the right code', async () => {
    const ctx = make();
    await requestOtp(ctx, PHONE, 1_000_000);
    const code = codeFrom(ctx.sent);
    for (let i = 0; i < 3; i++) assert.throws(() => verifyOtp(ctx, PHONE, '999999', 1_001_000), (e) => e.status === 401);
    assert.throws(() => verifyOtp(ctx, PHONE, code, 1_002_000), (e) => e.status === 429);
  });

  it('drops the code when the SMS could not be sent', async () => {
    const ctx = make();
    ctx.sms = { send: async () => { throw new Error('boom'); } };
    await assert.rejects(requestOtp(ctx, PHONE), (e) => e.status === 502);
    assert.equal(ctx.db.prepare('SELECT COUNT(*) AS n FROM otp_codes').get().n, 0);
  });
});

describe('Twilio sender', () => {
  const config = loadConfig({
    NODE_ENV: 'test', JWT_SECRET: 'x'.repeat(40), OTP_MODE: 'twilio',
    TWILIO_ACCOUNT_SID: 'ACtest', TWILIO_AUTH_TOKEN: 'secret', TWILIO_FROM: '+15550001111',
  });

  it('posts the message with basic auth', async () => {
    let seen;
    const sender = createSmsSender(config, {
      fetchImpl: async (url, init) => { seen = { url, init }; return { ok: true, status: 201 }; },
    });
    await sender.send('+919876543210', 'hello');
    assert.match(seen.url, /Accounts\/ACtest\/Messages\.json$/);
    assert.equal(seen.init.headers.Authorization, `Basic ${Buffer.from('ACtest:secret').toString('base64')}`);
    assert.equal(seen.init.body.get('To'), '+919876543210');
  });

  it('throws when the provider refuses', async () => {
    const sender = createSmsSender(config, { fetchImpl: async () => ({ ok: false, status: 400 }) });
    await assert.rejects(sender.send('+919876543210', 'x'), /400/);
  });
});

describe('refresh tokens', () => {
  let s;
  before(async () => { s = await startServer(); });
  after(() => s.close());

  it('rotates: the new token works and the old one does not', async () => {
    const first = await s.signIn('+919444444444');
    const res = await s.request('POST', '/auth/refresh', { body: { refresh_token: first.refresh_token } });
    assert.equal(res.status, 200);
    assert.notEqual(res.body.refresh_token, first.refresh_token);
    assert.equal((await s.request('GET', '/profile', { token: res.body.access_token })).status, 200);
  });

  it('reusing a spent token ends every session for that user', async () => {
    const first = await s.signIn('+919555555555');
    const second = (await s.request('POST', '/auth/refresh', { body: { refresh_token: first.refresh_token } })).body;

    const replay = await s.request('POST', '/auth/refresh', { body: { refresh_token: first.refresh_token } });
    assert.equal(replay.status, 401);
    // The legitimate holder's newer token is gone too.
    const after = await s.request('POST', '/auth/refresh', { body: { refresh_token: second.refresh_token } });
    assert.equal(after.status, 401);
  });

  it('rejects an unknown refresh token', async () => {
    const res = await s.request('POST', '/auth/refresh', { body: { refresh_token: 'nope' } });
    assert.equal(res.status, 401);
  });

  it('signing out revokes the refresh token, and never errors', async () => {
    const session = await s.signIn('+919666666666');
    const out = await s.request('POST', '/auth/signout', { body: { refresh_token: session.refresh_token } });
    assert.equal(out.status, 200);
    assert.equal((await s.request('POST', '/auth/refresh', { body: { refresh_token: session.refresh_token } })).status, 401);
    // No body at all is fine too: the app signs out locally regardless.
    assert.equal((await s.request('POST', '/auth/signout')).status, 200);
  });
});

describe('Google sign-in', () => {
  let s;
  const fakeGoogle = async (idToken) => {
    if (idToken === 'bad') {
      const { unauthorized } = await import('../src/lib/errors.js');
      throw unauthorized('Google sign-in failed. Please try again.');
    }
    return { sub: `g-${idToken}`, email: `${idToken}@example.com`, name: 'Gita Google' };
  };
  before(async () => { s = await startServer({ deps: { google: fakeGoogle } }); });
  after(() => s.close());

  it('creates an account from a verified token, with the Google name', async () => {
    const res = await s.request('POST', '/auth/google', { body: { id_token: 'anna' } });
    assert.equal(res.status, 200);
    assert.equal(res.body.user.email, 'anna@example.com');
    assert.equal(res.body.user.full_name, 'Gita Google');
  });

  it('is the same account the second time', async () => {
    const a = await s.request('POST', '/auth/google', { body: { id_token: 'ben' } });
    const b = await s.request('POST', '/auth/google', { body: { id_token: 'ben' } });
    assert.equal(a.body.user.id, b.body.user.id);
  });

  it('refuses a token Google does not vouch for', async () => {
    assert.equal((await s.request('POST', '/auth/google', { body: { id_token: 'bad' } })).status, 401);
  });

  it('needs a token in the body', async () => {
    assert.equal((await s.request('POST', '/auth/google', { body: {} })).status, 422);
  });

  it('is unavailable until a client id is configured', async () => {
    const plain = await startServer();
    const res = await plain.request('POST', '/auth/google', { body: { id_token: 'x' } });
    assert.equal(res.status, 422);
    assert.match(res.body.message, /not configured/);
    await plain.close();
  });
});

describe('rate limiting', () => {
  it('throttles the sign-in endpoints harder than the rest', async () => {
    const s = await startServer({ env: { RATE_LIMIT_AUTH_MAX: '3' } });
    const statuses = [];
    for (let i = 0; i < 5; i++) {
      statuses.push((await s.request('POST', '/auth/otp', { body: { phone: '+919777777777' } })).status);
    }
    assert.deepEqual(statuses.slice(0, 3).every((x) => x === 200), true);
    assert.equal(statuses.at(-1), 429);
    assert.equal((await s.request('GET', '/catalog/coupons')).status, 200);
    await s.close();
  });
});

describe('configuration', () => {
  it('refuses to start in production with unsafe settings', () => {
    assert.throws(() => loadConfig({ NODE_ENV: 'production' }), /JWT_SECRET is required/);
    assert.throws(
      () => loadConfig({ NODE_ENV: 'production', JWT_SECRET: 'short' }), /at least 32/);
    assert.throws(
      () => loadConfig({ NODE_ENV: 'production', JWT_SECRET: 'x'.repeat(40), OTP_MODE: 'fixed' }),
      /not allowed in production/);
    assert.throws(
      () => loadConfig({ NODE_ENV: 'production', JWT_SECRET: 'x'.repeat(40) }), /TWILIO/);
  });

  it('accepts a complete production setup', () => {
    const c = loadConfig({
      NODE_ENV: 'production', JWT_SECRET: 'x'.repeat(40),
      TWILIO_ACCOUNT_SID: 'AC', TWILIO_AUTH_TOKEN: 't', TWILIO_FROM: '+1555',
    });
    assert.equal(c.otp.mode, 'twilio');
  });

  it('reports every problem at once', () => {
    assert.throws(() => loadConfig({ NODE_ENV: 'production', PORT: 'abc', OTP_MODE: 'fixed' }),
      (e) => /JWT_SECRET/.test(e.message) && /PORT/.test(e.message) && /OTP_MODE/.test(e.message));
  });
});
