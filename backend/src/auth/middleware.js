import { verifyAccessToken } from './tokens.js';
import { forbidden, unauthorized } from '../lib/errors.js';

/** Requires a valid `Authorization: Bearer ...` and loads `req.user`. */
export function authenticate({ db, config }) {
  return (req, _res, next) => {
    const header = req.get('authorization') || '';
    const [scheme, token] = header.split(' ');
    if (scheme?.toLowerCase() !== 'bearer' || !token) throw unauthorized();

    const claims = verifyAccessToken(config, token);
    const user = db.prepare('SELECT * FROM users WHERE id = ?').get(claims.sub);
    // A token for a deleted account is no longer good.
    if (!user) throw unauthorized();
    req.user = user;
    next();
  };
}

/** Allows only users in the given role (checked against the database, not the token). */
export function requireRole(role) {
  return (req, _res, next) => {
    if (req.user.role !== role) {
      throw forbidden(`This is only available to ${role} accounts`);
    }
    next();
  };
}
