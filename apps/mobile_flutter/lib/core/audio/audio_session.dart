import 'package:audio_session/audio_session.dart';

import '../platform/mobile.dart';

/// Release the microphone's iOS routing after a take, before the room fades back in.
Future<void> configurePlayback() async {
  if (!isNativeMobile) return;
  try {
    await (await AudioSession.instance).configure(const AudioSessionConfiguration.speech());
  } catch (_) {
    // A device without a session can still open the text lesson.
  }
}
