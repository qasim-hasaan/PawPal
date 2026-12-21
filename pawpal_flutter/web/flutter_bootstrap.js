{{flutter_js}}
{{flutter_build_config}}

// No serviceWorkerSettings: Flutter's own worker is deprecated and only unregisters itself. PawPal registers sw.js instead.
_flutter.loader.load();

if ('serviceWorker' in navigator && location.protocol !== 'file:') {
  navigator.serviceWorker.register('sw.js').then(() => navigator.serviceWorker.ready).then((registration) => {
    // Once the app has started, hand the worker every file this browser loaded so the next visit works offline.
    setTimeout(() => {
      const cache = [location.href.split('#')[0], ...performance.getEntriesByType('resource').map((entry) => entry.name)]
      registration.active?.postMessage({ cache });
    }, 8000);
  }).catch(() => {});
}
