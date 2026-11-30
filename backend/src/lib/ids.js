import { randomInt, randomUUID } from 'node:crypto';

/** `od-3f9a...` — a prefix makes ids recognisable in logs. */
export const newId = (prefix) => `${prefix}-${randomUUID()}`;

/** The short reference shown to people, e.g. `#NT-482913`. */
export const newReference = (prefix) => `#${prefix}-${randomInt(100000, 1000000)}`;
