import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

/// Shows [url] in the address bar without loading it (and without a history entry).
void replaceBrowserUrl(String url) => web.window.history.replaceState(null, '', url);

// The hash prefix belongs to the browser, not to the lesson route names.
// Install once before binding initialization, including on content retries.
final _edition = Uri.base.fragment == '/new-v' || Uri.base.fragment.startsWith('/new-v/');
bool _configured = false;
bool configureAdventureUrl() {
  if (!_configured) {
    if (_edition) ui_web.urlStrategy = const _AdventureUrls();
    _configured = true;
  }
  return _edition;
}

class _AdventureUrls extends ui_web.HashUrlStrategy {
  const _AdventureUrls();

  @override
  String getPath() {
    final path = super.getPath();
    return path.startsWith('/new-v/') ? path.substring('/new-v'.length) : '/';
  }

  @override
  String prepareExternalUrl(String internalUrl) => super.prepareExternalUrl('/new-v${internalUrl.startsWith('/') ? internalUrl : '/$internalUrl'}');
}
