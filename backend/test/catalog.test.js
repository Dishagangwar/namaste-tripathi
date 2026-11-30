import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { startServer } from './helpers.js';

describe('catalogue and config', () => {
  let s;
  before(async () => { s = await startServer(); });
  after(() => s.close());

  it('serves every collection the app reads, in the app’s wire format', async () => {
    const expected = { restaurants: 6, hotels: 5, properties: 8, providers: 8, offers: 4, coupons: 3 };
    for (const [kind, count] of Object.entries(expected)) {
      const res = await s.request('GET', `/catalog/${kind}`);
      assert.equal(res.status, 200, kind);
      assert.equal(res.body.length, count, kind);
    }
    const [restaurant] = (await s.request('GET', '/catalog/restaurants')).body;
    for (const key of ['id', 'name', 'cuisine', 'rating', 'delivery_time', 'cost_for_two',
      'image', 'tags', 'free_delivery', 'badge', 'menu']) {
      assert.ok(key in restaurant, `restaurant.${key}`);
    }
    assert.ok(restaurant.menu.length > 0);
    assert.ok('is_veg' in restaurant.menu[0]);

    const [hotel] = (await s.request('GET', '/catalog/hotels')).body;
    assert.ok('price_per_night' in hotel && 'discount_percent' in hotel);
    const [provider] = (await s.request('GET', '/catalog/providers')).body;
    assert.ok(Array.isArray(provider.expertise) && Array.isArray(provider.reviews_list));
  });

  it('keeps the catalogue in its original order', async () => {
    const { body } = await s.request('GET', '/catalog/restaurants');
    assert.equal(body[0].id, 'r1');
  });

  it('looks an item up by id, and 404s on an unknown kind or id', async () => {
    assert.equal((await s.request('GET', '/catalog/restaurants/r1')).body.id, 'r1');
    assert.equal((await s.request('GET', '/catalog/coupons/SAVE20')).body.code, 'SAVE20');
    assert.equal((await s.request('GET', '/catalog/restaurants/nope')).status, 404);
    assert.equal((await s.request('GET', '/catalog/widgets')).status, 404);
  });

  it('serves the config with the tiles flagged as the app expects', async () => {
    const { status, body } = await s.request('GET', '/config');
    assert.equal(status, 200);
    assert.ok(body.categories.some((c) => c.is_wide === true));
    assert.ok(body.categories.some((c) => c.is_wide === false));
    assert.ok(body.ride_options.length > 0 && body.saved_places.length > 0);
    assert.ok(typeof body.traveler_tip === 'string');
    assert.ok(Array.isArray(body.filters.cuisine));
  });

  it('allows caching of public content', async () => {
    const res = await s.request('GET', '/catalog/offers');
    assert.match(res.headers.get('cache-control'), /max-age=60/);
  });

  it('answers errors as { message }, and rejects bad JSON cleanly', async () => {
    const res = await s.request('GET', '/nope');
    assert.equal(res.status, 404);
    assert.ok(typeof res.body.message === 'string');

    const bad = await fetch(`${s.url}/auth/otp`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{oops',
    });
    assert.equal(bad.status, 400);
    assert.match((await bad.json()).message, /not valid JSON/);
  });

  it('reports health', async () => {
    const res = await s.request('GET', '/health');
    assert.equal(res.body.status, 'ok');
  });

  it('sends security headers and hides the framework', async () => {
    const res = await s.request('GET', '/health');
    assert.equal(res.headers.get('x-powered-by'), null);
    assert.ok(res.headers.get('x-content-type-options'));
  });
});
