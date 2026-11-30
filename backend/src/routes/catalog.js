import { Router } from 'express';
import { CATALOG_KINDS, getCatalogItem, getConfig, listCatalog } from '../catalog.js';
import { notFound } from '../lib/errors.js';

/** Public, read-only content. Safe for clients and CDNs to cache briefly. */
export function catalogRoutes({ db }) {
  const r = Router();
  const cache = (res) => res.set('Cache-Control', 'public, max-age=60');

  r.get('/catalog/:kind', (req, res) => {
    if (!(req.params.kind in CATALOG_KINDS)) throw notFound();
    cache(res);
    res.json(listCatalog(db, req.params.kind));
  });

  r.get('/catalog/:kind/:id', (req, res) => {
    if (!(req.params.kind in CATALOG_KINDS)) throw notFound();
    const item = getCatalogItem(db, req.params.kind, req.params.id);
    if (!item) throw notFound();
    cache(res);
    res.json(item);
  });

  r.get('/config', (_req, res) => {
    cache(res);
    res.json(getConfig(db));
  });

  return r;
}
