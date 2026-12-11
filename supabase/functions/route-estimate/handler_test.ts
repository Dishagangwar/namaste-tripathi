import { type Deps, handle } from "./handler.ts";

function equal(actual: unknown, expected: unknown) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(`${JSON.stringify(actual)} != ${JSON.stringify(expected)}`);
  }
}

let sent: Record<string, unknown> | undefined;

function deps(google: unknown, over: Partial<Deps> = {}): Deps {
  sent = undefined;
  return {
    apiKey: "secret-key",
    isSignedIn: () => Promise.resolve(true),
    fetch: ((_: string, init?: RequestInit) => {
      sent = JSON.parse(init!.body as string);
      return Promise.resolve(new Response(JSON.stringify(google)));
    }) as typeof fetch,
    ...over,
  };
}

const post = (body: unknown, auth = "Bearer t") =>
  new Request("http://x", {
    method: "POST",
    headers: { Authorization: auth },
    body: JSON.stringify(body),
  });

const ride = { latitude: 28.7, longitude: 77.4, destination: " Sector 62 " };

Deno.test("signed-out callers and bad input cost nothing", async () => {
  const out = deps({}, { isSignedIn: () => Promise.resolve(false) });
  equal((await handle(post(ride), out)).status, 401);
  equal((await handle(post({ destination: "x" }), deps({}))).status, 400);
  equal((await handle(post(ride), deps({}, { apiKey: "" }))).status, 503);
  equal(sent, undefined);
});
