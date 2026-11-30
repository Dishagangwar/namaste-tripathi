import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { orderStatus, rideStatus } from '../src/lib/lifecycle.js';
import { loadConfig } from '../src/config.js';
import { startServer } from './helpers.js';

describe('profile', () => {
  let s, a;
  before(async () => { s = await startServer(); a = await s.signIn('+919800000001'); });
  after(() => s.close());

  it('returns the columns the app reads', async () => {
    const { body } = await s.request('GET', '/profile', { token: a.access_token });
    for (const k of ['id', 'full_name', 'role', 'location_label', 'address', 'phone']) {
      assert.ok(k in body, k);
    }
    assert.equal(body.role, 'user');
  });

  it('saves the fields the app sends and returns the result', async () => {
    const res = await s.request('PATCH', '/profile', {
      token: a.access_token,
      body: { full_name: '  Darsh  ', role: 'provider', location_label: 'Work', address: '12 Park Road' },
    });
    assert.equal(res.status, 200);
    assert.equal(res.body.full_name, 'Darsh');
    assert.equal(res.body.role, 'provider');
    const again = await s.request('GET', '/profile', { token: a.access_token });
    assert.equal(again.body.address, '12 Park Road');
  });

  it('a partial update leaves the other fields alone', async () => {
    await s.request('PATCH', '/profile', { token: a.access_token, body: { location_label: 'Home' } });
    const { body } = await s.request('GET', '/profile', { token: a.access_token });
    assert.equal(body.full_name, 'Darsh');
    assert.equal(body.location_label, 'Home');
  });

  it('rejects an invalid role or empty name', async () => {
    assert.equal((await s.request('PATCH', '/profile', { token: a.access_token, body: { role: 'admin' } })).status, 422);
    assert.equal((await s.request('PATCH', '/profile', { token: a.access_token, body: { full_name: '   ' } })).status, 422);
  });

  it('cannot change fields it does not own', async () => {
    await s.request('PATCH', '/profile', { token: a.access_token, body: { id: 'hacked', phone: '+1000' } });
    const { body } = await s.request('GET', '/profile', { token: a.access_token });
    assert.equal(body.id, a.user.id);
    assert.equal(body.phone, '+919800000001');
  });
});

