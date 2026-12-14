import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

import '../audio/take_recorder.dart';
import 'mobile_io.dart';

typedef SfxPlayer = void Function(String asset);

SfxPlayer? get sfxPlayer => isNativeMobile ? _sounds.play : null;
final _sounds = _InterfaceSounds();

/// Reuse the six short UI samples. Stop even an in-flight sound when the
/// microphone opens. Drop native decoders when the app goes into the background.
class _InterfaceSounds with WidgetsBindingObserver {
  _InterfaceSounds() {
    WidgetsBinding.instance.addObserver(this);
    recordingsInProgress.addListener(() {
      if (recordingsInProgress.value > 0) _clear();
    });
  }

  final _players = <String, AudioPlayer>{};

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden) _clear();
  }

  void _clear() {
    for (final player in _players.values) {
      player.dispose().ignore();
    }
    _players.clear();
  }

  void play(String asset) => _play(asset).ignore();

  Future<void> _play(String asset) async {
    if (recordingsInProgress.value > 0 || appInBackground) return;
    final player = _players.putIfAbsent(asset, AudioPlayer.new);
    try {
      if (player.audioSource == null) {
        await player.setAsset(asset);
      } else {
        await player.seek(Duration.zero);
      }
      if (_players[asset] == player && !player.playing) await player.play();
    } catch (_) {
      if (_players[asset] == player) _players.remove(asset);
      await player.dispose();
    }
  }
}
