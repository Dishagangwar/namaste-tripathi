/**
 * Orders and rides move through their stages over time.
 *
 * There is no kitchen app or dispatcher yet to push an order forward, so the
 * stage is worked out from how long ago it was placed. When real actors
 * exist, they would write the status and this file would shrink to nothing.
 * Cancelled and finished records are never changed.
 */

const minutes = (iso, now) => (now - Date.parse(iso)) / 60_000;

export function orderStatus(order, config, now = Date.now()) {
  if (order.status === 'cancelled' || order.status === 'delivered') return order.status;
  const age = minutes(order.created_at, now);
  const stage = config.orderStageMinutes;
  if (age >= stage.delivered) return 'delivered';
  if (age >= stage.onTheWay) return 'on_the_way';
  if (age >= stage.preparing) return 'preparing';
  return 'placed';
}

export function rideStatus(ride, config, now = Date.now()) {
  if (ride.status === 'cancelled' || ride.status === 'completed') return ride.status;
  const age = (now - Date.parse(ride.created_at)) / 1000;
  const stage = config.rideStageSeconds;
  if (age >= stage.completed) return 'completed';
  if (age >= stage.assigned) return 'assigned';
  return 'searching';
}
