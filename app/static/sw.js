const CACHE = "virda-shell-v2";
const SHELL = ["/", "/style.css", "/app.js", "/manifest.webmanifest", "/icon.svg"];

self.addEventListener("install", event => {
  event.waitUntil(
    caches.open(CACHE)
      .then(cache => cache.addAll(SHELL))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", event => {
  event.waitUntil(
    caches.keys()
      .then(keys => Promise.all(
        keys.filter(key => key.startsWith("virda-shell-") && key !== CACHE)
          .map(key => caches.delete(key))
      ))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", event => {
  const request = event.request;
  const url = new URL(request.url);

  // Never cache authenticated or changing application data.
  if (
    request.method !== "GET" ||
    url.origin !== self.location.origin ||
    url.pathname.startsWith("/api/") ||
    url.pathname.startsWith("/mcp") ||
    url.pathname.startsWith("/oauth/")
  ) return;

  if (request.mode === "navigate") {
    const network = fetch(request);
    event.respondWith(network.catch(() => caches.match("/")));
    event.waitUntil(
      network.then(response => {
        if (response.ok) {
          return caches.open(CACHE).then(cache => cache.put("/", response.clone()));
        }
      }).catch(() => undefined)
    );
    return;
  }

  if (!SHELL.includes(url.pathname) || url.pathname === "/") return;

  const update = caches.open(CACHE).then(cache =>
    fetch(request).then(response => {
      if (response.ok) cache.put(request, response.clone());
      return response;
    })
  );
  event.respondWith(
    caches.match(request).then(cached => cached || update)
  );
  event.waitUntil(update.then(() => undefined).catch(() => undefined));
});
