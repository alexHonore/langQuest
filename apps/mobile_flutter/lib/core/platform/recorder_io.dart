import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:record/record.dart';

import '../audio/audio_session.dart';
import '../audio/take_recorder.dart';
import '../audio/wav.dart';
import 'mobile_io.dart';
import 'playback_io.dart';

bool get canRecordTakes => isNativeMobile;
void prepareTakeRecorder() {} // No permission prompt until the learner presses the mic.
TakeRecorder createTakeRecorder() => NativeRecorder();

/// One recorder per press. Read PCM directly so a very short word, its level,
/// the preview, and the WAV sent for assessment all use the very same frames.
class NativeRecorder implements TakeRecorder {
  NativeRecorder({AudioRecorder? recorder}) : _recorder = recorder ?? AudioRecorder();

  static const _config = RecordConfig(encoder: AudioEncoder.pcm16bits, numChannels: 1, sampleRate: 16000, streamBufferSize: 1024);

  final AudioRecorder _recorder;
  final _pcm = BytesBuilder(copy: false);
  final _levels = StreamController<double>.broadcast();
  final _live = Completer<bool>();
  final _ended = Completer<void>();
  StreamSubscription<RecordState>? _state;
  StreamSubscription<Uint8List>? _stream;
  AppLifecycleListener? _lifecycle;
  bool _counted = false;
  bool _finishing = false;
  bool _aborted = false;
  Future<void>? _closing;
  int _rate = _config.sampleRate;
  int _peak = 0;

  @override
  Stream<double> get levels => _levels.stream;

  @override
  Future<void> start() async {
    if (_counted || _closing != null || appInBackground) throw const RecorderException(RecorderFailure.failed);
    _counted = true;
    recordingsInProgress.value++;
    _lifecycle = AppLifecycleListener(onHide: _interrupt);
    try {
      if (!await _recorder.hasPermission()) throw const RecorderException(RecorderFailure.blocked);
      if (_aborted) throw const RecorderException(RecorderFailure.failed);
      await _recorder.setOnConfigChanged((config) {
        if (config.numChannels != 1 || config.sampleRate <= 0 || (_pcm.isNotEmpty && config.sampleRate != _rate)) {
          _interrupt();
        } else {
          _rate = config.sampleRate;
        }
      });
      if (_aborted) throw const RecorderException(RecorderFailure.failed);
      _state = _recorder.onStateChanged().listen((state) {
        if (state != RecordState.record && !_finishing) _interrupt();
      }, onError: (Object _) => _interrupt());
      final input = await _recorder.startStream(_config);
      if (_aborted) throw const RecorderException(RecorderFailure.failed);
      _stream = input.listen(
        _capture,
        onError: (Object _) => _interrupt(),
        onDone: () {
          _ended.complete();
          if (!_finishing) _interrupt();
        },
      );
      // Ready means the device delivered samples, including silence. Do not
      // gate on loudness or discard the first syllable.
      if (!await _live.future.timeout(const Duration(seconds: 5)) || _aborted) throw const RecorderException(RecorderFailure.failed);
    } catch (error) {
      await dispose();
      if (error is RecorderException) rethrow;
      if (error is PlatformException) {
        final reason = '${error.code} ${error.message}'.toLowerCase();
        if (reason.contains('permission')) throw const RecorderException(RecorderFailure.blocked);
        if (reason.contains('no input') || reason.contains('no device')) throw const RecorderException(RecorderFailure.noMicrophone);
      }
      throw const RecorderException(RecorderFailure.failed);
    }
  }

  void _capture(Uint8List chunk) {
    if (_aborted || chunk.isEmpty) return;
    // Both native encoders yield complete little-endian mono frames.
    if (chunk.length.isOdd) return _interrupt();
    _pcm.add(chunk);
    final bytes = ByteData.sublistView(chunk);
    var peak = 0;
    for (var i = 0; i < chunk.length; i += 2) {
      peak = math.max(peak, bytes.getInt16(i, Endian.little).abs());
    }
    _peak = math.max(_peak, peak);
    _levels.add(peakToDbfs(peak / 32768));
    if (!_live.isCompleted) _live.complete(true);
  }

  void _interrupt() {
    if (!_aborted) unawaited(dispose());
  }

  @override
  Future<RecordedTake?> stop() async {
    if (!_live.isCompleted || _aborted || _finishing) {
      if (!_finishing) await dispose();
      return null;
    }
    _finishing = true;
    try {
      await _recorder.stop().timeout(const Duration(seconds: 3));
      await _ended.future.timeout(const Duration(seconds: 2));
      if (_aborted || _pcm.isEmpty) return null;
      return NativeTake(_pcm.takeBytes(), _rate, peakToDbfs(_peak / 32768));
    } finally {
      await dispose();
    }
  }

  @override
  Future<void> dispose() => _closing ??= _release();

  Future<void> _release() async {
    _aborted = true;
    _lifecycle?.dispose();
    if (!_live.isCompleted) _live.complete(false);
    _pcm.clear();
    unawaited(_levels.close());
    try {
      await _state?.cancel();
      await _stream?.cancel();
    } finally {
      await _recorder.dispose().catchError((Object _) {});
      if (_counted) {
        if (Platform.isIOS && recordingsInProgress.value == 1) await configurePlayback();
        recordingsInProgress.value--;
      }
    }
  }
}

class NativeTake implements RecordedTake {
  NativeTake(Uint8List pcm, this.rate, this.peakLevelDb) : _pcm = pcm, duration = Duration(microseconds: pcm.length ~/ 2 * 1000000 ~/ rate);

  final int rate;
  Uint8List _pcm;
  final _preview = TakePreview();
  @override
  final Duration duration;
  @override
  final double peakLevelDb;
  @override
  String get mimeType => 'audio/wav';

  @override
  Future<Uint8List> bytes() async => pcm16ToWav(_pcm, rate);

  @override
  Future<Uint8List> wav({int sampleRate = 16000}) async {
    if (sampleRate == rate || _pcm.isEmpty) return bytes();
    // Some devices negotiate a different input rate. Keep real time and
    // pitch when making the listening model's fixed-rate copy.
    final input = ByteData.sublistView(_pcm);
    final frames = _pcm.length ~/ 2;
    final output = ByteData(2 * (frames * sampleRate / rate).round());
    for (var i = 0; i < output.lengthInBytes; i += 2) {
      final pos = i ~/ 2 * rate / sampleRate;
      final left = pos.floor();
      final a = input.getInt16(left * 2, Endian.little);
      final b = input.getInt16(math.min(left + 1, frames - 1) * 2, Endian.little);
      output.setInt16(i, (a + (b - a) * (pos - left)).round(), Endian.little);
    }
    return pcm16ToWav(output.buffer.asUint8List(), sampleRate);
  }

  @override
  Future<void> play() async {
    if (_pcm.isNotEmpty) await _preview.play(pcm16ToWav(_pcm, rate));
  }

  @override
  void stop() => _preview.stop();

  @override
  void dispose() {
    stop();
    _pcm = Uint8List(0);
  }
}
