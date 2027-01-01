# SDVG Pocket

**Minecraft: Java Edition launcher for Android · ARM64 · source preview**

SDVG Pocket is an independent Android launcher project based on the real [Amethyst Android engine](https://github.com/AngelAuraMC/Amethyst-Android), the successor to PojavLauncher. It is not affiliated with Mojang or Microsoft. The Android package will be separate from the desktop SDVGLauncher.

## Что уже есть

- Свой пакет `net.sdvg.pocket` и иконка без логотипов Minecraft или Amethyst.
- Перламутровая светлая тема, автоматическая тёмная тема, адаптация под экран и крупная подпись профиля запуска.
- Экран «Проверка устройства»: Android API, архитектура, ОЗУ, свободная память и OpenGL ES. Это диагностика, не обещание FPS.
- Безопасный экран учётной записи: не имитирует рабочий вход, не создаёт офлайн-ники и не отправляет токены чужого приложения. Удалено логирование токенов из затронутого upstream-кода.

**Это предварительная версия интерфейса и исходников. Minecraft пока не запускается.** Готовый релиз требует разрешённого Microsoft/Minecraft-входа, проверки владения Java Edition, аудита поставляемых нативных/JRE-компонентов и успешного запуска на реальном ARM64-телефоне или планшете. После подтверждённого первого входа можно отдельно сделать игру без сети для установленной и купленной копии; это ещё не реализовано и не проверено. APK не включает файлы самой игры.

## Сборка

Нужны Linux или WSL, Git, JDK 21, Android SDK Platform 37, NDK 27.3.13750724 и обычное подключение к интернету для исходников и Gradle.

1. Скопируй этот репозиторий и открой терминал в его папке.
2. Запусти `bash scripts/prepare-engine.sh ./engine`. Скрипт скачивает точный коммит Amethyst и накладывает изменения SDVG Pocket. Он не изменяет существующую папку `engine`.
3. Укажи установленный Android SDK в `ANDROID_HOME`, затем запусти `cd engine && ./gradlew :app_pojavlauncher:assembleDebug`.
4. Отладочный APK (если сборка прошла): `engine/app_pojavlauncher/build/outputs/apk/debug/`. Пробная сборка не является релизом и не даёт запуск игры.

GitHub Actions проверяет патч отдельным заданием. Ручной workflow «Android source and preview» дополнительно собирает APK, если запуск выбран с параметром `build_preview_apk`. Он проверяет подпись отладочного APK, но не публикует APK и не встраивает дополнительные бинарные JRE, игровые данные либо чужой OAuth-клиент.

## Источники и лицензии

- Upstream: [AngelAuraMC/Amethyst-Android, зафиксированный исходный коммит](https://github.com/AngelAuraMC/Amethyst-Android/tree/b0c24f8b7646aeda6dba23bdbb1c71d778ef904f), LGPL-3.0. В этом репозитории сохраняется патч плюс точная ссылка на базу; уведомления Amethyst, PojavLauncher и зависимостей нужно сохранять в соответствующих исходниках и дистрибутиве.
- [Лицензии нативных зависимостей upstream](https://github.com/AngelAuraMC/Amethyst-Android/blob/b0c24f8b7646aeda6dba23bdbb1c71d778ef904f/README.md#credits--dependencies) проверяются по компонентам перед любым публичным бинарным релизом. Отдельные сторонние файлы могут подпадать под собственные условия.
- [Условия Minecraft](https://www.minecraft.net/en-us/eula) · [Microsoft/Mojang: Java Game Service API](https://help.minecraft.net/hc/en-us/articles/16254801392141-New-Java-Edition-Game-Service-API-Review-or-Application-Process).

