// just_audio 0.10 marks its range API experimental. Keep it confined here
// so speech previews never have to be persisted to a temporary audio file.
// ignore_for_file: experimental_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../content/content_source.dart';

/// just_audio requests byte ranges over its loopback-only server. One player
/// per clip limits the lifetime of the URL to that playback. In particular,
/// a learner's preview is never written to the course cache or a temp file.
class MemoryClip extends StreamAudioSource {
  MemoryClip(this.bytes, this.mime);
  final Uint8List bytes;
  final String mime;

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final from = start ?? 0;
    final to = (end ?? bytes.length).clamp(from, bytes.length);
    return StreamAudioResponse(
      sourceLength: bytes.length,
      contentLength: to - from,
      offset: from,
      stream: Stream.value(Uint8List.sublistView(bytes, from, to)),
      contentType: mime,
    );
  }
}

/// The browser caches recorded course lines as they are heard. Do the same
/// on phones, only for public, immutable MP3s in the configured content bucket.
/// Authenticated URLs, synthesized replies and microphone audio stay out.
class CourseClips {
  CourseClips(this.root, {this.get = http.get, this.directory = getTemporaryDirectory});

  final Uri root;
  final Future<http.Response> Function(Uri) get;
  final Future<Directory> Function() directory;
  final _loading = <Uri, Future<File>>{};

  bool accepts(Uri uri) =>
      uri.scheme == 'https' && !uri.hasQuery && !uri.hasFragment && uri.toString().startsWith(root.resolve('audio/').toString()) && uri.path.endsWith('.mp3');

  Future<File> load(Uri uri) {
    if (!accepts(uri)) throw ArgumentError('Only public course audio may be cached');
    return _loading.putIfAbsent(
      uri,
      () => _load(uri).whenComplete(() {
        _loading.remove(uri);
      }),
    );
  }

  Future<File> _load(Uri uri) async {
    final dir = Directory('${(await directory()).path}/course-clips');
    final file = File('${dir.path}/${sha256.convert(utf8.encode(uri.toString()))}.mp3');
    if (await file.exists()) return file;
    final response = await get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200 || response.bodyBytes.isEmpty) throw const HttpException('Course clip unavailable');
    await dir.create(recursive: true);
    final temp = await File('${file.path}.part').writeAsBytes(response.bodyBytes);
    return temp.rename(file.path);
  }
}

final _clips = CourseClips(ContentLocation.parse(const String.fromEnvironment('LQ_CONTENT_BASE_URL')).base);

/// Join an in-flight public download if a learner taps while this runs.
/// Installed assets already live on the phone and need no network work.
void prepareNativeClip(String url) {
  final uri = Uri.tryParse(url);
  if (uri != null && _clips.accepts(uri)) _clips.load(uri).ignore();
}

Future<AudioSource> nativeSource(String url) async {
  final uri = Uri.parse(url);
  if (uri.scheme == 'asset' && uri.path.startsWith('/assets/')) return AudioSource.asset(uri.path.substring(1));
  if (uri.data case final data? when data.mimeType.startsWith('audio/')) {
    return MemoryClip(data.contentAsBytes(), data.mimeType);
  }
  if (_clips.accepts(uri)) {
    try {
      return AudioSource.file((await _clips.load(uri)).path);
    } on FileSystemException {
      // Playback still works without local storage.
    } on MissingPlatformDirectoryException {
      // A cache directory isn't available.
    }
  }
  if (uri.scheme == 'https') return AudioSource.uri(uri);
  throw const FormatException('Unsupported clip URL');
}
