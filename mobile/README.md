# Evently — Flutter

Новое приложение для поиска городских событий. Для посетителей, которые хотят найти мероприятие, узнать место и время и сохранить планы. Аналоги по задачам: Eventbrite, Meetup, Ticketon. Это самостоятельный Flutter-клиент, существующий SwiftUI-клиент в `../ios` не заменяется.

## SDK

Flutter 3.50.2 / Dart 3.14.2, iOS 15+. Launcher использует официальный SDK в `mobile/.toolchains/flutter-3.50.2/flutter`; при отсутствии скачивает его и проверяет SHA-256. Каталог SDK исключён из Git и анализа. Для ручных Flutter-команд из корня репозитория используйте `mobile/.toolchains/flutter-3.50.2/flutter/bin/flutter`. CI закреплён на той же версии.

UI использует официальный `material_ui` (Material 3). Для iOS 27 добавлены Scene Manifest и регистрация плагинов/MethodChannel через `FlutterImplicitEngineDelegate`; старый Flutter 3.24 не подходит для этого запуска. Android-конфигурация приведена к версиям инструментов Flutter 3.50.2; Android-сборка после миграции ещё не проверена.

## Нативное приложение в iPhone Simulator

Основной запуск теперь открывает настоящий iPhone Simulator и устанавливает Flutter iOS app:

```sh
/Users/ruslan/Documents/ChatGPT/evently/mobile/Start_Evently.command
```

Launcher поднимает Rails API, разрешает зависимости Flutter, проверяет iOS runtime, при необходимости скачивает официальный образ через Xcode, выбирает/создаёт виртуальный iPhone и выполняет `flutter run -d SIMULATOR_UDID`. Chrome для этого запуска не используется. Первый запуск требует интернета и нескольких GB под образ iOS. iOS runtime установлен. Предыдущая нативная сборка прошла, но приложение падало из-за UIScene; повторный запуск после миграции проверяется отдельно в `docs/NATIVE_VERIFICATION.md`. Launcher записывает этапы и ошибки в `mobile/evently-startup.log`.

Если Docker выключен, launcher открывает установленный Docker Desktop и ждёт daemon до 120 секунд. Затем Compose ждёт здорового состояния API/БД до 180 секунд. При неудаче запуск останавливается с названием этапа; демоданные вместо API не подставляются.

Открыть iOS-проект вручную: `mobile/ios/Runner.xcworkspace`. Это Flutter Runner; старый SwiftUI-проект в корневой `ios/` к этому запуску отношения не имеет. Simulator не требует Apple Developer Team для подписи. Для физического iPhone и релиза signing/APNs настраиваются отдельно.

Локальный API в симуляторе: `http://localhost:8000`. HTTP exception добавлен только в Runner Debug-Info.plist; release использует исходный Info.plist и требует HTTPS API_BASE_URL. Камера на симуляторе может отсутствовать: экран показывает понятную ошибку. Для демонстрации реальной камеры нужен телефон. Push/Crashlytics delivery не подтверждены.

В среде агента CoreSimulator XPC и сетевые загрузки CocoaPods недоступны. `pod install` разрешил Firebase SDK 11.15.0, но загрузка AppAuth остановилась из-за DNS к GitHub. Launcher выполняет установку из обычного пользовательского терминала. Нативная сборка/установка пока не выполнена и не выдаётся за успешную.

## Firebase подключён

Создан бесплатный проект `evently-87130`: Email/Password и Google включены, Firestore eur3 и owner-only rules опубликованы, debug SHA-1/SHA-256 Android зарегистрированы, FCM V1 включён. Реальные client identifiers уже находятся в приложении. Подробности, ограничения и готовые конфигурации: [FIREBASE_CONNECTED.md](docs/FIREBASE_CONNECTED.md).

```sh
cd mobile
./Start_Evently.command
```

Обычный запуск использует Firebase автоматически. DEMO_MODE по умолчанию отключает Firebase; для проверки входа в демо передать `--dart-define=FIREBASE_ENABLED=true`. Maps key и APNs пока не подключены, реальные sign-in/push/release проверки остаются впереди.

## Запуск

Проверенная здесь версия SDK: Flutter 3.24.5 / Dart 3.5.4. Зависимости зафиксированы в `pubspec.lock`.

```sh
cd mobile
flutter pub get
flutter run -d chrome --web-port=5174 --dart-define=DEMO_MODE=true
```

Для Android/iOS: `flutter devices`, затем `flutter run -d DEVICE_ID --dart-define=DEMO_MODE=true`. Деморежим содержит 36 явно помеченных примеров и не выпускает билеты. Он нужен для воспроизводимого знакомства с интерфейсом и integration-теста.

Локальный Rails API (деморежим выключен по умолчанию; перед запуском backend должен быть поднят):

```sh
flutter run -d chrome --web-port=5174 --dart-define=API_BASE_URL=http://localhost:8000
```

