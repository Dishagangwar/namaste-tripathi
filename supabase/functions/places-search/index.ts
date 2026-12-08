import { handle } from "./handler.ts";

async function isSignedIn(authorization: string): Promise<boolean> {
  const response = await fetch(`${Deno.env.get("SUPABASE_URL")}/auth/v1/user`, {
    headers: {
      Authorization: authorization,
      apikey: Deno.env.get("SUPABASE_ANON_KEY") ?? "",
    },
  });
  await response.body?.cancel();
  return response.ok;
}

Deno.serve((req) =>
  handle(req, {
    apiKey: Deno.env.get("GOOGLE_PLACES_API_KEY"),
    isSignedIn,
    fetch,
  })
);
