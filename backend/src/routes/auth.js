import { Router } from 'express';
import { requestOtp, verifyOtp } from '../auth/otp.js';
import {
  revokeRefreshToken,
  rotateRefreshToken,
  sessionFor,
  signAccessToken,
  publicUser,
} from '../auth/tokens.js';
import { nowIso, transaction } from '../db.js';
import { newId } from '../lib/ids.js';
import { parse, text, z } from '../lib/validate.js';

export function authRoutes({ db, config, sms, google, limiter }) {
  const r = Router();

  r.post('/otp', limiter, async (req, res) => {
    const { phone } = parse(z.object({ phone: text(20, { min: 1 }) }), req.body);
    await requestOtp({ db, config, sms }, phone);
    // Same answer whether or not the number has an account.
    res.json({ sent: true });
  });

  r.post('/verify', limiter, (req, res) => {
    const { phone, token } = parse(
      z.object({ phone: text(20, { min: 1 }), token: text(10, { min: 1 }) }),
      req.body,
    );
    verifyOtp({ db, config }, phone, token);

    const user = transaction(db, () => {
      const existing = db.prepare('SELECT * FROM users WHERE phone = ?').get(phone);
      if (existing) return existing;
      const now = nowIso();
      const id = newId('u');
      db.prepare(
        'INSERT INTO users (id, phone, created_at, updated_at) VALUES (?, ?, ?, ?)',
      ).run(id, phone, now, now);
      return db.prepare('SELECT * FROM users WHERE id = ?').get(id);
    });
    res.json(sessionFor(db, config, user));
  });

  r.post('/google', limiter, async (req, res) => {
    const { id_token: idToken } = parse(
      z.object({ id_token: text(4096, { min: 1 }) }),
      req.body,
    );
    const profile = await google(idToken);

    const user = transaction(db, () => {
      let found = db.prepare('SELECT * FROM users WHERE google_sub = ?').get(profile.sub);
      if (!found && profile.email) {
        // Same person who signed up another way: link, do not duplicate.
        found = db.prepare('SELECT * FROM users WHERE email = ?').get(profile.email);
        if (found) {
          db.prepare('UPDATE users SET google_sub = ?, updated_at = ? WHERE id = ?').run(
            profile.sub, nowIso(), found.id,
          );
        }
      }
      if (found) return db.prepare('SELECT * FROM users WHERE id = ?').get(found.id);

      const now = nowIso();
      const id = newId('u');
      db.prepare(
        `INSERT INTO users (id, email, google_sub, full_name, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?)`,
      ).run(id, profile.email, profile.sub, profile.name, now, now);
      return db.prepare('SELECT * FROM users WHERE id = ?').get(id);
    });
    res.json(sessionFor(db, config, user));
  });

  r.post('/refresh', (req, res) => {
    const { refresh_token: token } = parse(
      z.object({ refresh_token: text(200, { min: 1 }) }),
      req.body,
    );
    const { user, refreshToken } = rotateRefreshToken(db, config, token);
    res.json({
      user: publicUser(user),
      access_token: signAccessToken(config, user),
      refresh_token: refreshToken,
      token_type: 'Bearer',
      expires_in: config.accessTtlSeconds,
    });
  });

  // Signing out must never fail from the user's point of view.
  r.post('/signout', (req, res) => {
    const token = req.body?.refresh_token;
    if (typeof token === 'string' && token) revokeRefreshToken(db, token);
    res.json({ signed_out: true });
  });

  return r;
}
