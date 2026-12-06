> Обновление 6 декабря: карта переведена на OpenStreetMap. Актуальные проверки: NATIVE_VERIFICATION.md, FIREBASE_CONNECTED.md и LICENSE_REVIEW.md. OSM согласован пользователем.

# Evently Flutter: соответствие критериям

Актуализировано: 6 декабря 2026. «Код есть» не означает «подтверждено на устройстве». Новое приложение находится в `mobile/`; SwiftUI-клиент остался в `ios/` родительского проекта.

| № | Требование | Реализация | Что ещё нужно подтвердить/доделать |
|---|---|---|---|
| 1 | Dart, null safety, слои, Repository, DI | domain/data/presentation, контракты, Riverpod overrides | Реализовано в исходниках; analyze проверяет типы |
| 2 | Material 3, ≥5 экранов, темы, адаптив | 8 экранов, system/light/dark, rail/bottom nav, 1/2 колонки | Телефон нативно проверен: обе темы, поворот, основные экраны. Планшет/эскизы и правка контраста системной строки требуют проверки |
| 3 | Provider + Riverpod/BLoC | Provider/ChangeNotifier — тема; Riverpod — feed/favorites/auth/DI | README обосновывает выбор; есть учебные примеры трёх подходов |
| 4 | REST/JSON, loading/error/empty | http, UTF-8 DTO, timeout, поиск/debounce, refresh | DTO ручной: json_serializable/freezed из недельного задания не подключён; реальный каталог Rails подтверждён в iPhone Simulator |
| 5 | SharedPreferences + SQLite/Hive, offline | SQLite pages/events/favorites, настройки, account scope, cache-first feed | Web использует browser preferences; перезапуск/airplane mode проверить на устройстве |
| 6 | GoRouter, params, nested, guard | StatefulShellRoute, named routes, id, profile redirect | Widget-сценарии проходят; нативно подтверждены guard гостя и вход в профиль |
| 7 | Firebase Auth/Firestore/FCM | email/Google, профиль/избранное, owner-only rules, tokens и push navigation | Firebase-проект создан, providers Enabled, owner-only rules опубликованы, Android debug SHA и OAuth настроены. Google-вход и запись профиля/избранного подтверждены нативно и Console. APNs и device delivery остаются непроверенными; см. FIREBASE_CONNECTED.md. Web FCM не настроен |
| 8 | Карта/GPS | По запросу пользователя Google Maps заменён на OpenStreetMap/flutter_map: маркеры, переход к событию, GPS и отказ в разрешении | OSM согласован пользователем. Настоящие тайлы/атрибуция и отказ GPS подтверждены в iPhone Simulator. У API нет координат, поэтому реальные маркеры событий не проверены |
| 9 | Lazy lists, pagination, cached images, DevTools | builders, 20/page, SQLite, CachedNetworkImage, bundled covers | Rails pagination добавлена локально; production нужно обновить. DevTools screenshots/цифры не получены |
| 10 | Камера/сенсоры + свой Kotlin channel | Фото с камеры без аудио; battery MethodChannel Kotlin + Swift | Устройство, разрешения, lifecycle, системное сравнение заряда |
| 11 | Unit/widget/integration, >40%, analyze | Тесты DTO/repo/state/cache/screens, e2e, coverage gate >40% | Flutter tests и analyze проходят; актуальное покрытие см. NATIVE_VERIFICATION.md. Integration-тест на устройстве не запускался |
| 12 | CI на push, analyze/test/APK artifact | GitHub Actions verify + emulator integration + APK/coverage | Ветка codex/flutter-checklist опубликована в miracleunvrs/evently. Verify первого прогона зелёный: APK собран. Android integration ещё выполняется. |
| 13 | Signed release, Crashlytics, публикация | Release config, запрет debug-signing release, CI AAB+symbols, Crashlytics hooks, store/privacy drafts | Keystore, Firebase config, нативная сборка, iOS symbols/capabilities, account deletion, финальные материалы, реальная distribution/publication |

## Недельные материалы

| Неделя | Где находится результат | Статус |
|---|---|---|
| 1 | Flutter scaffold, examples/dart_basics.dart, README | SDK доступен; doctor не чистый из-за ограничений среды. Flutter добавлен отдельной веткой в существующий GitHub miracleunvrs/evently |
| 2 | presentation/*, theme/app.dart | UI написан; эскизы/скриншоты не созданы |
| 3 | examples/state_evolution.dart, settings.dart, README | Три подхода и Provider есть; последовательная история коммитов не выдумана |
| 4 | domain/data/presentation, providers.dart | Слои, Repository, Riverpod DI |
| 5 | event_repository.dart, event_dto.dart, feed controller | REST/JSON/состояния; генератор DTO не подключён |
| 6 | local_store.dart, settings.dart | SQLite/cache-first/settings, guest/account/demo scopes |
| 7 | app.dart, responsive catalog | Named/nested navigation, route guard, responsive |
| 8 | firebase_services.dart, firebase/firestore.rules | Google-вход и запись профиля/избранного подтверждены нативно и Console. Push delivery, email/password и Crashlytics ещё не подтверждены |
| 9 | device_screens.dart, Rails coordinates migration | OSM согласован; тайлы и отказ GPS нативно проверены. Требуются координаты событий |
| 10 | lazy lists, cache, pages; DEVICE_VERIFICATION.md | Профилирование до/после ещё не проведено |
| 11 | camera screen, MainActivity.kt, AppDelegate.swift | Нативно проверены fallback камеры и ответ battery channel в симуляторе; съёмка/заряд на телефоне не проверены |
| 12 | .github/workflows/flutter.yml | Первый GitHub verify job зелёный и APK собран; полный emulator integration ещё выполняется |
| 13 | test/, integration_test/, tool/check_coverage.dart | Unit/widget проходят; coverage >40%. Сквозной integration_test на устройстве не запускался |
| 14 | release config + STORE_LISTING/PRIVACY_POLICY | Подписанный AAB, Crashlytics delivery и публикация отсутствуют |
| 15 | Сценарий защиты ниже | Требуется живая демонстрация |

## Сценарий защиты, 7–10 минут

1. Цель, пользователи и аналоги — 1 мин.
2. Слои, Repository, DI, Provider/Riverpod — 1–2 мин.
3. Каталог, поиск, детали, избранное; отключение сети — 2 мин.
4. Firebase-вход/синхронизация/push, карта и отказ GPS — 2 мин (после настройки).
5. Камера и battery channel — 1 мин.
6. Настоящие analyze/test/coverage/CI/DevTools results и ограничения — 1–2 мин.

Билеты, Phantom/Solana, QR-проверка и organizer dashboard в Flutter-клиент пока не перенесены. Они не имитируются и не засчитываются как выполненные функции нового приложения.
