{{flutter_js}}
{{flutter_build_config}}

// Fades the loading screen out once the app has drawn its first frame. Runs even if start-up fails,
// so the page never stays stuck behind it.
function hideSplash() {
  const splash = document.getElementById('splash');
  if (!splash) return;
  splash.classList.add('gone');
  setTimeout(() => splash.remove(), 450);
}

// No serviceWorkerSettings: Flutter's own worker is deprecated and only unregisters itself. PawPal registers sw.js instead.
_flutter.loader.load({
  onEntrypointLoaded: async (engineInitializer) => {
    try {
      const appRunner = await engineInitializer.initializeEngine();
      await appRunner.runApp();
    } finally {
      requestAnimationFrame(() => requestAnimationFrame(hideSplash));
    }
  },
});

if ('serviceWorker' in navigator && location.protocol !== 'file:') {
  navigator.serviceWorker.register('sw.js').then(() => navigator.serviceWorker.ready).then((registration) => {
    // Once the app has started, hand the worker every file this browser loaded so the next visit works offline.
    setTimeout(() => {
      const cache = [location.href.split('#')[0], ...performance.getEntriesByType('resource').map((entry) => entry.name)]
      registration.active?.postMessage({ cache });
    }, 8000);
  }).catch(() => {});
}
