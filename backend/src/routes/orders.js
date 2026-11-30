import { Router } from 'express';
import { getCatalogItem } from '../catalog.js';
import { nowIso, transaction } from '../db.js';
import { conflict, invalid, notFound } from '../lib/errors.js';
import { newId, newReference } from '../lib/ids.js';
import { orderStatus } from '../lib/lifecycle.js';
import { orderRow } from '../lib/serializers.js';
import { parse, text, z } from '../lib/validate.js';

const create = z.object({
  restaurant_id: text(80, { min: 1 }),
  lines: z
    .array(
      z.object({
        item_id: text(80, { min: 1 }),
        quantity: z.number().int().min(1).max(50),
      }),
    )
    .min(1, 'An order needs at least one item')
    .max(50),
  payment_method: z.enum(['gpay', 'paytm', 'card', 'netbank', 'cod']),
  coupon_code: text(40).nullish(),
  instructions: z.array(text(80)).max(10).default([]),
  // What the app showed the customer. Never trusted: it is only compared
  // with the server's own figure so a stale basket is caught.
  total: z.number().optional(),
});

const money = (n) => Math.round(n * 100) / 100;

/**
 * Prices an order from the catalogue, the way the app's basket does:
 * subtotal, ₹50 delivery (free with FREEDEL over its minimum), 9% tax, and
 * the coupon's flat or percentage discount.
 */
export function priceOrder(db, input) {
  const restaurant = getCatalogItem(db, 'restaurants', input.restaurant_id);
  if (!restaurant) throw invalid('That restaurant does not exist');

  const menu = new Map(restaurant.menu.map((m) => [m.id, m]));
  const merged = new Map();
  for (const line of input.lines) {
    const item = menu.get(line.item_id);
    if (!item) throw invalid(`"${line.item_id}" is not on ${restaurant.name}'s menu`);
    merged.set(line.item_id, (merged.get(line.item_id) ?? 0) + line.quantity);
  }
  const lines = [...merged].map(([id, quantity]) => {
    const item = menu.get(id);
    if (quantity > 50) throw invalid(`At most 50 of "${item.name}" per order`);
    return { item_id: id, name: item.name, quantity, price: item.price };
  });

  const subtotal = money(lines.reduce((s, l) => s + l.price * l.quantity, 0));

  let coupon = null;
  if (input.coupon_code) {
    coupon = getCatalogItem(db, 'coupons', input.coupon_code);
    if (!coupon) throw invalid('That coupon does not exist');
    if (subtotal < coupon.min_order) {
      throw invalid(`${coupon.code} needs an order of at least ₹${coupon.min_order}`);
    }
  }

  const deliveryFee = coupon?.code === 'FREEDEL' ? 0 : 50;
  const taxes = Math.round(subtotal * 0.09);
  const discount = coupon
    ? money(coupon.percent > 0 ? (subtotal * coupon.percent) / 100 : coupon.flat)
    : 0;
  const total = money(Math.max(0, subtotal + deliveryFee + taxes - discount));
  return { restaurant, lines, subtotal, deliveryFee, taxes, discount, total, coupon };
}

export function orderRoutes({ db, config, auth }) {
  const r = Router();
  r.use(auth);

  r.get('/', (req, res) => {
    const limit = Math.min(Number(req.query.limit) || 100, 200);
    const rows = db
      .prepare('SELECT * FROM orders WHERE user_id = ? ORDER BY created_at DESC, rowid DESC LIMIT ?')
      .all(req.user.id, limit);
    const now = Date.now();
    res.json(rows.map((o) => orderRow(o, config, now)));
  });

  r.get('/:id', (req, res) => {
    const row = db
      .prepare('SELECT * FROM orders WHERE id = ? AND user_id = ?')
      .get(req.params.id, req.user.id);
    if (!row) throw notFound('Order not found');
    res.json(orderRow(row, config, Date.now()));
  });

  r.post('/', (req, res) => {
    const input = parse(create, req.body);
    const priced = priceOrder(db, input);

    if (input.total !== undefined && Math.abs(input.total - priced.total) > 1) {
      throw conflict('Prices have changed. Please review your basket.', {
        expected_total: priced.total,
      });
    }

    const id = newId('od');
    transaction(db, () => {
      db.prepare(
        `INSERT INTO orders (id, user_id, restaurant_id, restaurant_name, image, lines,
           subtotal, delivery_fee, taxes, discount, total, payment_method, coupon_code,
           instructions, status, reference, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'placed', ?, ?)`,
      ).run(
        id, req.user.id, priced.restaurant.id, priced.restaurant.name,
        priced.restaurant.image, JSON.stringify(priced.lines), priced.subtotal,
        priced.deliveryFee, priced.taxes, priced.discount, priced.total,
        input.payment_method, priced.coupon?.code ?? null,
        JSON.stringify(input.instructions), newReference('NT'), nowIso(),
      );
    });
    const row = db.prepare('SELECT * FROM orders WHERE id = ?').get(id);
    res.status(201).json(orderRow(row, config, Date.now()));
  });

  // Only while the kitchen has not started.
  r.post('/:id/cancel', (req, res) => {
    const row = db
      .prepare('SELECT * FROM orders WHERE id = ? AND user_id = ?')
      .get(req.params.id, req.user.id);
    if (!row) throw notFound('Order not found');
    const status = orderStatus(row, config);
    if (status !== 'placed') {
      throw conflict(`This order is already ${status.replace(/_/g, ' ')} and cannot be cancelled`);
    }
    db.prepare("UPDATE orders SET status = 'cancelled' WHERE id = ?").run(row.id);
    res.json(orderRow({ ...row, status: 'cancelled' }, config, Date.now()));
  });

  return r;
}
