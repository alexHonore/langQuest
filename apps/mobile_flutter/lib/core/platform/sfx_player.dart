/// Playing the interface's short sounds: in the browser, an audio element per sound; elsewhere none (no audio plugin
/// in this build), so [sfxPlayer] is null there.
library;

export 'sfx_player_stub.dart' if (dart.library.js_interop) 'sfx_player_web.dart';
