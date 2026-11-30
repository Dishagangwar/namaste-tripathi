import cors from 'cors';
import express from 'express';
import { rateLimit } from 'express-rate-limit';
import helmet from 'helmet';
import { createGoogleVerifier } from './auth/google.js';
import { authenticate } from './auth/middleware.js';
import { createSmsSender } from './auth/sms.js';
import { HttpError } from './lib/errors.js';
import { authRoutes } from './routes/auth.js';
import { bookingRoutes } from './routes/bookings.js';
import { catalogRoutes } from './routes/catalog.js';
import { favouriteRoutes } from './routes/favourites.js';
import { marketplaceRoutes } from './routes/marketplace.js';
import { orderRoutes } from './routes/orders.js';
import { profileRoutes } from './routes/profile.js';
import { providerRoutes } from './routes/provider.js';
import { rideRoutes } from './routes/rides.js';

/**
 * Builds the Express app. Everything it needs is passed in, so tests can use
 * an in-memory database and fake SMS / Google without touching the network.
 */
export function createApp({ config, db, deps = {} }) {
  const sms = deps.sms ?? createSmsSender(config);
  const google = deps.google ?? createGoogleVerifier(config);
  const auth = authenticate({ db, config });

  const tooMany = (_req, res) =>
    res.status(429).json({ message: 'Too many requests. Please slow down.' });
  const limiter = (limit) =>
    rateLimit({
      windowMs: config.rateLimit.windowMs,
      limit,
      standardHeaders: 'draft-8',
      legacyHeaders: false,
      handler: tooMany,
    });

  const app = express();
  app.disable('x-powered-by');
  app.set('trust proxy', config.trustProxy);

  app.use(helmet());
  app.use(cors({ origin: config.corsOrigins.length ? config.corsOrigins : true }));
  app.use(express.json({ limit: '100kb' }));
  app.use(limiter(config.rateLimit.max));

  if (config.logRequests) {
    app.use((req, res, next) => {
      const started = process.hrtime.bigint();
      res.on('finish', () => {
        const ms = Number(process.hrtime.bigint() - started) / 1e6;
        console.log(
          JSON.stringify({ method: req.method, path: req.path, status: res.statusCode, ms: Math.round(ms) }),
        );
      });
      next();
    });
  }

  app.get('/health', (_req, res) => {
    db.prepare('SELECT 1').get();
    res.json({ status: 'ok', uptime_seconds: Math.round(process.uptime()) });
  });

  const authLimiter = limiter(config.rateLimit.authMax);
  const ctx = { db, config, auth, sms, google, limiter: authLimiter };

  app.use(catalogRoutes(ctx));
  app.use('/auth', authRoutes(ctx));
  app.use('/profile', profileRoutes(ctx));
  app.use('/bookings', bookingRoutes(ctx));
  app.use('/orders', orderRoutes(ctx));
  app.use('/rides', rideRoutes(ctx));
  app.use('/favourites', favouriteRoutes(ctx));
  app.use('/provider', providerRoutes(ctx));
  app.use(marketplaceRoutes(ctx));

  app.use((req, res) => {
    res.status(404).json({ message: `No route for ${req.method} ${req.path}` });
  });

  // Every error leaves as `{ message }`, which is what the app reads.
  // eslint-disable-next-line no-unused-vars
  app.use((error, req, res, _next) => {
    if (error instanceof HttpError) {
      return res.status(error.status).json({ message: error.message, ...error.extra });
    }
    if (error.type === 'entity.parse.failed') {
      return res.status(400).json({ message: 'The request body is not valid JSON' });
    }
    if (error.type === 'entity.too.large') {
      return res.status(413).json({ message: 'The request body is too large' });
    }
    console.error(`[error] ${req.method} ${req.path}`, error);
    res.status(500).json({ message: 'Something went wrong on our side.' });
  });

  return app;
}
