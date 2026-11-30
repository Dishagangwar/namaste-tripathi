import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';
import { HttpError, invalid, unauthorized } from '../lib/errors.js';

/** International format: + then 8 to 15 digits, not starting with 0. */
export const PHONE_PATTERN = /^\+[1-9]\d{7,14}$/;

const hashCode = (config, phone, code) =>
  createHmac('sha256', config.jwtSecret).update(`${phone}:${code}`).digest('hex');

/**
 * Creates and sends a one-time code. Asking again too soon is refused so the
 * endpoint cannot be used to flood someone with texts.
 */
export async function requestOtp({ db, config, sms }, phone, now = Date.now()) {
  if (!PHONE_PATTERN.test(phone)) throw invalid('Invalid phone number');

  const existing = db.prepare('SELECT created_at FROM otp_codes WHERE phone = ?').get(phone);
  if (existing && now - existing.created_at < config.otp.resendSeconds * 1000) {
    const wait = Math.ceil((config.otp.resendSeconds * 1000 - (now - existing.created_at)) / 1000);
    throw new HttpError(429, `Please wait ${wait}s before asking for another code`);
  }

  const code =
    config.otp.mode === 'fixed'
      ? config.otp.devCode
      : String(randomInt(0, 1_000_000)).padStart(6, '0');

  db.prepare(
    `INSERT INTO otp_codes (phone, code_hash, expires_at, attempts, created_at)
     VALUES (?, ?, ?, 0, ?)
     ON CONFLICT (phone) DO UPDATE SET
       code_hash = excluded.code_hash, expires_at = excluded.expires_at,
       attempts = 0, created_at = excluded.created_at`,
  ).run(phone, hashCode(config, phone, code), now + config.otp.ttlSeconds * 1000, now);

  try {
    await sms.send(phone, `Your Namaste Tripathi code is ${code}. It expires in ${Math.round(config.otp.ttlSeconds / 60)} minutes.`);
  } catch (error) {
    // Do not leave a code the user never received sitting in the table.
    db.prepare('DELETE FROM otp_codes WHERE phone = ?').run(phone);
    throw new HttpError(502, 'We could not send the code. Please try again.', {
      cause: error.message,
    });
  }
}

/** Checks a code. A code works once, expires, and allows a few wrong tries. */
export function verifyOtp({ db, config }, phone, code, now = Date.now()) {
  const row = db.prepare('SELECT * FROM otp_codes WHERE phone = ?').get(phone);
  if (!row) throw unauthorized('That code is not right');

  if (row.expires_at < now) {
    db.prepare('DELETE FROM otp_codes WHERE phone = ?').run(phone);
    throw unauthorized('That code has expired. Ask for a new one.');
  }
  if (row.attempts >= config.otp.maxAttempts) {
    throw new HttpError(429, 'Too many wrong tries. Ask for a new code.');
  }

  const given = Buffer.from(hashCode(config, phone, code));
  const wanted = Buffer.from(row.code_hash);
  const ok = given.length === wanted.length && timingSafeEqual(given, wanted);
  if (!ok) {
    db.prepare('UPDATE otp_codes SET attempts = attempts + 1 WHERE phone = ?').run(phone);
    throw unauthorized('That code is not right');
  }
  db.prepare('DELETE FROM otp_codes WHERE phone = ?').run(phone);
}
