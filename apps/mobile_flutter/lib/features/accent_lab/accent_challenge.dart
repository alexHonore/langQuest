import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import 'accent_catalog.dart';
import 'lab_sample.dart';
import 'mouth_diagram.dart';

/// One turn per sound. Alternate finding the gesture and finding its
/// spelling. The tally counts choices only, never pronunciation or XP.
class AccentChallenge extends StatefulWidget {
  const AccentChallenge(this.accent, {super.key});
  final LabAccent accent;

  @override
  State<AccentChallenge> createState() => _AccentChallengeState();
}

class _AccentChallengeState extends State<AccentChallenge> {
  late List<SoundDrill> _round;
  late List<SoundDrill> _choices;
  final _misses = <SoundDrill>[];
  int _index = 0;
  SoundDrill? _picked;
  SoundDrill get _answer => _round[_index];
  bool get _gesture => _index.isEven;

  @override
  void initState() {
    super.initState();
    _start(widget.accent.sounds);
  }

  void _start(List<SoundDrill> sounds) {
    _round = [...sounds]..shuffle();
    _index = 0;
    _misses.clear();
    _prepare();
  }

  void _prepare() {
    _picked = null;
    final others = widget.accent.sounds.where((s) => s != _answer).toList()..shuffle();
    _choices = [_answer, ...others.take(2)]..shuffle();
  }

  void _pick(SoundDrill sound) {
    if (_picked != null) return;
    setState(() {
      _picked = sound;
      if (sound != _answer) _misses.add(_answer);
    });
  }

  void _next() => setState(() {
    _index++;
    if (_index < _round.length) _prepare();
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = LangQuestColors.of(context);
    final finished = _index == _round.length;
    final answered = _picked != null;
    final total = _round.length;
    return SingleChildScrollView(
      key: ValueKey((_round, _index, answered)),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(
            minHeight: 7,
            borderRadius: BorderRadius.circular(12),
            value: (_index + (answered && !finished ? 1 : 0)) / total,
            color: c.accent,
            backgroundColor: c.accentSoft,
          ),
          const SizedBox(height: 18),
          if (finished) ...[
            Icon(LucideIcons.flag, size: 48, color: c.accentText),
            const SizedBox(height: 14),
            Text(
              l.labResult,
              style: displayStyle(size: 25, color: c.textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(l.practiceDoneScore(total - _misses.length, total), textAlign: TextAlign.center),
            const SizedBox(height: 20),
            if (_misses.isNotEmpty) ...[
              Text('${l.abcReview} · ${_misses.map((s) => '[${s.ipa}]').join('   ')}', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => setState(() => _start(_misses)), child: Text(l.labReplay)),
              const SizedBox(height: 8),
            ],
            TactileButton(
              label: l.gamePlayAgain,
              icon: LucideIcons.rotateCcw,
              primary: _misses.isEmpty,
              onPressed: () => setState(() => _start(widget.accent.sounds)),
            ),
          ] else ...[
            Text(l.stepOf(_index + 1, total), style: eyebrowStyle(c.accentText)),
            const SizedBox(height: 8),
            if (answered) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  _picked == _answer ? l.firstCorrect : l.labFeedback,
                  style: displayStyle(size: 24, color: _picked == _answer ? c.success : c.textPrimary),
                ),
              ),
              const SizedBox(height: 12),
              SurfaceCard(
                child: Column(
                  children: [
                    SizedBox(width: 116, child: MouthDiagram(_answer.place)),
                    const SizedBox(height: 6),
                    LabSample(_answer),
                    const SizedBox(height: 12),
                    Text(
                      '[${_answer.ipa}]  ${_answer.gesture}',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.accentText, fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(_answer.tryIt, style: TextStyle(color: c.textPrimary, height: 1.4)),
                    const SizedBox(height: 14),
                    LabAudio(widget.accent, _answer),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TactileButton(label: l.next, icon: LucideIcons.arrowRight, onPressed: _next),
            ] else ...[
              Text(_gesture ? l.labMatchGesture : l.labMatchSound, style: displayStyle(size: 22, color: c.textPrimary)),
              const SizedBox(height: 14),
              SurfaceCard(
                color: c.accentSoft,
                child: Column(
                  children: [
                    Text(
                      '[${_answer.ipa}]',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: c.accentText),
                    ),
                    const SizedBox(height: 8),
                    if (_gesture) ...[
                      LabSample(_answer, compact: true),
                      const SizedBox(height: 12),
                      LabAudio(widget.accent, _answer),
                    ] else ...[
                      SizedBox(width: 104, child: MouthDiagram(_answer.place)),
                      Text(
                        _answer.gesture,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.textPrimary),
                      ),
                    ],
                  ],
                ),
              ),
              for (final choice in _choices) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  key: ValueKey('answer-${choice.ipa}'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 62),
                    backgroundColor: c.surface,
                    side: BorderSide(color: c.borderStrong),
                    foregroundColor: c.textPrimary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    padding: const EdgeInsets.all(12),
                  ),
                  onPressed: () => _pick(choice),
                  child: _gesture ? Text(choice.gesture, textAlign: TextAlign.center) : LabSample(choice, compact: true),
                ),
              ],
            ],
          ],
          const SizedBox(height: 16),
          ActionRow(icon: LucideIcons.audioLines, tint: c.accentText, title: l.labTitle, subtitle: l.labPitch, onTap: () => context.replace('/accent-lab')),
        ],
      ),
    );
  }
}
