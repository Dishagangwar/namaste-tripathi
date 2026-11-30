# Namaste Tripathi API

The REST backend for the Namaste Tripathi app. Node.js, Express 5, and SQLite
(Node's built-in `node:sqlite`, so there is nothing native to compile).

It serves the **same 22 endpoints and the same JSON field names** the app's
Retrofit client (`lib/data/api/api_service.dart`) already declares, so the
existing parsers read its responses unchanged. It also adds the service
provider side: services, jobs, earnings and reviews.

## Run it

Needs Node 22.13 or newer (developed on 24).

```bash
cd backend
npm install
cp .env.example .env     # optional in development
npm run dev              # http://localhost:3000
npm test
```

In development (`OTP_MODE=fixed`, the default) **any phone number signs in with
the code `123456`**, just like the app's built-in demo backend. This mode
refuses to start in production.

The catalogue (restaurants, hotels, properties, providers, offers, coupons and
the app config) is loaded from `data/catalog/*.json` on every start. Those
files are the source of truth: edit one and restart to change content.

## Configuration

| Variable | Default | Purpose |
| --- | --- | --- |
| `PORT` | `3000` | Port to listen on |
| `DATABASE_PATH` | `./data/app.db` | SQLite file |
| `JWT_SECRET` | random in dev | Signs access tokens. **Required in production, 32+ characters** |
| `ACCESS_TOKEN_TTL_SECONDS` | `900` | Access token lifetime |
| `REFRESH_TOKEN_TTL_DAYS` | `30` | Refresh token lifetime |
| `OTP_MODE` | `fixed` (dev) / `twilio` (prod) | `fixed`, `console` or `twilio` |
| `OTP_DEV_CODE` | `123456` | The code in `fixed` mode |
| `TWILIO_ACCOUNT_SID` `TWILIO_AUTH_TOKEN` `TWILIO_FROM` | | Needed for `twilio` mode |
| `GOOGLE_CLIENT_IDS` | | Comma-separated client IDs whose Google ID tokens are accepted |
| `CORS_ORIGINS` | any | Comma-separated allowed origins |
| `TRUST_PROXY` | `false` | Set `true` behind a load balancer so rate limits see real IPs |
| `RATE_LIMIT_MAX` / `RATE_LIMIT_AUTH_MAX` | `300` / `20` | Requests per 15 min per IP; the second applies to sign-in endpoints |

The server checks its configuration at start and lists every problem at once
rather than failing on the first.

## Endpoints

Errors are always `{ "message": "..." }` with a meaningful status (the app shows
`message` to the user).

### Public

| | |
| --- | --- |
| `GET /health` | Liveness |
| `GET /catalog/{restaurants,hotels,properties,providers,offers,coupons}` | Lists, in catalogue order |
| `GET /catalog/:kind/:id` | One item (`code` for offers and coupons) |
| `GET /config` | Service tiles, saved places, ride options, filters, tip |
| `GET /marketplace/providers` | Available service providers with their active services |
| `GET /marketplace/providers/:id` | One provider, with reviews |

### Auth

| | |
| --- | --- |
| `POST /auth/otp` `{phone}` | Send a code. `422` for a bad number, `429` if asked again too soon |
| `POST /auth/verify` `{phone, token}` | Sign in. `401` for a wrong or expired code |
| `POST /auth/google` `{id_token}` | Sign in with a Google ID token |
| `POST /auth/refresh` `{refresh_token}` | New access + refresh token (rotation) |
| `POST /auth/signout` `{refresh_token?}` | Revoke the refresh token. Never fails |

Sign-in returns `{ user, access_token, refresh_token, token_type, expires_in }`.
Send `Authorization: Bearer <access_token>` on everything below.

### Customer (signed in)

| | |
| --- | --- |
| `GET` / `PATCH /profile` | `full_name`, `role` (`user`/`provider`), `location_label`, `address` |
| `GET` / `POST /bookings` | The user's itinerary |
| `GET` / `POST /orders`, `GET /orders/:id`, `POST /orders/:id/cancel` | Food orders |
| `GET` / `POST /rides`, `POST /rides/:id/cancel` | Bike taxi and cab rides |
| `GET` / `POST` / `DELETE /favourites` | `{item_type: property\|restaurant, item_id}` |
| `POST /service-requests` | Ask a provider for a service |
| `GET /service-requests` | Your requests |
| `POST /service-requests/:id/cancel` | Before work starts |
| `POST /service-requests/:id/review` | `{rating 1-5, comment}`, once, after completion |

### Service provider (`role = provider`)

| | |
| --- | --- |
| `GET` / `PATCH /provider/profile` | Business name, category, about, area; rating |
| `PATCH /provider/availability` | `{available}` |
| `GET` / `POST /provider/services`, `PATCH` / `DELETE /provider/services/:id` | The services offered |
| `GET /provider/jobs?status=requested,accepted` | Incoming and active jobs |
| `POST /provider/jobs/:id/{accept,decline,start,complete}` | `requested → accepted → in_progress → completed` |
| `GET /provider/earnings?tz_offset_minutes=330` | Total, today, last 7 days, recent jobs |
| `GET /provider/reviews` | Rating and reviews |

## Design decisions worth knowing

- **Prices are never trusted from the client.** An order is priced from the
  catalogue (subtotal, ₹50 delivery, 9% tax, coupon rules, as in the app's
  basket). If the app's `total` differs from the server's by more than ₹1 the
  server answers `409` with `expected_total`. A ride's fare is recomputed the
  same way. A provider job's amount comes from the service's price.
- **Refresh tokens rotate and are hashed.** Presenting a token that was
  already used is treated as theft and ends every session for that user.
- **One-time codes** are HMAC-hashed, expire, work once, and lock after a few
  wrong tries. Asking for another is rate-limited per number.
- **Isolation.** Every user query is scoped by the caller's id; another user's
  order, ride or job answers `404`, not `403`.
- **Order and ride progress is simulated.** There is no kitchen or dispatcher
  app, so status advances with elapsed time (`placed → preparing → on_the_way
  → delivered`; ride `searching → assigned → completed`). The stage delays are
  configurable (`ORDER_*`, `RIDE_*`). When real actors exist they would write
  the status and `src/lib/lifecycle.js` would go away.
- **Payments are not processed.** The order stores the payment method; the app's
  checkout is still a mock. A real gateway (Razorpay, Stripe) belongs in the
  order flow, with its webhook confirming payment.
- **Image fields are asset paths** (`assets/images/…`), exactly as the app's
  bundled data has them; the app resolves them locally. Hosting images means
  changing those fields to URLs.

## Connecting the Flutter app

The server is ready; the app needs these changes on its side to use it
(`ApiClient.live(baseUrl)` is the existing seam):

1. **A third backend mode** in `lib/data/backend.dart` that builds
   `ApiClient.live(const String.fromEnvironment('API_BASE_URL'))`.
2. **Auth on every request.** `ApiClient.live` attaches no credentials. Add a
   Dio interceptor that sends `Authorization: Bearer <access_token>`, keeps the
   tokens from `/auth/verify` and `/auth/google` in secure storage, and on a
   `401` calls `/auth/refresh` once and retries.
3. **Google sign-in** must send `{ "id_token": ... }` to `/auth/google`; the demo
   version sends no body.
4. **The provider app** still runs on in-memory sample data; point
   `ProviderCubit` at the `/provider/*` endpoints.

Android emulators reach the host machine at `http://10.0.2.2:3000`; iOS
simulators at `http://localhost:3000`.

## Deploying

```bash
docker build -t namaste-api .
docker run -p 3000:3000 -v namaste-data:/var/lib/namaste \
  -e JWT_SECRET=... -e TWILIO_ACCOUNT_SID=... -e TWILIO_AUTH_TOKEN=... \
  -e TWILIO_FROM=... -e GOOGLE_CLIENT_IDS=... -e TRUST_PROXY=true namaste-api
```

The database is one SQLite file, so run a **single instance** with the volume
mounted. To scale out, move the data layer to PostgreSQL (the schema in
`src/migrations.js` ports directly, and the `supabase/` migrations in this
repo already describe a Postgres equivalent).

Put it behind HTTPS (a load balancer or reverse proxy); tokens must not travel
in the clear.
