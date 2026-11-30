import { Router } from 'express';
import { requireRole } from '../auth/middleware.js';
import { nowIso } from '../db.js';
import { conflict, notFound } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { jobRow, reviewRow, serviceRow } from '../lib/serializers.js';
import { parse, text, z } from '../lib/validate.js';

const businessPatch = z.object({
  business_name: text(80, { min: 1 }).optional(),
  category: text(60, { min: 1 }).optional(),
  about: text(500).optional(),
  area: text(200).optional(),
});

const serviceBody = z.object({
  name: text(80, { min: 1 }),
  price: z.number().positive().max(1_000_000),
  minutes: z.number().int().min(1).max(1440),
  active: z.boolean().default(true),
});

/** What a job can do next: [allowed current states, new state]. */
const TRANSITIONS = {
  accept: [['requested'], 'accepted'],
  decline: [['requested'], 'declined'],
  start: [['accepted'], 'in_progress'],
  complete: [['in_progress'], 'completed'],
};

/** The provider's row, created on first use from the account's name. */
export function ensureProviderProfile(db, user) {
  const now = nowIso();
  db.prepare(
    `INSERT OR IGNORE INTO provider_profiles (user_id, business_name, created_at, updated_at)
     VALUES (?, ?, ?, ?)`,
  ).run(user.id, user.full_name ? `${user.full_name}'s services` : 'My business', now, now);
  return db.prepare('SELECT * FROM provider_profiles WHERE user_id = ?').get(user.id);
}

export function ratingSummary(db, providerId) {
  const row = db
    .prepare('SELECT COUNT(*) AS n, AVG(rating) AS avg FROM provider_reviews WHERE provider_id = ?')
    .get(providerId);
  return { review_count: row.n, rating: row.n ? Math.round(row.avg * 10) / 10 : 0 };
}

export function profileView(db, profile) {
  return {
    business_name: profile.business_name,
    category: profile.category,
    about: profile.about,
    area: profile.area,
    available: Boolean(profile.available),
    ...ratingSummary(db, profile.user_id),
  };
}

