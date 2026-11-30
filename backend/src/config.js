import { randomBytes } from 'node:crypto';

/**
 * Reads configuration from environment variables. Pure: pass any `env` object,
 * which is how the tests build a server without touching process state.
 */
export function loadConfig(env = process.env) {
  const problems = [];
  const nodeEnv = env.NODE_ENV || 'development';
  const production = nodeEnv === 'production';

  const number = (name, fallback) => {
    const raw = env[name];
    if (raw === undefined || raw === '') return fallback;
    const value = Number(raw);
    if (!Number.isFinite(value) || value < 0) {
      problems.push(`${name} must be a non-negative number (got "${raw}")`);
      return fallback;
    }
    return value;
  };
  const list = (name) =>
    (env[name] || '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);

  let jwtSecret = env.JWT_SECRET;
  if (!jwtSecret) {
    if (production) problems.push('JWT_SECRET is required in production');
    // Dev only: tokens stop working when the process restarts.
    jwtSecret = randomBytes(32).toString('hex');
  } else if (production && jwtSecret.length < 32) {
    problems.push('JWT_SECRET must be at least 32 characters in production');
  }

  const otpMode = env.OTP_MODE || (production ? 'twilio' : 'fixed');
  if (!['fixed', 'console', 'twilio'].includes(otpMode)) {
    problems.push(`OTP_MODE must be fixed, console or twilio (got "${otpMode}")`);
  }
  if (production && otpMode === 'fixed') {
    problems.push('OTP_MODE=fixed accepts a known code and is not allowed in production');
  }
  const twilio = {
    accountSid: env.TWILIO_ACCOUNT_SID || '',
    authToken: env.TWILIO_AUTH_TOKEN || '',
    from: env.TWILIO_FROM || '',
  };
  if (otpMode === 'twilio' && !(twilio.accountSid && twilio.authToken && twilio.from)) {
    problems.push('OTP_MODE=twilio needs TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN and TWILIO_FROM');
  }

  // Read every number before checking for problems, so a bad value is
  // reported with the rest instead of being quietly replaced by a default.
  const port = number('PORT', 3000);
  const accessTtlSeconds = number('ACCESS_TOKEN_TTL_SECONDS', 15 * 60);
  const refreshTtlDays = number('REFRESH_TOKEN_TTL_DAYS', 30);
  const otpNumbers = {
    ttlSeconds: number('OTP_TTL_SECONDS', 300),
    maxAttempts: number('OTP_MAX_ATTEMPTS', 5),
    resendSeconds: number('OTP_RESEND_SECONDS', 30),
  };
  const rateLimit = {
    windowMs: number('RATE_LIMIT_WINDOW_MS', 15 * 60 * 1000),
    max: number('RATE_LIMIT_MAX', 300),
    authMax: number('RATE_LIMIT_AUTH_MAX', 20),
  };
  const orderStageMinutes = {
    preparing: number('ORDER_PREPARING_AFTER_MIN', 2),
    onTheWay: number('ORDER_ON_THE_WAY_AFTER_MIN', 15),
    delivered: number('ORDER_DELIVERED_AFTER_MIN', 35),
  };
  const rideStageSeconds = {
    assigned: number('RIDE_ASSIGNED_AFTER_SEC', 20),
    completed: number('RIDE_COMPLETED_AFTER_SEC', 20 * 60),
  };

  if (problems.length) {
    throw new Error(`Invalid configuration:\n  - ${problems.join('\n  - ')}`);
  }

  return Object.freeze({
    nodeEnv,
    production,
    port,
    databasePath: env.DATABASE_PATH || './data/app.db',
    jwtSecret,
    accessTtlSeconds,
    refreshTtlDays,
    otp: Object.freeze({
      mode: otpMode,
      devCode: env.OTP_DEV_CODE || '123456',
      ...otpNumbers,
    }),
    twilio: Object.freeze(twilio),
    googleClientIds: list('GOOGLE_CLIENT_IDS'),
    // Empty means "any origin", which suits a mobile app with no browser
    // client. Set it when a web front end exists.
    corsOrigins: list('CORS_ORIGINS'),
    trustProxy: env.TRUST_PROXY === 'true' ? 1 : false,
    rateLimit: Object.freeze(rateLimit),
    // There is no kitchen or dispatcher app, so orders and rides move through
    // their stages by elapsed time. See src/lib/lifecycle.js.
    orderStageMinutes: Object.freeze(orderStageMinutes),
    rideStageSeconds: Object.freeze(rideStageSeconds),
    logRequests: env.LOG_REQUESTS ? env.LOG_REQUESTS === 'true' : nodeEnv !== 'test',
  });
}
