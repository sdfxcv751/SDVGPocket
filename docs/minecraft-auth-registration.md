# Как разблокировать официальный вход Minecraft Java

Новые сторонние лаунчеры не получают доступ к игровому API автоматически. Mojang рассматривает заявки и разрешает доступ отдельно. См. [статью Minecraft Help](https://help.minecraft.net/hc/en-us/articles/16254801392141-New-Java-Edition-Game-Service-API-Review-or-Application-Process) или её [испанскую версию](https://help.minecraft.net/hc/es-es/articles/16254801392141-New-Java-Edition-Game-Service-API-Review-or-Application-Process).

1. Владелец проекта регистрирует своё приложение в Microsoft Entra. Для Pocket и настольной версии нужно согласовать точные разрешённые платформы, адреса возврата и приложения, под которыми фактически будут выпущены сборки. См. [регистрацию мобильного приложения](https://learn.microsoft.com/en-us/entra/identity-platform/scenario-mobile-app-registration) и [адреса возврата](https://learn.microsoft.com/en-us/entra/identity-platform/how-to-add-redirect-uri).
2. В официальной форме Minecraft владелец проекта подаёт на рассмотрение собственный Application (client) ID. Простая регистрация в Microsoft не заменяет разрешение Mojang. Пароли, коды входа, секреты и токены не отправляются в GitHub, CI или чат.
3. После одобрения собираем тестовую версию с разрешённым ID и проверяем её обычным аккаунтом, который владеет Java Edition. Отдельно проверяем аккаунт без игры, отмену входа и выход из аккаунта.
4. Только после этого проверяем полный сценарий: вход, установка файлов из официального источника, открытие главного меню, создание мира, выход и повторный запуск. Не добавляем файлы Minecraft в архивы лаунчера.

## Черновик описания для заявки

> SDVGlauncher and SDVGPocket are independent launchers for players who already own Minecraft: Java Edition. The launchers will let players sign in through Microsoft, verify access to Java Edition, download unmodified game files from official sources, and run Minecraft locally. The launchers will not distribute Minecraft binaries or collect Microsoft passwords.

Ссылки на проекты: [Pocket](https://github.com/sdfxcv751/SDVGPocket) · [SDVGlauncher Preview](https://github.com/sdfxcv751/SDVGlauncher-Preview) · [сайт](https://sdfxcv751.github.io/SDVGlauncher-Preview/).

Это черновик, не отправленная заявка. Перед подачей впиши актуальные публичные сборки, идентификаторы приложений и подтверждённое описание защиты токенов для каждой платформы.
