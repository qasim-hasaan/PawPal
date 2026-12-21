// Network first, so every deploy reaches users; the cache is only the offline copy.
// The page sends the files it loaded (the right CanvasKit build for this browser included), and they are cached here.
const cacheName = 'pawpal-flutter-2.0.0'
const scope = self.registration.scope

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(cacheName).then((cache) => cache.addAll(['./', './index.html', './flutter_bootstrap.js', './main.dart.js', './manifest.json'].map((path) => new URL(path, scope).href))).then(() => self.skipWaiting()))
})

self.addEventListener('activate', (event) => {
  event.waitUntil(caches.keys().then((keys) => Promise.all(keys
    .filter((key) => key.startsWith('pawpal-flutter-') && key !== cacheName)
    .map((key) => caches.delete(key)))).then(() => self.clients.claim()))
})

const ours = (href) => href.startsWith(scope) && !href.endsWith('/sw.js')
const clean = (href) => {
  const url = new URL(href)
  url.search = ''
  url.hash = ''
  return url.href
}

self.addEventListener('message', (event) => {
  const urls = Array.isArray(event.data?.cache) ? event.data.cache.filter((href) => typeof href === 'string' && ours(href)).map(clean) : []
  if (urls.length) event.waitUntil(caches.open(cacheName).then((cache) => Promise.all(urls.map((href) => cache.match(href).then((hit) => hit ?? cache.add(href).catch(() => {}))))))
})

self.addEventListener('fetch', (event) => {
  if (event.request.method !== 'GET') return
  const href = clean(event.request.url)
  if (!ours(href)) return
  event.respondWith((async () => {
    const cache = await caches.open(cacheName)
    try {
      const response = await fetch(event.request)
      if (response.ok) event.waitUntil(cache.put(href, response.clone()))
      return response
    } catch {
      return await cache.match(href) ?? (event.request.mode === 'navigate' ? await cache.match(new URL('./', scope).href) : undefined) ?? Response.error()
    }
  })())
})
