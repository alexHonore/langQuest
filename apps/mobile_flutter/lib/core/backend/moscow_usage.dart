import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'account.dart';
import 'api_client.dart';

final moscowUsageProvider = Provider<ValueNotifier<DateTime?>>((ref) {
  final value = ValueNotifier<DateTime?>(null);
  ref.onDispose(value.dispose);
  return value;
});

int daysUntilReset(DateTime reset, DateTime now) => (reset.difference(now).inMilliseconds / Duration.millisecondsPerDay).ceil().clamp(1, 32);

String restMessage(DateTime reset, DateTime now) {
  final days = daysUntilReset(reset, now);
  return 'Revenez dans $days jour${days == 1 ? '' : 's'} pour reprendre les échanges avec l’IA. La balade et les exercices écrits restent disponibles.';
}

/// Only Moscow requests to our production service carry a session. Neither
/// arbitrary preview hosts nor shared vocabulary requests receive credentials.
class MoscowClient extends http.BaseClient {
  MoscowClient(this.inner, this.api, this.rest);
  final http.Client inner;
  final LangQuestApi? api;
  final ValueNotifier<DateTime?> rest;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.origin != 'https://langquest-moscow-pilot.langquest-nsh.workers.dev') return inner.send(request);
    if (request.url.path == '/course-audio' && (request is! http.Request || (jsonDecode(request.body) as Map)['kind'] != 'moscow')) return inner.send(request);
    if (!const ['/course-audio', '/turn-audio', '/chat', '/voice', '/usage'].contains(request.url.path)) return inner.send(request);
    final session = api;
    if (session != null) {
      final token = await session.accessToken();
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
        if (session.installationId != null) request.headers['X-Installation-Id'] = session.installationId!;
        request.followRedirects = false;
      }
    }
    final response = await inner.send(request);
    if (response.statusCode != 429) return response;
    final bytes = await response.stream.toBytes();
    try {
      final body = jsonDecode(utf8.decode(bytes));
      final error = body is Map ? body['error'] : null;
      if (error is Map && error['code'] == 'rate_limited' && error['details'] is Map) {
        final reset = ApiException(429, 'rate_limited', '', (error['details'] as Map).cast<String, Object?>()).aiRestsUntil;
        if (reset != null && reset.isAfter(DateTime.now())) rest.value = reset;
      }
    } on FormatException {
      // Legacy rate limiters may have an empty or plain-text body.
    }
    return http.StreamedResponse(Stream.value(bytes), 429, headers: response.headers, request: request);
  }

  @override
  void close() => inner.close();
}

final moscowClientProvider = Provider<http.Client>((ref) {
  final client = MoscowClient(http.Client(), ref.watch(apiProvider), ref.watch(moscowUsageProvider));
  ref.onDispose(client.close);
  return client;
});

/// A single read when opening settings. No background polling or AI calls.
typedef MoscowAllowance = ({int? percent, DateTime reset});

Future<MoscowAllowance?> readMoscowAllowance(http.Client client, Uri base) async {
  try {
    final response = await client.post(base.resolve('/usage'), headers: {'content-type': 'application/json'}, body: '{}').timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) return null;
    final data = jsonDecode(response.body) as Map;
    if (!data.containsKey('percent')) return null;
    final reset = DateTime.parse(data['resumesAt'] as String);
    final percent = data['percent'] as int?;
    if (!reset.isAfter(DateTime.now()) || (percent != null && (percent < 0 || percent > 100))) return null;
    return (percent: percent, reset: reset);
  } catch (_) {
    return null;
  }
}
