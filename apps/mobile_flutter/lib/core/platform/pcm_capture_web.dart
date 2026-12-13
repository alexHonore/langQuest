import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../audio/take_recorder.dart';
import '../audio/wav.dart';

/// Safari can return a playable-looking MP4 with missing audio on short
/// holds. Collect microphone samples on the audio thread instead. The level,
/// duration, replay and submitted audio all come from the same samples.
class PcmCapture {
  static Future<bool> prepare(web.AudioContext context) async {
    try {
      // Both calls begin in the press gesture, while permission is pending.
      if (context.state != 'running') context.resume().toDart.ignore();
      await context.audioWorklet.addModule(Uri.base.resolve('microphone.js').toString()).toDart.timeout(const Duration(seconds: 2));
      return true;
    } catch (_) {
      return false;
    }
  }

  PcmCapture(web.AudioContext context, web.MediaStream stream, void Function(double) onLevel, void Function() onError)
    : rate = context.sampleRate.round(),
      _source = context.createMediaStreamSource(stream),
      _node = web.AudioWorkletNode(context, 'langquest-microphone', web.AudioWorkletNodeOptions(channelCount: 1, channelCountMode: 'explicit')) {
    // Accepting the permission dialog can interrupt a previously running
    // iPad audio context as the system switches to microphone input.
    if (context.state != 'running') context.resume().toDart.ignore();
    _node.onprocessorerror = ((web.Event _) {
      if (_closed.isCompleted) return;
      _closed.complete(false);
      onError();
    }).toJS;
    _node.port.onmessage = ((web.MessageEvent event) {
      if (_closed.isCompleted) return;
      final data = event.data;
      if (data == null) {
        _closed.complete(true);
        return;
      }
      final samples = (data as JSInt16Array).toDart;
      _pcm.add(Uint8List.view(samples.buffer, samples.offsetInBytes, samples.lengthInBytes));
      var peak = 0;
      for (final sample in samples) {
        if (sample.abs() > peak) peak = sample.abs();
      }
      if (peak > _peak) _peak = peak;
      onLevel(peakToDbfs(peak / 32767));
    }).toJS;
    _source.connect(_node);
    _node.connect(context.destination);
  }

  final int rate;
  final web.MediaStreamAudioSourceNode _source;
  final web.AudioWorkletNode _node;
  final _closed = Completer<bool>();
  final _pcm = BytesBuilder(copy: false);
  int _peak = 0;

  double get peakDb => peakToDbfs(_peak / 32767);
  Duration get duration => Duration(microseconds: (_pcm.length * Duration.microsecondsPerSecond) ~/ (2 * rate));

  Future<web.Blob?> finish() async {
    _node.port.postMessage('stop'.toJS);
    // An interrupted worklet must not leave a partial recording for sending.
    if (!await _closed.future.timeout(const Duration(seconds: 1), onTimeout: () => false) || _pcm.isEmpty) return null;
    final bytes = pcm16ToWav(_pcm.toBytes(), rate);
    return web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'audio/wav'));
  }

  void dispose() {
    if (!_closed.isCompleted) _closed.complete(false);
    _source.disconnect();
    _node.disconnect();
    _node.port.close();
    _pcm.clear();
  }
}
