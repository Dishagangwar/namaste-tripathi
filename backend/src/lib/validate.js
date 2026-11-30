import { z } from 'zod';
import { invalid } from './errors.js';

/**
 * Parses `value` against `schema` or throws a 422 whose message names the
 * first problem, the way the app expects (`{ message }`).
 */
export function parse(schema, value) {
  const result = schema.safeParse(value ?? {});
  if (result.success) return result.data;
  const issues = result.error.issues.map((i) => ({
    field: i.path.join('.'),
    message: i.message,
  }));
  const first = issues[0];
  throw invalid(first.field ? `${first.field}: ${first.message}` : first.message, {
    errors: issues,
  });
}

/** A trimmed string with a length limit. */
export const text = (max, { min = 0 } = {}) =>
  z.string().trim().min(min).max(max);

export { z };
