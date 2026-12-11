// Road distance and trip time for a ride, from the Google Routes API.
//
// The key stays here, in a function secret; the app never sees it.

const ROUTES = "https://routes.googleapis.com/directions/v2:computeRoutes";

export interface Deps {
  apiKey: string | undefined;
  // True when the Authorization header belongs to a signed-in user.
  isSignedIn: (authorization: string) => Promise<boolean>;
  fetch: typeof fetch;
}

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const inRange = (v: unknown, limit: number): v is number =>
  typeof v === "number" && Number.isFinite(v) && Math.abs(v) <= limit;

export async function handle(req: Request, deps: Deps): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "Use POST" });

  // Every estimate is billed, so only signed-in users may ask for one.
  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization || !(await deps.isSignedIn(authorization))) {
    return reply(401, { error: "Sign in to get a fare" });
  }
  if (!deps.apiKey) return reply(503, { error: "Routes is not configured" });

  let input: Record<string, unknown>;
  try {
    input = await req.json();
  } catch {
    return reply(400, { error: "Body must be JSON" });
  }

  const destination = typeof input?.destination === "string"
    ? input.destination.trim().slice(0, 200)
    : "";
  const { latitude, longitude } = input ?? {};
  if (!destination || !inRange(latitude, 90) || !inRange(longitude, 180)) {
    return reply(400, { error: "Send a pickup point and a destination" });
  }

  const response = await deps.fetch(ROUTES, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Goog-Api-Key": deps.apiKey,
      "X-Goog-FieldMask": "routes.distanceMeters,routes.duration",
    },
    body: JSON.stringify({
      origin: { location: { latLng: { latitude, longitude } } },
      destination: { address: destination },
      travelMode: "TWO_WHEELER",
      regionCode: "in",
    }),
  });
  if (!response.ok) {
    console.error("Routes error", response.status, await response.text());
    return reply(502, { error: "Fare estimates are unavailable" });
  }

  const route = (await response.json()).routes?.[0];
  // Google leaves out zero values, so a missing distance means no route.
  if (!route?.distanceMeters) return reply(200, { route: null });

  return reply(200, {
    route: {
      distanceKm: Math.round(route.distanceMeters / 100) / 10,
      // "754s"
      minutes: Math.max(1, Math.round(parseFloat(route.duration ?? "0") / 60)),
    },
  });
}
