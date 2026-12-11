// True when the Authorization header belongs to a signed-in user.
export async function isSignedIn(authorization: string): Promise<boolean> {
  const response = await fetch(`${Deno.env.get("SUPABASE_URL")}/auth/v1/user`, {
    headers: {
      Authorization: authorization,
      apikey: Deno.env.get("SUPABASE_ANON_KEY") ?? "",
    },
  });
  await response.body?.cancel();
  return response.ok;
}
