// Lets the app open without a connection.
//
// App files: network first, so a new deploy shows up right away, falling back to
// the saved copy when offline or when the network stalls.
// Flutter engine and font files on gstatic.com: saved copy first, because their
// URLs change whenever their content does.
// Everything else (Supabase) is never touched.
const CACHE = 'logland-v1';
const STALL_MS = 4000;

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

async function fetchAndSave(request) {
  const response = await fetch(request);
  if (response.ok) {
    const cache = await caches.open(CACHE);
    // Not being able to save (e.g. storage full) must not break loading.
    await cache.put(request, response.clone()).catch(() => {});
  }
  return response;
}

async function networkFirst(event) {
  const network = fetchAndSave(event.request);
  event.waitUntil(network.catch(() => {}));
  const saved = await caches.match(event.request);
  if (!saved) return network;
  const stalled = new Promise((resolve) => setTimeout(() => resolve(saved), STALL_MS));
  return Promise.race([network.catch(() => saved), stalled]);
}

async function savedFirst(event) {
  return (await caches.match(event.request)) || fetchAndSave(event.request);
}

self.addEventListener('fetch', (event) => {
  if (event.request.method !== 'GET') return;
  const url = new URL(event.request.url);
  if (url.origin === self.location.origin) {
    event.respondWith(networkFirst(event));
  } else if (url.hostname === 'www.gstatic.com' || url.hostname === 'fonts.gstatic.com') {
    event.respondWith(savedFirst(event));
  }
});
