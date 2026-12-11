import 'content_bundle.dart';
import 'content_models.dart';

/// The blank a course leaves in a line for the learner to complete.
final _blank = RegExp(r'…|\.\.\.');

/// A blank written against the word before it, or after it ("Je suis… / Je m'appelle…").
final _gluedBefore = RegExp(r'(?<=[\p{L}\p{N}])(?=…|\.\.\.)', unicode: true);
final _gluedAfter = RegExp(r'(?<=…|\.\.\.)(?=[\p{L}\p{N}])', unicode: true);

/// Whether [e] is a line in which the learner says their own name, with a blank for it ("Me llamo …", "smiti …",
/// "私は…です"). Another blank ("Soy de …") is not a name, and neither is an example name ("Меня зовут Анна.").
bool leavesNameBlank(Expression e) => e.byLearner && e.intentKey == 'introduce_name' && _blank.hasMatch(e.text);

/// [line] with [name] in its blank: in its text, its other forms (romanization, reading) and its meanings ("Je
/// m'appelle …"). It keeps its id, so its recording (which stops before the name) and its speech check stay the
/// course's line; it is [Expression.personal].
Expression withNameIn(Expression line, String name) {
  String fill(String text) => text.replaceAll(_blank, name);
  // A meaning is in a language written with spaces: the name stands apart from the words around it. (The line itself
  // keeps its own spacing: Japanese has none, 私はAlexです.)
  String fillMeaning(String text) => fill(text.replaceAll(_gluedBefore, ' ').replaceAll(_gluedAfter, ' '));
  return line.withWording(
    text: fill(line.text),
    forms: [for (final f in line.forms) ExpressionForm(script: f.script, scheme: f.scheme, text: fill(f.text))],
    meanings: {
      for (final entry in line.meanings.entries)
        entry.key: Meaning(
          meaning: fillMeaning(entry.value.meaning),
          note: entry.value.note,
          literal: entry.value.literal == null ? null : fillMeaning(entry.value.literal!),
        ),
    },
    personal: true,
  );
}

/// [original] with the learner's first [name] in every line that leaves it blank ([leavesNameBlank]): the learner's
/// own introduction, everywhere the line is shown. Without a [name], or without such a line, [original] itself.
ContentBundle withLearnerName(ContentBundle original, String? name) {
  if (name == null || name.isEmpty) return original;
  var changed = false;
  final chapters = [
    for (final chapter in original.chapters)
      if (!chapter.missions.any((m) => m.expressions.any(leavesNameBlank)))
        chapter
      else
        chapter.withMissions([
          for (final mission in chapter.missions)
            if (!mission.expressions.any(leavesNameBlank))
              mission
            else
              mission.withExpressions([
                for (final line in mission.expressions)
                  if (leavesNameBlank(line)) withNameIn(line, name) else line,
              ]),
        ]),
  ];
  for (var i = 0; i < chapters.length && !changed; i++) {
    changed = !identical(chapters[i], original.chapters[i]);
  }
  if (!changed) return original;
  return ContentBundle(
    tracks: original.tracks,
    chapters: chapters,
    loadedTracks: original.tracks.where((t) => original.isLoaded(t.id)).map((t) => t.id),
    skills: original.skills,
    roles: original.roles,
    examples: original.examples,
    voices: original.voices,
    speakerReferences: original.speakerReferences,
  );
}
