import { Router } from 'express';
import { getConfig } from '../catalog.js';
import { nowIso } from '../db.js';
import { conflict, invalid, notFound } from '../lib/errors.js';
import { newId, newReference } from '../lib/ids.js';
import { rideStatus } from '../lib/lifecycle.js';
import { rideRow } from '../lib/serializers.js';
import { parse, text, z } from '../lib/validate.js';

const BASE_FARE = 15;

const create = z.object({
  option_id: text(40, { min: 1 }),
  from_address: text(300).default(''),
  to_address: text(300, { min: 1 }),
  distance_km: z.number().positive().max(200),
  // What the app quoted. Compared with the server's figure, never trusted.
  fare: z.number().optional(),
});

export function rideRoutes({ db, config, auth }) {
  const r = Router();
  r.use(auth);

  r.get('/', (req, res) => {
    const rows = db
      .prepare('SELECT * FROM rides WHERE user_id = ? ORDER BY created_at DESC, rowid DESC LIMIT 100')
      .all(req.user.id);
    const now = Date.now();
    res.json(rows.map((x) => rideRow(x, config, now)));
  });

  r.post('/', (req, res) => {
    const input = parse(create, req.body);
    const option = (getConfig(db).ride_options ?? []).find((o) => o.id === input.option_id);
    if (!option) throw invalid('That ride type does not exist');

    const fare = Math.round(option.price_per_km * input.distance_km) + BASE_FARE;
    if (input.fare !== undefined && Math.abs(input.fare - fare) > 1) {
      throw conflict('The fare has changed. Please check the price again.', {
        expected_fare: fare,
      });
    }

    const id = newId('rd');
    db.prepare(
      `INSERT INTO rides (id, user_id, option_id, ride_type, from_address, to_address,
         distance_km, fare, eta, status, reference, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'searching', ?, ?)`,
    ).run(
      id, req.user.id, option.id, option.title, input.from_address, input.to_address,
      input.distance_km, fare, option.eta, newReference('RD'), nowIso(),
    );
    const row = db.prepare('SELECT * FROM rides WHERE id = ?').get(id);
    res.status(201).json(rideRow(row, config, Date.now()));
  });

  r.post('/:id/cancel', (req, res) => {
    const row = db
      .prepare('SELECT * FROM rides WHERE id = ? AND user_id = ?')
      .get(req.params.id, req.user.id);
    if (!row) throw notFound('Ride not found');
    const status = rideStatus(row, config);
    if (status === 'completed' || status === 'cancelled') {
      throw conflict(`This ride is already ${status}`);
    }
    db.prepare("UPDATE rides SET status = 'cancelled' WHERE id = ?").run(row.id);
    res.json(rideRow({ ...row, status: 'cancelled' }, config, Date.now()));
  });

  return r;
}
