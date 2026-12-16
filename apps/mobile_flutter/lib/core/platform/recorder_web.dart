import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../audio/take_recorder.dart';
import '../audio/wav.dart';
import 'browser_kind.dart';
import 'pcm_capture_web.dart';

/// The microphone needs a secure context and a supported capture path.
bool get canRecordTakes {
  try {
    final window = web.window;
    return window.isSecureContext &&
        window.navigator.has('mediaDevices') &&
        (window.has('MediaRecorder') || (window.has('AudioContext') && window.has('AudioWorkletNode')));
  } catch (_) {
    return false;
  }
}

TakeRecorder createTakeRecorder() => _WebTakeRecorder();

bool get _usePcm => currentBrowserKind() == BrowserKind.iosSafari || !web.window.has('MediaRecorder');

void prepareTakeRecorder() {
  if (_usePcm) unawaited(PcmCapture.warmUp());
}

/// getUserMedia refusals are DOMExceptions named NotAllowedError (refused), NotFoundError (no microphone), …
RecorderFailure _failureOf(Object error) {
  var name = '';
  try {
    name = '${(error as JSObject).getProperty<JSAny?>('name'.toJS).dartify()}';
  } catch (_) {}
  final text = '$name $error';
  if (text.contains('NotAllowedError') || text.contains('SecurityError') || text.contains('PermissionDenied')) {
    return RecorderFailure.blocked;
  }
  if (text.contains('NotFoundError') || text.contains('DevicesNotFound') || text.contains('OverconstrainedError')) {
    return RecorderFailure.noMicrophone;
  }
  return RecorderFailure.failed;
}

/// A short sequence of iOS retries can share a registered processor. Only
/// keep a suspended context after a clean stop. No stream, node, port or
/// previous take survives here, and the next press reacquires permission.
class _IdleProcessor {
  static web.AudioContext? _idle;
  static Timer? _expiry;
  static StreamSubscription<web.Event>? _visibility;

  static web.AudioContext? take() {
    final context = _idle;
    _idle = null;
    _expiry?.cancel();
    _visibility?.cancel();
    _visibility = null;
    if (context == null || context.state == 'closed') return null;
    if (context.state != 'suspended') {
      context.close().toDart.ignore();
      return null;
    }
    return context;
  }

  static void _close() => take()?.close().toDart.ignore();

  static void keep(web.AudioContext context) {
    _close();
    if (web.document.hidden || context.state != 'running') {
      context.close().toDart.ignore();
      return;
    }
    _idle = context;
    context.suspend().toDart.then<void>((_) {}, onError: (Object _) {
      if (_idle == context) _close();
    });
    _expiry = Timer(const Duration(seconds: 20), _close);
    _visibility = web.document.onVisibilityChange.listen((_) {
      if (web.document.hidden) _close();
    });
  }
}

class _WebTakeRecorder implements TakeRecorder {
  web.AudioContext? _context;
  web.MediaStream? _stream;
  web.MediaRecorder? _recorder;
  PcmCapture? _pcm;
  Completer<bool>? _ready;
  Completer<void>? _stopped;
  Timer? _meter;
  final _chunks = <web.Blob>[];
  final _levels = StreamController<double>.broadcast();
  final _clock = Stopwatch();
  double _peak = 0;
  bool _measured = false;
  bool _disposed = false;

  /// Whether this recorder is counted in [recordingsInProgress].
  bool _counted = false;

  @override
  Stream<double> get levels => _levels.stream;

