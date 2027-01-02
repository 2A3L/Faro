[English](desarrollo.en.md) · [中文](desarrollo.zh-CN.md) · [हिन्दी](desarrollo.hi.md) · **Español** · [العربية](desarrollo.ar.md) · [Français](desarrollo.fr.md) · [বাংলা](desarrollo.bn.md) · [Português](desarrollo.pt-BR.md) · [Русский](desarrollo.ru.md) · [Bahasa Indonesia](desarrollo.id.md)

# Desarrollo

La interfaz GTK anterior, la integración con KDE, las pruebas, las mediciones y un mapa del código. Para compilar e instalar Faro, consulta el [README](../../README.md#compilar-e-instalar).

## Compatibilidad

El cliente ligero dibuja sus propios controles. Permite usar teclado, texto UTF-8, selección por arrastre y portapapeles de texto. No proporciona el árbol de accesibilidad AT-SPI de los widgets GTK. Para usuarios de lectores de pantalla y para comparar ambas versiones se conserva la interfaz anterior como opción separada. Comparte los favoritos y el motor de operaciones. El objetivo normal de compilación e instalación solo necesita las bibliotecas del cliente ligero.

```sh
make gtk
./build/faro-gtk .
```

La variante anterior requiere GTK 4.12 o superior y `glib-compile-resources`. En algunos directorios grandes su cuadrícula puede iniciarse a mitad del listado. La tecla Inicio la devuelve al principio. En el cliente ligero se comprueba la primera fila antes de enviar esa tecla.

## Integración de Faro con el escritorio KDE

Los dos servicios son opcionales. Requieren Python 3, PyGObject y, para el selector, GTK 3. El puente abre carpetas locales con Faro. El selector de archivos es una ventana GTK independiente con la paleta de Faro, compatible con el portal del escritorio. No reutiliza la interfaz SDL del explorador.

### Instalación por usuario

1. Copiar `integration/filemanager1/faro-filemanager.py` y `portal/faro_chooser.py` a `~/.local/lib/faro/`, con permiso de ejecución.
2. Crear `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service` con `[D-BUS Service]`, `Name=org.freedesktop.FileManager1` y `Exec=` seguido de la ruta absoluta al primer script.
3. Crear otro archivo `org.freedesktop.impl.portal.desktop.faro.service` con `Name=org.freedesktop.impl.portal.desktop.faro` y la ruta absoluta al segundo script. Copiar `portal/faro.portal` a `~/.local/share/xdg-desktop-portal/portals/`.
4. En `~/.config/xdg-desktop-portal/kde-portals.conf`, conservar las preferencias del archivo de sistema y añadir bajo `[preferred]` `org.freedesktop.impl.portal.FileChooser=faro;kde;`.
5. Recargar la configuración D-Bus con `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig`, detener `plasma-dolphin.service` si posee FileManager1 y reiniciar `xdg-desktop-portal.service`.

Para volver al comportamiento de KDE, retirar los dos archivos de activación de usuario y la línea FileChooser, terminar los procesos asociados a los dos scripts, recargar D-Bus y reiniciar el portal. Mantener los demás ajustes del usuario.

El puente ShowItems abre la carpeta contenedora sin seleccionar el elemento específico. ShowItemProperties y las rutas remotas no están implementadas. El selector no se ancla todavía a la ventana padre de Wayland.

### Prueba aislada

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```

## Pruebas

`make test` valida el ELF, su enlace sin GTK ni Qt, el lanzador y las pruebas del cliente ligero. Requiere Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`) y las dependencias de compilación. Las operaciones usan perfiles y archivos temporales. `make test-gtk` prueba la interfaz anterior con sus dependencias adicionales, incluido PyGObject.

