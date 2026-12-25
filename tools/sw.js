// Keeps the whole app on the device, so it starts and works without internet.
// tools/finish_web.py fills in the two constants.
const VERSION = '';
const FILES = {}; // path: SHA-256

const PREFIX = 'mysudoku-';
const CACHE = PREFIX + VERSION;

// A new version downloads in the background, all or nothing, and takes over
// when the app is next opened. The hashes keep two versions from mixing.
self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE).then((cache) =>
      cache.addAll(Object.entries(FILES).map(([path, hash]) =>
        new Request(path, { cache: 'no-cache', integrity: 'sha256-' + hash })))),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((names) => Promise.all(names
      .filter((name) => name.startsWith(PREFIX) && name !== CACHE)
      .map((name) => caches.delete(name)))),
  );
});

self.addEventListener('fetch', (event) => {
  if (event.request.method !== 'GET') return;
  const target = event.request.mode === 'navigate' ? 'index.html' : event.request;
  event.respondWith(
    caches.open(CACHE)
      .then((cache) => cache.match(target))
      .then((saved) => saved || fetch(event.request)),
  );
});
