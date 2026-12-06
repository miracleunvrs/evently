import 'package:evently_mobile/data/api_config.dart';
import 'package:evently_mobile/domain/event.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String resolve({
    String configured = '',
    bool release = false,
    bool web = true,
    bool android = false,
    String host = 'localhost',
  }) => resolveApiBaseUrl(
    configured: configured,
    release: release,
    web: web,
    android: android,
    browserHost: host,
  );
  test('local debug web and emulators use the matching backend host', () {
    expect(resolve(), 'http://localhost:8000');
    expect(resolve(host: '127.0.0.1'), 'http://127.0.0.1:8000');
    expect(resolve(host: '::1'), 'http://[::1]:8000');
    expect(resolve(web: false, android: true), 'http://10.0.2.2:8000');
    expect(resolve(web: false), 'http://localhost:8000');
  });
  test('release and remote previews require explicit API configuration', () {
    expect(() => resolve(release: true), throwsA(isA<AppFailure>()));
    expect(() => resolve(host: 'preview.example'), throwsA(isA<AppFailure>()));
    expect(
      () => resolve(configured: 'http://example.test', release: true),
      throwsA(isA<AppFailure>()),
    );
    expect(
      resolve(configured: 'https://api.example.test/', release: true),
      'https://api.example.test',
    );
    expect(
      () => resolve(configured: 'https://user:password@example.test'),
      throwsA(isA<AppFailure>()),
    );
  });
}
