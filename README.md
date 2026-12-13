# Faro

Explorador de archivos para Linux x86-64 escrito en ensamblador NASM. La interfaz ligera de Faro utiliza SDL3 para la ventana y la entrada, Cairo para el dibujo y Pango para el texto. Funciona en Wayland nativo mediante memoria compartida y en X11 con una superficie de CPU. GIO se ocupa de las asociaciones de archivos, los volúmenes y la papelera.

El programa dibuja las filas visibles y reutiliza los iconos. La lectura y ordenación inicial de la carpeta, las miniaturas y las transferencias se ejecutan en segundo plano. En reposo el bucle espera eventos y comprueba la cola de trabajos pendientes. Mover el ratón dentro de una misma celda mantiene el dibujo anterior.

## Abrir

Busca **Faro** en el menú de aplicaciones. Abre una carpeta con doble clic o selecciona un elemento y pulsa **Intro**. Un archivo se entrega a la aplicación asociada a su tipo en el escritorio. El botón derecho sobre un elemento abre sus acciones.

También puedes iniciar Faro desde una terminal. Sin argumentos abre tu carpeta personal. Si recibe un archivo, muestra la carpeta que lo contiene.

```sh
faro
faro ~/Descargas
```

### Teclado y ratón

| Acción | Atajo |
| --- | --- |
| Editar la ruta, incluidas rutas relativas y `~/` | Ctrl + L |
| Recorrer los controles visibles en ambos sentidos | Tab o Mayús + Tab |
| Mover la selección por la carpeta | Flechas, Inicio, Fin, Re Pág y Av Pág |
| Pasar del filtro a sus resultados | Tab o ↓ |
| Filtrar por nombre en la carpeta actual | Ctrl + F |
| Abrir el único resultado del filtro | Intro |
| Atrás, adelante y subir un nivel | Alt + ←, Alt + →, Alt + ↑ |
| Ir a Inicio | Alt + Inicio |
| Iconos o lista con tamaño y fecha | Ctrl + 1, Ctrl + 2 |
| Mostrar u ocultar archivos ocultos | Ctrl + H |
| Guardar o quitar la carpeta actual de Favoritos | Ctrl + D |
| Ver detalles y previsualización | F4 |
| Actualizar la carpeta | F5 |
| Mostrar u ocultar Lugares | F9 |
| Crear una carpeta o un archivo vacío | Ctrl + Mayús + N, Ctrl + N |
| Cambiar el nombre del elemento seleccionado | F2 |
| Seleccionar todo o quitar la selección | Ctrl + A, Ctrl + Mayús + A |
| Copiar, cortar y pegar dentro de la ventana | Ctrl + C, Ctrl + X, Ctrl + V |
| Copiar rutas como texto al portapapeles del escritorio | Ctrl + Mayús + C |
| Pedir confirmación para mover a la papelera | Supr |
| Salir de la edición o filtro, cancelar la transferencia o quitar la selección | Esc |
| Ver atajos de teclado | F1 |
| Cerrar la ventana | Ctrl + Q, Ctrl + W |

La rueda desplaza la zona bajo el puntero, incluidos Lugares y Detalles. En una ventana pequeña, F9 y F4 dan espacio al panel solicitado. Los botones muestran sus atajos al detener el puntero sobre ellos. El menú **Nombre** permite ordenar por nombre, fecha o tamaño. Las carpetas aparecen primero. Ctrl y Mayús permiten seleccionar varios elementos. La estrella guarda el favorito en `$XDG_CONFIG_HOME/faro/favorites.v1`, normalmente `~/.config/faro/favorites.v1`. La × de un favorito solo quita su acceso directo.

## Qué se conserva

- La copia se prepara en el destino y se publica con `renameat2(RENAME_NOREPLACE)`. Si el nombre ya existe, se conserva el archivo existente. La copia de árboles respeta los enlaces simbólicos, incluidos los rotos. El límite es de 128 niveles de directorios.
- Los movimientos y renombrados se limitan al mismo sistema de archivos. Entre volúmenes puedes copiar y verificar el resultado antes de decidir qué hacer con el original.
- Un lote se detiene en el primer error y conserva las operaciones que ya terminaron. Esc solicita la cancelación. No interrumpe una publicación ya completada.
- La papelera requiere confirmación y deja **Cancelar** como respuesta predeterminada. Si el sistema de archivos carece de papelera, la operación falla. Para restaurar, usa la papelera del escritorio.
- La copia conserva datos y permisos básicos de archivos ordinarios. No replica ACL, atributos extendidos ni relaciones de enlaces duros. Un árbol en edición concurrente no constituye una instantánea.
- El filtro busca dentro de la carpeta actual. El portapapeles de archivos pertenece a la ventana. Las rutas de texto sí se comparten con otras aplicaciones.
- Las miniaturas se calculan en segundo plano para PNG, JPEG y WebP estático, con límites de 24 MiB por archivo, 36 megapíxeles y 16 384 píxeles por lado. La caché de miniaturas y extractos tiene un presupuesto de 8 MiB. En cuadrículas muy grandes se ajusta la resolución de las miniaturas. La memoria de decodificación transitoria se contabiliza aparte. El extracto de texto se limita a 12 líneas y 1 024 bytes. El panel evita seguir enlaces y abrir archivos especiales.
- Al abrir o modificar una entrada, Faro contrasta su identidad en disco con la selección visible. Al crear, mover, copiar o renombrar también comprueba la carpeta de destino. Si una carpeta se reemplaza durante un diálogo, la operación se cancela. Una copia o corte fallidos descartan el portapapeles interno anterior.

