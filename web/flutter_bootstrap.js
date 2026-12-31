{{flutter_js}}
{{flutter_build_config}}

// No serviceWorkerSettings: Flutter's own service worker only uninstalls itself,
// and would replace sw.js, which makes the app open offline.
_flutter.loader.load();
