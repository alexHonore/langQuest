import 'dart:io';

import 'browser_kind.dart';

BrowserKind currentBrowserKind() {
  if (Platform.isIOS) return BrowserKind.iosApp;
  if (Platform.isAndroid) return BrowserKind.androidApp;
  return BrowserKind.other;
}
