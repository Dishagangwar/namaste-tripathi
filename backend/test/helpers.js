import { fileURLToPath } from 'node:url';
import { createApp } from '../src/app.js';
import { seedCatalog } from '../src/catalog.js';
import { loadConfig } from '../src/config.js';
import { openDatabase } from '../src/db.js';

const CATALOG_DIR = fileURLToPath(new URL('../data/catalog', import.meta.url));

/** Starts the real app on a random port with an in-memory database. */
export async function startServer({ env = {}, deps = {} } = {}) {
  const config = loadConfig({
    NODE_ENV: 'test',
    JWT_SECRET: 'test-secret-test-secret-test-secret-123456',
    OTP_MODE: 'fixed',
    OTP_RESEND_SECONDS: '0',
    RATE_LIMIT_MAX: '100000',
    RATE_LIMIT_AUTH_MAX: '100000',
    DATABASE_PATH: ':memory:',
    ...env,
  });
  const db = openDatabase(':memory:');
  seedCatalog(db, CATALOG_DIR);
  const app = createApp({ config, db, deps });
  const server = await new Promise((resolve) => {
    const s = app.listen(0, '127.0.0.1', () => resolve(s));
  });
  const url = `http://127.0.0.1:${server.address().port}`;

  async function request(method, path, { token, body, headers = {} } = {}) {
    const response = await fetch(url + path, {
      method,
      headers: {
        ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}),
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
        ...headers,
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const raw = await response.text();
    let json = null;
    try { json = raw ? JSON.parse(raw) : null; } catch { json = raw; }
    return { status: response.status, body: json, headers: response.headers };
  }

  /** Signs a phone number in and returns its session. */
  async function signIn(phone, { role } = {}) {
    await request('POST', '/auth/otp', { body: { phone } });
    const res = await request('POST', '/auth/verify', {
      body: { phone, token: config.otp.devCode },
    });
    if (res.status !== 200) throw new Error(`sign-in failed: ${JSON.stringify(res.body)}`);
    const session = res.body;
    if (role) {
      await request('PATCH', '/profile', {
        token: session.access_token,
        body: { role, full_name: `Tester ${phone.slice(-4)}` },
      });
    }
    return session;
  }

  return {
    url, db, config, request, signIn,
    close: () => new Promise((resolve) => server.close(() => { db.close(); resolve(); })),
  };
}
