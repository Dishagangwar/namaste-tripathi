import { createHash, randomBytes } from 'node:crypto';
import jwt from 'jsonwebtoken';
import { transaction } from '../db.js';
import { newId } from '../lib/ids.js';
import { unauthorized } from '../lib/errors.js';

const sha256 = (value) => createHash('sha256').update(value).digest('hex');

/** A short-lived signed token that proves who is calling. */
export function signAccessToken(config, user) {
  return jwt.sign({ role: user.role }, config.jwtSecret, {
    subject: user.id,
    expiresIn: config.accessTtlSeconds,
    algorithm: 'HS256',
  });
}

export function verifyAccessToken(config, token) {
  try {
    return jwt.verify(token, config.jwtSecret, { algorithms: ['HS256'] });
  } catch {
    throw unauthorized('Your session has expired. Please sign in again.');
  }
}

/**
 * Refresh tokens are opaque random strings; only their hash is stored, so a
 * leaked database cannot be used to sign in.
 */
export function issueRefreshToken(db, config, userId, now = Date.now()) {
  const token = randomBytes(32).toString('base64url');
  db.prepare(
    `INSERT INTO refresh_tokens (id, user_id, token_hash, expires_at, created_at)
     VALUES (?, ?, ?, ?, ?)`,
  ).run(
    newId('rt'),
    userId,
    sha256(token),
    now + config.refreshTtlDays * 86_400_000,
    now,
  );
  return token;
}

/**
 * Exchanges a refresh token for a new one (rotation). Presenting a token that
 * was already used means it was probably stolen, so every session for that
 * user is ended.
 */
export function rotateRefreshToken(db, config, token, now = Date.now()) {
  const expired = () => unauthorized('Your session has expired. Please sign in again.');

  // Decided inside the transaction, thrown outside it: an error thrown in
  // here would roll back the revocation that reuse detection depends on.
  const outcome = transaction(db, () => {
    const row = db
      .prepare('SELECT * FROM refresh_tokens WHERE token_hash = ?')
      .get(sha256(token));
    if (!row) return { ok: false };

    if (row.revoked_at) {
      db.prepare(
        'UPDATE refresh_tokens SET revoked_at = ? WHERE user_id = ? AND revoked_at IS NULL',
      ).run(now, row.user_id);
      return { ok: false };
    }
    if (row.expires_at < now) return { ok: false };

    const user = db.prepare('SELECT * FROM users WHERE id = ?').get(row.user_id);
    if (!user) return { ok: false };

    db.prepare('UPDATE refresh_tokens SET revoked_at = ? WHERE id = ?').run(now, row.id);
    return { ok: true, user, refreshToken: issueRefreshToken(db, config, user.id, now) };
  });

  if (!outcome.ok) throw expired();
  return { user: outcome.user, refreshToken: outcome.refreshToken };
}

export function revokeRefreshToken(db, token, now = Date.now()) {
  db.prepare(
    'UPDATE refresh_tokens SET revoked_at = ? WHERE token_hash = ? AND revoked_at IS NULL',
  ).run(now, sha256(token));
}

/** The body every successful sign-in returns. */
export function sessionFor(db, config, user) {
  return {
    user: publicUser(user),
    access_token: signAccessToken(config, user),
    refresh_token: issueRefreshToken(db, config, user.id),
    token_type: 'Bearer',
    expires_in: config.accessTtlSeconds,
  };
}

export function publicUser(user) {
  return {
    id: user.id,
    phone: user.phone,
    email: user.email,
    full_name: user.full_name,
    role: user.role,
  };
}
