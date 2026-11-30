import { fileURLToPath } from 'node:url';
import { createApp } from './app.js';
import { seedCatalog } from './catalog.js';
import { loadConfig } from './config.js';
import { openDatabase } from './db.js';

const config = loadConfig();
const db = openDatabase(config.databasePath);
seedCatalog(db, fileURLToPath(new URL('../data/catalog', import.meta.url)));

const app = createApp({ config, db });
const server = app.listen(config.port, () => {
  console.log(`Namaste Tripathi API on :${config.port} (${config.nodeEnv}, otp=${config.otp.mode})`);
  if (config.otp.mode === 'fixed') {
    console.log(`  Any phone number signs in with the code ${config.otp.devCode}. Development only.`);
  }
});

// Expired codes and tokens are useless; sweep them hourly.
const sweep = setInterval(() => {
  const now = Date.now();
  db.prepare('DELETE FROM otp_codes WHERE expires_at < ?').run(now);
  db.prepare('DELETE FROM refresh_tokens WHERE expires_at < ?').run(now);
}, 60 * 60 * 1000);
sweep.unref();

function shutdown(signal) {
  console.log(`${signal} received, shutting down`);
  server.close(() => {
    db.close();
    process.exit(0);
  });
  // Do not hang forever on a stuck connection.
  setTimeout(() => process.exit(1), 10_000).unref();
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
