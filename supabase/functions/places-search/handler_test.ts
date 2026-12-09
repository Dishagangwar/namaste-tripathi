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

Deno.test("a location searches nearby; a term searches by text", async () => {
  const response = await handle(post(here), deps());
  const text = await response.text();
  equal(calls[0].url.endsWith("places:searchNearby"), true);
  equal(text.includes("secret-key"), false);
  equal(JSON.parse(text).places[0].photoUrl, "https://img.example/1");
  equal(JSON.parse(text).places[0].name, "Cafe");

  await handle(post({ query: "  dosa  " }), deps());
  equal(calls[0].url.endsWith("places:searchText"), true);
  equal(calls[0].body?.textQuery, "dosa");
  equal(calls[0].body?.locationBias, undefined);
});

Deno.test("hotels are searched as lodging; unknown kinds fall back", async () => {
  await handle(post({ ...here, kind: "lodging" }), deps());
  equal(calls[0].body?.includedTypes, ["lodging"]);
  await handle(post({ query: "inn", kind: "lodging" }), deps());
  equal(calls[0].body?.includedType, "lodging");
  await handle(post({ ...here, kind: "casino" }), deps());
  equal(calls[0].body?.includedTypes, ["restaurant"]);
});

Deno.test("a Google failure becomes a 502", async () => {
  const d = deps({
    fetch: (() =>
      Promise.resolve(new Response("no", { status: 403 }))) as typeof fetch,
  });
  equal((await handle(post(here), d)).status, 502);
});
