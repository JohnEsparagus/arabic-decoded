/// Keeps the browser's back and forward in step with the app's pages. Only
/// a browser has a history of its own, so everywhere else this is nothing.
library;

export 'browser_history_native.dart'
    if (dart.library.js_interop) 'browser_history_web.dart';
