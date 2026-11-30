import { Router } from 'express';
import { nowIso } from '../db.js';
import { newId, newReference } from '../lib/ids.js';
import { bookingRow } from '../lib/serializers.js';
import { parse, text, z } from '../lib/validate.js';

const create = z.object({
  title: text(120, { min: 1 }),
  subtitle: text(200).default(''),
  kind: text(40, { min: 1 }),
  when_label: text(80).default(''),
  status: z.enum(['confirmed', 'processing', 'completed']).default('confirmed'),
  image: text(300).default(''),
  location: text(300).nullish(),
  reference: text(40).nullish(),
});

export function bookingRoutes({ db, auth }) {
  const r = Router();
  r.use(auth);

  r.get('/', (req, res) => {
    const rows = db
      .prepare('SELECT * FROM bookings WHERE user_id = ? ORDER BY created_at DESC, rowid DESC LIMIT 200')
      .all(req.user.id);
    res.json(rows.map(bookingRow));
  });

  r.post('/', (req, res) => {
    const b = parse(create, req.body);
    const id = newId('bk');
    db.prepare(
      `INSERT INTO bookings (id, user_id, title, subtitle, kind, when_label, status,
         image, location, reference, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    ).run(
      id, req.user.id, b.title, b.subtitle, b.kind, b.when_label, b.status,
      b.image, b.location ?? null, b.reference || newReference('BK'), nowIso(),
    );
    res.status(201).json(bookingRow(db.prepare('SELECT * FROM bookings WHERE id = ?').get(id)));
  });

  return r;
}
