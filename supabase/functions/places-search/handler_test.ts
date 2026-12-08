import { type Deps, handle } from "./handler.ts";

function equal(actual: unknown, expected: unknown) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(`${JSON.stringify(actual)} != ${JSON.stringify(expected)}`);
  }
}

const calls: { url: string; body?: Record<string, unknown> }[] = [];

function deps(over: Partial<Deps> = {}): Deps {
  calls.length = 0;
  return {
    apiKey: "secret-key",
    isSignedIn: () => Promise.resolve(true),
    fetch: ((url: string, init?: RequestInit) => {
      calls.push({ url, body: init?.body && JSON.parse(init.body as string) });
      const body = url.includes("/media")
        ? { photoUri: "https://img.example/1" }
        : {
          places: [{
            id: "p1",
            displayName: { text: "Cafe" },
            location: { latitude: 1, longitude: 2 },
            photos: [{ name: "places/p1/photos/a" }],
          }],
        };
      return Promise.resolve(new Response(JSON.stringify(body)));
    }) as typeof fetch,
    ...over,
  };
}

const post = (body: unknown, auth: string | null = "Bearer t") =>
  new Request("http://x", {
    method: "POST",
    headers: auth ? { Authorization: auth } : {},
    body: JSON.stringify(body),
  });

const here = { latitude: 28.7, longitude: 77.4 };

Deno.test("signed-out callers cost nothing", async () => {
  const d = deps({ isSignedIn: () => Promise.resolve(false) });
  equal((await handle(post(here), d)).status, 401);
  equal((await handle(post(here, null), d)).status, 401);
  equal(calls.length, 0);
});

Deno.test("a missing key and bad input are refused", async () => {
  equal((await handle(post(here), deps({ apiKey: undefined }))).status, 503);
  equal((await handle(post({ latitude: 999 }), deps())).status, 400);
  equal(calls.length, 0);
});