Для локального Rails на Android Emulator: `API_BASE_URL=http://10.0.2.2:8000`; iOS Simulator: `http://127.0.0.1:8000`. Debug Android разрешает local HTTP. Прежний Railway domain возвращает 404 и больше не используется как default. Для release требуется явный рабочий HTTPS API_BASE_URL. Настройка iOS ATS для локального HTTP выполняется только в debug-конфигурации.

Настройки интеграций: скопировать `config.example.json` в `config.local.json`, заполнить публичные параметры вашего Firebase app, затем `flutter run --dart-define-from-file=config.local.json`. Конфигурации Android и iOS имеют разные Firebase APP_ID. Секретные ключи серверного service account в приложение не добавлять.

## Экраны и архитектура

8 экранов: афиша с поиском, подробности события, избранное, карта, email/Google-вход и регистрация, профиль, настройки, камера. Material 3, светлая/тёмная/системная тема, bottom navigation на телефоне и rail на планшете. Lazy `SliverList.builder`/`ListView.builder`, страницы по 20, pull-to-refresh, debounce 350 мс, loading/error/empty, CachedNetworkImage, bundled Evently covers.

- `lib/domain`: сущность Event, EventPage, контракты репозиториев/кэша, ошибки. Нет Flutter/Firebase зависимостей.
- `lib/data`: REST/UTF-8 JSON DTO, SQLite/cache, Firebase auth/profile/favorites/push.
- `lib/presentation`: экраны, Riverpod-контроллеры, GoRouter и Provider-настройки.
- DI: `ProviderScope` принимает LocalStore и FirebaseEnvironment в main; тесты заменяют Repository providers.

**Почему Provider + Riverpod:** ChangeNotifier/Provider подходит настройкам темы — одно небольшое состояние, которое сохраняется в SharedPreferences. Основная логика использует Riverpod 2: явные зависимости, независимые от UI репозитории, AsyncValue для избранного/деталей, Notifier для страниц/поиска и удобные overrides в тестах. BLoC решает те же задачи, но здесь требует больше событий и классов для небольшого количества переходов.

Сравнение недели 3: setState прост для локального переключателя, но привязывает данные к одному экрану; InheritedWidget позволяет передавать состояние вниз, однако требует ручных уведомлений и работы с зависимостями; Provider снижает этот код. Примеры эволюции — `examples/state_evolution.dart`; самостоятельные Dart-задачи — `examples/dart_basics.dart`.

DTO написан вручную с `fromJson/toJson`, проверкой даты/вместимости и числовых строк Rails. Генераторы json_serializable/freezed пока не подключены: обязательная JSON-сериализация реализована, пункт недельного задания о генерации кода остаётся отдельной доработкой.

## Данные и offline

REST: `GET /events?q=...&page=1&per_page=20` → `{items: [...], next_page: 2|null}`; старый сервер с ответом-массивом также поддерживается (без дальнейших серверных страниц). Таймаут 12 секунд. Публичный production backend нужно обновить отдельно: изменения локального Rails не публикуются автоматически.

SQLite хранит ответы по нормализованному запросу/странице, отдельный индекс событий и избранное по scope (`guest` или Firebase uid). Каталог сначала показывает сохранённую страницу и запускает обновление. При сетевой ошибке остаётся кэш с offline-меткой; если кэша нет — ошибка с повтором. Детали используют network-first с fallback на сохранённое событие. Браузерный preview использует SharedPreferences вместо недоступного на web нативного SQLite. Настройки темы также находятся в SharedPreferences. Auth-пароли/токены туда не записываются.

Избранное аккаунта синхронизируется с `users/{uid}/favorites`, сохраняется локально и обновляется после входа/refresh; SQLite v2 хранит отдельную очередь добавлений/удалений до подтверждения конкретной версии Firestore. Ошибки отправки не очищают очередь; повтор выполняется при входе и обновлении избранного. Guest-избранное автоматически не переносится в аккаунт. Избранное деморежима имеет отдельное пространство и не отправляется в Firestore. Каталог не зависит от Firebase. При скрытии события на сервере его details возвращает not found; ранее кэшированные сведения могут оставаться доступны офлайн.

## Firebase и карты

