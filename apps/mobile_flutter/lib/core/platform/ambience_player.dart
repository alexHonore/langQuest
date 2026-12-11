/// Looping a place's ambience: in the browser, an audio element; elsewhere none in this build (no audio plugin), so
/// [ambienceLoopFactory] is null there.
library;

export 'ambience_player_stub.dart' if (dart.library.js_interop) 'ambience_player_web.dart';