## Compilar e instalar

En CachyOS y Arch se necesitan NASM, Make, GCC para el enlace, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, Cairo, Pango, GLib/GIO y GdkPixbuf. El comando `rsvg-convert` de librsvg convierte los iconos en PNG al compilar. El ejecutable lleva los recursos incorporados. Python solo participa en las pruebas.

```sh
make -j
./build/faro .
make install
```

La instalación por usuario reemplaza el ejecutable de `~/.local/bin/faro` y actualiza la entrada de menú y su icono. No modifica la aplicación predeterminada ni el archivo de favoritos. Si había ventanas abiertas, inicia otra para usar el ejecutable nuevo. `make uninstall` retira los tres archivos instalados y conserva los favoritos.

### Compatibilidad

El cliente ligero dibuja sus propios controles. Permite usar teclado, texto UTF-8, selección por arrastre y portapapeles de texto. No proporciona el árbol de accesibilidad AT-SPI de los widgets GTK. Para usuarios de lectores de pantalla y para comparar ambas versiones se conserva la interfaz anterior como opción separada. Comparte los favoritos y el motor de operaciones. El objetivo normal de compilación e instalación solo necesita las bibliotecas del cliente ligero.

```sh
make gtk
./build/faro-gtk .
```

La variante anterior requiere GTK 4.12 o superior y `glib-compile-resources`. En algunos directorios grandes su cuadrícula puede iniciarse a mitad del listado. La tecla Inicio la devuelve al principio. En el cliente ligero se comprueba la primera fila antes de enviar esa tecla.

## Pruebas

`make test` valida el ELF, su enlace sin GTK ni Qt, el lanzador y las pruebas del cliente ligero. Requiere Python 3, Pillow, binutils, Xvfb, xauth, xdotool, dbus-run-session, desktop-file-utils y las dependencias de compilación. Las operaciones usan perfiles y archivos temporales. `make test-gtk` prueba la interfaz anterior con sus dependencias adicionales, incluido PyGObject.

| Prueba | Qué observa |
| --- | --- |
| `tests/fs.py` | Colisiones, árboles, enlaces, archivos dispersos, cancelación y recuperación de la papelera. |
| `tests/light_preview.py` | Píxeles, proporciones, rotación EXIF, UTF-8, invalidación, caché y cola de miniaturas. |
| `tests/light_ui.py` | Ventanas reales en Xvfb, primer elemento de 10.000, selección, cambios externos, historial, favoritos, operaciones y filtros. |
| `tests/open.py` | Asociación de prueba en una sesión privada, rutas exactas y contenido por SHA-256, incluidos espacios y porcentajes literales. |

### Medir el consumo y la respuesta

[Resultados de la migración y condiciones de prueba](docs/rendimiento.md).

Se necesita Tesseract con español. `make bench` mide el cliente ligero. Para comparar con GTK y con su variante sin GL/Vulkan, ejecuta ambas compilaciones y alterna el orden de las seis rondas.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

Cada proceso usa un perfil nuevo en Xvfb, la misma ventana de 1170 × 744 y carpetas temporales con 100 y 10.000 archivos. El cronómetro distingue el primer nombre visible del momento en que se ven los dos primeros nombres ordenados y el total exacto. La calibración por OCR ocurre fuera del intervalo. La memoria RSS y la proporcional PSS proceden de `/proc/PID/smaps_rollup` del proceso de la ventana. La prueba deja las cachés del sistema intactas. Los resultados dependen de las bibliotecas compartidas, el tamaño de la ventana y la carga del equipo. El escritorio Wayland, los ayudantes de sesión y el almacenamiento en frío se evalúan por separado.

## Código

- [main.asm](src/light/main.asm), [wayland.asm](src/light/wayland.asm) y [window.inc](src/light/window.inc) gestionan la ventana, el intercambio de búferes y la entrega de eventos.
- [paint.asm](src/light/paint.asm), [chrome.inc](src/light/chrome.inc), [pointer.inc](src/light/pointer.inc) y [views.asm](src/light/views.asm) dibujan el explorador y gestionan el foco.
- [model.asm](src/light/model.asm) enumera y vigila el directorio, procesa los filtros Unicode y conserva la selección por identidad.
- [nav_light.inc](src/light/nav_light.inc), [commands.inc](src/light/commands.inc), [editor.asm](src/light/editor.asm) y [menu.asm](src/light/menu.asm) implementan navegación, acciones, edición y menús.
- [inspector.asm](src/light/inspector.asm) y [preview.asm](src/light/preview.asm) muestran los detalles, el texto y las miniaturas.
- [actions.asm](src/light/actions.asm) prepara las operaciones que ejecuta el [motor común](src/fs.asm).
- [sidebar.asm](src/light/sidebar.asm) y [favorites.asm](src/light/favorites.asm) gestionan los accesos, los discos y el espacio disponible.
- [assets/icons](assets/icons) y [assets/ui](assets/ui) contienen los iconos originales. La interfaz GTK anterior conserva su [descripción](assets/window.ui) y [estilo](assets/faro.css).
