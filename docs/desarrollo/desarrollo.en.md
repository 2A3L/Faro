**English** · [中文](desarrollo.zh-CN.md) · [हिन्दी](desarrollo.hi.md) · [Español](desarrollo.md) · [العربية](desarrollo.ar.md) · [Français](desarrollo.fr.md) · [বাংলা](desarrollo.bn.md) · [Português](desarrollo.pt-BR.md) · [Русский](desarrollo.ru.md) · [Bahasa Indonesia](desarrollo.id.md)

# Development

The previous GTK interface, the KDE integration, the tests, the measurements, and a map of the code. To build and install Faro, see the [README](../readme/README.en.md#build-and-install).

## Compatibility

The light client draws its own controls. It allows using the keyboard, UTF-8 text, drag selection, and the text clipboard. It does not provide the AT-SPI accessibility tree of GTK widgets. For screen reader users and to compare both versions, the previous interface is kept as a separate option. It shares the favorites and the operations engine. The normal build and install target only needs the light client’s libraries.

```sh
make gtk
./build/faro-gtk .
```

The previous variant requires GTK 4.12 or later and `glib-compile-resources`. In some large directories its grid may start halfway through the listing. The Home key returns it to the beginning. In the light client the first row is checked before sending that key.

## Faro integration with the KDE desktop

Both services are optional. They require Python 3, PyGObject and, for the chooser, GTK 3. The bridge opens local folders with Faro. The file chooser is a standalone GTK window with Faro's palette, compatible with the desktop portal. It does not reuse the file manager's SDL interface.

### Per-user installation

1. Copy `integration/filemanager1/faro-filemanager.py` and `portal/faro_chooser.py` to `~/.local/lib/faro/`, with execute permission.
2. Create `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service` with `[D-BUS Service]`, `Name=org.freedesktop.FileManager1`, and `Exec=` followed by the absolute path to the first script.
3. Create another file `org.freedesktop.impl.portal.desktop.faro.service` with `Name=org.freedesktop.impl.portal.desktop.faro` and the absolute path to the second script. Copy `portal/faro.portal` to `~/.local/share/xdg-desktop-portal/portals/`.
4. In `~/.config/xdg-desktop-portal/kde-portals.conf`, keep the preferences from the system file and add under `[preferred]` `org.freedesktop.impl.portal.FileChooser=faro;kde;`.
5. Reload the D-Bus configuration with `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig`, stop `plasma-dolphin.service` if it owns FileManager1, and restart `xdg-desktop-portal.service`.

To return to KDE's behavior, remove the two user activation files and the FileChooser line, terminate the processes associated with the two scripts, reload D-Bus, and restart the portal. Keep the user's other settings.

The ShowItems bridge opens the containing folder without selecting the specific item. ShowItemProperties and remote paths are not implemented. The chooser is not yet anchored to the Wayland parent window.

### Isolated test

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```

## Tests

`make test` validates the ELF, its linking without GTK or Qt, the launcher, and the light client tests. It requires Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`), and the build dependencies. The operations use temporary profiles and files. `make test-gtk` tests the previous interface with its additional dependencies, including PyGObject.

| Test | What it observes |
| --- | --- |
| `tests/fs.py` | Collisions, trees, links, sparse files, cancellation, `fsync` errors, the descriptor limit, and trash recovery. Disk errors are simulated with `strace`; without it those cases are skipped. |
| `tests/light_preview.py` | Pixels, proportions, EXIF rotation, UTF-8, invalidation, cache, thumbnail queue, and formats without an external reader. |
| `tests/light_ui.py` | Real windows in Xvfb, first item of 10,000, selection, external changes, history, favorites, operations, and filters. |
| `tests/workspaces.py` | Tabs, panes, dragging, collisions, editing focus, concurrent search, and opening files with the same name. |
| `tests/visits.py` and `tests/activity.py` | Persistence, capacity, pause, deletion, concurrent access, and real visits versus reloads. |
| `tests/typeahead.py` | Initial, prefixes, Spanish keyboard, editing, scrolling, and pane separation. |
| `tests/shortcuts.py` | Links after restarting, double click and middle click, collisions, special names, folder changes, and preservation of originals. |
| `tests/marquee.py` | Visible border while dragging, copied set, cancellation, wheel, and pane isolation. |
| `tests/undo.py` | Identities, receipts, substitutions, changes in descendants, retries, and history limits. |
| `tests/clipboard.py` and `tests/foreign_actions.py` | Desktop MIME, 9,000 paths, foreign content, and transfer between two processes. |
| `tests/appearance.py` | Themes, density, zoom, damaged configuration, restart, and cancellation. |
| `tests/i18n.py` | The template matches the executable’s texts; each language translates all of them, with the same format placeholders and key names, and passes `msgfmt --check`. Desktop entry in the ten languages. |
| `tests/language.py` | Language change from the menu, saved profile and restart, exact return to Spanish, rejection of links and unknown contents, and choice by `LANG` and `LANGUAGE`. |
| `tests/context.py` | Code and Konsole from an item’s menu and the background menu, literal paths, multiple selection, and local Trash without launching other applications. |
| `tests/volumes.py` | Disk menu, mount permissions, unmounting, checking, and repair consent with simulated devices. |
| `tests/gallery.py` | Folder menu, image filter, level limit, viewer and trash in subfolders, Esc, Ctrl+G, exit on navigation, and **Open Containing Folder** from the gallery, the search, and a link. |
| `tests/viewer.py` and `make test-visor` | EXIF orientation, zoom toward the pointer, browsing, animated GIF, isolated formats, links, trash, renaming, full screen, and preview. |
| `tests/open.py` | Test association in a private session, exact paths, and content by SHA-256, including literal spaces and percent signs. |

