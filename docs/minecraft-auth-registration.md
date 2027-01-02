# Официальный вход для SDVGlauncher: черновик заявки

Публичные версии пока являются превью. Для рабочего входа нужен собственный идентификатор приложения Microsoft и одобрение доступа к игровому API Minecraft. Заявка ещё не отправлена.

1. Сначала проверь, нет ли у проекта готовой регистрации или уже отправленной заявки. Если регистрации нет, открой [инструкцию Microsoft Entra](https://learn.microsoft.com/en-us/entra/identity-platform/quickstart-register-app) и зарегистрируй приложение **SDVGlauncher**, которое поддерживает личные аккаунты Microsoft. Для настольного входа настрой адрес возврата под фактическую реализацию клиента.
2. В разделе **Overview** найди два значения: **Application (client) ID** и **Directory (tenant) ID**. Подготовь email проекта, который можно сверить в Azure. Пароли, секреты, коды и токены не нужны.
3. Открой [форму Mojang AppID Review](https://aka.ms/mce-reviewappid). В одной заявке укажи одну регистрацию, её имя, оба идентификатора, email и [публичный сайт проекта](https://sdfxcv751.github.io/SDVGlauncher-Preview/). Владелец проверяет требования и отправляет заявку. Форма указывает на еженедельные проверки, но не гарантирует срок ответа.

## Описание для формы

> SDVGlauncher is an independent desktop launcher for people who already own Minecraft: Java Edition. We request access to verify a signed-in player's game entitlement and profile before enabling gameplay. The launcher will download the game's files from official sources rather than redistributing them. Public builds are currently interface previews.

После одобрения отдельно проверь вход и владение игрой, отказ для аккаунта без игры, создание первого мира и повторный запуск. Одобрение не означает, что эти тесты уже прошли. Pocket проверяется отдельно: этот черновик относится к настольной регистрации и не решает сбой Android-движка.