| Prueba | Qué observa |
| --- | --- |
| `tests/fs.py` | Colisiones, árboles, enlaces, archivos dispersos, cancelación, errores de `fsync`, límite de descriptores y recuperación de la papelera. Los errores de disco se simulan con `strace`; sin él esos casos se omiten. |
| `tests/light_preview.py` | Píxeles, proporciones, rotación EXIF, UTF-8, invalidación, caché, cola de miniaturas y formatos sin lector externo. |
| `tests/light_ui.py` | Ventanas reales en Xvfb, primer elemento de 10.000, selección, cambios externos, historial, favoritos, operaciones y filtros. |
| `tests/workspaces.py` | Pestañas, paneles, arrastre, colisiones, foco de edición, búsqueda concurrente y apertura de homónimos. |
| `tests/visits.py` y `tests/activity.py` | Persistencia, capacidad, pausa, borrado, accesos concurrentes y visitas reales frente a recargas. |
| `tests/typeahead.py` | Inicial, prefijos, teclado español, edición, desplazamiento y separación de paneles. |
| `tests/shortcuts.py` | Enlaces después de reiniciar, doble clic y clic central, colisiones, nombres especiales, cambios de carpeta y conservación de originales. |
| `tests/marquee.py` | Borde visible al arrastrar, conjunto copiado, cancelación, rueda y aislamiento de paneles. |
| `tests/undo.py` | Identidades, recibos, sustituciones, cambios en descendientes, reintentos y límites de historial. |
| `tests/clipboard.py` y `tests/foreign_actions.py` | MIME de escritorio, 9.000 rutas, contenido ajeno y transferencia entre dos procesos. |
| `tests/appearance.py` | Temas, densidad, zoom, configuración dañada, reinicio y cancelación. |
| `tests/i18n.py` | La plantilla coincide con los textos del ejecutable; cada idioma traduce todos, con los mismos marcadores de formato y nombres de tecla, y pasa `msgfmt --check`. Entrada de escritorio en los diez idiomas. |
| `tests/language.py` | Cambio de idioma desde el menú, perfil guardado y reinicio, vuelta exacta al español, rechazo de enlaces y contenidos desconocidos, y elección por `LANG` y `LANGUAGE`. |
| `tests/context.py` | Code y Konsole desde el menú de un elemento y del fondo, rutas literales, selección múltiple y Papelera local sin lanzar otras aplicaciones. |
| `tests/volumes.py` | Menú de discos, permisos de montaje, desmontaje, comprobación y consentimiento de reparación con dispositivos simulados. |
| `tests/gallery.py` | Menú de carpeta, filtro de imágenes, tope de niveles, visor y papelera en subcarpetas, Esc, Ctrl+G, fin al navegar y **Abrir ubicación** desde la galería, la búsqueda y un enlace. |
| `tests/viewer.py` y `make test-visor` | Orientación EXIF, zoom hacia el puntero, recorrido, GIF animado, formatos aislados, enlaces, papelera, renombrado, pantalla completa y vista previa. |
| `tests/open.py` | Asociación de prueba en una sesión privada, rutas exactas y contenido por SHA-256, incluidos espacios y porcentajes literales. |

### Medir el consumo y la respuesta

