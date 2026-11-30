import { Router } from 'express';
import { nowIso } from '../db.js';
import { profileRow } from '../lib/serializers.js';
import { parse, text, z } from '../lib/validate.js';

const patch = z.object({
  full_name: text(80, { min: 1 }).optional(),
  role: z.enum(['user', 'provider']).optional(),
  location_label: text(40, { min: 1 }).optional(),
  address: text(300).optional(),
});

export function profileRoutes({ db, auth }) {
  const r = Router();
  r.use(auth);

  r.get('/', (req, res) => res.json(profileRow(req.user)));

  r.patch('/', (req, res) => {
    const changes = parse(patch, req.body);
    const next = { ...req.user, ...changes };
    db.prepare(
      `UPDATE users SET full_name = ?, role = ?, location_label = ?, address = ?,
         updated_at = ? WHERE id = ?`,
    ).run(next.full_name, next.role, next.location_label, next.address, nowIso(), req.user.id);
    res.json(profileRow(db.prepare('SELECT * FROM users WHERE id = ?').get(req.user.id)));
  });

  return r;
}
