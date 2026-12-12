# Faro

Explorador de archivos de escritorio para Linux x86-64. La aplicación está escrita en ensamblador NASM. GTK 4 dibuja los controles, entrega los eventos y proporciona los componentes de accesibilidad. El programa usa GIO para integrarse con el escritorio y llamadas directas al núcleo Linux para trabajar con archivos.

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
| Ver ayuda y versión | F1 |
| Cerrar la ventana | Ctrl + Q, Ctrl + W |

El menú **Nombre** permite ordenar por nombre, fecha o tamaño. Las carpetas aparecen primero. Ctrl y Mayús permiten seleccionar varios elementos. La estrella guarda el favorito en `$XDG_CONFIG_HOME/faro/favorites.v1`, normalmente `~/.config/faro/favorites.v1`. La × de un favorito solo quita su acceso directo.

## Qué se conserva

- La copia se prepara en el destino y se publica con `renameat2(RENAME_NOREPLACE)`. Si el nombre ya existe, se conserva el archivo existente. La copia de árboles respeta los enlaces simbólicos, incluidos los rotos. El límite es de 128 niveles de directorios.
- Los movimientos y renombrados se limitan al mismo sistema de archivos. Entre volúmenes puedes copiar y verificar el resultado antes de decidir qué hacer con el original.
- Un lote se detiene en el primer error y conserva las operaciones que ya terminaron. Esc solicita la cancelación. No interrumpe una publicación ya completada.
- La papelera requiere confirmación y deja **Cancelar** como respuesta predeterminada. Si el sistema de archivos carece de papelera, la operación falla. Para restaurar, usa la papelera del escritorio.
- La copia conserva datos y permisos básicos de archivos ordinarios. No replica ACL, atributos extendidos ni relaciones de enlaces duros. Un árbol en edición concurrente no constituye una instantánea.
- El filtro busca dentro de la carpeta actual. El portapapeles de archivos pertenece a la ventana. Las rutas de texto sí se comparten con otras aplicaciones.
- Las miniaturas se calculan en segundo plano para PNG, JPEG y WebP estático, con límites de 24 MiB por archivo, 36 megapíxeles y 16 384 píxeles por lado. Se conservan como máximo 128 miniaturas en RAM. El extracto de texto se limita a 12 líneas y 1 024 bytes. El panel evita seguir enlaces y abrir archivos especiales.

## Compilar e instalar

En CachyOS o Arch se necesitan NASM, Make, GCC, pkgconf, GTK 4.12 o posterior y las herramientas de GLib, incluido `glib-compile-resources`. El ejecutable usa bibliotecas compartidas de la distribución. Los iconos, el estilo y la descripción de la ventana se incrustan en el ELF.

```sh
make -j
./build/faro .
make install
```

El destino predeterminado es `~/.local`. La instalación añade el ejecutable, el icono y la entrada de menú. Conserva las asociaciones de archivos del escritorio. `make uninstall` retira esos tres archivos y deja tus favoritos intactos.

## Pruebas

`make test` ejecuta las comprobaciones del ELF, el lanzador y los módulos. Las pruebas usan datos temporales. Para la interfaz hacen falta Xvfb, xauth, xdotool, D-Bus, Python 3, PyGObject, Pillow y desktop-file-utils. Los scripts Python son herramientas de prueba. Faro se ejecuta sin ellos.

| Prueba | Qué observa |
| --- | --- |
| `tests/fs.py` | Efectos en disco, colisiones, árboles, enlaces, archivos dispersos, cancelación y recuperación de la papelera. |
| `tests/preview.py` | Proporciones, orientación EXIF, caché, texto y reciclaje de celdas. |
| `tests/ui.py` | Interacción con el ELF en Xvfb, nombres Unicode, historial, filtro, selección después de cambios externos y contenido de archivos. |
| `tests/open.py` | Entrega a una aplicación asociada de prueba, con ruta exacta y SHA-256 del contenido. |
| `tests/favorites.py` | Persistencia entre procesos, combinación de cambios y rechazo de un archivo incompleto. |

La medición opcional requiere además Tesseract con el idioma español. Las dos variantes usan procesos nuevos, Xvfb con Cairo y archivos vacíos en un directorio temporal. La segunda desactiva GL y Vulkan solo para la prueba. Se miden los primeros iconos visibles y se verifica después el contador de elementos mediante OCR.

```sh
python3 tests/bench.py build/faro
python3 tests/bench.py build/faro --sin-gl
```

## Código

- [main.asm](src/main.asm) registra la aplicación y carga los recursos. [input.inc](src/input.inc), [navigation.inc](src/navigation.inc) y [presentation.inc](src/presentation.inc) gestionan las órdenes, las rutas y el estado visual.
- [model.asm](src/model.asm) enumera, filtra, ordena y observa el directorio. Agrupa eventos de GIO y comprueba nombre, dispositivo e inodo antes de restaurar una selección.
- [views.asm](src/views.asm), [inspector.asm](src/inspector.asm) y [preview.asm](src/preview.asm) enlazan los elementos visibles con las vistas y procesan las miniaturas.
- [actions.asm](src/actions.asm) controla diálogos y trabajos asíncronos. [fs.asm](src/fs.asm) implementa las operaciones mediante la ABI de Linux x86-64 y la papelera de GIO.
- [favorites.asm](src/favorites.asm) y [storage.asm](src/storage.asm) gestionan los marcadores, los volúmenes montados y el espacio.
- [window.ui](assets/window.ui), [faro.css](assets/faro.css) e [icons](assets/icons/) contienen los recursos visuales de GTK.
