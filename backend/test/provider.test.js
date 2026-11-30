import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { startServer } from './helpers.js';

const inHours = (h) => new Date(Date.now() + h * 3_600_000).toISOString();

describe('provider side', () => {
  let s, pro, other, customer;
  before(async () => {
    s = await startServer();
    pro = await s.signIn('+919810000001', { role: 'provider' });
    other = await s.signIn('+919810000002', { role: 'provider' });
    customer = await s.signIn('+919810000003');
  });
  after(() => s.close());

  const P = (path, method = 'GET', body, who = pro) =>
    s.request(method, `/provider${path}`, { token: who.access_token, body });

  describe('access', () => {
    it('is closed to signed-out callers and to customers', async () => {
      assert.equal((await s.request('GET', '/provider/profile')).status, 401);
      const res = await s.request('GET', '/provider/profile', { token: customer.access_token });
      assert.equal(res.status, 403);
    });
  });

  describe('business profile', () => {
    it('is created on first use from the account name', async () => {
      const res = await P('/profile');
      assert.equal(res.status, 200);
      assert.match(res.body.business_name, /Tester 0001/);
      assert.equal(res.body.available, true);
      assert.equal(res.body.review_count, 0);
      assert.equal(res.body.rating, 0);
    });

    it('can be edited, partially', async () => {
      const res = await P('/profile', 'PATCH', { business_name: 'Tripathi Home Care', area: 'Rajnagar' });
      assert.equal(res.body.business_name, 'Tripathi Home Care');
      assert.equal(res.body.area, 'Rajnagar');
      assert.equal(res.body.category, 'Home Services');
      assert.equal((await P('/profile', 'PATCH', { business_name: '' })).status, 422);
    });

    it('goes offline and back', async () => {
      assert.deepEqual((await P('/availability', 'PATCH', { available: false })).body, { available: false });
      assert.equal((await P('/profile')).body.available, false);
      await P('/availability', 'PATCH', { available: true });
      assert.equal((await P('/availability', 'PATCH', { available: 'yes' })).status, 422);
    });
  });

  describe('services', () => {
    it('adds, edits, switches off and deletes', async () => {
      const added = await P('/services', 'POST', { name: 'Pipe leak repair', price: 450, minutes: 60 });
      assert.equal(added.status, 201);
      assert.equal(added.body.active, true);

      const edited = await P(`/services/${added.body.id}`, 'PATCH', { price: 500, active: false });
      assert.equal(edited.body.price, 500);
      assert.equal(edited.body.active, false);
      assert.equal(edited.body.name, 'Pipe leak repair');

      assert.equal((await P('/services')).body.length, 1);
      assert.equal((await P(`/services/${added.body.id}`, 'DELETE')).status, 204);
      assert.equal((await P('/services')).body.length, 0);
    });

    it('validates price and duration', async () => {
      for (const bad of [
        { name: '', price: 10, minutes: 10 },
        { name: 'x', price: 0, minutes: 10 },
        { name: 'x', price: -5, minutes: 10 },
        { name: 'x', price: 10, minutes: 0 },
        { name: 'x', price: 10, minutes: 1.5 },
        { name: 'x', price: '10', minutes: 10 },
      ]) {
        assert.equal((await P('/services', 'POST', bad)).status, 422, JSON.stringify(bad));
      }
    });

    it('keeps one provider out of another’s services', async () => {
      const mine = (await P('/services', 'POST', { name: 'Mine', price: 100, minutes: 30 })).body;
      assert.equal((await P(`/services/${mine.id}`, 'PATCH', { price: 1 }, other)).status, 404);
      assert.equal((await P(`/services/${mine.id}`, 'DELETE', undefined, other)).status, 404);
      assert.deepEqual((await P('/services', 'GET', undefined, other)).body, []);
      await P(`/services/${mine.id}`, 'DELETE');
    });
  });

  describe('a job from request to payment to review', () => {
    let service, job;
    before(async () => {
      service = (await P('/services', 'POST', { name: 'Fan installation', price: 300, minutes: 45 })).body;
    });

    const request = (over = {}, who = customer) => s.request('POST', '/service-requests', {
      token: who.access_token,
      body: {
        provider_id: pro.user.id, service_id: service.id, scheduled_for: inHours(4),
        address: 'B-14, Diya Green City', notes: 'Second floor', ...over,
      },
    });

    it('the provider is discoverable by customers, with only active services', async () => {
      const res = await s.request('GET', '/marketplace/providers');
      assert.equal(res.status, 200);
      const mine = res.body.find((p) => p.id === pro.user.id);
      assert.ok(mine);
      assert.deepEqual(mine.services.map((x) => x.name), ['Fan installation']);
      assert.equal(res.body.find((p) => p.id === other.user.id), undefined); // no services yet
    });

    it('a customer requests it; the price comes from the service, not the client', async () => {
      const res = await request({ amount: 1 });
      assert.equal(res.status, 201);
      job = res.body;
      assert.equal(job.status, 'requested');
      assert.equal(job.amount, 300);
      assert.equal(job.service_name, 'Fan installation');
      assert.match(job.customer_name, /Tester|^$/);
    });

    it('the request lands in the provider’s jobs, not anyone else’s', async () => {
      assert.deepEqual((await P('/jobs')).body.map((j) => j.id), [job.id]);
      assert.deepEqual((await P('/jobs', 'GET', undefined, other)).body, []);
      assert.equal((await P('/jobs?status=accepted')).body.length, 0);
      assert.equal((await P('/jobs?status=requested,accepted')).body.length, 1);
    });

    it('rejects bad requests', async () => {
      assert.equal((await request({ provider_id: pro.user.id }, pro)).status, 403); // own service
      assert.equal((await request({ service_id: 'nope' })).status, 404);
      assert.equal((await request({ provider_id: 'nope' })).status, 404);
      assert.equal((await request({ scheduled_for: '2020-01-01T00:00:00Z' })).status, 422);
      assert.equal((await request({ scheduled_for: 'tomorrow' })).status, 422);
      assert.equal((await request({ address: '' })).status, 422);
      assert.equal((await s.request('POST', '/service-requests', { body: {} })).status, 401);
    });

    it('will not move a job through steps out of order', async () => {
      for (const action of ['start', 'complete']) {
        const res = await P(`/jobs/${job.id}/${action}`, 'POST');
        assert.equal(res.status, 409, action);
        assert.match(res.body.message, /requested/);
      }
    });

    it('another provider cannot touch it', async () => {
      assert.equal((await P(`/jobs/${job.id}/accept`, 'POST', undefined, other)).status, 404);
    });

    it('accept → start → complete, each only once', async () => {
      assert.equal((await P(`/jobs/${job.id}/accept`, 'POST')).body.status, 'accepted');
      assert.equal((await P(`/jobs/${job.id}/accept`, 'POST')).status, 409);
      assert.equal((await P(`/jobs/${job.id}/start`, 'POST')).body.status, 'in_progress');
      const done = await P(`/jobs/${job.id}/complete`, 'POST');
      assert.equal(done.body.status, 'completed');
      assert.ok(done.body.completed_at);
      assert.equal((await P(`/jobs/${job.id}/complete`, 'POST')).status, 409);
      assert.equal((await P(`/jobs/${job.id}/decline`, 'POST')).status, 409);
    });

    it('earnings count the completed job, today, in the right day', async () => {
      const e = (await P('/earnings')).body;
      assert.equal(e.total, 300);
      assert.equal(e.jobs_completed, 1);
      assert.equal(e.today, 300);
      assert.equal(e.last_7_days.length, 7);
      assert.equal(e.last_7_days.at(-1).amount, 300);
      assert.equal(e.last_7_days.slice(0, 6).every((d) => d.amount === 0), true);
      assert.equal(e.recent[0].id, job.id);
    });

    it('earnings respect the provider’s own timezone', async () => {
      // Pick an offset that puts the provider on a different calendar day
      // than UTC right now, so the test fails if the offset is ignored.
      const offset = new Date().getUTCHours() >= 10 ? 840 : -840;
      const localDay = new Date(Date.now() + offset * 60_000).toISOString().slice(0, 10);
      const utcDay = new Date().toISOString().slice(0, 10);
      assert.notEqual(localDay, utcDay);

      const shifted = (await P(`/earnings?tz_offset_minutes=${offset}`)).body;
      assert.equal(shifted.total, 300);
      assert.equal(shifted.last_7_days.at(-1).date, localDay);
      assert.equal(shifted.last_7_days.at(-1).amount, 300);
      assert.equal(shifted.today, 300);

      const utc = (await P('/earnings')).body;
      assert.equal(utc.last_7_days.at(-1).date, utcDay);
      assert.equal((await P('/earnings?tz_offset_minutes=99999')).status, 422);
    });

    it('declining earns nothing', async () => {
      const second = (await request()).body;
      assert.equal((await P(`/jobs/${second.id}/decline`, 'POST')).body.status, 'declined');
      assert.equal((await P('/earnings')).body.total, 300);
    });

    it('the customer sees their own requests, and can cancel before work starts', async () => {
      const third = (await request()).body;
      const mine = (await s.request('GET', '/service-requests', { token: customer.access_token })).body;
      assert.ok(mine.some((m) => m.id === third.id));
      assert.equal(mine[0].provider_id, pro.user.id);

      const cancelled = await s.request('POST', `/service-requests/${third.id}/cancel`, { token: customer.access_token });
      assert.equal(cancelled.body.status, 'cancelled');
      assert.equal((await s.request('POST', `/service-requests/${third.id}/cancel`, { token: customer.access_token })).status, 409);
      // and the provider cannot then accept it
      assert.equal((await P(`/jobs/${third.id}/accept`, 'POST')).status, 409);
      assert.equal((await s.request('POST', `/service-requests/${third.id}/cancel`, { token: other.access_token })).status, 404);
    });

    it('a completed job cannot be cancelled', async () => {
      const res = await s.request('POST', `/service-requests/${job.id}/cancel`, { token: customer.access_token });
      assert.equal(res.status, 409);
    });

    it('only the customer who booked can review, once, after completion', async () => {
      const fresh = (await request()).body;
      const early = await s.request('POST', `/service-requests/${fresh.id}/review`, {
        token: customer.access_token, body: { rating: 5 },
      });
      assert.equal(early.status, 409);

      const review = (rating, who = customer) => s.request('POST', `/service-requests/${job.id}/review`, {
        token: who.access_token, body: { rating, comment: 'Great work' },
      });
      assert.equal((await review(6)).status, 422);
      assert.equal((await review(0)).status, 422);
      assert.equal((await review(5, other)).status, 404);
      assert.equal((await review(4)).status, 201);
      assert.equal((await review(5)).status, 409);
    });

    it('the review feeds the provider’s rating', async () => {
      const res = await P('/reviews');
      assert.equal(res.body.count ?? res.body.review_count, 1);
      assert.equal(res.body.rating, 4);
      assert.equal(res.body.reviews[0].comment, 'Great work');
      assert.equal((await P('/profile')).body.rating, 4);
      const listing = (await s.request('GET', `/marketplace/providers/${pro.user.id}`)).body;
      assert.equal(listing.rating, 4);
      assert.equal(listing.reviews.length, 1);
    });

    it('an offline provider takes no new requests and drops off the list', async () => {
      await P('/availability', 'PATCH', { available: false });
      assert.equal((await request()).status, 409);
      const list = (await s.request('GET', '/marketplace/providers')).body;
      assert.equal(list.find((p) => p.id === pro.user.id), undefined);
      await P('/availability', 'PATCH', { available: true });
    });

    it('a service switched off cannot be booked', async () => {
      await P(`/services/${service.id}`, 'PATCH', { active: false });
      assert.equal((await request()).status, 404);
      await P(`/services/${service.id}`, 'PATCH', { active: true });
    });
  });

  it('a 404 for a provider that does not exist', async () => {
    assert.equal((await s.request('GET', '/marketplace/providers/nobody')).status, 404);
  });
});
