# Firebase Cloud Messaging — полная настройка BearCord

FCM-клиент уже подключён в Flutter: приложение получает FCM-токен, регистрирует его в BearCord API, принимает сообщения в foreground и открывает нужную комнату при нажатии на push. Для реальной доставки нужно один раз связать приложение и сервер с Firebase-проектом.

## 1. Создать Firebase-проект

1. Открой https://console.firebase.google.com/ и создай проект BearCord.
2. В проекте открой **Project settings → General**.
3. Добавь Android-приложение с package name `tailsbear.ru.bearcord`.
4. Скачай `google-services.json` и положи в `Flutter/android/app/google-services.json`.
5. Добавь iOS-приложение с Bundle ID `tailsbear.ru.bearcord` (он уже прописан в Runner). Не меняй его в Firebase отдельно от Xcode.
6. Скачай `GoogleService-Info.plist` и добавь его в `Runner` через Xcode, включив target membership для Runner.

## 2. Подключить Google Services в Android

В `Flutter/android/settings.gradle.kts` добавь в существующий блок `plugins`:

```kotlin
id("com.google.gms.google-services") version "4.4.2" apply false
```

В `Flutter/android/app/build.gradle.kts` добавь в верхний блок `plugins`:

```kotlin
id("com.google.gms.google-services")
```

Делай это после того, как `google-services.json` уже лежит в `android/app/`. Не добавляй этот плагин в общий `android/build.gradle.kts`.

## 3. Настроить iOS и APNs

1. Открой `Flutter/ios/Runner.xcworkspace` в Xcode.
2. У Runner → **Signing & Capabilities** добавь **Push Notifications**.
3. Добавь **Background Modes** и включи **Remote notifications**.
4. В Apple Developer создай APNs Authentication Key (`.p8`).
5. В Firebase Console открой **Project settings → Cloud Messaging → Apple app configuration** и загрузи `.p8`, Key ID и Team ID.
6. Убедись, что `GoogleService-Info.plist` добавлен именно в Runner target.

## 4. Установить зависимости Flutter

Из каталога `Flutter/`:

```bash
flutter pub get
cd ios
pod install
cd ..
flutter run
```

После добавления Firebase-конфигурации пересобери приложение. Простого hot reload недостаточно.

## 5. Подготовить базу BearCord

Выполни миграцию из комплекта на базе данных BearCord:

```bash
mysql -u USER -p bear_cord < Backend/migrations/001_push_devices.sql
```

Она создаёт таблицу `push_devices` для привязки FCM-токенов к аккаунтам. Сделай резервную копию БД перед миграцией.

## 6. Обновить PHP API и включить отправку

1. Разверни `Backend/api/v2.php` поверх текущего API, сохранив конфигурацию подключения к БД и остальные локальные изменения. Не заменяй рабочий API вслепую — сравни изменения, если на сервере есть собственные патчи.
2. В Firebase Console открой **Project settings → Service accounts** и создай приватный ключ сервисного аккаунта с разрешением отправки FCM.
3. Положи JSON-ключ вне публичного web root, например:

```text
/var/www/www-root/data/bearcord-private/firebase-service-account.json
```

4. Задай для PHP-FPM переменную окружения:

```text
BEARCORD_FIREBASE_SERVICE_ACCOUNT=/var/www/www-root/data/bearcord-private/firebase-service-account.json
```

5. Убедись, что у пользователя PHP-FPM есть право читать файл, а у посторонних пользователей доступа нет. Проверь PHP-расширения `curl` и `openssl`, затем перезапусти PHP-FPM.

**Никогда не добавляй service-account JSON в ZIP, Git, Flutter assets или публичную папку сайта.** Этот ключ даёт серверу полномочия отправлять push от имени Firebase-проекта.

## 7. Проверка

- Запусти приложение на физическом Android/iPhone и разреши уведомления.
- Проверь, что у пользователя появилась запись в `push_devices`.
- Отправь тестовое push из Firebase Console на FCM-токен устройства.
- Затем проверь штатное уведомление BearCord от сервера.

## Важно про текущий комплект

В архиве нет `google-services.json`, `GoogleService-Info.plist`, APNs `.p8` и service-account JSON: это приватные файлы твоего Firebase/Apple-проектов. Без них приложение собирается с оговорками и FCM не сможет доставлять реальные push. Серверный отправитель в `Backend/api/v2.php` использует OAuth JWT и FCM HTTP v1; его работа зависит от корректного service-account JSON, PHP `curl`/`openssl` и переменной окружения.