### Measure resource use and responsiveness

[Faro versus PCManFM, Thunar, Dolphin, and rustyfiles](../rendimiento/comparativa.en.md) · [Comparison of Faro 0.2.1 and 0.2.2 with Dolphin](../rendimiento/historial.en.md#faro-and-dolphin-on-the-same-machine) · [Measurements of Faro 0.2.1 and of the migration](../rendimiento/historial.en.md#faro-performance--december-12-2026).

Tesseract with Spanish language data is required. `make bench` measures the light client. To compare with GTK and with its variant without GL/Vulkan, run both builds and alternate the order of the six rounds.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

To compare with other file managers, `tests/bench_dolphin.py` measures folder opening and `tests/bench_imagenes.py` the thumbnails of 48 photos, against Dolphin or against the file managers you indicate with `--app Nombre=ruta`. `make infografias` regenerates the GIFs in `docs/infografias` from the figures in `tools/infografias/datos.json`; it needs `rsvg-convert` and `ffmpeg`.

`tests/bench_copia_ventana.py` measures copying from the window of each file manager, `tests/bench_uso.py` scrolling, tabs, the preview, search, and a folder that changes, and `tests/bench_copia.py` copying and the trash against `cp` and `gio`. `tests/bench_rustyfiles.py` compares opening and copying with rustyfiles only. The results and how to repeat them are in the [comparison](../rendimiento/comparativa.en.md#how-to-reproduce-it).

Each process uses a fresh profile in Xvfb, the same 1170 × 744 window, and temporary folders with 100 and 10,000 files. The stopwatch distinguishes the first visible name from the moment when the first two sorted names and the exact total are visible. The OCR calibration happens outside the interval. The RSS memory and the proportional PSS come from `/proc/PID/smaps_rollup` of the window’s process. Against other file managers the processes that each one starts are also added, and the services the desktop would already have running are started before the stopwatch ([method](../rendimiento/comparativa.en.md)). The test leaves the system caches intact. The results depend on the shared libraries, the window size, and the computer’s load. The Wayland desktop and cold storage are evaluated separately.

## Code

- [visits.asm](../../src/light/visits.asm) stores the events and generates the counts of [Visits](../../src/light/activity.inc).
- [typeahead.inc](../../src/light/typeahead.inc) jumps to the next match over the already normalized names.
- [shortcuts.asm](../../src/light/shortcuts.asm) creates the links without replacing existing files.
- [marquee.inc](../../src/light/marquee.inc) computes and paints the rectangular selection, with scrolling on reaching the edges and cancellation with **Esc**.
- [workspaces.inc](../../src/light/workspaces.inc) coordinates the tabs and panes with the model and view of each location.
- [search.inc](../../src/light/search.inc) enumerates subfolders and checks the identity of each parent.
- [drop.inc](../../src/light/drop.inc), [drag_wl.asm](../../src/light/drag_wl.asm), [drag_x.asm](../../src/light/drag_x.asm), and [clipboard.asm](../../src/light/clipboard.asm) exchange files with the desktop.
- [undo.asm](../../src/light/undo.asm) manages the history and [transfer.asm](../../src/light/transfer.asm) presents progress and conflicts.
- [appearance.asm](../../src/light/appearance.asm) preserves the appearance settings.
- [i18n.asm](../../src/light/i18n.asm) chooses the language and translates each interface text with the tables that [tools/i18n](../../tools/i18n/) generates from [i18n/](../../i18n/).
- [main.asm](../../src/light/main.asm), [wayland.asm](../../src/light/wayland.asm), and [window.inc](../../src/light/window.inc) manage the window, buffer swapping, and event delivery.
- [gallery.inc](../../src/light/gallery.inc) presents the image gallery with its subfolder limit.
- [viewer.inc](../../src/light/viewer.inc) integrates the viewer into the window. [visor/](../../visor/src/) reads, scales, and paints images in Rust, and decodes JPEG, RAW, Targa, and PNM thumbnails.
- [paint.asm](../../src/light/paint.asm), [chrome.inc](../../src/light/chrome.inc), [pointer.inc](../../src/light/pointer.inc), and [views.asm](../../src/light/views.asm) draw the file manager and manage focus.
- [model.asm](../../src/light/model.asm) enumerates and watches the directory, processes Unicode filters, and keeps the selection by identity.
- [nav_light.inc](../../src/light/nav_light.inc), [commands.inc](../../src/light/commands.inc), [editor.asm](../../src/light/editor.asm), and [menu.asm](../../src/light/menu.asm) implement navigation, actions, editing, and menus.
- [inspector.asm](../../src/light/inspector.asm) and [preview.asm](../../src/light/preview.asm) show details, text, and thumbnails.
- [actions.asm](../../src/light/actions.asm) prepares the operations run by the [common engine](../../src/fs.asm).
- [sidebar.asm](../../src/light/sidebar.asm) and [favorites.asm](../../src/light/favorites.asm) manage the shortcuts, disks, and available space.
- [disks.c](../../src/light/disks.c) coordinates the [dialog](../../src/light/disk_dialog.c) and [disk operations](../../src/light/disk_ops.c). A `GTask` queries UDisks2 and checks device identity and mount mode. Polkit handles authorization.
- [assets/icons](../../assets/icons) and [assets/ui](../../assets/ui) contain the original icons. The previous GTK interface keeps its [description](../../assets/window.ui) and [style](../../assets/faro.css).
