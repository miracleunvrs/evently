import 'package:flutter/foundation.dart';

import '../domain/event.dart';

String resolveApiBaseUrl({
  required String configured,
  required bool release,
  required bool web,
  required bool android,
  String browserHost = 'localhost',
}) {
  if (configured.isNotEmpty) {
    final uri = Uri.tryParse(configured);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.scheme != 'https' && (release || uri.scheme != 'http'))) {
      throw const AppFailure('Укажите корректный HTTPS адрес API_BASE_URL.');
    }
    return configured.replaceAll(RegExp(r'/$'), '');
  }
  if (release ||
      (web && !{'localhost', '127.0.0.1', '::1'}.contains(browserHost))) {
    throw const AppFailure('Для этой сборки нужно настроить API_BASE_URL.');
  }
  if (web) return Uri(scheme: 'http', host: browserHost, port: 8000).toString();
  return android ? 'http://10.0.2.2:8000' : 'http://localhost:8000';
}

String get apiBaseUrl => resolveApiBaseUrl(
  configured: const String.fromEnvironment('API_BASE_URL'),
  release: kReleaseMode,
  web: kIsWeb,
  android: defaultTargetPlatform == TargetPlatform.android,
  browserHost: Uri.base.host,
);
