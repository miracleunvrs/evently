# Evently — Flutter mobile

Нативное приложение для поиска городских событий: посетитель изучает афишу, открывает детали, сохраняет избранное и смотрит адреса на OpenStreetMap. Целевая аудитория — жители и гости города, планирующие свободное время. Аналоги по задачам: Eventbrite, Meetup, Ticketon.

Это Flutter-приложение для Android/iOS. Существующие веб- и SwiftUI-клиенты родительского проекта — отдельные приложения.

## Быстрый запуск на Mac

```sh
/Users/ruslan/Documents/ChatGPT/evently/mobile/Start_Evently.command
```

Нужны установленные Xcode и Docker Desktop. Launcher запускает Docker, ждёт здорового состояния Rails API/PostgreSQL, выбирает официальный Flutter 3.50.2 / Dart 3.14.2, собирает Runner.app, проверяет UIScene и UUID Flutter Engine, устанавливает новый bundle и открывает его в iPhone Simulator. На Xcode 27 окно симулятора называется Device Hub. Первый запуск скачивает SDK/runtime и требует нескольких GB. Журнал: `evently-startup.log`.

Нативный запуск на iOS 27 подтверждён. Старый Flutter 3.24 не подходит: устранён startup crash из-за отсутствия UIScene. Минимальная версия приложения — iOS 15. Simulator не требует платного Apple Developer; для доставки iOS push необходим APNs и signing. Камера/батарея симулятора могут быть недоступны.

API симулятора iPhone: `http://localhost:8000`. Для Android Emulator: `http://10.0.2.2:8000`. Локальный HTTP разрешён только в debug. В release требуется явный HTTPS `API_BASE_URL`.

## Экраны

| Экран | Основные действия |
|---|---|
| Афиша | REST-каталог, поиск с debounce, обновление, пагинация |
| Событие | Описание, вместимость, цена, адрес, избранное, карта/камера |
| Избранное | Локальные планы и синхронизация аккаунта |
| Карта | OSM, адреса, маркеры при наличии координат, запрос геопозиции |
| Вход/регистрация | Email/password и Google |
| Профиль | Данные аккаунта, push, выход |
| Настройки | Светлая/тёмная/системная тема, battery channel, лицензии |
| Камера | Локальное фото без записи аудио и отправки на сервер |

Material 3 реализован официальным пакетом `material_ui` для Flutter 3.50. На телефоне используется нижняя навигация, на широком экране — NavigationRail и две колонки карточек. Списки строятся лениво; сетевые изображения кэшируются. Для отсутствующей обложки используется оформление средствами Flutter. JPEG без подтверждённого происхождения исключены из asset bundle.

## Архитектура и управление состоянием

- `lib/domain`: Event/EventPage, контракты Repository/Cache, AppFailure. Нет Flutter/Firebase зависимостей.
- `lib/data`: REST через http, JSON DTO, SQLite, Firebase Auth/Firestore/FCM.
- `lib/presentation`: экраны, Riverpod-контроллеры, GoRouter, Provider-настройки.
- DI: ProviderScope получает LocalStore и FirebaseEnvironment; репозитории заменяются через overrides в тестах.

**Почему Provider + Riverpod:** тема — небольшое состояние ChangeNotifier с SharedPreferences, для него достаточно Provider. Каталог, асинхронный поиск, избранное и аккаунт используют Riverpod 2: явные зависимости, состояния загрузки/ошибки, управление жизненным циклом и удобная подмена репозиториев. Flutter BLoC дал бы больше event/state-классов для текущего масштаба. Учебное сравнение setState → InheritedWidget → Provider находится в `examples/state_evolution.dart`; задачи Dart — в `examples/dart_basics.dart`.

JSON сериализуется в EventDto с проверками данных Rails, числовых строк и дат. Генератор DTO пока не используется: обязательное требование JSON выполнено вручную, дополнительное недельное задание с json_serializable/freezed остаётся отдельно отмеченным.

## Сеть, хранение и fallback

SQLite хранит страницы отдельно для запроса/номера страницы, детали и избранное. Сначала показывается кэш, затем запрашивается обновление. При отсутствии сети используется только подходящий кэш; автоматического переключения на демонстрационные данные нет. Неудачный refresh сохраняет уже загруженный список. Поиск использует debounce 350 мс и защиту от устаревших ответов. Пагинация ограничивает страницу 20 событиями, устраняет дубли и отклоняет зацикленный курсор.

Избранное разделено между гостем и UID аккаунтов. Изменения Firestore сохраняются в SQLite outbox до подтверждения конкретной ревизии. Ошибки синхронизации не удаляют локальные планы. Тема сохраняется в SharedPreferences. Токены авторизации туда не записываются.

Полная матрица ошибок и результатов — `docs/CRITERIA_AUDIT.md`, `docs/OSM_MIGRATION.md` и `docs/NATIVE_VERIFICATION.md`.

## Firebase и карта

