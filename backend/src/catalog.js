import { readFileSync, existsSync } from 'node:fs';
import { join } from 'node:path';
import { transaction } from './db.js';

/** Which JSON field identifies each kind of catalogue item. */
export const CATALOG_KINDS = {
  restaurants: 'id',
  hotels: 'id',
  properties: 'id',
  providers: 'id',
  offers: 'code',
  coupons: 'code',
};

export function listCatalog(db, kind) {
  return db
    .prepare('SELECT data FROM catalog_items WHERE kind = ? ORDER BY position')
    .all(kind)
    .map((r) => JSON.parse(r.data));
}

export function getCatalogItem(db, kind, id) {
  const row = db
    .prepare('SELECT data FROM catalog_items WHERE kind = ? AND id = ?')
    .get(kind, id);
  return row ? JSON.parse(row.data) : null;
}

export function getConfig(db) {
  const config = {};
  for (const row of db.prepare('SELECT key, value FROM app_config').all()) {
    config[row.key] = JSON.parse(row.value);
  }
  return config;
}

/**
 * Loads the catalogue from `dir` (one JSON file per kind, plus config.json),
 * replacing what is in the database. The files are the source of truth, so
 * editing one and restarting is how content changes.
 */
export function seedCatalog(db, dir) {
  transaction(db, () => {
    for (const [kind, idField] of Object.entries(CATALOG_KINDS)) {
      const file = join(dir, `${kind}.json`);
      if (!existsSync(file)) continue;
      const items = JSON.parse(readFileSync(file, 'utf8'));
      db.prepare('DELETE FROM catalog_items WHERE kind = ?').run(kind);
      const insert = db.prepare(
        'INSERT INTO catalog_items (kind, id, position, data) VALUES (?, ?, ?, ?)',
      );
      items.forEach((item, position) => {
        insert.run(kind, String(item[idField]), position, JSON.stringify(item));
      });
    }

    const configFile = join(dir, 'config.json');
    if (existsSync(configFile)) {
      const config = JSON.parse(readFileSync(configFile, 'utf8'));
      db.prepare('DELETE FROM app_config').run();
      const insert = db.prepare('INSERT INTO app_config (key, value) VALUES (?, ?)');
      for (const [key, value] of Object.entries(config)) {
        insert.run(key, JSON.stringify(value));
      }
    }
  });
}
