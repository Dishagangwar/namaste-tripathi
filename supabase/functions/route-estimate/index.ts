import { isSignedIn } from "../_shared/auth.ts";
import { handle } from "./handler.ts";

Deno.serve((req) =>
  handle(req, {
    // The same server key as places-search; it needs the Routes API too.
    apiKey: Deno.env.get("GOOGLE_PLACES_API_KEY"),
    isSignedIn,
    fetch,
  })
);
