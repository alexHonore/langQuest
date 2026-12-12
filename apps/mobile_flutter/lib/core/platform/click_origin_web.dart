import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Flutter Web collapses short clicks on accessible buttons into a tap
/// action. Only a physical click has a positive UIEvent.detail (click count).
/// Keep just that distinction while the hold control is mounted.
class ClickOrigin {
  final _recent = Stopwatch();
  late final JSFunction _classify = ((web.MouseEvent event) {
    _recent.reset();
    if (event.detail > 0) {
      _recent.start();
    } else {
      _recent.stop();
    }
  }).toJS;

  ClickOrigin() {
    web.document.addEventListener('click', _classify, true.toJS);
  }

  bool get fromPointer => _recent.isRunning && _recent.elapsedMilliseconds < 350;

  void dispose() {
    web.document.removeEventListener('click', _classify, true.toJS);
  }
}