  @override
  Future<void> start() async {
    if (_recorder != null || _pcm != null || _disposed) return;
    Future<bool>? preparing;
    final web.MediaStream stream;
    try {
      // Pause the room before Safari switches to the microphone audio route.
      _counted = true;
      recordingsInProgress.value++;
      final request = web.window.navigator.mediaDevices.getUserMedia(web.MediaStreamConstraints(audio: true.toJS)).toDart;
      try {
        final ready = _usePcm ? _IdleProcessor.take() : null;
        final context = _context = ready ?? web.AudioContext();
        if (ready != null) {
          context.resume().toDart.ignore();
          preparing = Future.value(true);
        } else if (_usePcm) {
          preparing = PcmCapture.prepare(context);
        }
      } catch (_) {}
      stream = await request;
    } catch (error) {
      _release();
      throw RecorderException(_failureOf(error));
    }
    _stream = stream;
    if (_disposed) {
      // Closed while the browser was asking for the microphone: give it back at once.
      _release();
      throw const RecorderException(RecorderFailure.failed);
    }
    try {
      final track = stream.getAudioTracks().toDart.first;
      final ready = _ready = Completer<bool>();
      var started = false;

      void checkReady() {
        if (!ready.isCompleted && started && track.readyState == 'live' && !track.muted && (_pcm != null || _recorder?.state == 'recording')) {
          ready.complete(true);
        }
      }

      void interrupted() {
        if (_recorder == null && _pcm == null) return;
        _release();
        if (!_levels.isClosed) unawaited(_levels.close());
      }

      track.addEventListener('unmute', ((web.Event _) => checkReady()).toJS);
      track.addEventListener(
        'mute',
        ((web.Event _) {
          if (ready.isCompleted) interrupted();
        }).toJS,
      );
      track.addEventListener('ended', ((web.Event _) => interrupted()).toJS);
      _peak = 0;
      _measured = false;

      if (preparing != null && await preparing) {
        if (_disposed) throw const RecorderException(RecorderFailure.failed);
        try {
          _pcm = PcmCapture(_context!, stream, (db) {
            if (_pcm == null) return;
            // Wait for the first block, even a quiet one. A loudness gate
            // would throw away the beginning of a word.
            started = true;
            checkReady();
            _levels.add(db);
          }, interrupted);
        } catch (_) {
          // Older WebKit builds may have AudioWorklet but no usable node.
        }
      }
      if (_disposed) throw const RecorderException(RecorderFailure.failed);
      if (_pcm == null) {
        final recorder = _recorder = web.MediaRecorder(stream);
        final stopped = _stopped = Completer<void>();
        recorder.addEventListener(
          'start',
          ((web.Event _) {
            started = true;
            checkReady();
          }).toJS,
        );
        recorder.addEventListener('error', ((web.Event _) => interrupted()).toJS);
        recorder.addEventListener(
          'dataavailable',
          ((web.BlobEvent event) {
            if (event.data.size > 0) _chunks.add(event.data);
          }).toJS,
        );
        recorder.addEventListener(
          'stop',
          ((web.Event _) {
            if (!stopped.isCompleted) stopped.complete();
            if (_recorder == recorder) interrupted();
          }).toJS,
        );
        recorder.start();
      }
      final live = await ready.future.timeout(const Duration(seconds: 5), onTimeout: () => false);
      if (!live || _disposed || track.muted || track.readyState != 'live' || (_pcm == null && _recorder?.state != 'recording')) {
        throw const RecorderException(RecorderFailure.failed);
      }
      _clock
        ..reset()
        ..start();
    } catch (_) {
      _release();
      throw const RecorderException(RecorderFailure.failed);
    }
    if (_pcm == null && _context != null) _meterFrom(_context!, stream);
  }

  /// The peak of each 50 ms of input, from an analyser on the same stream (MediaRecorder reports no level).
  void _meterFrom(web.AudioContext context, web.MediaStream stream) {
    try {
      if (context.state == 'suspended') context.resume().toDart.ignore();
      final analyser = context.createAnalyser()..fftSize = 2048;
      context.createMediaStreamSource(stream).connect(analyser);
      final samples = JSFloat32Array.withLength(analyser.fftSize);
      _meter = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (context.state != 'running') return;
        analyser.getFloatTimeDomainData(samples);
        var peak = 0.0;
        for (final sample in samples.toDart) {
          final magnitude = sample.abs();
          if (magnitude > peak) peak = magnitude;
        }
        _measured = true;
        if (peak > _peak) _peak = peak;
        if (!_levels.isClosed) _levels.add(peakToDbfs(peak));
      });
    } catch (_) {
      // No level: the take is still recorded, only not measured.
    }
  }

  @override
  Future<RecordedTake?> stop() async {
    final pcm = _pcm;
    if (pcm != null) {
      _pcm = null;
      var complete = false;
      try {
        final blob = await pcm.finish();
        if (blob == null || _disposed) return null;
        complete = true;
        return _WebTake(blob, web.URL.createObjectURL(blob), pcm.duration, pcm.peakDb);
      } finally {
        pcm.dispose();
        _release(reuseProcessor: complete);
      }
    }
    final recorder = _recorder;
    if (recorder == null) return null;
    _recorder = null;
    _meter?.cancel();
    _clock.stop();
    try {
      if (recorder.state != 'inactive') recorder.stop();
      await _stopped!.future.timeout(const Duration(seconds: 2));
    } catch (_) {
      // A missing final chunk can leave a truncated or unplayable file.
      _chunks.clear();
      return null;
    } finally {
      _release();
    }
    final peak = _measured ? peakToDbfs(_peak) : null;
    if (_chunks.isEmpty) return null;
    // Chrome names the codec (`audio/webm;codecs=opus`), Safari `audio/mp4`; an empty type is Chrome's WebM.
    final mime = recorder.mimeType.isEmpty ? (_chunks.first.type.isEmpty ? 'audio/webm' : _chunks.first.type) : recorder.mimeType;
    final blob = web.Blob(_chunks.toJS, web.BlobPropertyBag(type: mime));
    _chunks.clear();
    return _WebTake(blob, web.URL.createObjectURL(blob), _clock.elapsed, peak);
  }

  /// Stops the microphone (the browser's recording indicator goes off) and the level analyser.
  void _release({bool reuseProcessor = false}) {
    final ready = _ready;
    _ready = null;
    _pcm?.dispose();
    _pcm = null;
    if (ready != null && !ready.isCompleted) ready.complete(false);
    _recorder = null;
    _meter?.cancel();
    _meter = null;
    final stream = _stream;
    _stream = null;
    if (stream != null) {
      for (final track in stream.getTracks().toDart) {
        track.stop();
      }
    }
    final context = _context;
    _context = null;
    if (context != null && context.state != 'closed') {
      if (reuseProcessor) {
        _IdleProcessor.keep(context);
      } else {
        context.close().toDart.ignore();
      }
    }
    // Only bring the room audio back after releasing the input track.
    if (_counted) {
      _counted = false;
      recordingsInProgress.value--;
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    final recorder = _recorder;
    _recorder = null;
    try {
      if (recorder != null && recorder.state != 'inactive') recorder.stop();
    } catch (_) {}
    _chunks.clear();
    _release();
    if (!_levels.isClosed) await _levels.close();
  }
}

