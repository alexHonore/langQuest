import '../../core/content/content_models.dart';
import '../../core/learning/journey.dart';
import '../learn/learn_content.dart';
import 'word_bank.dart';
import 'word_clips.g.dart';

/// A small, course-local vocabulary set. Its checkpoint is separate from
/// the scene's progress, the microphone checks and the ABCs game results.
class SceneWords {
  const SceneWords(this.key, this.words);

  final String key;
  final List<SceneWord> words;
  String get checkpoint => 'words/$key';
  String get recallCheckpoint => 'recall/$key';

  // Short practice cannot exempt a learner who later switches to Easy.
  bool completedBy(Journey path) => path.visits.contains(checkpoint) || path.quickVocabulary && path.visits.contains(recallCheckpoint);

  static List<SceneWords> forScene(String track, String blueprint, {bool basics = false, bool full = false, SpeakerForm form = SpeakerForm.course}) {
    final source = track == 'chinese-mandarin' ? 'chinese-simplified' : track;
    final bank = sceneVocabulary[source];
    if (bank == null) return const [];
    final keys = basics ? [Journey.basicsKey] : [blueprint, if (full) '$blueprint/full'];
    return [
      for (final key in keys)
        if (bank[key] case final words?) SceneWords(key, [for (final word in words) _inflect(word, source, form)]),
    ];
  }

  /// The course's illustrated dictionary, including words whose first
  /// occurrence depends on the route through the chapters.
  static Iterable<SceneWord> glossary(String track, SpeakerForm form) sync* {
    final source = track == 'chinese-mandarin' ? 'chinese-simplified' : track;
    final bank = sceneVocabulary[source];
    if (bank == null) return;
    for (final word in [...?replyVocabulary[source], ...bank.values.expand((deck) => deck)]) {
      yield _inflect(word, source, form);
    }
  }

  // Use the same agreements that speakers will see in the next line.
  static SceneWord _inflect(SceneWord word, String track, SpeakerForm form) {
    if (form != SpeakerForm.feminine) return word;
    return switch ((track, word.idea)) {
      ('russian', WordIdea.iWant) => const SceneWord(WordIdea.iWant, 'Я хотела бы', 'Ya khotela by'),
      ('arabic-moroccan', WordIdea.neighbour) => const SceneWord(WordIdea.neighbourF, 'الجارة', 'Ljara'),
      ('arabic-moroccan', WordIdea.newOne) => const SceneWord(WordIdea.newFemale, 'الجديدة', 'Ljdida'),
      ('russian', WordIdea.neighbour) => const SceneWord(WordIdea.neighbourF, 'Соседка', 'Sosedka'),
      ('russian', WordIdea.newOne) => const SceneWord(WordIdea.newFemale, 'Новая', 'Novaya'),
      ('spanish-latin-american' || 'spanish-spain', WordIdea.neighbour) => const SceneWord(WordIdea.neighbourF, 'Vecina'),
      ('spanish-latin-american' || 'spanish-spain', WordIdea.newOne) => const SceneWord(WordIdea.newFemale, 'Nueva'),
      ('portuguese-brazilian' || 'portuguese-european', WordIdea.thanks) => const SceneWord(WordIdea.thanks, 'Obrigada'),
      _ => word,
    };
  }

  Expression expression(int index) {
    final word = words[index];
    final id = 'word/$key/$index';
    return Expression(
      id: id,
      key: id,
      intentKey: id,
      slotId: null,
      speaker: Speaker.learner,
      text: word.text,
      forms: [if (word.latin case final reading?) ExpressionForm(script: 'Latn', scheme: 'transliteration', text: reading)],
      register: 'neutral',
      meanings: {
        'fr': Meaning(meaning: word.idea.fr),
        'en': Meaning(meaning: word.idea.en),
      },
    );
  }

  /// The excerpt cut from a course line for "please", where there is one.
  String? clipFor(String track, int index) {
    final phrase = words[index];
    if (phrase.idea != WordIdea.please) return null;
    return const {'russian', 'lingala', 'swahili', 'spanish-latin-american'}.contains(track) ? 'assets/sounds/beginner/$track-please.mp3' : null;
  }

  /// The word's own bundled recording ([wordClip]).
  String? recordingFor(String track, int index) => wordClip(track, words[index].text);

  // Never play a longer sentence under an isolated word. Local practice ids
  // must never be sent to the server as curriculum expression ids.
  Expression? audioFor(int index, Iterable<Expression> candidates) {
    final target = normalizeForCompare(words[index].text);
    return candidates.where((line) => !line.personal && normalizeForCompare(line.text) == target).firstOrNull;
  }
}

/// The bundled recording of [text], a word of [track]'s picture decks (`word_clips.g.dart`, made by
/// `scripts/src/synthesize-word-audio.ts`): every word card can be heard, offline too, whether or not a course line
/// says the word alone and whatever voices the device has.
String? wordClip(String track, String text) {
  final clips = wordClips[track == 'chinese-mandarin' ? 'chinese-simplified' : track];
  if (clips == null) return null;
  if (clips[text] case final file?) return file;
  final target = normalizeForCompare(text);
  if (target.isEmpty) return null;
  for (final entry in clips.entries) {
    if (normalizeForCompare(entry.key) == target) return entry.value;
  }
  return null;
}