[Faro frente a PCManFM, Thunar, Dolphin y rustyfiles](../rendimiento/comparativa.md) · [Comparación de Faro 0.2.1 y 0.2.2 con Dolphin](../rendimiento/historial.md#faro-y-dolphin-en-el-mismo-equipo) · [Mediciones de Faro 0.2.1 y de la migración](../rendimiento/historial.md#rendimiento-de-faro--12-de-diciembre-de-2026).

Se necesita Tesseract con español. `make bench` mide el cliente ligero. Para comparar con GTK y con su variante sin GL/Vulkan, ejecuta ambas compilaciones y alterna el orden de las seis rondas.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

Para comparar con otros exploradores, `tests/bench_dolphin.py` mide la apertura de carpetas y `tests/bench_imagenes.py` las miniaturas de 48 fotos, frente a Dolphin o a los exploradores que indiques con `--app Nombre=ruta`. `make infografias` regenera los GIF de `docs/infografias` a partir de las cifras de `tools/infografias/datos.json`; necesita `rsvg-convert` y `ffmpeg`.

`tests/bench_copia_ventana.py` mide la copia desde la ventana de cada explorador, `tests/bench_uso.py` el desplazamiento, las pestañas, la vista previa, la búsqueda y una carpeta que cambia, y `tests/bench_copia.py` la copia y la papelera frente a `cp` y `gio`. `tests/bench_rustyfiles.py` compara apertura y copia solo con rustyfiles. Los resultados y cómo repetirlos están en la [comparativa](../rendimiento/comparativa.md#cómo-repetirlo).

Cada proceso usa un perfil nuevo en Xvfb, la misma ventana de 1170 × 744 y carpetas temporales con 100 y 10.000 archivos. El cronómetro distingue el primer nombre visible del momento en que se ven los dos primeros nombres ordenados y el total exacto. La calibración por OCR ocurre fuera del intervalo. La memoria RSS y la proporcional PSS proceden de `/proc/PID/smaps_rollup` del proceso de la ventana. Frente a otros exploradores también se suman los procesos que cada uno arranca, y los servicios que el escritorio ya tendría en marcha se arrancan antes del cronómetro ([método](../rendimiento/comparativa.md)). La prueba deja las cachés del sistema intactas. Los resultados dependen de las bibliotecas compartidas, el tamaño de la ventana y la carga del equipo. El escritorio Wayland y el almacenamiento en frío se evalúan por separado.

## Código

- [visits.asm](../../src/light/visits.asm) almacena los eventos y genera los recuentos de [Visitas](../../src/light/activity.inc).
- [typeahead.inc](../../src/light/typeahead.inc) salta a la siguiente coincidencia sobre los nombres ya normalizados.
- [shortcuts.asm](../../src/light/shortcuts.asm) crea los enlaces sin reemplazar archivos existentes.
- [marquee.inc](../../src/light/marquee.inc) calcula y pinta la selección rectangular, con desplazamiento al llegar a los bordes y cancelación con **Esc**.
- [workspaces.inc](../../src/light/workspaces.inc) coordina las pestañas y los paneles con el modelo y la vista de cada ubicación.
- [search.inc](../../src/light/search.inc) enumera subcarpetas y comprueba la identidad de cada padre.
- [drop.inc](../../src/light/drop.inc), [drag_wl.asm](../../src/light/drag_wl.asm), [drag_x.asm](../../src/light/drag_x.asm) y [clipboard.asm](../../src/light/clipboard.asm) intercambian archivos con el escritorio.
- [undo.asm](../../src/light/undo.asm) gestiona el historial y [transfer.asm](../../src/light/transfer.asm) presenta el progreso y los conflictos.
- [appearance.asm](../../src/light/appearance.asm) conserva los ajustes de apariencia.
- [i18n.asm](../../src/light/i18n.asm) elige el idioma y traduce cada texto de la interfaz con las tablas que genera [tools/i18n](../../tools/i18n/) a partir de [i18n/](../../i18n/).
- [main.asm](../../src/light/main.asm), [wayland.asm](../../src/light/wayland.asm) y [window.inc](../../src/light/window.inc) gestionan la ventana, el intercambio de búferes y la entrega de eventos.
- [gallery.inc](../../src/light/gallery.inc) presenta la galería de imágenes con su tope de subcarpetas.
- [viewer.inc](../../src/light/viewer.inc) integra el visor en la ventana. [visor/](../../visor/src/) lee, escala y pinta las imágenes en Rust, y decodifica las miniaturas de JPEG, RAW, Targa y PNM.
- [paint.asm](../../src/light/paint.asm), [chrome.inc](../../src/light/chrome.inc), [pointer.inc](../../src/light/pointer.inc) y [views.asm](../../src/light/views.asm) dibujan el explorador y gestionan el foco.
- [model.asm](../../src/light/model.asm) enumera y vigila el directorio, procesa los filtros Unicode y conserva la selección por identidad.
- [nav_light.inc](../../src/light/nav_light.inc), [commands.inc](../../src/light/commands.inc), [editor.asm](../../src/light/editor.asm) y [menu.asm](../../src/light/menu.asm) implementan navegación, acciones, edición y menús.
- [inspector.asm](../../src/light/inspector.asm) y [preview.asm](../../src/light/preview.asm) muestran los detalles, el texto y las miniaturas.
- [actions.asm](../../src/light/actions.asm) prepara las operaciones que ejecuta el [motor común](../../src/fs.asm).
- [sidebar.asm](../../src/light/sidebar.asm) y [favorites.asm](../../src/light/favorites.asm) gestionan los accesos, los discos y el espacio disponible.
- [disks.c](../../src/light/disks.c) coordina el [diálogo](../../src/light/disk_dialog.c) y las [operaciones de disco](../../src/light/disk_ops.c). Un `GTask` consulta UDisks2 y comprueba la identidad del dispositivo y el modo de montaje. Polkit gestiona la autorización.
- [assets/icons](../../assets/icons) y [assets/ui](../../assets/ui) contienen los iconos originales. La interfaz GTK anterior conserva su [descripción](../../assets/window.ui) y [estilo](../../assets/faro.css).