1. Создать/выбрать Firebase project. Включить Email/Password и Google в Authentication, Firestore, Messaging, Crashlytics. Зарегистрировать Android app `kz.evently.evently_mobile`, iOS app `kz.evently.eventlyMobile`; проверить точные bundle IDs в Xcode перед регистрацией.
2. Для Android положить `google-services.json` в `android/app/`. В Firebase добавить SHA-1/SHA-256 debug и release сертификатов. Gradle подключает Google Services/Crashlytics только при наличии реального файла.
3. Для iOS добавить `GoogleService-Info.plist` в Runner target. Указать `GOOGLE_IOS_CLIENT_ID` и `GOOGLE_REVERSED_CLIENT_ID` в своей Xcode configuration: они используются Info.plist для Google URL scheme. Включить Push Notifications и загрузить APNs key в Firebase. Не включать production APS entitlement, пока не настроен signing profile.
4. Заполнить `FIREBASE_*` и `FIREBASE_ENABLED=true` в своей Dart-конфигурации. Deploy rules: `firebase deploy --only firestore:rules --project YOUR_PROJECT_ID` из `mobile/`. Правила не выдаёт роли organizer/admin и разрешают пользователю только свой профиль, избранное и device tokens.
5. Карта: `flutter_map` + OpenStreetMap, без Google Maps SDK и API key. Включена по умолчанию, `MAPS_ENABLED` больше не используется. Источник тайлов при необходимости задаётся через `OSM_TILE_URL` (по умолчанию `https://tile.openstreetmap.org/{z}/{x}/{y}.png`). Ссылка © OpenStreetMap contributors постоянно видна на карте.
6. Маркеры строятся только по реальной паре latitude/longitude. Нажатие открывает событие; «Моя геопозиция» запрашивает разрешение и перемещает карту. При отказе GPS карта и адреса доступны. Если тайлы не загружаются, показывается сообщение с повтором и сохраняется список адресов. Карта показывает до пяти страниц каталога плюс отдельно выбранное событие; неполный/офлайн-каталог явно помечен. Тайлы просмотренной области кэшируются с HTTP expiry/ETag; предзагрузка и скачивание областей отсутствуют. Полноценная офлайн-карта не заявляется. Правила сервиса: https://operations.osmfoundation.org/policies/tiles/.

7. Push запрашивается по действию Profile → уведомления, token сохраняется под uid, обновления отслеживаются. `event_id` в payload открывает детали. Web FCM service worker в эту версию не входит; delivery проверяется на Android/iOS.
8. В release Crashlytics включён при успешной Firebase initialization. `ENABLE_CRASH_TEST=true` показывает отправку non-fatal в настройках. iOS требует добавить Crashlytics run script и dSYM upload в Xcode Build Phases. Обфускационные symbols сохранить и загрузить через `firebase crashlytics:symbols:upload --app=FIREBASE_APP_ID build/symbols`.

## Билеты и полномочия

В этой Flutter-версии нет выпуска Web3/QR-билетов, платежей, панели организатора и проверки QR. Существующие правила уникальности, capacity, single-use и Phantom/Solana не обходятся: экран деталей объясняет, что билеты доступны в веб-версии. Firebase UID пока не обменивается на Rails JWT. Для переноса операций с билетами потребуется отдельный серверный bridge с проверкой ID token, кошелька и роли; подключение Firebase само по себе не даёт доступ к Rails API.

Камера делает фото события локально, аудио отключено. Собственный `MethodChannel('kz.evently/device')` получает заряд: Kotlin `MainActivity.kt`, Swift `AppDelegate.swift`.

## Проверки и CI

```sh
dart format --output=none --set-exit-if-changed lib test integration_test tool
flutter analyze --fatal-infos
dart run tool/domain_smoke.dart
flutter test --coverage
dart run tool/check_coverage.dart
flutter test integration_test/evently_flow_test.dart -d DEVICE_ID --dart-define=DEMO_MODE=true
flutter build web --dart-define=DEMO_MODE=true
```

Unit: DTO, capacity, поиск, REST/кэш/ошибки, debounce/stale responses, Riverpod, избранное и SQLite. Widget: каталог → детали → избранное → guard, error/retry, поиск, темы, Platform Channel, карта fallback, адаптивность, камера без разрешения. Integration: реальное приложение, demo → favorite → details. Coverage gate строго >40%, без удаления файлов из отчёта ради процента.

`../.github/workflows/flutter.yml`: format/analyze/tests/coverage, debug APK artifact, Android-emulator integration; manual release job с AAB и symbols. Пайплайн пока не отправлялся в GitHub и зелёный статус не заявляется. Эта рабочая копия не имеет `.git`; исходный репозиторий не изменён автоматически.

Актуальные результаты 6 декабря и замена карты — [OSM_MIGRATION.md](docs/OSM_MIGRATION.md). История ранних проверок среды — `docs/VERIFICATION.md`. Device-проверки, протокол DevTools и Firebase delivery — `docs/DEVICE_VERIFICATION.md`. Матрица требований — `docs/CRITERIA_AUDIT.md`.

## Release и сдача

Сгенерировать собственный upload keystore локально через `keytool`, хранить вне Git. Создать `android/key.properties` по примеру. Release без него намеренно завершается ошибкой; debug-подпись не выдаётся за release.

```sh
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=config.local.json
```

CI secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_PROPERTIES`, `GOOGLE_SERVICES_JSON`, `APP_CONFIG_JSON`, environment `mobile-release`. Выпускной job создаёт артефакт, не загружает его в Play/App Distribution. Раздача через Firebase App Distribution и загрузка в Play Console выполняются после настройки аккаунтов.

`docs/STORE_LISTING.md`: тексты и список реальных скриншотов. `docs/PRIVACY_POLICY.md`: черновик с недостающими данными оператора. До публикации также нужны финальные iOS-иконки/splash вместо scaffold (Android и web уже используют оформление Evently), экран удаления аккаунта и доверенная каскадная очистка Firestore, подтверждённые правила Firebase, ограничения API keys, проверка актуальных Play требований, подписанный AAB и device-проверки. Исторические коммиты за 15 недель и скриншоты DevTools не выдумываются.
