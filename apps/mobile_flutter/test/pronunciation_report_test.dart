import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:langquest_mobile/core/audio/wav.dart';
import 'package:langquest_mobile/core/backend/ai_rest.dart';
import 'package:langquest_mobile/core/backend/api_client.dart';
import 'package:langquest_mobile/core/backend/curriculum_ids.dart';
import 'package:langquest_mobile/core/backend/pronunciation_coach.dart';
import 'package:langquest_mobile/core/backend/pronunciation_report.dart';
import 'package:langquest_mobile/core/backend/server_course.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';

import 'recording_fakes.dart';
import 'support.dart';

const course = ServerCourse(enrollmentId: 'enr-1', targetVarietyId: 'es-ES', speechCheck: true);
const chapter = 'es_es_ch1';
const mission = 'es_greet';

Uint8List wavOf(int samples) => pcm16ToWav(Uint8List(samples * 2), 16000);

KeptTake take(String phrase, {int second = 0, String? reference, int samples = 1600, double? peak = -12}) => KeptTake(
  phraseId: '$chapter:$mission:$phrase',
  referenceId: reference ?? '$chapter:$mission:$phrase',
  wav: wavOf(samples),
  peakLevelDb: peak,
  at: DateTime.utc(2026, 12, 11, 10, 0, second),
);

http.Response ok(Map<String, Object?> data) =>
    http.Response(jsonEncode({'ok': true, 'data': data}), 200, headers: {'content-type': 'application/json; charset=utf-8'});

PronunciationReport reportOf(String missionKey, List<KeptTake> takes, {bool redo = false, int score = 70, List<String> rework = const []}) =>
    PronunciationReport(
      missionKey: missionKey,
      redo: redo,
      lines: [
        for (final t in takes)
          ReportLine(
            phraseId: t.phraseId,
            feedback: PronunciationFeedback(
              score: rework.contains(t.phraseId) ? 45 : 90,
              band: rework.contains(t.phraseId) ? PronunciationBand.hardToUnderstand : PronunciationBand.nativeLike,
              matchesTarget: true,
            ),
          ),
      ],
      score: score,
      band: PronunciationBand.clearAccent,
      summary: 'Clear overall.',
      strengths: const ['Good rhythm.'],
      focus: [if (rework.isNotEmpty) ReportFocus(title: 'The rolled r', tip: 'Tap the tongue once.', phraseIds: rework)],
      at: DateTime.utc(2026, 12, 11, 10, 5),
    );