class _WebTake implements RecordedTake {
  _WebTake(this._blob, this._url, this.duration, this.peakLevelDb) {
    // Prepare only this take's private local URL, never the public clip pool.
    _ready = web.HTMLAudioElement()
      ..preload = 'auto'
      ..src = _url;
  }

  web.HTMLAudioElement? _ready;

  final web.Blob _blob;
  final String _url;
  @override
  final Duration duration;
  @override
  final double? peakLevelDb;

  @override
  String get mimeType => _blob.type;

  @override
  Future<Uint8List> bytes() async => (await _blob.arrayBuffer().toDart).toDart.asUint8List();

  /// Decodes the take (WAV, WebM/Opus or AAC in MP4) and renders it mono at [sampleRate] in an offline
  /// audio context, then writes 16-bit WAV.
  @override
  Future<Uint8List?> wav({int sampleRate = 16000}) => _toWav(_blob, sampleRate);
  web.HTMLAudioElement? _audio;
  Completer<bool>? _done;
  bool _disposed = false;

  @override
  Future<void> play() async {
    if (_disposed) return;
    stop();
    final done = Completer<bool>();
    void finish(bool played) {
      if (!done.isCompleted) done.complete(played);
    }

    final ready = _ready;
    _ready = null;
    final audio = ready != null && ready.error == null ? ready : (web.HTMLAudioElement()..src = _url);
    audio.onended = ((web.Event _) {
      if (done.isCompleted) return;
      finish(true);
      // play() on an ended element starts again from the beginning.
      _ready = audio;
    }).toJS;
    audio.onerror = ((web.Event _) => finish(false)).toJS;
    _audio = audio;
    _done = done;
    previewsInProgress.value++;
    try {
      // A blocked or undecodable preview must not look like a normal end.
      unawaited(audio.play().toDart.then<void>((_) {}, onError: (Object _) => finish(false)));
      if (!await done.future.timeout(duration + const Duration(seconds: 5), onTimeout: () => false)) {
        throw const ReplayException();
      }
    } finally {
      audio.onended = null;
      audio.onerror = null;
      if (_audio == audio) stop();
      previewsInProgress.value--;
    }
  }

  @override
  void stop() {
    final audio = _audio;
    _audio = null;
    audio?.pause();
    final done = _done;
    if (done != null && !done.isCompleted) done.complete(true);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    stop();
    _ready = null;
    web.URL.revokeObjectURL(_url);
  }
}

/// [blob] as 16-bit mono WAV at [sampleRate]; null when the browser cannot decode it (a helper returning the outcome:
/// no nullable local is captured by a closure, which dart2js has miscompiled in this file's catch blocks).
Future<Uint8List?> _toWav(web.Blob blob, int sampleRate) async {
  try {
    final data = await blob.arrayBuffer().toDart;
    final probe = web.OfflineAudioContext(web.OfflineAudioContextOptions(numberOfChannels: 1, length: 1, sampleRate: sampleRate));
    final decoded = await probe.decodeAudioData(data).toDart;
    final frames = (decoded.duration * sampleRate).ceil();
    if (frames <= 0) return null;
    final offline = web.OfflineAudioContext(web.OfflineAudioContextOptions(numberOfChannels: 1, length: frames, sampleRate: sampleRate));
    final source = offline.createBufferSource()..buffer = decoded;
    source.connect(offline.destination);
    source.start(0);
    final rendered = await offline.startRendering().toDart;
    final samples = rendered.getChannelData(0).toDart;
    final pcm = Uint8List(samples.length * 2);
    final view = ByteData.sublistView(pcm);
    for (var i = 0; i < samples.length; i++) {
      view.setInt16(i * 2, (samples[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
    }
    return pcm16ToWav(pcm, sampleRate);
  } catch (_) {
    return null;
  }
}
