@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:langquest_mobile/core/audio/clip_player.dart';
import 'package:langquest_mobile/core/audio/take_recorder.dart';
import 'package:langquest_mobile/core/audio/wav.dart';
import 'package:langquest_mobile/core/backend/account.dart';
import 'package:langquest_mobile/core/content/content_source.dart';
import 'package:langquest_mobile/core/platform/ambience_io.dart';
import 'package:langquest_mobile/core/platform/clip_source_io.dart';
import 'package:langquest_mobile/core/platform/playback_io.dart';
import 'package:langquest_mobile/core/platform/recorder_io.dart';
import 'package:record/record.dart';

/// Stand in only for the native channels. The buffering, lifecycle, permission
/// logic, meter, media decoding and WAV conversion are the real adapters.
class _Mic implements AudioRecorder {
  final permission = Completer<bool>();
  final frames = StreamController<Uint8List>();
  final states = StreamController<RecordState>.broadcast();
  final requested = Completer<RecordConfig>();
  int releases = 0;
  void Function(RecordConfig)? adjusted;

  @override
  Future<bool> hasPermission({bool request = true}) => permission.future;
  @override
  Future<void> setOnConfigChanged(void Function(RecordConfig)? callback) async => adjusted = callback;
  @override
  Stream<RecordState> onStateChanged() => states.stream;
  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    requested.complete(config);
    return frames.stream;
  }

  @override
  Future<String?> stop() async {
    states.add(RecordState.stop);
    await frames.close();
    return null;
  }

  @override
  Future<void> dispose() async {
    releases++;
    if (!frames.isClosed) unawaited(frames.close());
    await states.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Output implements AudioPlayer {
  final started = Completer<void>();
  final ended = Completer<void>();
  LoopMode? loop;
  @override
  double speed = 1;
  @override
  double volume = 0;
  int releases = 0;
  @override
  bool playing = false;
  @override
  Stream<PlayerException> get errorStream => const Stream.empty();
  @override
  Duration get position => const Duration(milliseconds: 200);
  @override
  Duration get duration => const Duration(milliseconds: 800);
  @override
  ProcessingState get processingState => ended.isCompleted ? ProcessingState.completed : ProcessingState.ready;
  @override
  Future<Duration?> setAudioSource(AudioSource source, {bool preload = true, int? initialIndex, Duration? initialPosition}) async => duration;
  @override
  Future<Duration?> setAsset(String asset, {String? package, bool preload = true, Duration? initialPosition, dynamic tag}) async => duration;
  @override
  Future<void> setSpeed(double value) async => speed = value;
  @override
  Future<void> setVolume(double value) async => volume = value;
  @override
  Future<void> setLoopMode(LoopMode mode) async => loop = mode;
  @override
  Future<void> play() {
    if (!started.isCompleted) started.complete();
    playing = true;
    return ended.future;
  }

  @override
  Future<void> pause() async => playing = false;
  @override
  Future<void> dispose() async {
    releases++;
    playing = false;
    if (!ended.isCompleted) ended.complete();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    expect(recordingsInProgress.value, 0);
    expect(voicesPlaying.value, 0);
    expect(previewsInProgress.value, 0);
  });

  test('a short word survives a quiet first block and a final block on release', () async {
    final mic = _Mic()..permission.complete(true);
    final recorder = NativeRecorder(recorder: mic);
    final opening = recorder.start();
    expect(recordingsInProgress.value, 1);
    final config = await mic.requested.future;
    expect((config.sampleRate, config.encoder, config.numChannels), (16000, AudioEncoder.pcm16bits, 1));
    mic.frames.add(Uint8List(1600));
    await opening;
    final level = recorder.levels.first;
    final word = Uint8List(1600);
    ByteData.sublistView(word).setInt16(0, -16384, Endian.little);
    mic.frames.add(word);
    expect(await level, closeTo(-6.02, .01));
    mic.frames.add(Uint8List(1600));
    final take = (await recorder.stop())!;
    expect(take.duration, const Duration(milliseconds: 150));
    expect(take.peakLevelDb, closeTo(-6.02, .01));
    expect(apiEncodingFor(take.mimeType), 'wav');
    final wav = await take.bytes();
    expect(isRiff(wav), isTrue);
    expect(wav.length, 4844);
    expect(ByteData.sublistView(wav).getInt16(1644, Endian.little), -16384);
    expect(await take.wav(), wav);
    await recorder.dispose();
    expect(mic.releases, 1);
    take.dispose();
  });

  test('negotiated input rate is preserved for replay and converted for assessment', () async {
    final mic = _Mic()..permission.complete(true);
    final recorder = NativeRecorder(recorder: mic);
    final opening = recorder.start();
    final config = await mic.requested.future;
    mic.adjusted!(config.copyWith(sampleRate: 48000));
    mic.frames.add(Uint8List(4800));
    await opening;
    final take = (await recorder.stop())!;
    expect(take.duration.inMilliseconds, 50);
    expect(isSilentTake(take.peakLevelDb), isTrue);
    expect(ByteData.sublistView(await take.bytes()).getUint32(24, Endian.little), 48000);
    final wav = (await take.wav())!;
    expect(wav.length, 1644);
    expect(ByteData.sublistView(wav).getUint32(24, Endian.little), 16000);
    take.dispose();
  });

  test('denied permission and a cancellation during the prompt never start capture', () async {
    for (final cancel in [false, true]) {
      final mic = _Mic();
      final recorder = NativeRecorder(recorder: mic);
      final failure = expectLater(
        recorder.start(),
        throwsA(isA<RecorderException>().having((e) => e.failure, 'reason', cancel ? RecorderFailure.failed : RecorderFailure.blocked)),
      );
      if (cancel) await recorder.dispose();
      mic.permission.complete(cancel);
      await failure;
      expect(mic.requested.isCompleted, isFalse);
      expect(mic.releases, 1);
    }
  });

  test('a route interruption closes the meter, releases the microphone and discards the take', () async {
    final mic = _Mic()..permission.complete(true);
    final recorder = NativeRecorder(recorder: mic);
    final opening = recorder.start();
    await mic.requested.future;
    mic.frames.add(Uint8List(1600));
    await opening;
    final closed = recorder.levels.drain<void>();
    mic.states.add(RecordState.pause);
    await closed;
    expect(await recorder.stop(), isNull);
    expect(mic.releases, 1);
  });

  test('in-memory clips answer decoder range requests, including the final partial chunk', () async {
    final bytes = pcm16ToWav(Uint8List(200), 16000);
    final clip = await nativeSource('data:audio/wav;base64,${base64Encode(bytes)}') as MemoryClip;
    final part = await clip.request(230, 320);
    expect((part.offset, part.contentLength, part.sourceLength, part.contentType), (230, 14, bytes.length, 'audio/wav'));
    expect(await part.stream.single, bytes.sublist(230));
    expect(await (await clip.request()).stream.single, bytes);
    await expectLater(nativeSource('file:///private/file.mp3'), throwsFormatException);
  });

  test('lip sync measures decoded MP3 and WAV in 50 ms intervals', () {
    final pcm = Uint8List(3200);
    ByteData.sublistView(pcm).setInt16(1710, 16384, Endian.little);
    expect(clipPeaks(pcm16ToWav(pcm, 16000)), [0.0, .8]);
    final peaks = clipPeaks(File('assets/sounds/beginner/arabic-moroccan-word.mp3').readAsBytesSync());
    expect(peaks, contains(greaterThan(.1)));
    expect(peaks.toSet().length, greaterThan(2));
  });

  test('bundled sound and repaired narration resolve to installed assets, never the website', () async {
    const path = 'assets/sounds/story/';
    final asset = Directory(path).listSync().whereType<File>().firstWhere((f) => f.path.endsWith('.mp3')).path;
    final url = bundledClipUrl(asset);
    expect(url, 'asset:///$asset');
    expect((await nativeSource(url) as UriAudioSource).uri.toString(), url);
    final repairs = File('assets/audio/repairs.json').readAsStringSync();
    final location = ContentLocation.parse(null).withAudioRepairs(repairs, bundledAudioRoot);
    for (final entry in (jsonDecode(repairs) as Map).entries) {
      final uri = location.clip('assets/audio/${entry.key}');
      expect(uri.scheme, 'asset');
      expect(File(uri.path.substring(1)).existsSync(), isTrue);
    }
  });

  test('only public course clips are cached, and hearing them again needs no network', () async {
    final dir = await Directory.systemTemp.createTemp('course-clips-test');
    addTearDown(() => dir.delete(recursive: true));
    final root = Uri.parse('https://content.test/lessons/');
    var calls = 0;
    final cache = CourseClips(
      root,
      directory: () async => dir,
      get: (uri) async {
        calls++;
        return http.Response.bytes([1, 2, 3], 200);
      },
    );
    final clip = root.resolve('audio/lines/test.mp3');
    expect(cache.accepts(clip), isTrue);
    expect(cache.accepts(clip.replace(query: 'token=abc')), isFalse);
    expect(cache.accepts(clip.replace(host: 'api.test')), isFalse);
    expect(cache.accepts(root.resolve('accounts/speech.mp3')), isFalse);
    await Future.wait([cache.load(clip), cache.load(clip)]);
    expect(await (await cache.load(clip)).readAsBytes(), [1, 2, 3]);
    expect(calls, 1);
  });

  testWidgets('a stopped load cannot play over a new line, and the mic preempts a voice', (tester) async {
    final waiting = Completer<AudioSource>();
    final first = _Output(), second = _Output();
    final queue = [first, second];
    final player = NativeClipPlayer(makePlayer: () => queue.removeAt(0), source: (url) => url == 'pending' ? waiting.future : nativeSource(url));
    final stale = player.play('pending');
    final progress = <double>[];
    player.progress.listen(progress.add);
    final next = player.play('asset:///assets/sounds/ui/flip.mp3', rate: .55);
    await tester.pump();
    await stale;
    waiting.complete(AudioSource.asset('old.mp3'));
    await tester.pump(const Duration(milliseconds: 60));
    expect(first.started.isCompleted, isFalse);
    expect(second.speed, .55);
    expect(progress, [.25]);
    expect(voicesPlaying.value, 1);
    recordingsInProgress.value++;
    await tester.pump();
    await next;
    recordingsInProgress.value--;
    expect(second.releases, 1);
    player.dispose();
  });

  testWidgets('ambience fades, pauses for recording, resumes and releases', (tester) async {
    final output = _Output();
    final room = NativeAmbience('cafe.mp3', player: output);
    room.fadeTo(1, over: const Duration(milliseconds: 200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(output.loop, LoopMode.one);
    expect(output.volume, .5);
    recordingsInProgress.value++;
    room.fadeTo(0, over: Duration.zero);
    expect(output.playing, isFalse);
    expect(output.volume, 0);
    recordingsInProgress.value--;
    room.fadeTo(.35, over: Duration.zero);
    expect(output.playing, isTrue);
    expect(output.volume, .35);
    room.dispose();
    await tester.pump(const Duration(milliseconds: 600));
    expect(output.releases, 1);
  });

  test('account callbacks accept only the registered route with a one-time code or error', () {
    expect(isMobileAuthCallback(Uri.parse('$mobileAuthCallback?code=one')), isTrue);
    expect(isMobileAuthCallback(Uri.parse('$mobileAuthCallback?error=expired')), isTrue);
    for (final invalid in [
      'https://example.test?code=abc',
      'org.langquest.mobile://other/callback?code=abc',
      '$mobileAuthCallback?code=abc&code=def',
      '$mobileAuthCallback#access_token=abc',
      '$mobileAuthCallback?code=a&refresh_token=b',
      mobileAuthCallback,
    ]) {
      expect(isMobileAuthCallback(Uri.parse(invalid)), isFalse, reason: invalid);
    }
  });
}