Проект `evently-87130`: Google и Email/Password включены, Firestore eur3 с owner-only rules. Нативно подтверждены Google-вход, возврат в профиль и запись профиля/избранного, видимая в Firebase Console. Email/password, восстановление на втором устройстве, доставка FCM и отчёта Crashlytics ещё требуют отдельных проверок. Платного Apple Developer нет; iOS push не заявлен как работающий.

Обычный режим включает Firebase. `DEMO_MODE=true` отключает его по умолчанию и использует явно помеченные демонстрационные события. Для native Firebase нужны platform-конфигурации; приватные service-account keys в приложение не помещаются. Локальные Firebase config, signing keys и пароли исключены из Git.

Google Maps заменён на OpenStreetMap по согласованию пользователя. Ключ карты не требуется. На нативном iPhone подтверждены реальные тайлы и видимая кликабельная атрибуция. У текущих Rails-событий нет координат: показываются адреса без вымышленных маркеров. Отказ в геолокации не блокирует карту. Кэшируются только просмотренные тайлы по HTTP cache headers; скачивания офлайн-регионов нет. `OSM_TILE_URL` позволяет заменить сервер при сборке.

Лицензии: Настройки → Лицензии и авторские права. Инвентаризация и ограничения: `docs/LICENSE_REVIEW.md`. После обновления зависимостей выполнить `python3 tool/collect_licenses.py` на Mac с разрешёнными iOS-зависимостями.

## Проверки

После запуска launcher используйте SDK из `.toolchains/flutter-3.50.2/flutter/bin`:

```sh
dart format --output=none --set-exit-if-changed lib test integration_test test_driver tool
flutter analyze --fatal-infos
dart run tool/domain_smoke.dart
python3 -m unittest discover -s tool -p 'test_*.py'
flutter test --coverage
dart run tool/check_coverage.dart
```

Локально подтверждены analyze без ошибок, 41 unit/widget-тест, покрытие 71,69% (952/1328 строк), 18 domain smoke-проверок и 14 Python-тестов. Coverage gate требует строго больше 40%. Эти цифры не заменяют проверку Firebase delivery, нативных SDK или производительности.

Нативные integration-сценарии:

```sh
flutter test integration_test/evently_flow_test.dart -d DEVICE_ID --dart-define=DEMO_MODE=true
```

Первый сценарий: каталог → избранное → детали → тёмная/светлая тема. Второй: настоящий локальный HTTP fixture → SQLite → закрытие приложения/БД и сервера → новый экземпляр приложения без сервера → офлайн-каталог, избранное и детали. Используется отдельная тестовая БД; production Firestore не затрагивается. Это проверяет механизм хранения, а не доступность реального Rails API.

Для PNG-снимков и JSON-отчёта integration-теста:

```sh
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/evently_flow_test.dart -d DEVICE_ID --dart-define=DEMO_MODE=true --dart-define=CAPTURE_SCREENSHOTS=true
```

Артефакты сохраняются в `build/integration-results`. Demo-скриншоты явно обозначаются как demo, снимок офлайна использует тестовый HTTP fixture. Это не результаты DevTools Performance. Протокол настоящего профилирования — `docs/DEVICE_VERIFICATION.md`.

## CI и release

GitHub Actions: `../.github/workflows/flutter.yml`. При каждом push запускаются format, analyze, unit/widget, coverage, Python/smoke, APK и Android-emulator integration. Артефакты: APK, coverage, native integration PNG/JSON. Актуальный статус и ссылки на прогоны фиксируются в `docs/CRITERIA_AUDIT.md`; наличие workflow само по себе не означает успешный прогон.

Ручной release job запускается только с явно выбранным input `release=true`, после успешных verify/integration и настройки environment `mobile-release`. Нужны secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_PROPERTIES`, `GOOGLE_SERVICES_JSON`, `APP_CONFIG_JSON`. Release без собственного upload keystore намеренно завершается ошибкой; debug-подпись не выдаётся за release.

```sh
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=config.local.json
```

Секреты подписи нельзя коммитить. Сохраните keystore, пароль и symbols в защищённом месте. Публикация в Play/App Distribution не выполняется автоматически. Store listing и privacy policy — черновики в `docs/`, перед публикацией требуются оператор/контакт, account deletion, права на контент и проверки release/Crashlytics. Подписанный release и публикация пока не подтверждены.

## Границы Evently

В Flutter пока не перенесены Web3/QR-билеты, платежи и кабинеты организатора/администратора. Firebase UID не обменивается на Rails JWT и не даёт роль организатора. Существующие правила Phantom, Token-2022, capacity, уникальности и single-use билетов не обходятся. Исторические коммиты за 15 недель, цифры профилирования и публикация не имитируются.

Подготовка demo release без передачи ключей в CI и локальная подпись APK/AAB описаны в [ANDROID_RELEASE.md](docs/ANDROID_RELEASE.md). Production release и demo release различаются явно.
