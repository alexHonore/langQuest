import 'package:flutter/foundation.dart';

/// How a take sounded, in the AI's estimate.
enum PronunciationBand { nativeLike, clearAccent, hardToUnderstand, offTarget, noSpeech }

/// One word of the phrase, as the AI heard it.
enum WordSound { good, unclear, mispronounced, missing }

@immutable
class FeedbackWord {
  const FeedbackWord({required this.word, required this.sound, this.tip});

  final String word;
  final WordSound sound;

  /// In the learner's instruction language.
  final String? tip;
}

/// How one phrase of a mission sounded, in its pronunciation report (`POST /v1/speech/pronunciation-report`; the
/// fields are those of `pronunciation-feedback`'s answer): a listening model's estimate, never an acoustic measurement,
/// and not counted as progress (ADR-006).
@immutable
class PronunciationFeedback {
  const PronunciationFeedback({
    required this.score,
    required this.band,
    required this.matchesTarget,
    this.heard = '',
    this.heardIpa = '',
    this.targetIpa = '',
    this.words = const [],
    this.summary = '',
    this.tip = '',
  });

  factory PronunciationFeedback.fromResponse(Map<String, Object?> data) {
    String text(String key) => data[key] is String ? data[key] as String : '';
    return PronunciationFeedback(
      score: (data['score'] as num?)?.round(),
      band: switch (data['band']) {
        'native_like' => PronunciationBand.nativeLike,
        'clear_accent' => PronunciationBand.clearAccent,
        'hard_to_understand' => PronunciationBand.hardToUnderstand,
        'no_speech' => PronunciationBand.noSpeech,
        _ => PronunciationBand.offTarget,
      },
      matchesTarget: data['matchesTarget'] == true,
      heard: text('heard'),
      heardIpa: text('heardIpa'),
      targetIpa: text('targetIpa'),
      words: [
        for (final w in (data['words'] as List? ?? const []))
          if (w is Map && w['word'] is String)
            FeedbackWord(
              word: w['word'] as String,
              sound: switch (w['status']) {
                'good' => WordSound.good,
                'unclear' => WordSound.unclear,
                'missing' => WordSound.missing,
                _ => WordSound.mispronounced,
              },
              tip: w['tip'] is String && (w['tip'] as String).trim().isNotEmpty ? (w['tip'] as String).trim() : null,
            ),
      ],
      summary: text('summary'),
      tip: text('tip'),
    );
  }

  /// 0-100; null when nothing was listened to.
  final int? score;
  final PronunciationBand band;
  final bool matchesTarget;
  final String heard;
  final String heardIpa;
  final String targetIpa;
  final List<FeedbackWord> words;
  final String summary;
  final String tip;
}
