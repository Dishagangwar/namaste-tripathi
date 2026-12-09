// Restaurant and hotel discovery through the Google Places API (New).
//
// The Places key stays here, in a function secret; the app never sees it.
// Results are passed straight through and never stored, as Google's terms
// require.

const PLACES = "https://places.googleapis.com/v1";
// Each result costs a further photo request, so keep the page small.
const MAX_RESULTS = 10;
const RADIUS_METRES = 5000;

// What the app may ask for, and the label used when Google gives none.
const KINDS: Record<string, string> = {
  restaurant: "Restaurant",
  lodging: "Hotel",
};

const FIELDS = [
  "id",
  "displayName",
  "formattedAddress",
  "location",
  "rating",
  "userRatingCount",
  "photos",
  "currentOpeningHours.openNow",
  "primaryTypeDisplayName",
  "googleMapsUri",
].map((f) => `places.${f}`).join(",");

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

  // Every search is billed, so only signed-in users may make one.
  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization || !(await deps.isSignedIn(authorization))) {
    return reply(401, { error: "Sign in to search nearby restaurants" });
  }
  if (!deps.apiKey) return reply(503, { error: "Places is not configured" });

  let input: Record<string, unknown>;
  try {
    input = await req.json();
  } catch {
    return reply(400, { error: "Body must be JSON" });
  }

  const kind = typeof input?.kind === "string" && input.kind in KINDS
    ? input.kind
    : "restaurant";
  const query = typeof input?.query === "string"
    ? input.query.trim().slice(0, 100)
    : "";
  const centre = inRange(input?.latitude, 90) && inRange(input?.longitude, 180)
    ? { latitude: input.latitude, longitude: input.longitude }
    : null;
  if (!query && !centre) {
    return reply(400, { error: "Send a location or a search term" });
  }

  const circle = centre && { center: centre, radius: RADIUS_METRES };
  const [method, body] = query
    ? ["searchText", {
      textQuery: query,
      includedType: kind,
      pageSize: MAX_RESULTS,
      // A bias, not a limit: "pizza in Delhi" still works from elsewhere.
      ...(circle ? { locationBias: { circle } } : {}),
    }]
    : ["searchNearby", {
      includedTypes: [kind],
      maxResultCount: MAX_RESULTS,
      rankPreference: "DISTANCE",
      locationRestriction: { circle },
    }];

  const response = await deps.fetch(`${PLACES}/places:${method}`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Goog-Api-Key": deps.apiKey,
      "X-Goog-FieldMask": FIELDS,
    },
    body: JSON.stringify(body),
  });
  if (!response.ok) {
    console.error("Places error", response.status, await response.text());
    return reply(502, { error: "Restaurant search is unavailable" });
  }

  const data = await response.json();
  const places = await Promise.all(
    // deno-lint-ignore no-explicit-any
    (data.places ?? []).map(async (p: any) => {
      const photo = p.photos?.[0];
      return {
        id: p.id,
        name: p.displayName?.text ?? "",
        address: p.formattedAddress ?? "",
        latitude: p.location?.latitude ?? null,
        longitude: p.location?.longitude ?? null,
        rating: p.rating ?? null,
        ratingCount: p.userRatingCount ?? 0,
        openNow: p.currentOpeningHours?.openNow ?? null,
        category: p.primaryTypeDisplayName?.text ?? "Restaurant",
        mapsUrl: p.googleMapsUri ?? "",
        photoUrl: photo ? await photoUrl(photo.name, deps) : null,
        photoCredit: photo?.authorAttributions?.[0]?.displayName ?? null,
      };
    }),
  );
  return reply(200, { places });
}

// Asks for the image's address rather than the image, so the app can load it
// without the key. A missing photo is not worth failing the search over.
async function photoUrl(name: string, deps: Deps): Promise<string | null> {
  try {
    const response = await deps.fetch(
      `${PLACES}/${name}/media?maxWidthPx=800&skipHttpRedirect=true`,
      { headers: { "X-Goog-Api-Key": deps.apiKey! } },
    );
    if (!response.ok) return null;
    return (await response.json()).photoUri ?? null;
  } catch {
    return null;
  }
}
