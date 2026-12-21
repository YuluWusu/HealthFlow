const prefix = "hf-nutrition-" + self.registration.scope;
const current = prefix + "__VERSION__";
self.addEventListener("install", (e) =>
  e.waitUntil(
    (async () => {
      const { files } = await (
        await fetch("./cache-list.json", { cache: "no-store" })
      ).json();
      const cache = await caches.open(current);
      await cache.addAll(
        ["./", "../styles.css", "../images/brand/logo.png", ...files].map(
          (url) =>
            new Request(new URL(url, self.location.href), { cache: "reload" }),
        ),
      );
      await self.skipWaiting();
    })(),
  ),
);
self.addEventListener("activate", (e) =>
  e.waitUntil(
    (async () => {
      for (const key of await caches.keys())
        if (key.startsWith(prefix) && key !== current) await caches.delete(key);
      await self.clients.claim();
    })(),
  ),
);
self.addEventListener("fetch", (e) => {
  if (
    e.request.method === "GET" &&
    new URL(e.request.url).origin === self.location.origin
  )
    e.respondWith(
      caches
        .open(current)
        .then(async (c) => (await c.match(e.request)) || fetch(e.request)),
    );
});