describe('bookings', () => {
  let s, a, b;
  before(async () => {
    s = await startServer();
    a = await s.signIn('+919800000002');
    b = await s.signIn('+919800000003');
  });
  after(() => s.close());

  const booking = { title: 'Taj Palace', subtitle: '2 nights', kind: 'Hotel', when_label: 'Nov 21, 2026 • 8:35 PM', status: 'confirmed', image: 'assets/images/hotel1.jpg', location: 'Mumbai' };

  it('stores a booking and stamps an id and reference', async () => {
    const res = await s.request('POST', '/bookings', { token: a.access_token, body: booking });
    assert.equal(res.status, 201);
    assert.ok(res.body.id);
    assert.match(res.body.reference, /^#BK-\d{6}$/);
    assert.equal(res.body.title, 'Taj Palace');
  });

  it('lists newest first, only the caller’s own', async () => {
    await s.request('POST', '/bookings', { token: a.access_token, body: { ...booking, title: 'Second' } });
    const mine = (await s.request('GET', '/bookings', { token: a.access_token })).body;
    assert.deepEqual(mine.map((x) => x.title), ['Second', 'Taj Palace']);
    assert.deepEqual((await s.request('GET', '/bookings', { token: b.access_token })).body, []);
  });

  it('requires sign-in and a title', async () => {
    assert.equal((await s.request('GET', '/bookings')).status, 401);
    assert.equal((await s.request('POST', '/bookings', { token: a.access_token, body: { kind: 'Hotel' } })).status, 422);
    assert.equal((await s.request('POST', '/bookings', { token: a.access_token, body: { ...booking, status: 'bogus' } })).status, 422);
  });
});

describe('favourites', () => {
  let s, a, b;
  before(async () => { s = await startServer(); a = await s.signIn('+919800000004'); b = await s.signIn('+919800000005'); });
  after(() => s.close());

  it('starts empty and keeps each user’s own list', async () => {
    assert.deepEqual((await s.request('GET', '/favourites', { token: a.access_token })).body, { property: [], restaurant: [] });
    await s.request('POST', '/favourites', { token: a.access_token, body: { item_type: 'property', item_id: 'pr2' } });
    assert.deepEqual((await s.request('GET', '/favourites', { token: b.access_token })).body.property, []);
  });

  it('adds, is idempotent, and removes (204)', async () => {
    const body = { item_type: 'restaurant', item_id: 'r1' };
    assert.equal((await s.request('POST', '/favourites', { token: a.access_token, body })).status, 201);
    assert.equal((await s.request('POST', '/favourites', { token: a.access_token, body })).status, 201);
    assert.deepEqual((await s.request('GET', '/favourites', { token: a.access_token })).body.restaurant, ['r1']);
    assert.equal((await s.request('DELETE', '/favourites', { token: a.access_token, body })).status, 204);
    assert.deepEqual((await s.request('GET', '/favourites', { token: a.access_token })).body.restaurant, []);
  });

  it('refuses something that is not in the catalogue, or a bad type', async () => {
    assert.equal((await s.request('POST', '/favourites', { token: a.access_token, body: { item_type: 'property', item_id: 'nope' } })).status, 422);
    assert.equal((await s.request('POST', '/favourites', { token: a.access_token, body: { item_type: 'hotel', item_id: 'h1' } })).status, 422);
  });
});

describe('orders', () => {
  let s, a, b, r1, item;
  before(async () => {
    s = await startServer();
    a = await s.signIn('+919800000006');
    b = await s.signIn('+919800000007');
    r1 = (await s.request('GET', '/catalog/restaurants/r1')).body;
    item = r1.menu[0];
  });
  after(() => s.close());

  const place = (token, over = {}) => s.request('POST', '/orders', {
    token,
    body: { restaurant_id: 'r1', lines: [{ item_id: item.id, quantity: 2 }], payment_method: 'gpay', ...over },
  });

  it('prices the order itself: subtotal, ₹50 delivery, 9% tax', async () => {
    const res = await place(a.access_token);
    assert.equal(res.status, 201);
    const subtotal = item.price * 2;
    assert.equal(res.body.subtotal, subtotal);
    assert.equal(res.body.delivery_fee, 50);
    assert.equal(res.body.taxes, Math.round(subtotal * 0.09));
    assert.equal(res.body.total, subtotal + 50 + Math.round(subtotal * 0.09));
    assert.equal(res.body.status, 'placed');
    assert.match(res.body.reference, /^#NT-\d{6}$/);
    assert.equal(res.body.restaurant_name, r1.name);
    assert.deepEqual(res.body.lines, [{ item_id: item.id, name: item.name, quantity: 2, price: item.price }]);
  });

  it('ignores prices and totals the client claims', async () => {
    const res = await s.request('POST', '/orders', {
      token: a.access_token,
      body: {
        restaurant_id: 'r1', payment_method: 'cod',
        lines: [{ item_id: item.id, quantity: 1, price: 1, name: 'Free food' }],
        subtotal: 1, delivery_fee: 0, taxes: 0, discount: 0, status: 'delivered',
      },
    });
    assert.equal(res.status, 201);
    assert.equal(res.body.subtotal, item.price);
    assert.equal(res.body.status, 'placed');
    assert.equal(res.body.lines[0].name, item.name);
  });

  it('merges repeated lines and rejects unknown items or restaurants', async () => {
    const merged = await place(a.access_token, { lines: [{ item_id: item.id, quantity: 1 }, { item_id: item.id, quantity: 2 }] });
    assert.equal(merged.body.lines[0].quantity, 3);
    assert.equal((await place(a.access_token, { lines: [{ item_id: 'zzz', quantity: 1 }] })).status, 422);
    assert.equal((await place(a.access_token, { restaurant_id: 'nope' })).status, 422);
    assert.equal((await place(a.access_token, { lines: [] })).status, 422);
    assert.equal((await place(a.access_token, { lines: [{ item_id: item.id, quantity: 0 }] })).status, 422);
    assert.equal((await place(a.access_token, { payment_method: 'bitcoin' })).status, 422);
  });

  it('applies a coupon, and enforces its minimum', async () => {
    // WELCOME50: flat ₹50, no minimum
    const ok = await place(a.access_token, { coupon_code: 'WELCOME50' });
    assert.equal(ok.body.discount, 50);
    assert.equal(ok.body.coupon_code, 'WELCOME50');
    // SAVE20: 20% above ₹300
    const big = r1.menu.find((m) => m.price * 2 >= 300) ?? item;
    const pct = await place(a.access_token, { lines: [{ item_id: big.id, quantity: 4 }], coupon_code: 'SAVE20' });
    assert.equal(pct.body.discount, Math.round(big.price * 4 * 0.2 * 100) / 100);
    // FREEDEL needs ₹500
    const small = await s.request('POST', '/orders', {
      token: a.access_token,
      body: { restaurant_id: 'r1', payment_method: 'gpay', lines: [{ item_id: item.id, quantity: 1 }], coupon_code: 'FREEDEL' },
    });
    assert.equal(small.status, 422);
    assert.equal((await place(a.access_token, { coupon_code: 'NOPE' })).status, 422);
  });

  it('FREEDEL removes the delivery fee once the minimum is met', async () => {
    const res = await place(a.access_token, { lines: [{ item_id: item.id, quantity: 10 }], coupon_code: 'FREEDEL' });
    assert.equal(res.status, 201);
    assert.equal(res.body.delivery_fee, 0);
  });

  it('a stale basket total is caught with 409 and the real figure', async () => {
    const res = await place(a.access_token, { total: 1 });
    assert.equal(res.status, 409);
    assert.ok(res.body.expected_total > 1);
    const ok = await place(a.access_token, { total: res.body.expected_total });
    assert.equal(ok.status, 201);
  });

  it('lists newest first and only your own; others get 404 on a lookup', async () => {
    const mine = (await s.request('GET', '/orders', { token: a.access_token })).body;
    assert.ok(mine.length >= 2);
    assert.ok(mine[0].created_at >= mine.at(-1).created_at);
    assert.deepEqual((await s.request('GET', '/orders', { token: b.access_token })).body, []);
    assert.equal((await s.request('GET', `/orders/${mine[0].id}`, { token: b.access_token })).status, 404);
    assert.equal((await s.request('GET', `/orders/${mine[0].id}`, { token: a.access_token })).status, 200);
  });

  it('can be cancelled while placed, and only once', async () => {
    const o = (await place(a.access_token)).body;
    const cancelled = await s.request('POST', `/orders/${o.id}/cancel`, { token: a.access_token });
    assert.equal(cancelled.body.status, 'cancelled');
    assert.equal((await s.request('POST', `/orders/${o.id}/cancel`, { token: a.access_token })).status, 409);
    assert.equal((await s.request('POST', `/orders/${o.id}/cancel`, { token: b.access_token })).status, 404);
    const read = await s.request('GET', `/orders/${o.id}`, { token: a.access_token });
    assert.equal(read.body.status, 'cancelled');
  });

  it('requires sign-in', async () => {
    assert.equal((await s.request('POST', '/orders', { body: {} })).status, 401);
  });
});

describe('order and ride lifecycle', () => {
  const config = loadConfig({ NODE_ENV: 'test', JWT_SECRET: 'x'.repeat(40) });
  const created = '2026-11-30T12:00:00.000Z';
  const at = (min) => Date.parse(created) + min * 60_000;

  it('moves an order forward with time', () => {
    const o = { status: 'placed', created_at: created };
    assert.equal(orderStatus(o, config, at(0)), 'placed');
    assert.equal(orderStatus(o, config, at(2)), 'preparing');
    assert.equal(orderStatus(o, config, at(15)), 'on_the_way');
    assert.equal(orderStatus(o, config, at(35)), 'delivered');
  });

  it('never revives a cancelled order', () => {
    assert.equal(orderStatus({ status: 'cancelled', created_at: created }, config, at(500)), 'cancelled');
  });

  it('moves a ride forward with time', () => {
    const r = { status: 'searching', created_at: created };
    assert.equal(rideStatus(r, config, at(0)), 'searching');
    assert.equal(rideStatus(r, config, at(0.5)), 'assigned');
    assert.equal(rideStatus(r, config, at(25)), 'completed');
    assert.equal(rideStatus({ ...r, status: 'cancelled' }, config, at(25)), 'cancelled');
  });
});

describe('rides', () => {
  let s, a, b, bike;
  before(async () => {
    s = await startServer();
    a = await s.signIn('+919800000008');
    b = await s.signIn('+919800000009');
    bike = (await s.request('GET', '/config')).body.ride_options.find((o) => o.id === 'bike');
  });
  after(() => s.close());

  const book = (token, over = {}) => s.request('POST', '/rides', {
    token,
    body: { option_id: 'bike', from_address: 'Home', to_address: 'Sector 62, Noida', distance_km: 7.4, ...over },
  });

  it('works out the fare itself: per-km price plus ₹15', async () => {
    const res = await book(a.access_token);
    assert.equal(res.status, 201);
    assert.equal(res.body.fare, Math.round(bike.price_per_km * 7.4) + 15);
    assert.equal(res.body.status, 'searching');
    assert.equal(res.body.ride_type, bike.title);
    assert.equal(res.body.eta, bike.eta);
    assert.match(res.body.reference, /^#RD-\d{6}$/);
  });

  it('accepts the app’s own quote, and 409s on a stale one', async () => {
    const fare = Math.round(bike.price_per_km * 7.4) + 15;
    assert.equal((await book(a.access_token, { fare })).status, 201);
    const stale = await book(a.access_token, { fare: 5 });
    assert.equal(stale.status, 409);
    assert.equal(stale.body.expected_fare, fare);
  });

  it('validates the destination, distance and ride type', async () => {
    assert.equal((await book(a.access_token, { to_address: '  ' })).status, 422);
    assert.equal((await book(a.access_token, { distance_km: 0 })).status, 422);
    assert.equal((await book(a.access_token, { distance_km: 5000 })).status, 422);
    assert.equal((await book(a.access_token, { option_id: 'rocket' })).status, 422);
  });

  it('lists only your own, and can cancel', async () => {
    const ride = (await book(a.access_token)).body;
    assert.deepEqual((await s.request('GET', '/rides', { token: b.access_token })).body, []);
    assert.equal((await s.request('POST', `/rides/${ride.id}/cancel`, { token: b.access_token })).status, 404);
    const cancelled = await s.request('POST', `/rides/${ride.id}/cancel`, { token: a.access_token });
    assert.equal(cancelled.body.status, 'cancelled');
    assert.equal((await s.request('POST', `/rides/${ride.id}/cancel`, { token: a.access_token })).status, 409);
  });
});
