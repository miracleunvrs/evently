# Фактическая проверка — 5 декабря 2026

> История предыдущей проверки. Актуальные результаты 6 декабря: [OSM_MIGRATION.md](OSM_MIGRATION.md). Unit/widget-тесты теперь исполняются, карта переведена на OpenStreetMap.

- Flutter 3.24.5, Dart 3.5.4. Зависимости разрешены из локального package cache, pubspec.lock записан.
- `flutter analyze --no-pub`: успешно, No issues found.
- `dart run tool/domain_smoke.dart`: 15 проверок успешно. Модели, sold-out boundary, координаты, UTF-8 JSON, поиск/страницы и offline fallback REST.
- `dart --enable-asserts run examples/dart_basics.dart`: успешно.
- `flutter build web --no-pub --dart-define=DEMO_MODE=true`: успешно. Не является доказательством Android/iOS compilation или проверки UX в браузере.
- `flutter test --no-pub --coverage`: запуск тестового движка не состоялся: `SocketException ... Operation not permitted ... 127.0.0.1`. Покрытие не измерено, прохождение тестов не заявляется. Тесты необходимо запустить в обычном терминале/CI.
- Ruby syntax check: controller/model/coordinates migration/catalog integration test — Syntax OK. Rails tests и миграция не выполнялись: sandbox не даёт доступа к Docker socket/локальному PostgreSQL.
- `flutter doctor -v`: не чистый; сеть не разрешает DNS к registries, ADB и CoreSimulator не могут работать в sandbox. Наличие JDK/Android Studio не заменяет реальную проверку устройства.
- APK/AAB, CI на GitHub, Firebase Auth/Firestore/FCM/Crashlytics delivery, Google Maps, камера/заряд на физическом устройстве и DevTools screenshots пока не подтверждены.

Рабочая папка не содержит Git checkout. Изменения не коммитились, не пушились и не публиковались. Изменения Rails должны быть перенесены/применены к нужному API отдельно.

## Firebase подключён

Актуальный результат настройки консолей и повторной сборки: [FIREBASE_CONNECTED.md](FIREBASE_CONNECTED.md). После подключения Firebase analyze без замечаний и web-сборка с FIREBASE_ENABLED=true успешны.

## Проверка работающего приложения

Порт 5174 слушает Dart. Интерфейс в браузере отрисован; профиль перенаправляет на вход, поля и кнопка Google включены, Firebase initialization подтверждена браузерными логами. Обнаружен недоступный Railway domain (404), удалён из defaults. Локальный Rails выдавал PendingMigrationError; миграция координат применена через development UI. /health: ok/database ok; /events?page=1&per_page=20 возвращает 8 опубликованных событий и next_page=null.

API defaults теперь локальные только для debug localhost/эмуляторов; release требует явного HTTPS API_BASE_URL. CORS и compose дополнены портом 5174. Launcher обновляет db/api через compose и запускает Flutter с localhost:8000. Для применения к уже запущенным процессам нужен перезапуск launcher; загрузка каталога после этого пока не подтверждена.

## Переход на нативный iPhone Simulator

Start_Evently.command переключён на iOS simulator, без Chrome. Добавлен helper выбора/создания iPhone и установки официального runtime. Xcode/iOS Simulator SDK 27.0 установлен, но images.plist показывает пустые images/standaloneBundles: образ iOS отсутствует. simctl из sandbox не может подключиться к CoreSimulator XPC. CocoaPods dependency resolution дошёл до AppAuth 1.7.6/Firebase SDK 11.15.0, но GitHub DNS недоступен; pod install не завершился. Это блокеры среды, не подтверждение native build. Debug plist разрешает local HTTP только для localhost; release plist не менялся.
