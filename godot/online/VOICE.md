# Голосовые комнаты — план интеграции
Supabase содержит 10 голосовых комнат городов и 1010 текстовых комнат. Текстовые комнаты используют существующие RPC, включая жалобы. 
Для запуска LiveKit требуется облачный проект или собственный сервер, LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET в секретах Supabase. Не помещать секрет в GitHub или APK.
voice-token/index.ts — исходник брокера токенов, НЕ развёрнут. Проверяет сессию через Auth, город, ограничения и доступность комнаты. Токен только для микрофона, срок 5 минут. До запуска проверить серверные санкции и поведение JWT.
Клиент: Godot Android plugin v2 с LiveKit Android SDK; Gradle export, разрешение RECORD_AUDIO по явному действию, слушание по умолчанию без микрофона, отключение при уходе из комнаты/приложения. Нужен собранный и протестированный плагин. Не включать голос до прохождения тестов. Без записи и скрытого прослушивания. Уведомлять участников о присутствии модератора. Тестировать на двух устройствах.
Docs: https://docs.godotengine.org/en/4.4/tutorials/platform/android/android_plugin.html
https://docs.livekit.io/transport/sdk-platforms/android/
https://docs.livekit.io/frontends/reference/tokens-grants/
