# Результаты автоматических проверок — 6 декабря 2026

Flutter 3.50.2 / Dart 3.14.2. Локальные unit/widget: 41 тест прошёл. Analyze: без замечаний. Python: 16 тестов прошли. Domain smoke: 18 проверок в предыдущем подтверждённом прогоне.

Последний замер line coverage: **71,69% (952/1328)**. Порог строго больше 40% пройден. Ниже — файлы, вошедшие в фактический LCOV; это не покрытие нативного Kotlin/Swift, Firebase Rules или устройство/Firebase delivery.

| Файл в LCOV | Покрыто / строк | Покрытие |
|---|---:|---:|
| `lib/data/api_config.dart` | 9/12 | 75.00% |
| `lib/data/event_dto.dart` | 36/36 | 100.00% |
| `lib/data/event_repository.dart` | 59/59 | 100.00% |
| `lib/data/firebase_services.dart` | 25/110 | 22.73% |
| `lib/data/local_store.dart` | 133/143 | 93.01% |
| `lib/data/osm_tiles.dart` | 0/11 | 0.00% |
| `lib/domain/event.dart` | 17/17 | 100.00% |
| `lib/firebase_options.dart` | 7/9 | 77.78% |
| `lib/presentation/account_screens.dart` | 70/157 | 44.59% |
| `lib/presentation/app.dart` | 109/134 | 81.34% |
| `lib/presentation/catalog_screens.dart` | 130/162 | 80.25% |
| `lib/presentation/device_screens.dart` | 97/161 | 60.25% |
| `lib/presentation/event_map.dart` | 52/67 | 77.61% |
| `lib/presentation/providers.dart` | 107/142 | 75.35% |
| `lib/presentation/settings.dart` | 7/7 | 100.00% |
| `lib/presentation/widgets.dart` | 94/101 | 93.07% |

## Нативная проверка

iPhone Simulator: запуск, реальные REST-события, детали, избранное, OSM-тайлы/атрибуция, отказ GPS, темы, камера fallback, Google-вход, профиль и Firestore-запись проверены вручную. Это отдельные результаты, а не unit/widget-тесты.

Android CI integration дополнительно проверяет офлайн-перезапуск SQLite, Kotlin battery channel и экран лицензий; завершённый результат должен подтверждаться workflow и артефактами, а не наличием сценария.

PR: https://github.com/miracleunvrs/evently/pull/1

Автоматические отчёты и screenshots сохраняются workflow в evently-native-integration, APK — в evently-debug-apk. Release-подготовка отдельная; unsigned файлы не выдаются за подписанный релиз.
