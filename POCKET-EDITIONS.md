# SDVG Pocket и PocketLite — сборки для проверки

Обе редакции собираются из одного закреплённого исходного дерева Amethyst. Это **не релиз с запуском игры**: флаг превью и проверка владения Minecraft не менялись, регистрация разрешённого входа Microsoft не входит в этот патч. Ничьи игровые файлы, токены и чужие идентификаторы приложений в сборки не добавляются.

| | Pocket | PocketLite |
|---|---|---|
| Название | SDVG Pocket | SDVG PocketLite |
| Пакет релиза | `net.sdvg.pocket` | `net.sdvg.pocket.lite` |
| Пакет отладки | `net.sdvg.pocket.debug` | `net.sdvg.pocket.lite.debug` |
| Начальный размер рендера по короткой стороне | ориентир 720 px, до 1080 px на более мощном устройстве | ориентир 540 px |
| Начальная память | обычный адаптивный выбор Amethyst, до 2048 МБ | не больше 1152 МБ, меньше на слабых устройствах |

Ориентиры рендера округляются до шага ползунка и ограничиваются его диапазоном. Профиль Lite не уменьшает память ниже безопасного выбора обычной редакции на слабых устройствах только ради отличия. Пользовательские настройки памяти и масштаба имеют приоритет. Это настройки, а не измерения FPS или обещание, что Lite запустит тяжёлую сборку. Нативный движок одинаковый; Lite не обещает заметно меньший размер APK.

У каждой редакции свой UID, папка установки Minecraft в `files/game` приложения, аккаунты, настройки, миры и отдельный адрес встроенного Android-проводника. Доступ к старой общей папке не запрашивается. Старые папки не удаляются и не переносятся автоматически; сохраняйте копии миров перед удалением или переустановкой приложения. Данные одной редакции нельзя использовать или стереть в другой через интерфейс этой сборки.

## Проверка исходников

```sh
bash scripts/prepare-engine.sh ./engine-source --source-only
javac --release 8 -d /tmp/sdvg-edition-tests editions/PocketGameStorage.java editions/PocketEditionDefaults.java tests/EditionDefaultsTest.java
java -cp /tmp/sdvg-edition-tests EditionDefaultsTest
```

## Диагностическая сборка

С закреплёнными инструментами из README сначала разверните полный движок в новый каталог:
```sh
bash scripts/prepare-engine.sh ./engine
python3 diagnostics/prepare_modern_mobileglues.py ./engine
(cd engine && ./gradlew :app_pojavlauncher:assemblePocketDebug :app_pojavlauncher:assemblePocketLiteDebug)
```

Пути выходов: `engine/app_pojavlauncher/build/outputs/apk/pocket/debug/` и `engine/app_pojavlauncher/build/outputs/apk/pocketLite/debug/`. CI проверяет подписи, ID пакетов, названия, разрешения и нативные компоненты обеих сборок. Бинарные артефакты диагностических сборок не публикуются; полноценный тест ARM64 на Android, аудит зависимостей и тест разрешённого входа остаются отдельными воротами перед игровым релизом.
