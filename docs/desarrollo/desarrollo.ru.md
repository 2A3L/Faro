[English](desarrollo.en.md) · [中文](desarrollo.zh-CN.md) · [हिन्दी](desarrollo.hi.md) · [Español](desarrollo.md) · [العربية](desarrollo.ar.md) · [Français](desarrollo.fr.md) · [বাংলা](desarrollo.bn.md) · [Português](desarrollo.pt-BR.md) · **Русский** · [Bahasa Indonesia](desarrollo.id.md)

# Разработка

Прежний интерфейс GTK, интеграция с KDE, тесты, измерения и карта кода. Чтобы собрать и установить Faro, см. [README](../readme/README.ru.md#сборка-и-установка).

## Совместимость

Лёгкий клиент сам рисует свои элементы управления. Поддерживает клавиатуру, текст UTF-8, выделение перетаскиванием и текстовый буфер обмена. Не предоставляет дерево доступности AT-SPI виджетов GTK. Для пользователей программ чтения с экрана и для сравнения обеих версий прежний интерфейс сохранён как отдельный вариант. Он использует общее избранное и движок операций. Обычной цели сборки и установки нужны только библиотеки лёгкого клиента.

```sh
make gtk
./build/faro-gtk .
```

Прежний вариант требует GTK 4.12 или новее и `glib-compile-resources`. В некоторых больших каталогах его сетка может открыться с середины списка. Клавиша Home возвращает её в начало. В лёгком клиенте перед отправкой этой клавиши проверяется первый ряд.

## Интеграция Faro с рабочим окружением KDE

Обе службы необязательны. Им требуются Python 3, PyGObject и, для диалога выбора, GTK 3. Мост открывает локальные папки в Faro. Диалог выбора файлов — это отдельное окно GTK с палитрой Faro, совместимое с порталом рабочего стола. Он не использует повторно SDL-интерфейс файлового менеджера.

### Установка для пользователя

1. Скопируйте `integration/filemanager1/faro-filemanager.py` и `portal/faro_chooser.py` в `~/.local/lib/faro/` с правом на выполнение.
2. Создайте `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service` с `[D-BUS Service]`, `Name=org.freedesktop.FileManager1` и `Exec=`, за которым следует абсолютный путь к первому скрипту.
3. Создайте другой файл `org.freedesktop.impl.portal.desktop.faro.service` с `Name=org.freedesktop.impl.portal.desktop.faro` и абсолютным путём ко второму скрипту. Скопируйте `portal/faro.portal` в `~/.local/share/xdg-desktop-portal/portals/`.
4. В `~/.config/xdg-desktop-portal/kde-portals.conf` сохраните предпочтения из системного файла и добавьте в раздел `[preferred]` строку `org.freedesktop.impl.portal.FileChooser=faro;kde;`.
5. Перезагрузите конфигурацию D-Bus командой `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig`, остановите `plasma-dolphin.service`, если ему принадлежит FileManager1, и перезапустите `xdg-desktop-portal.service`.

Чтобы вернуться к поведению KDE, удалите два пользовательских файла активации и строку FileChooser, завершите процессы, связанные с двумя скриптами, перезагрузите D-Bus и перезапустите портал. Остальные настройки пользователя сохраните.

Мост ShowItems открывает содержащую папку, не выделяя конкретный элемент. ShowItemProperties и удалённые пути не реализованы. Диалог выбора пока не привязывается к родительскому окну Wayland.

### Изолированный тест

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```

## Тесты

`make test` проверяет ELF, его компоновку без GTK и Qt, средство запуска и тесты лёгкого клиента. Требуются Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`) и зависимости сборки. Операции используют временные профили и файлы. `make test-gtk` проверяет прежний интерфейс с его дополнительными зависимостями, включая PyGObject.

