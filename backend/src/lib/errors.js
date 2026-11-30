/** An error whose message is safe to show the client. */
export class HttpError extends Error {
  constructor(status, message, extra = {}) {
    super(message);
    this.status = status;
    this.extra = extra;
  }
}

export const badRequest = (m, x) => new HttpError(400, m, x);
export const unauthorized = (m = 'Not signed in') => new HttpError(401, m);
export const forbidden = (m = 'Not allowed') => new HttpError(403, m);
export const notFound = (m = 'Not found') => new HttpError(404, m);
export const conflict = (m, x) => new HttpError(409, m, x);
export const invalid = (m, x) => new HttpError(422, m, x);