void main() {
  group('ApiPronunciationReporter', () {
    test('Accent Lab checks mixed published phrases without reporting a lesson mission', () async {
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map;
        expect(body.containsKey('missionId'), isFalse);
        expect((body['takes'] as List).length, 4);
        return ok({'lines': [], 'score': null, 'band': 'no_speech', 'summary': '', 'strengths': [], 'focus': []});
      });
      final reporter = ApiPronunciationReporter(
        api: LangQuestApi(baseUrl: 'https://api.test', accessToken: () async => 't', client: client),
        course: course,
      );
      await reporter.report(
        chapterKey: accentLabReportKey,
        missionKey: accentLabReportKey,
        takes: [for (var i = 0; i < 4; i++) take('p$i', second: i)],
      );
    });
    test('the takes go together, as WAV, with the phrases\' server ids and the mission\'s; the answer maps back to the phrases', () async {
      final sent = <Map<String, Object?>>[];
      final hola = take('hola', second: 1);
      // A line repeated from another mission: the server knows the published line.
      final adios = take('adios', second: 2, reference: 'es_es_ch1:es_bye:adios', peak: null);
      final client = MockClient((request) async {
        expect(request.url.path, '/v1/speech/pronunciation-report');
        sent.add((jsonDecode(request.body) as Map).cast<String, Object?>());
        return ok({
          'reportId': '00000000-0000-4000-8000-000000000001',
          'targetVarietyId': 'es-ES',
          'method': 'ai_listening',
          'lines': [
            {
              'expressionId': expressionServerId(hola.referenceId),
              'score': 58,
              'band': 'clear_accent',
              'matchesTarget': true,
              'heard': 'Jola',
              'heardIpa': 'ˈxola',
              'targetIpa': 'ˈola',
              'words': [
                {'word': 'Hola', 'status': 'mispronounced', 'tip': 'The h is silent.'},
              ],
              'tip': 'Keep the h silent.',
            },
            {
              'expressionId': expressionServerId(adios.referenceId),
              'score': 91,
              'band': 'native_like',
              'matchesTarget': true,
              'heard': 'Adiós',
              'heardIpa': 'aˈðjos',
              'targetIpa': 'aˈðjos',
              'words': [],
              'tip': '',
            },
          ],
          'score': 75,
          'band': 'clear_accent',
          'summary': 'Easy to follow; one sound to fix.',
          'strengths': ['Your “d” in adiós is soft, as it should be.'],
          'focus': [
            {
              'title': 'The silent h',
              'tip': 'Start “hola” on the o.',
              'expressionIds': [expressionServerId(hola.referenceId), 'not-a-phrase-sent'],
            },
          ],
          'model': 'test/model',
          'version': 'ai-listening-report@test',
        });
      });
      final reporter = ApiPronunciationReporter(
        api: LangQuestApi(baseUrl: 'https://api.test', accessToken: () async => 't', client: client),
        course: course,
        newId: () => '00000000-0000-4000-8000-0000000000aa',
        clock: () => DateTime.utc(2026, 12, 11, 12),
      );
      final report = await reporter.report(chapterKey: chapter, missionKey: mission, takes: [hola, adios]);

      final body = sent.single;
      expect((body['enrollmentId'], body['targetVarietyId'], body['missionId']), ('enr-1', 'es-ES', missionServerId(chapter, mission)));
      expect(body['clientRequestId'], '00000000-0000-4000-8000-0000000000aa');
      final takes = (body['takes']! as List).cast<Map<String, Object?>>();
      expect([for (final t in takes) t['expressionId']], [expressionServerId(hola.referenceId), expressionServerId(adios.referenceId)]);
      final audio = takes.first['audio']! as Map;
      expect((audio['source'], audio['encoding'], audio['sampleRateHz']), ('inline', 'wav', 16000));
      expect(base64Decode(audio['base64'] as String), hola.wav);
      expect(takes.first['recording'], {'peakLevelDb': -12.0});

      expect((report.missionKey, report.redo, report.key, report.score, report.band), (mission, false, mission, 75, PronunciationBand.clearAccent));
      expect([for (final l in report.lines) l.phraseId], [hola.phraseId, adios.phraseId], reason: 'back to the phrases on screen');
      expect(report.lineOf(hola.phraseId)!.feedback.words.single.tip, 'The h is silent.');
      expect(report.strengths, ['Your “d” in adiós is soft, as it should be.']);
      expect(report.focus.single.phraseIds, [hola.phraseId], reason: 'an id that was not sent is dropped');
      expect(report.phrasesToRework, [hola.phraseId]);
      expect(report.at, DateTime.utc(2026, 12, 11, 12));
    });

    test('at most the 12 latest takes, within the size the API takes; a refusal is "unavailable"', () async {
      final counts = <int>[];
      var refuse = false;
      final client = MockClient((request) async {
        if (refuse) {
          return http.Response(
            jsonEncode({
              'ok': false,
              'error': {'code': 'provider_unavailable', 'message': 'x'},
            }),
            503,
            headers: {'content-type': 'application/json'},
          );
        }
        counts.add(((jsonDecode(request.body) as Map)['takes'] as List).length);
        return ok({'lines': [], 'score': null, 'band': 'no_speech', 'summary': '', 'strengths': [], 'focus': []});
      });
      final reporter = ApiPronunciationReporter(
        api: LangQuestApi(baseUrl: 'https://api.test', accessToken: () async => 't', client: client),
        course: course,
      );
      await reporter.report(
        chapterKey: chapter,
        missionKey: mission,
        takes: [for (var i = 0; i < 15; i++) take('p$i', second: i)],
      );
      // About 2 MB each: two fit in the request, not three.
      await reporter.report(
        chapterKey: chapter,
        missionKey: mission,
        takes: [for (var i = 0; i < 4; i++) take('big$i', second: i, samples: 1000000)],
      );
      expect(counts, [12, 2]);
      await expectLater(reporter.report(chapterKey: chapter, missionKey: mission, takes: const []), throwsA(isA<PronunciationReportUnavailable>()));
      refuse = true;
      await expectLater(reporter.report(chapterKey: chapter, missionKey: mission, takes: [take('hola')]), throwsA(isA<PronunciationReportUnavailable>()));
    });
  });

  test('when LangQuest\'s AI rests on the account, the refusal says until when (any other refusal is "unavailable")', () async {
    var details = <String, Object?>{'reason': 'ai_monthly_rest', 'resumesAt': '2027-01-01T00:00:00.000Z'};
    final client = MockClient(
      (request) async => http.Response(
        jsonEncode({
          'ok': false,
          'error': {'code': 'rate_limited', 'message': 'x', 'details': details},
        }),
        429,
        headers: {'content-type': 'application/json'},
      ),
    );
    final reporter = ApiPronunciationReporter(
      api: LangQuestApi(baseUrl: 'https://api.test', accessToken: () async => 't', client: client),
      course: course,
    );
    await expectLater(
      reporter.report(chapterKey: chapter, missionKey: mission, takes: [take('hola')]),
      throwsA(isA<PronunciationReportResting>().having((e) => e.until, 'until', DateTime.utc(2027))),
    );
    details = {'retryAfterSeconds': 30};
    await expectLater(reporter.report(chapterKey: chapter, missionKey: mission, takes: [take('hola')]), throwsA(isA<PronunciationReportUnavailable>()));
  });

  test('how a phrase sounded: no speech, and unknown statuses, are read safely', () {
    final silent = PronunciationFeedback.fromResponse({'score': null, 'band': 'no_speech', 'matchesTarget': false, 'words': []});
    expect((silent.score, silent.band), (null, PronunciationBand.noSpeech));
    final odd = PronunciationFeedback.fromResponse({
      'score': 40.4,
      'band': 'something_new',
      'words': [
        {'word': 'x', 'status': '???'},
      ],
    });
    expect((odd.score, odd.band, odd.words.single.sound), (40, PronunciationBand.offTarget, WordSound.mispronounced));
  });

  test('a report reads back as it was saved (with its redo apart), and says what to rework first', () {
    final report = reportOf(mission, [take('hola'), take('adios', second: 1), take('gracias', second: 2)], rework: ['$chapter:$mission:gracias']);
    final back = PronunciationReport.fromJson(jsonDecode(jsonEncode(report.toJson())) as Map<String, Object?>);
    expect(jsonEncode(back.toJson()), jsonEncode(report.toJson()));
    expect(back.phrasesToRework, ['$chapter:$mission:gracias']);
    final redo = reportOf(mission, [take('gracias')], redo: true);
    expect((redo.key, PronunciationReport.fromJson(jsonDecode(jsonEncode(redo.toJson())) as Map<String, Object?>).redo), ('$mission#redo', true));
  });

  group('MissionTakes', () {
    test('the latest take of each phrase, at most 12, for the 3 reports last practised for; forgetting spares later takes', () async {
      final container = await testContainer();
      addTearDown(container.dispose);
      final takes = container.read(missionTakesProvider.notifier);
      final first = take('hola');
      takes.keep(mission, first);
      final again = take('hola', second: 5);
      takes.keep(mission, again);
      expect(takes.takesFor(mission), [again]);
      for (var i = 0; i < 13; i++) {
        takes.keep(mission, take('p$i', second: 10 + i));
      }
      expect(takes.takesFor(mission), hasLength(12));
      expect(takes.takesFor(mission).map((t) => t.phraseId), isNot(contains(again.phraseId)), reason: 'the oldest phrase goes first');

      takes.keep('m2', take('a'));
      takes.keep('m3', take('a'));
      takes.keep(reportKeyOf('m3', redo: true), take('a'));
      expect(container.read(missionTakesProvider).keys, ['m2', 'm3', 'm3#redo'], reason: 'three reports at most');

      final reported = takes.takesFor('m2');
      final later = take('b', second: 30);
      takes.keep('m2', later);
      takes.forget('m2', reported);
      expect(takes.takesFor('m2'), [later]);
      takes.clear();
      expect(container.read(missionTakesProvider), isEmpty);
    });
  });

  group('ReportRequests', () {
    test('one model call for the mission\'s takes: saved, then forgotten; a failure keeps them to ask again', () async {
      final reporter = FakeReporter([(missionKey, takes, redo) => null, (missionKey, takes, redo) => reportOf(missionKey, takes, redo: redo)]);
      final container = ProviderContainer(overrides: [...await testOverrides(), pronunciationReporterProvider.overrideWithValue(reporter)]);
      addTearDown(container.dispose);
      final takes = container.read(missionTakesProvider.notifier)
        ..keep(mission, take('hola'))
        ..keep(mission, take('adios', second: 1));
      final requests = container.read(reportRequestsProvider.notifier);

      await requests.request(chapterKey: chapter, missionKey: mission);
      expect(container.read(reportRequestsProvider)[mission], ReportStatus.failed);
      expect(takes.takesFor(mission), hasLength(2), reason: 'kept to ask again');
      expect(container.read(missionReportsProvider), isEmpty);

      reporter.gate = Completer<void>();
      final pending = requests.request(chapterKey: chapter, missionKey: mission);
      expect(container.read(reportRequestsProvider)[mission], ReportStatus.listening);
      await requests.request(chapterKey: chapter, missionKey: mission);
      expect(reporter.calls, hasLength(2), reason: 'never twice at once');
      reporter.gate!.complete();
      await pending;
      expect(reporter.calls.last.takes.map((t) => t.phraseId), ['$chapter:$mission:hola', '$chapter:$mission:adios']);
      expect(container.read(reportRequestsProvider), isEmpty);
      expect(container.read(missionReportsProvider)[mission]!.lines, hasLength(2));
      expect(takes.takesFor(mission), isEmpty);

      // Nothing kept: no call.
      await requests.request(chapterKey: chapter, missionKey: mission);
      expect(reporter.calls, hasLength(2));
    });

    test('while LangQuest\'s AI rests, a report waits: its takes are kept, and none is sent until the AI is back', () async {
      final until = DateTime.now().add(const Duration(days: 3));
      final reporter = FakeReporter([
        (missionKey, takes, redo) => throw PronunciationReportResting(until),
        (missionKey, takes, redo) => reportOf(missionKey, takes),
      ]);
      final container = ProviderContainer(overrides: [...await testOverrides(), pronunciationReporterProvider.overrideWithValue(reporter)]);
      addTearDown(container.dispose);
      final takes = container.read(missionTakesProvider.notifier)..keep(mission, take('hola'));
      final requests = container.read(reportRequestsProvider.notifier);

      await requests.request(chapterKey: chapter, missionKey: mission);
      expect(container.read(reportRequestsProvider)[mission], ReportStatus.resting);
      expect(container.read(aiRestProvider), until);
      expect(takes.takesFor(mission), hasLength(1), reason: 'kept for when the AI is back');

      // Another mission's takes are not sent only to be refused.
      takes.keep('m2', take('a'));
      await requests.request(chapterKey: chapter, missionKey: 'm2');
      expect(container.read(reportRequestsProvider)['m2'], ReportStatus.resting);
      expect(reporter.calls, hasLength(1));

      // The AI is back: asked again, the report is made.
      container.read(aiRestProvider.notifier).restUntil(DateTime.now().subtract(const Duration(seconds: 1)));
      await requests.request(chapterKey: chapter, missionKey: mission);
      expect(container.read(missionReportsProvider)[mission], isNotNull);
      expect(container.read(reportRequestsProvider)[mission], isNull);
      expect(reporter.calls, hasLength(2));
    });

    test('a redo has its own takes and its own report; reports stay on the device until reset', () async {
      final reporter = FakeReporter([(missionKey, takes, redo) => reportOf(missionKey, takes, redo: redo, score: 88)]);
      final container = ProviderContainer(overrides: [...await testOverrides(), pronunciationReporterProvider.overrideWithValue(reporter)]);
      addTearDown(container.dispose);
      container.read(missionReportsProvider.notifier).save(reportOf(mission, [take('hola')], score: 60));
      container.read(missionTakesProvider.notifier).keep(reportKeyOf(mission, redo: true), take('hola', second: 9));
      await container.read(reportRequestsProvider.notifier).request(chapterKey: chapter, missionKey: mission, redo: true);
      expect(reporter.calls.single.redo, isTrue);
      final reports = container.read(missionReportsProvider);
      expect((reports[mission]!.score, reports['$mission#redo']!.score), (60, 88));

      // Read again from the device's storage.
      final stored = container.read(learnerStoreProvider).prefs.getString(MissionReports.key)!;
      final reopened = await testContainer(prefs: {MissionReports.key: stored});
      addTearDown(reopened.dispose);
      expect(reopened.read(missionReportsProvider).keys, unorderedEquals([mission, '$mission#redo']));
      reopened.read(missionReportsProvider.notifier).clear();
      expect(reopened.read(missionReportsProvider), isEmpty);
      expect(reopened.read(learnerStoreProvider).prefs.getString(MissionReports.key), isNull);
    });
  });
}
