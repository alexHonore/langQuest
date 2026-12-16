import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Coordinates all players, including asynchronous first listens. A new tap
/// or microphone press invalidates any previous playback before the next await.
class SpeechService {
  int _generation = 0;
  int get generation => _generation;
  final _failures = StreamController<void>.broadcast();
  final _stopListeners = <VoidCallback>{};
  void addStopListener(VoidCallback listener) => _stopListeners.add(listener);
  void removeStopListener(VoidCallback listener) => _stopListeners.remove(listener);

  void unavailable() {
    if (!_failures.isClosed) _failures.add(null);
  }

  Future<void> stop() async {
    _generation++;
    for (final listener in [..._stopListeners]) {
      listener();
    }
  }
}

final speechServiceProvider = Provider<SpeechService>((ref) {
  final service = SpeechService();
  ref.onDispose(service.stop);
  ref.onDispose(service._failures.close);
  return service;
});

final playbackFailureProvider = StreamProvider<void>((ref) => ref.watch(speechServiceProvider)._failures.stream);
