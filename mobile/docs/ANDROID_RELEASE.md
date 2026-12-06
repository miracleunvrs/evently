# Android: пакет для сдачи

## Варианты

- Debug APK: артефакт `evently-debug-apk` workflow Flutter mobile. Предназначен для отладки, не является release.
- Demo release: release/obfuscated APK и AAB с `DEMO_MODE=true`. Работает на явных демонстрационных событиях; Firebase по умолчанию выключен. Используется для установки/защиты и проверки release toolchain; не выдаётся за опубликованный production-клиент.
- Production release: нужны реальный HTTPS API, Firebase platform config, подтверждённые интеграции, политика/удаление аккаунта и настройки магазина.

## Сборка и локальная подпись

Workflow `mobile-demo-release.yml` собирает **неподписанные** demo release APK/AAB и symbols. Разрешение unsigned действует только при явном Gradle property `eventlyUnsignedRelease=true`; обычный release без upload key по-прежнему останавливается ошибкой. Debug signing fallback не добавлен.

Скачать артефакт `evently-unsigned-demo-release` нужного прогона в `mobile/build/delivery/unsigned`, затем:

```sh
cd /Users/ruslan/Documents/ChatGPT/evently/mobile
python3 tool/sign_demo_release.py build/delivery/unsigned
```

Нужен JDK и Android build-tools с apksigner. Скрипт создаёт `android/upload-keystore.jks` и `android/key.properties`, только если своих credentials ещё нет. Существующий ключ не перезаписывается. Новый ключ: RSA 4096, контейнер PKCS12, alias upload, срок 10000 дней. Файлы имеют права 600 и исключены из Git. Пароли передаются инструментам через environment, не печатаются и не входят в CLI arguments.

Результаты — `build/delivery/signed/`:

- `evently-demo-release.apk`: устанавливаемый подписанный release APK;
- `evently-demo-release.aab`: подписанный Android App Bundle;
- `signature-verification.txt`: apksigner verify с сертификатом;
- `release-manifest.json`: SHA-256 файлов и явное обозначение demo variant.

AAB проверяется jarsigner, APK — apksigner. Self-signed Android upload certificate ожидаем: это не сертификат HTTPS. Проверка подписи не является проверкой загрузки в Play или доставки Crashlytics.

**Сделайте приватную резервную копию keystore и key.properties.** Без ключа нельзя подписать обновление тем же сертификатом. Сохраните symbols из того же CI artifact для обфусцированной версии. Private key не передаётся в GitHub; workflow получает только исходники и собирает unsigned файлы.

## Перед публикацией

1. Проверить production API и Firebase, Google-вход с release SHA/Play App Signing сертификатом.
2. Подтвердить push/Crashlytics delivery и загрузку symbols.
3. Завершить privacy policy, Data safety, удаление аккаунта и права на контент.
4. Подготовить реальные production-скриншоты; demo PNG из integration явно обозначать demo.
5. Загрузить подходящую production AAB в internal testing и проверить установку. Этот шаг здесь не заявляется выполненным.
