/**
 * Schema migrations, applied in order. `PRAGMA user_version` records how far
 * a database has got, so each runs exactly once. Never edit a shipped
 * migration: add a new one.
 */
export const migrations = [
  `
  CREATE TABLE users (
    id             TEXT PRIMARY KEY,
    phone          TEXT UNIQUE,
    email          TEXT UNIQUE,
    google_sub     TEXT UNIQUE,
    full_name      TEXT NOT NULL DEFAULT '',
    role           TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'provider')),
    location_label TEXT NOT NULL DEFAULT 'Home',
    address        TEXT NOT NULL DEFAULT '',
    created_at     TEXT NOT NULL,
    updated_at     TEXT NOT NULL
  );

  CREATE TABLE otp_codes (
    phone      TEXT PRIMARY KEY,
    code_hash  TEXT NOT NULL,
    expires_at INTEGER NOT NULL,
    attempts   INTEGER NOT NULL DEFAULT 0,
    created_at INTEGER NOT NULL
  );

  CREATE TABLE refresh_tokens (
    id         TEXT PRIMARY KEY,
    user_id    TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL UNIQUE,
    expires_at INTEGER NOT NULL,
    revoked_at INTEGER,
    created_at INTEGER NOT NULL
  );
  CREATE INDEX refresh_tokens_user_idx ON refresh_tokens (user_id);

  -- Editorial content: restaurants, hotels, properties, providers, offers
  -- and coupons. Each row is the JSON document the app receives.
  CREATE TABLE catalog_items (
    kind     TEXT NOT NULL,
    id       TEXT NOT NULL,
    position INTEGER NOT NULL,
    data     TEXT NOT NULL,
    PRIMARY KEY (kind, id)
  );

  CREATE TABLE app_config (
    key   TEXT PRIMARY KEY,
    value TEXT NOT NULL
  );

  CREATE TABLE bookings (
    id         TEXT PRIMARY KEY,
    user_id    TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    title      TEXT NOT NULL,
    subtitle   TEXT NOT NULL DEFAULT '',
    kind       TEXT NOT NULL,
    when_label TEXT NOT NULL DEFAULT '',
    status     TEXT NOT NULL DEFAULT 'confirmed'
               CHECK (status IN ('confirmed', 'processing', 'completed')),
    image      TEXT NOT NULL DEFAULT '',
    location   TEXT,
    reference  TEXT NOT NULL,
    created_at TEXT NOT NULL
  );
  CREATE INDEX bookings_user_idx ON bookings (user_id, created_at);

  CREATE TABLE orders (
    id              TEXT PRIMARY KEY,
    user_id         TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    restaurant_id   TEXT NOT NULL,
    restaurant_name TEXT NOT NULL,
    image           TEXT NOT NULL DEFAULT '',
    lines           TEXT NOT NULL,
    subtotal        REAL NOT NULL,
    delivery_fee    REAL NOT NULL,
    taxes           REAL NOT NULL,
    discount        REAL NOT NULL,
    total           REAL NOT NULL,
    payment_method  TEXT NOT NULL,
    coupon_code     TEXT,
    instructions    TEXT NOT NULL DEFAULT '[]',
    status          TEXT NOT NULL DEFAULT 'placed'
                    CHECK (status IN ('placed', 'preparing', 'on_the_way', 'delivered', 'cancelled')),
    reference       TEXT NOT NULL,
    created_at      TEXT NOT NULL
  );
  CREATE INDEX orders_user_idx ON orders (user_id, created_at);

  CREATE TABLE rides (
    id           TEXT PRIMARY KEY,
    user_id      TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    option_id    TEXT NOT NULL,
    ride_type    TEXT NOT NULL,
    from_address TEXT NOT NULL DEFAULT '',
    to_address   TEXT NOT NULL,
    distance_km  REAL NOT NULL,
    fare         INTEGER NOT NULL,
    eta          TEXT NOT NULL DEFAULT '',
    status       TEXT NOT NULL DEFAULT 'searching'
                 CHECK (status IN ('searching', 'assigned', 'completed', 'cancelled')),
    reference    TEXT NOT NULL,
    created_at   TEXT NOT NULL
  );
  CREATE INDEX rides_user_idx ON rides (user_id, created_at);

  CREATE TABLE favourites (
    user_id    TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    item_type  TEXT NOT NULL CHECK (item_type IN ('property', 'restaurant')),
    item_id    TEXT NOT NULL,
    created_at TEXT NOT NULL,
    PRIMARY KEY (user_id, item_type, item_id)
  );
  `,
  `
  -- The service provider side.
  CREATE TABLE provider_profiles (
    user_id       TEXT PRIMARY KEY REFERENCES users (id) ON DELETE CASCADE,
    business_name TEXT NOT NULL,
    category      TEXT NOT NULL DEFAULT 'Home Services',
    about         TEXT NOT NULL DEFAULT '',
    area          TEXT NOT NULL DEFAULT '',
    available     INTEGER NOT NULL DEFAULT 1,
    created_at    TEXT NOT NULL,
    updated_at    TEXT NOT NULL
  );

  CREATE TABLE provider_services (
    id          TEXT PRIMARY KEY,
    provider_id TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    name        TEXT NOT NULL,
    price       REAL NOT NULL CHECK (price > 0),
    minutes     INTEGER NOT NULL CHECK (minutes > 0),
    active      INTEGER NOT NULL DEFAULT 1,
    created_at  TEXT NOT NULL
  );
  CREATE INDEX provider_services_idx ON provider_services (provider_id);

  -- A customer's request for a provider's service. The provider's "jobs".
  CREATE TABLE service_requests (
    id            TEXT PRIMARY KEY,
    provider_id   TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    customer_id   TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    customer_name TEXT NOT NULL DEFAULT '',
    service_id    TEXT,
    service_name  TEXT NOT NULL,
    scheduled_for TEXT NOT NULL,
    address       TEXT NOT NULL,
    amount        REAL NOT NULL,
    notes         TEXT NOT NULL DEFAULT '',
    status        TEXT NOT NULL DEFAULT 'requested'
                  CHECK (status IN ('requested', 'accepted', 'in_progress', 'completed', 'declined', 'cancelled')),
    completed_at  TEXT,
    created_at    TEXT NOT NULL
  );
  CREATE INDEX service_requests_provider_idx ON service_requests (provider_id, status);
  CREATE INDEX service_requests_customer_idx ON service_requests (customer_id);

  CREATE TABLE provider_reviews (
    id            TEXT PRIMARY KEY,
    provider_id   TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    request_id    TEXT NOT NULL UNIQUE REFERENCES service_requests (id) ON DELETE CASCADE,
    customer_name TEXT NOT NULL DEFAULT '',
    rating        INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment       TEXT NOT NULL DEFAULT '',
    created_at    TEXT NOT NULL
  );
  CREATE INDEX provider_reviews_idx ON provider_reviews (provider_id);
  `,
];
