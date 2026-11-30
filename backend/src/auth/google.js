import { OAuth2Client } from 'google-auth-library';
import { invalid, unauthorized } from '../lib/errors.js';

/**
 * Verifies a Google ID token (the one the app gets from the Google account
 * sheet) and returns who it belongs to. The token's audience must be one of
 * GOOGLE_CLIENT_IDS, so a token minted for some other app is refused.
 */
export function createGoogleVerifier(config) {
  const client = new OAuth2Client();
  return async function verify(idToken) {
    if (config.googleClientIds.length === 0) {
      throw invalid('Google sign-in is not configured on this server');
    }
    try {
      const ticket = await client.verifyIdToken({
        idToken,
        audience: config.googleClientIds,
      });
      const p = ticket.getPayload();
      if (!p?.sub) throw new Error('no subject');
      return {
        sub: p.sub,
        email: p.email_verified ? p.email : null,
        name: p.name || '',
      };
    } catch {
      throw unauthorized('Google sign-in failed. Please try again.');
    }
  };
}
