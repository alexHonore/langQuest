import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

/// Shows [url] in the address bar without loading it (and without a history entry).
void replaceBrowserUrl(String url) => web.window.history.replaceState(null, '', url);

// Unprefixed routes and existing /new-v bookmarks share the same learner.
// Keep prefixes out of lesson routes and select the store before Flutter starts.
String _prefixOf(String path) => RegExp(r'^/(classic|new-v)(?=/|\?|$)').firstMatch(path)?[0] ?? '';

final _urls = _LearnerUrls(_prefixOf(Uri.base.fragment));
bool _configured = false;
bool configureAdventureUrl() {
  if (!_configured) {
    ui_web.urlStrategy = _urls;
    _configured = true;
  }
  return _urls.prefix != '/classic';
}

class _LearnerUrls extends ui_web.HashUrlStrategy {
  const _LearnerUrls(this.prefix);
  final String prefix;

  // Pasting a hash or using Back can change editions in the same tab. Reload
  // before the old router can rewrite the destination or use the wrong store.
  @override
  void Function() addPopStateListener(ui_web.PopStateListener fn) => super.addPopStateListener((state) {
    if (_prefixOf(super.getPath()) != prefix) {
      web.window.location.reload();
      return;
    }
    fn(state);
  });

  @override
  String getPath() {
    final path = super.getPath();
    if (prefix.isEmpty) return path;
    if (!path.startsWith(prefix)) return '/';
    final route = path.substring(prefix.length);
    return route.startsWith('/') ? route : '/$route';
  }

  @override
  String prepareExternalUrl(String internalUrl) {
    if (prefix.isEmpty) return super.prepareExternalUrl(internalUrl);
    return super.prepareExternalUrl('$prefix${internalUrl.startsWith('/') ? internalUrl : '/$internalUrl'}');
  }
}
