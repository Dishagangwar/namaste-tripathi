import { Router } from 'express';
import { getCatalogItem } from '../catalog.js';
import { nowIso } from '../db.js';
import { invalid } from '../lib/errors.js';
import { parse, text, z } from '../lib/validate.js';

const body = z.object({
  item_type: z.enum(['property', 'restaurant']),
  item_id: text(80, { min: 1 }),
});

const KIND = { property: 'properties', restaurant: 'restaurants' };

export function favouriteRoutes({ db, auth }) {
  const r = Router();
  r.use(auth);

  r.get('/', (req, res) => {
    const out = { property: [], restaurant: [] };
    const rows = db
      .prepare('SELECT item_type, item_id FROM favourites WHERE user_id = ? ORDER BY created_at')
      .all(req.user.id);
    for (const row of rows) out[row.item_type].push(row.item_id);
    res.json(out);
  });

  r.post('/', (req, res) => {
    const f = parse(body, req.body);
    if (!getCatalogItem(db, KIND[f.item_type], f.item_id)) {
      throw invalid(`There is no ${f.item_type} with that id`);
    }
    // Saving twice is harmless, so it is not an error.
    db.prepare(
      'INSERT OR IGNORE INTO favourites (user_id, item_type, item_id, created_at) VALUES (?, ?, ?, ?)',
    ).run(req.user.id, f.item_type, f.item_id, nowIso());
    res.status(201).json(f);
  });

  r.delete('/', (req, res) => {
    const f = parse(body, req.body);
    db.prepare(
      'DELETE FROM favourites WHERE user_id = ? AND item_type = ? AND item_id = ?',
    ).run(req.user.id, f.item_type, f.item_id);
    res.status(204).end();
  });

  return r;
}
