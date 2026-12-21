// Network first, so every deploy reaches users; the cache is only the offline copy.
const cacheName = 'pawpal-shell-v3'
const shell = [
  './', './index.html', './manifest.webmanifest',
  './src/styles.css', './src/app.mjs', './src/views.mjs', './src/care.mjs', './src/storage.mjs',
  './assets/milo.webp', './assets/welcome.webp', './assets/pawpal-192.png', './assets/pawpal-512.png',
  './assets/fraunces.woff2', './assets/dm-sans.woff2',
].map((path) => new URL(path, self.registration.scope).href)
const cacheable = new Set(shell)

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(cacheName).then((cache) => cache.addAll(shell)))
})

self.addEventListener('activate', (event) => {
  event.waitUntil(caches.keys().then((keys) => Promise.all(keys
    .filter((key) => key.startsWith('pawpal-shell-') && key !== cacheName)
    .map((key) => caches.delete(key)))).then(() => self.clients.claim()))
})

self.addEventListener('fetch', (event) => {
  if (event.request.method !== 'GET') return
  const url = new URL(event.request.url)
  url.search = ''
  url.hash = ''
  if (!cacheable.has(url.href)) return
  event.respondWith((async () => {
    const cache = await caches.open(cacheName)
    try {
      const response = await fetch(event.request)
      if (response.ok) event.waitUntil(cache.put(url.href, response.clone()))
      return response
    } catch {
      return await cache.match(url.href) ?? Response.error()
    }
  })())
})
