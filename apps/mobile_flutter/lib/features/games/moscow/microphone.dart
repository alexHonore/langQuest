import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/audio/take_recorder.dart';
import '../../adventure/hold_button.dart';
import '../../learn/record_take.dart';
import 'city_controls.dart';

/// One hold, one recorder. Only an intentional release can send a take.
/// Permission delays, interruptions and the time limit never submit one.
class StreetMicrophone extends StatefulWidget {
  const StreetMicrophone({
    super.key,
    required this.create,
    required this.local,
    required this.recording,
    required this.submit,
    required this.onRelease,
    required this.error,
    this.unavailable,
  });
  final TakeRecorder Function() create;
  final bool local;
  final ValueChanged<bool> recording;
  final ValueChanged<RecordedTake> submit;
  final VoidCallback onRelease;
  final ValueChanged<String> error;
  // The microphone could not be opened at all.
  final VoidCallback? unavailable;
  @override
  State<StreetMicrophone> createState() => _StreetMicrophoneState();
}

class _StreetMicrophoneState extends State<StreetMicrophone> {
  TakeRecorder? recorder;
  StreamSubscription<double>? subscription;
  Timer? limit;
  bool opening = false, finishing = false;

  Future<void> _start() async {
    if (recorder != null || finishing) return;
    final mic = recorder = widget.create();
    widget.recording(true);
    setState(() => opening = true);
    try {
      await mic.start();
      if (!mounted || mic != recorder) return;
      setState(() => opening = false);
      subscription = mic.levels.listen((_) {}, onDone: () => _drop('Enregistrement interrompu.'), onError: (_) => _drop('Micro indisponible.'));
      limit = Timer(const Duration(seconds: 15), () => _drop('Essayez une réponse de moins de 15 secondes.'));
    } catch (_) {
      if (mounted && recorder == mic) {
        _drop('Micro indisponible. Vérifiez les autorisations, ou écrivez votre réponse.');
        widget.unavailable?.call();
      }
    }
  }

  TakeRecorder? _detach() {
    limit?.cancel();
    unawaited(subscription?.cancel());
    subscription = null;
    final mic = recorder;
    recorder = null;
    opening = false;
    return mic;
  }

  void _drop([String? reason]) {
    final mic = _detach();
    if (mic == null) return;
    unawaited(mic.dispose());
    if (!mounted) return;
    widget.recording(false);
    if (reason != null) widget.error(reason);
    setState(() {});
  }

  Future<void> _release() async {
    if (opening) {
      _drop('Attendez l’ouverture du micro.');
      return;
    }
    final mic = _detach();
    if (mic == null) return;
    widget.onRelease();
    setState(() => finishing = true);
    RecordedTake? take;
    try {
      take = await mic.stop();
    } catch (_) {
      /* A lost input device returns no take. */
    } finally {
      unawaited(mic.dispose());
    }
    if (!mounted) {
      take?.dispose();
      return;
    }
    setState(() => finishing = false);
    widget.recording(false);
    if (take == null || RecordTake.tooShort(take, held: true) || isSilentTake(take.peakLevelDb)) {
      take?.dispose();
      widget.error('Aucune parole détectée. Réessayez en maintenant le bouton.');
      return;
    }
    widget.submit(take);
  }

  @override
  void dispose() {
    unawaited(_detach()?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = recorder != null && !opening;
    return HoldButton(
      active: active,
      opening: opening,
      finishing: finishing,
      enabled: !finishing,
      local: widget.local,
      start: _start,
      release: _release,
      cancel: (why) => _drop(why == HoldCancellation.tap ? null : 'Enregistrement interrompu.'),
      face: PrimaryAction(
        active ? LucideIcons.audioLines : LucideIcons.mic,
        opening
            ? 'Ouverture du micro…'
            : finishing
            ? 'Un instant…'
            : active
            ? 'Relâchez pour terminer'
            : 'Maintenez pour parler',
        active: active,
      ),
    );
  }
}
