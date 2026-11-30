import { fileURLToPath } from 'node:url';
import { seedCatalog } from './catalog.js';
import { loadConfig } from './config.js';
import { openDatabase } from './db.js';

const config = loadConfig();
const db = openDatabase(config.databasePath);
seedCatalog(db, fileURLToPath(new URL('../data/catalog', import.meta.url)));
const count = db.prepare('SELECT COUNT(*) AS n FROM catalog_items').get().n;
console.log(`Seeded ${count} catalogue items into ${config.databasePath}`);
db.close();
