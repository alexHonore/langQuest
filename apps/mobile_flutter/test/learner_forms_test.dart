import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/core/content/content_models.dart';
import 'package:langquest_mobile/core/content/speaker_forms.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';

import 'support.dart';

void main() {
  test('older profiles use both scripts and course grammar, and explicit choices round-trip', () {
    final previous = LearnerState.fromJson({'v': 1});
    expect(previous.speakerForm, SpeakerForm.course);
    expect(previous.scriptFor('russian'), ScriptDisplay.nativeFirst);
    expect(previous.choseScriptFor('russian'), isFalse);
    expect(previous.firstName, isNull);
    final chosen = LearnerState.fromJson(
      previous.copyWith(scripts: {'russian': ScriptDisplay.latinFirst}, firstName: 'Alex', speakerForm: SpeakerForm.feminine).toJson(),
    );
    expect(chosen.scriptFor('russian'), ScriptDisplay.latinFirst);
    expect(chosen.choseScriptFor('russian'), isTrue);
    expect(chosen.scriptFor('japanese'), ScriptDisplay.nativeFirst);
    expect(chosen.firstName, 'Alex');
    expect(chosen.speakerForm, SpeakerForm.feminine);
    expect(chosen.copyWith(firstName: null).firstName, isNull);
    expect(chosen.copyWith(speakerForm: SpeakerForm.masculine).firstName, 'Alex');
    expect(LearnerState.fromJson({'v': 1, 'speakerForm': 'obsolete'}).speakerForm, SpeakerForm.course);
    expect(LearnerState.fromJson({'v': 1, 'scripts': {'russian': 'obsolete', 'hindi': 'latinOnly'}}).scripts, {'hindi': ScriptDisplay.latinOnly});
  });

  test('the old Latin-letters switch keeps Latin letters for the courses it covered, and a later choice wins', () {
    final enrollments = [
      {'trackId': 'russian', 'source': 'fr'},
      {'trackId': 'japanese', 'source': 'fr'},
    ];
    final before = LearnerState.fromJson({'v': 1, 'latinOnly': true, 'enrollments': enrollments});
    expect(before.enrollments.map((e) => e.trackId), ['russian', 'japanese']);
    expect(before.scriptFor('russian'), ScriptDisplay.latinOnly);
    expect(before.scriptFor('japanese'), ScriptDisplay.latinOnly);
    // A course started later uses the default until the learner chooses.
    expect(before.choseScriptFor('hindi'), isFalse);
    final later = LearnerState.fromJson({
      'v': 1,
      'latinOnly': true,
      'enrollments': enrollments,
      'scripts': {'russian': 'nativeOnly'},
    });
    expect(later.scriptFor('russian'), ScriptDisplay.nativeOnly);
    expect(later.scriptFor('japanese'), ScriptDisplay.latinOnly);
    expect(LearnerState.fromJson({'v': 1, 'latinOnly': false, 'enrollments': enrollments}).scripts, isEmpty);
  });

  test('a first name is kept as typed, without line breaks, control characters or extra spaces', () {
    expect(cleanFirstName('  Alex  '), 'Alex');
    expect(cleanFirstName('Marie\nClaire'), 'Marie Claire');
    expect(cleanFirstName('Jean   -  Luc'), 'Jean - Luc');
    expect(cleanFirstName('Zoé\u0000'), 'Zoé');
    expect(cleanFirstName('Ngozi\u2028Ada'), 'Ngozi Ada');
    expect(cleanFirstName('   '), isNull);
    expect(cleanFirstName(''), isNull);
    expect(cleanFirstName('Алекс'), 'Алекс');
    expect(cleanFirstName('a' * 60), 'a' * maxFirstNameLength);
    // Characters, not UTF-16 units: an emoji counts once and is not cut in half.
    expect(cleanFirstName('😀' * 50)!.runes.length, maxFirstNameLength);
    expect(LearnerState.fromJson({'v': 1, 'firstName': '  Alex\n'}).firstName, 'Alex');
    expect(LearnerState.fromJson({'v': 1, 'firstName': 42}).firstName, isNull);
  });

  test('Darija personal agreement keeps the review id and its Latin reading, without playing the masculine clip', () {
    final female = forSpeaker(testBundle, SpeakerForm.feminine);
    final original = testBundle.mission('ary_meet_neighbour')!.expressions.singleWhere((e) => e.key == 'ana_ljar_jdid');
    final line = female.mission('ary_meet_neighbour')!.expressions.singleWhere((e) => e.id == original.id);
    expect(line.text, 'أنا الجارة الجديدة');
    expect(line.displayLabel(display: ScriptDisplay.latinOnly), 'ana ljara jdida');
    expect(line.meaningIn('fr')!.meaning, 'Je suis la nouvelle voisine.');
    expect(female.referenceFor(line.id), isNull);
    expect(forSpeaker(testBundle, SpeakerForm.masculine).referenceFor(line.id), line.id);
    expect(testBundle.mission('ary_meet_neighbour')!.expressions.singleWhere((e) => e.id == line.id).text, 'أنا الجار الجديد');
  });

  test('French instructions agree even when the Darija greeting itself is the same for both speakers', () {
    for (final form in [SpeakerForm.masculine, SpeakerForm.feminine]) {
      final course = forSpeaker(testBundle, form);
      final line = course.mission('ary_greet_and_introduce')!.expressions.singleWhere((e) => e.text == 'متشرفين');
      expect(line.meaningIn('fr')!.meaning, form == SpeakerForm.feminine ? 'Enchantée.' : 'Enchanté.');
      expect(course.referenceFor(line.id), line.id);
    }
  });

  test('Egyptian dialogue uses the authored alternate recording and preserves the character and addressee', () {
    final female = forSpeaker(testBundle, SpeakerForm.feminine);
    final raw = testBundle.mission('arabic_egyptian_meet_neighbour')!;
    final mission = female.mission(raw.key)!;
    final before = raw.expressions.singleWhere((e) => e.slotId == 'new_neighbour');
    final after = mission.expressions.singleWhere((e) => e.id == before.id);
    final alternate = raw.expressions.singleWhere((e) => e.text == 'أنا جارتك الجديدة.');
    expect(after.text, alternate.text);
    expect(after.romanization, alternate.romanization);
    expect(female.referenceFor(after.id), alternate.id);
    expect(testBundle.voices.clipOf(alternate.id), isNotNull);
    final greeting = raw.expressions.firstWhere((e) => e.text.contains('يا جاري'));
    final addressed = mission.expressions.singleWhere((e) => e.id == greeting.id);
    expect(addressed.text, contains('يا جارتي'));
    expect(addressed.byLearner, isFalse);
    final toWoman = female.mission('arabic_egyptian_ask_directions')!.expressions.singleWhere((e) => e.text == 'شكراً ليكي، تسلمي');
    expect(female.referenceFor(toWoman.id), toWoman.id);
  });
}