| Тест | Что проверяет |
| --- | --- |
| `tests/fs.py` | Коллизии, деревья, ссылки, разреженные файлы, отмена, ошибки `fsync`, предел числа дескрипторов и восстановление из корзины. Ошибки диска имитируются с помощью `strace`; без него эти случаи пропускаются. |
| `tests/light_preview.py` | Пиксели, пропорции, поворот EXIF, UTF-8, инвалидация, кэш, очередь миниатюр и форматы без внешнего декодера. |
| `tests/light_ui.py` | Настоящие окна в Xvfb, первый элемент из 10 000, выделение, внешние изменения, журнал, избранное, операции и фильтры. |
| `tests/workspaces.py` | Вкладки, панели, перетаскивание, коллизии, фокус редактирования, параллельный поиск и открытие одноимённых. |
| `tests/visits.py` и `tests/activity.py` | Сохранение, ёмкость, пауза, очистка, одновременный доступ и настоящие посещения в сравнении с обновлениями. |
| `tests/typeahead.py` | Первая буква, префиксы, испанская клавиатура, редактирование, прокрутка и разделение панелей. |
| `tests/shortcuts.py` | Ссылки после перезапуска, двойной щелчок и щелчок средней кнопкой, коллизии, особые имена, смена папок и сохранность оригиналов. |
| `tests/marquee.py` | Видимая рамка при перетаскивании, скопированный набор, отмена, колесо и изоляция панелей. |
| `tests/undo.py` | Идентичности, квитанции, подмены, изменения у потомков, повторные попытки и пределы истории. |
| `tests/clipboard.py` и `tests/foreign_actions.py` | MIME-типы рабочего окружения, 9 000 путей, чужое содержимое и передача между двумя процессами. |
| `tests/appearance.py` | Темы, плотность, масштаб, повреждённая конфигурация, перезапуск и отмена. |
| `tests/i18n.py` | Шаблон совпадает с текстами исполняемого файла; каждый язык переводит все, с теми же заполнителями формата и названиями клавиш, и проходит `msgfmt --check`. Файл .desktop на десяти языках. |
| `tests/language.py` | Смена языка из меню, сохранённый профиль и перезапуск, точный возврат на испанский, отклонение ссылок и неизвестного содержимого и выбор по `LANG` и `LANGUAGE`. |
| `tests/context.py` | Code и Konsole из меню элемента и фона, буквальные пути, множественное выделение и локальная Корзина без запуска других приложений. |
| `tests/volumes.py` | Меню дисков, режимы доступа при монтировании, размонтирование, проверка и подтверждение исправления на имитируемых устройствах. |
| `tests/gallery.py` | Меню папки, фильтр изображений, ограничение уровней, просмотрщик и корзина в подпапках, Esc, Ctrl+G, завершение при переходе и **Открыть расположение** из галереи, поиска и ссылки. |
| `tests/viewer.py` и `make test-visor` | Ориентация EXIF, масштабирование в сторону указателя, листание, анимированный GIF, изолируемые форматы, ссылки, корзина, переименование, полноэкранный режим и предпросмотр. |
| `tests/open.py` | Тестовое сопоставление в приватном сеансе, точные пути и содержимое по SHA-256, включая пробелы и буквальные знаки процента. |

### Измерение потребления и отклика

