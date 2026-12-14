/// Select the microphone instructions for the browser or installed app.
library;

export 'browser_kind_stub.dart' if (dart.library.js_interop) 'browser_kind_web.dart';

/// Where the steps to allow the microphone differ.
enum BrowserKind { iosSafari, android, desktop, iosApp, androidApp, other }
