import { Router } from 'express';
import { nowIso } from '../db.js';
import { conflict, forbidden, invalid, notFound } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { jobRow, reviewRow, serviceRow } from '../lib/serializers.js';
import { parse, text, z } from '../lib/validate.js';
import { profileView } from './provider.js';

const requestBody = z.object({
  provider_id: text(80, { min: 1 }),
  service_id: text(80, { min: 1 }),
  scheduled_for: z.iso.datetime({ offset: true }),
  address: text(300, { min: 1 }),
  notes: text(500).default(''),
});

const reviewBody = z.object({
  rating: z.number().int().min(1).max(5),
  comment: text(500).default(''),
});

/**
 * What customers use to find a real provider and ask them for work. A
 * request lands in that provider's jobs.
 */
export function marketplaceRoutes({ db, auth }) {
  const r = Router();

  const servicesOf = (providerId) =>
    db
      .prepare('SELECT * FROM provider_services WHERE provider_id = ? AND active = 1 ORDER BY created_at, rowid')
      .all(providerId)
      .map(serviceRow);

  const listing = (profile) => ({
    id: profile.user_id,
    ...profileView(db, profile),
    services: servicesOf(profile.user_id),
  });

  // Public: anyone can browse who is available.
  r.get('/marketplace/providers', (_req, res) => {
    const rows = db
      .prepare(
        `SELECT p.* FROM provider_profiles p
         WHERE p.available = 1
           AND EXISTS (SELECT 1 FROM provider_services s WHERE s.provider_id = p.user_id AND s.active = 1)
         ORDER BY p.business_name`,
      )
      .all();
    res.json(rows.map(listing));
  });

  r.get('/marketplace/providers/:id', (req, res) => {
    const profile = db
      .prepare('SELECT * FROM provider_profiles WHERE user_id = ?')
      .get(req.params.id);
    if (!profile) throw notFound('Provider not found');
    const reviews = db
      .prepare('SELECT * FROM provider_reviews WHERE provider_id = ? ORDER BY created_at DESC LIMIT 20')
      .all(profile.user_id);
    res.json({ ...listing(profile), reviews: reviews.map(reviewRow) });
  });

  // Signed in from here on.
  r.post('/service-requests', auth, (req, res) => {
    const b = parse(requestBody, req.body);
    if (b.provider_id === req.user.id) throw forbidden('You cannot book your own service');
    if (Date.parse(b.scheduled_for) < Date.now() - 5 * 60_000) {
      throw invalid('scheduled_for: choose a time that is not in the past');
    }

    const profile = db
      .prepare('SELECT * FROM provider_profiles WHERE user_id = ?')
      .get(b.provider_id);
    if (!profile) throw notFound('Provider not found');
    if (!profile.available) throw conflict('This provider is not taking requests right now');

    const service = db
      .prepare('SELECT * FROM provider_services WHERE id = ? AND provider_id = ? AND active = 1')
      .get(b.service_id, b.provider_id);
    if (!service) throw notFound('That service is not offered');

    const id = newId('sr');
    db.prepare(
      `INSERT INTO service_requests (id, provider_id, customer_id, customer_name, service_id,
         service_name, scheduled_for, address, amount, notes, status, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'requested', ?)`,
    ).run(
      id, b.provider_id, req.user.id, req.user.full_name, service.id, service.name,
      b.scheduled_for, b.address, service.price, b.notes, nowIso(),
    );
    res.status(201).json(jobRow(db.prepare('SELECT * FROM service_requests WHERE id = ?').get(id)));
  });

  r.get('/service-requests', auth, (req, res) => {
    const rows = db
      .prepare(
        `SELECT q.*, p.business_name FROM service_requests q
         LEFT JOIN provider_profiles p ON p.user_id = q.provider_id
         WHERE q.customer_id = ? ORDER BY q.created_at DESC, q.rowid DESC LIMIT 100`,
      )
      .all(req.user.id);
    res.json(rows.map((q) => ({ ...jobRow(q), provider_id: q.provider_id, business_name: q.business_name })));
  });

  const ownRequest = (req) => {
    const q = db
      .prepare('SELECT * FROM service_requests WHERE id = ? AND customer_id = ?')
      .get(req.params.id, req.user.id);
    if (!q) throw notFound('Request not found');
    return q;
  };

  r.post('/service-requests/:id/cancel', auth, (req, res) => {
    const q = ownRequest(req);
    const done = db
      .prepare(
        `UPDATE service_requests SET status = 'cancelled'
         WHERE id = ? AND status IN ('requested', 'accepted')`,
      )
      .run(q.id);
    if (done.changes === 0) {
      throw conflict(`A request that is ${q.status.replace('_', ' ')} cannot be cancelled`);
    }
    res.json(jobRow(db.prepare('SELECT * FROM service_requests WHERE id = ?').get(q.id)));
  });

  r.post('/service-requests/:id/review', auth, (req, res) => {
    const q = ownRequest(req);
    const b = parse(reviewBody, req.body);
    if (q.status !== 'completed') throw conflict('You can review a job once it is completed');
    if (db.prepare('SELECT 1 FROM provider_reviews WHERE request_id = ?').get(q.id)) {
      throw conflict('You have already reviewed this job');
    }
    const id = newId('rv');
    db.prepare(
      `INSERT INTO provider_reviews (id, provider_id, request_id, customer_name, rating, comment, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
    ).run(id, q.provider_id, q.id, req.user.full_name, b.rating, b.comment, nowIso());
    res.status(201).json(reviewRow(db.prepare('SELECT * FROM provider_reviews WHERE id = ?').get(id)));
  });

  return r;
}