[Faro в сравнении с PCManFM, Thunar, Dolphin и rustyfiles](../rendimiento/comparativa.ru.md) · [Сравнение Faro 0.2.1 и 0.2.2 с Dolphin](../rendimiento/historial.ru.md#faro-и-dolphin-на-одном-и-том-же-компьютере) · [Измерения Faro 0.2.1 и миграции](../rendimiento/historial.ru.md#производительность-faro--12-декабря-2026-года).

Требуется Tesseract с испанским языком. `make bench` измеряет лёгкий клиент. Чтобы сравнить с GTK и с его вариантом без GL/Vulkan, запустите обе сборки и чередуйте порядок шести раундов.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

Для сравнения с другими файловыми менеджерами `tests/bench_dolphin.py` измеряет открытие папок, а `tests/bench_imagenes.py` — миниатюры 48 фотографий, в сравнении с Dolphin или с менеджерами, которые вы укажете через `--app Nombre=ruta`. `make infografias` заново создаёт GIF в `docs/infografias` по цифрам из `tools/infografias/datos.json`; нужны `rsvg-convert` и `ffmpeg`.

`tests/bench_copia_ventana.py` измеряет копирование из окна каждого файлового менеджера, `tests/bench_uso.py` — прокрутку, вкладки, предпросмотр, поиск и изменяющуюся папку, а `tests/bench_copia.py` — копирование и корзину в сравнении с `cp` и `gio`. `tests/bench_rustyfiles.py` сравнивает открытие и копирование только с rustyfiles. Результаты и способ их повторить приведены в [сравнении](../rendimiento/comparativa.ru.md#как-повторить).

Каждый процесс использует новый профиль в Xvfb, одно и то же окно 1170 × 744 и временные папки со 100 и 10 000 файлов. Секундомер различает первое видимое имя и момент, когда видны первые два отсортированных имени и точное общее число. Калибровка по OCR происходит вне измеряемого интервала. Память RSS и пропорциональная PSS берутся из `/proc/PID/smaps_rollup` процесса окна. При сравнении с другими файловыми менеджерами также суммируются процессы, которые запускает каждый из них, а службы, которые в рабочем окружении уже были бы запущены, стартуют до секундомера ([метод](../rendimiento/comparativa.ru.md)). Тест не трогает системные кэши. Результаты зависят от разделяемых библиотек, размера окна и нагрузки компьютера. Рабочее окружение Wayland и холодное чтение с накопителя оцениваются отдельно.

## Код

- [visits.asm](../../src/light/visits.asm) хранит события и формирует подсчёты для [Посещений](../../src/light/activity.inc).
- [typeahead.inc](../../src/light/typeahead.inc) переходит к следующему совпадению по уже нормализованным именам.
- [shortcuts.asm](../../src/light/shortcuts.asm) создаёт ссылки, не заменяя существующие файлы.
- [marquee.inc](../../src/light/marquee.inc) вычисляет и рисует прямоугольное выделение с прокруткой у краёв и отменой по **Esc**.
- [workspaces.inc](../../src/light/workspaces.inc) согласует вкладки и панели с моделью и видом каждого расположения.
- [search.inc](../../src/light/search.inc) перечисляет подпапки и проверяет идентичность каждого родителя.
- [drop.inc](../../src/light/drop.inc), [drag_wl.asm](../../src/light/drag_wl.asm), [drag_x.asm](../../src/light/drag_x.asm) и [clipboard.asm](../../src/light/clipboard.asm) обмениваются файлами с рабочим окружением.
- [undo.asm](../../src/light/undo.asm) управляет историей, а [transfer.asm](../../src/light/transfer.asm) показывает ход выполнения и конфликты.
- [appearance.asm](../../src/light/appearance.asm) сохраняет настройки оформления.
- [i18n.asm](../../src/light/i18n.asm) выбирает язык и переводит каждую строку интерфейса по таблицам, которые генерирует [tools/i18n](../../tools/i18n/) из [i18n/](../../i18n/).
- [main.asm](../../src/light/main.asm), [wayland.asm](../../src/light/wayland.asm) и [window.inc](../../src/light/window.inc) управляют окном, обменом буферов и доставкой событий.
- [gallery.inc](../../src/light/gallery.inc) показывает галерею изображений с ограничением по подпапкам.
- [viewer.inc](../../src/light/viewer.inc) встраивает просмотрщик в окно. [visor/](../../visor/src/) читает, масштабирует и рисует изображения на Rust и декодирует миниатюры JPEG, RAW, Targa и PNM.
- [paint.asm](../../src/light/paint.asm), [chrome.inc](../../src/light/chrome.inc), [pointer.inc](../../src/light/pointer.inc) и [views.asm](../../src/light/views.asm) рисуют файловый менеджер и управляют фокусом.
- [model.asm](../../src/light/model.asm) перечисляет каталог и следит за ним, обрабатывает фильтры Unicode и сохраняет выделение по идентичности.
- [nav_light.inc](../../src/light/nav_light.inc), [commands.inc](../../src/light/commands.inc), [editor.asm](../../src/light/editor.asm) и [menu.asm](../../src/light/menu.asm) реализуют навигацию, действия, редактирование и меню.
- [inspector.asm](../../src/light/inspector.asm) и [preview.asm](../../src/light/preview.asm) показывают сведения, текст и миниатюры.
- [actions.asm](../../src/light/actions.asm) подготавливает операции, которые выполняет [общий движок](../../src/fs.asm).
- [sidebar.asm](../../src/light/sidebar.asm) и [favorites.asm](../../src/light/favorites.asm) управляют ярлыками, дисками и доступным местом.
- [disks.c](../../src/light/disks.c) координирует [диалог](../../src/light/disk_dialog.c) и [операции с дисками](../../src/light/disk_ops.c). `GTask` обращается к UDisks2 и проверяет идентификатор устройства и режим монтирования. Авторизацией управляет Polkit.
- [assets/icons](../../assets/icons) и [assets/ui](../../assets/ui) содержат исходные значки. Прежний интерфейс GTK сохраняет своё [описание](../../assets/window.ui) и [стиль](../../assets/faro.css).
