import { orderStatus, rideStatus } from './lifecycle.js';

const plain = (row) => ({ ...row });

export function profileRow(user) {
  return {
    id: user.id,
    phone: user.phone,
    email: user.email,
    full_name: user.full_name,
    role: user.role,
    location_label: user.location_label,
    address: user.address,
  };
}

export function bookingRow(b) {
  return {
    id: b.id,
    title: b.title,
    subtitle: b.subtitle,
    kind: b.kind,
    when_label: b.when_label,
    status: b.status,
    image: b.image,
    location: b.location,
    reference: b.reference,
  };
}

export function orderRow(o, config, now) {
  return {
    id: o.id,
    restaurant_id: o.restaurant_id,
    restaurant_name: o.restaurant_name,
    image: o.image,
    lines: JSON.parse(o.lines),
    subtotal: o.subtotal,
    delivery_fee: o.delivery_fee,
    taxes: o.taxes,
    discount: o.discount,
    total: o.total,
    payment_method: o.payment_method,
    coupon_code: o.coupon_code,
    instructions: JSON.parse(o.instructions),
    status: orderStatus(o, config, now),
    reference: o.reference,
    created_at: o.created_at,
  };
}

export function rideRow(r, config, now) {
  return {
    id: r.id,
    option_id: r.option_id,
    ride_type: r.ride_type,
    from_address: r.from_address,
    to_address: r.to_address,
    distance_km: r.distance_km,
    fare: r.fare,
    eta: r.eta,
    status: rideStatus(r, config, now),
    reference: r.reference,
    created_at: r.created_at,
  };
}

export function serviceRow(s) {
  return {
    id: s.id,
    name: s.name,
    price: s.price,
    minutes: s.minutes,
    active: Boolean(s.active),
  };
}

export function jobRow(j) {
  return {
    id: j.id,
    customer_name: j.customer_name,
    service_id: j.service_id,
    service_name: j.service_name,
    scheduled_for: j.scheduled_for,
    address: j.address,
    amount: j.amount,
    notes: j.notes,
    status: j.status,
    completed_at: j.completed_at,
    created_at: j.created_at,
  };
}

export function reviewRow(r) {
  return {
    id: r.id,
    customer_name: r.customer_name,
    rating: r.rating,
    comment: r.comment,
    created_at: r.created_at,
  };
}

export { plain };