export function providerRoutes({ db, auth }) {
  const r = Router();
  r.use(auth, requireRole('provider'));

  // ---------------------------------------------------------------- profile
  r.get('/profile', (req, res) => {
    res.json(profileView(db, ensureProviderProfile(db, req.user)));
  });

  r.patch('/profile', (req, res) => {
    const c = parse(businessPatch, req.body);
    const current = ensureProviderProfile(db, req.user);
    const next = { ...current, ...c };
    db.prepare(
      `UPDATE provider_profiles SET business_name = ?, category = ?, about = ?, area = ?,
         updated_at = ? WHERE user_id = ?`,
    ).run(next.business_name, next.category, next.about, next.area, nowIso(), req.user.id);
    res.json(profileView(db, db.prepare('SELECT * FROM provider_profiles WHERE user_id = ?').get(req.user.id)));
  });

  r.patch('/availability', (req, res) => {
    const { available } = parse(z.object({ available: z.boolean() }), req.body);
    ensureProviderProfile(db, req.user);
    db.prepare('UPDATE provider_profiles SET available = ?, updated_at = ? WHERE user_id = ?')
      .run(available ? 1 : 0, nowIso(), req.user.id);
    res.json({ available });
  });

  // --------------------------------------------------------------- services
  const ownService = (req) => {
    const s = db
      .prepare('SELECT * FROM provider_services WHERE id = ? AND provider_id = ?')
      .get(req.params.id, req.user.id);
    if (!s) throw notFound('Service not found');
    return s;
  };

  r.get('/services', (req, res) => {
    const rows = db
      .prepare('SELECT * FROM provider_services WHERE provider_id = ? ORDER BY created_at, rowid')
      .all(req.user.id);
    res.json(rows.map(serviceRow));
  });

  r.post('/services', (req, res) => {
    const s = parse(serviceBody, req.body);
    const id = newId('svc');
    db.prepare(
      `INSERT INTO provider_services (id, provider_id, name, price, minutes, active, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
    ).run(id, req.user.id, s.name, s.price, s.minutes, s.active ? 1 : 0, nowIso());
    res.status(201).json(serviceRow(db.prepare('SELECT * FROM provider_services WHERE id = ?').get(id)));
  });

  r.patch('/services/:id', (req, res) => {
    const current = ownService(req);
    const c = parse(serviceBody.partial(), req.body);
    const next = { ...current, ...c, active: c.active === undefined ? current.active : (c.active ? 1 : 0) };
    db.prepare(
      'UPDATE provider_services SET name = ?, price = ?, minutes = ?, active = ? WHERE id = ?',
    ).run(next.name, next.price, next.minutes, next.active, current.id);
    res.json(serviceRow(db.prepare('SELECT * FROM provider_services WHERE id = ?').get(current.id)));
  });

  r.delete('/services/:id', (req, res) => {
    db.prepare('DELETE FROM provider_services WHERE id = ? AND provider_id = ?')
      .run(ownService(req).id, req.user.id);
    res.status(204).end();
  });

  // ------------------------------------------------------------------- jobs
  r.get('/jobs', (req, res) => {
    const wanted = String(req.query.status || '').split(',').filter(Boolean);
    let rows = db
      .prepare('SELECT * FROM service_requests WHERE provider_id = ? ORDER BY scheduled_for, rowid')
      .all(req.user.id);
    if (wanted.length) rows = rows.filter((j) => wanted.includes(j.status));
    res.json(rows.map(jobRow));
  });

  for (const [action, [from, to]] of Object.entries(TRANSITIONS)) {
    r.post(`/jobs/:id/${action}`, (req, res) => {
      const job = db
        .prepare('SELECT * FROM service_requests WHERE id = ? AND provider_id = ?')
        .get(req.params.id, req.user.id);
      if (!job) throw notFound('Job not found');

      // The status is in the WHERE clause too, so two taps racing cannot
      // both succeed.
      const done = db
        .prepare(
          `UPDATE service_requests SET status = ?, completed_at = ?
           WHERE id = ? AND status IN (${from.map(() => '?').join(',')})`,
        )
        .run(to, to === 'completed' ? nowIso() : null, job.id, ...from);
      if (done.changes === 0) {
        throw conflict(`You cannot ${action} a job that is ${job.status.replace('_', ' ')}`);
      }
      res.json(jobRow(db.prepare('SELECT * FROM service_requests WHERE id = ?').get(job.id)));
    });
  }

  // --------------------------------------------------------------- earnings
  r.get('/earnings', (req, res) => {
    // Days are the provider's own, not the server's: the app sends how far
    // its clock is from UTC.
    const { tz_offset_minutes: offset } = parse(
      z.object({ tz_offset_minutes: z.coerce.number().int().min(-840).max(840).default(0) }),
      req.query,
    );
    const dayOf = (iso) =>
      new Date(Date.parse(iso) + offset * 60_000).toISOString().slice(0, 10);

    const completed = db
      .prepare(
        `SELECT * FROM service_requests WHERE provider_id = ? AND status = 'completed'
         ORDER BY completed_at DESC`,
      )
      .all(req.user.id);

    const today = dayOf(new Date().toISOString());
    const byDay = new Map();
    for (const j of completed) {
      const d = dayOf(j.completed_at);
      byDay.set(d, (byDay.get(d) ?? 0) + j.amount);
    }
    const last7 = [];
    for (let i = 6; i >= 0; i--) {
      const d = new Date(Date.parse(`${today}T00:00:00Z`) - i * 86_400_000)
        .toISOString().slice(0, 10);
      last7.push({ date: d, amount: byDay.get(d) ?? 0 });
    }

    res.json({
      total: completed.reduce((s, j) => s + j.amount, 0),
      jobs_completed: completed.length,
      today: byDay.get(today) ?? 0,
      last_7_days: last7,
      recent: completed.slice(0, 20).map(jobRow),
    });
  });

  // ---------------------------------------------------------------- reviews
  r.get('/reviews', (req, res) => {
    const rows = db
      .prepare('SELECT * FROM provider_reviews WHERE provider_id = ? ORDER BY created_at DESC')
      .all(req.user.id);
    res.json({ ...ratingSummary(db, req.user.id), reviews: rows.map(reviewRow) });
  });

  return r;
}
