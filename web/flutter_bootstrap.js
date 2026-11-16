{{flutter_js}}
{{flutter_build_config}}

window.addEventListener('flutter-first-frame', () => {
  clearTimeout(window.paStartupWatchdog);
  document.getElementById('startup')?.remove();
}, { once: true });

const flutterConfig = {
  canvasKitBaseUrl: new URL('canvaskit/', document.baseURI).href,
  fontFallbackBaseUrl: new URL('fonts/', document.baseURI).href,
};

_flutter.loader.load({
  config: flutterConfig,
  onEntrypointLoaded: async (initializer) => {
    try {
      const runner = await initializer.initializeEngine(flutterConfig);
      await runner.runApp();
    } catch (_) { window.paStartupFailed(); }
  },
}).catch(() => window.paStartupFailed());
