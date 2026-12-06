# Firebase Evently — проверка 6 декабря 2026

## Подтверждено в нативном iPhone Simulator

- Google Sign-In открыл системную авторизацию Google, пользователь вошёл; callback вернулся в Evently, открылся защищённый профиль с именем аккаунта.
- Firestore Console подтвердила документ пользователя с email/name и серверной отметкой updatedAt.
- New Forms Festival добавлен в избранное авторизованного аккаунта через нативное приложение. В Console подтверждён документ favorites/8 с eventId = 8 и серверной отметкой времени. Это проверяет отправку данных в облако; восстановление на другом устройстве пока не проверено.
- Гостевое избранное отделено от аккаунта: после входа прежний гостевой выбор не появился в аккаунте автоматически.
- Системное разрешение уведомлений выдано с явного согласия пользователя. Регистрация push завершилась обработанным сообщением об ошибке, приложение продолжило работать. Доставка push не подтверждена.

## Конфигурация

- Проект evently-87130, Spark; Android kz.evently.evently_mobile, iOS kz.evently.eventlyMobile.
- Email/Password и Google включены; успешный email/password-вход в этой сессии не проверялся.
- Firestore eur3, owner-only rules опубликованы ранее. Нативная запись профиля/избранного прошла. Отрицательные проверки чужого аккаунта через rules emulator не выполнены.
- Cloud Messaging V1 включён. APNs authentication key не загружен, Apple team/provisioning и доставка не подтверждены.
- В исходники добавлены Push capability, device-only entitlement aps-environment и background fetch. При distribution export необходимо подтвердить production entitlement и профиль подписи. Эти изменения не заменяют APNs-ключ в Firebase.
- Google URL scheme/client IDs настроены. Private service-account keys не создавались.
- Crashlytics hooks подключены; в debug сбор данных выключен. Получение отчёта в Console не проверено.

## Исправления после проверки

PushService проверяет доступность APNs token перед запросом FCM token на iOS. Если разрешение есть, но APNs registration ещё не готова, приложение не сообщает об успешном включении и выводит понятную ошибку. Добавлены регрессионные тесты отказа permission и отсутствия APNs. Правка требует обновления запущенного приложения; нативное наблюдение выше относится к сборке до этой правки.

CFBundleName исправлен на Evently, чтобы системный Google prompt не показывал техническое evently_mobile. Изменение plist применяется после новой нативной сборки.

Пользователь подтвердил 6 декабря: Apple Developer Membership нет. APNs-доставку на iOS пока не заявляем; для проверки FCM можно использовать Android-устройство/эмулятор с Google Play Services.

## Осталось

Подключить Apple APNs key и signing, проверить получение FCM; подтвердить Crashlytics в подходящей сборке без подключённого debugger; проверить email/password, чтение избранного после новой установки/на втором устройстве, logout и отрицательные Security Rules. До этого Firebase-критерий выполнен частично.

Официальная настройка iOS FCM: https://firebase.google.com/docs/cloud-messaging/flutter/get-started
Нативные результаты и тесты: [NATIVE_VERIFICATION.md](NATIVE_VERIFICATION.md).
