import { isSignedIn } from "../_shared/auth.ts";
import { handle } from "./handler.ts";

Deno.serve((req) =>
  handle(req, {
    apiKey: Deno.env.get("GOOGLE_PLACES_API_KEY"),
    isSignedIn,
    fetch,
  })
);
