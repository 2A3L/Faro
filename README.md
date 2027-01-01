[English](README.en.md) · [中文](README.zh-CN.md) · [हिन्दी](README.hi.md) · **Español** · [العربية](README.ar.md) · [Français](README.fr.md) · [বাংলা](README.bn.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Bahasa Indonesia](README.id.md)

# Faro 1.0.1

Explorador de archivos para Linux x86-64, escrito en ensamblador NASM, con un visor de imágenes en Rust en el mismo ejecutable. Abre una carpeta de 10.000 archivos en unos 70 ms y ocupa unos 20 MiB de memoria. Tiene pestañas, doble panel, galería de imágenes con subcarpetas, visor integrado, búsqueda en subcarpetas y deshacer.

La interfaz, el «cliente ligero», usa SDL3 para la ventana y la entrada, Cairo para el dibujo y Pango para el texto. Funciona en Wayland nativo, mediante memoria compartida, y en X11 con una superficie de CPU. GIO se ocupa de las asociaciones de archivos, los volúmenes y la papelera.

![Faro en cifras: ejecutable de 4,9 MB, abre 10.000 archivos en 73 ms, lee más de 20 formatos de imagen y carga 55 bibliotecas, frente a 84 de PCManFM, 91 de Thunar y 273 de Dolphin](docs/infografias/resumen.gif)

**Contenido:** [Por qué Faro](#por-qué-faro) · [Qué puedes hacer](#qué-puedes-hacer) · [Formatos](#formatos) · [Consumo medido](#consumo-medido) · [Abrir](#abrir) · [Teclado y ratón](#teclado-y-ratón) · [Buscar y personalizar](#buscar-y-personalizar) · [Idiomas](#idiomas) · [Transferencias y deshacer](#transferencias-y-deshacer) · [Protección de los datos](#protección-de-los-datos-y-límites) · [Compilar e instalar](#compilar-e-instalar) · [Pruebas](#pruebas) · [Documentación](#documentación) · [Código](#código)

## Por qué Faro

- **Abre las carpetas rápido y gasta poca memoria.** Con 10.000 archivos mostró el contenido en 73 ms, 4,4 veces antes que PCManFM, el siguiente de los cuatro exploradores medidos, y ocupó 19 MiB, menos de la mitad que PCManFM. Las cifras están [más abajo](#consumo-medido).
- **Hace miniaturas sin derrochar.** Cada miniatura de una foto de 12 megapíxeles cuesta 28 ms de CPU, parecido a Thunar (26 ms) y Dolphin (29 ms); PCManFM gasta 125 ms. Con sus 24 miniaturas a la vista, Faro ocupa 26,5 MiB en un solo proceso; los demás, con 48, de 40 a 119 MiB. Los JPEG se decodifican ya reducidos, sin pasar por la foto entera.
- **Las imágenes se ven dentro del explorador.** Tiene un visor y una [galería](#galería-de-imágenes) que reúne también las fotos de las subcarpetas. Puedes borrar, copiar o renombrar sin salir de ellos. Lee más de 20 formatos de imagen, RAW de cámara incluidos. Mira la [tabla de formatos](#formatos).
- **Aísla a los lectores de los formatos con más riesgo.** PDF, vídeo, SVG, AVIF, HEIC, JPEG XL, PSD y JPEG 2000 se abren con `ffmpeg` o `pdftoppm` dentro de `bubblewrap`, un entorno aislado del resto del sistema. Ahí no tienen red, reciben solo el archivo y trabajan con límites de memoria, CPU y tiempo. El resto lo lee código Rust con topes de tamaño.
- **No pisa tus archivos.** Una copia nunca reemplaza un archivo que ya existe. Deshacer comprueba que el elemento sigue siendo el mismo antes de tocarlo. La papelera pide confirmación. Consulta [Protección de los datos](#protección-de-los-datos-y-límites).
- **Es un solo ejecutable de 4,9 MB** que no necesita GTK, Qt ni las bibliotecas de KDE. Una vez abierto tiene cargadas 55 bibliotecas compartidas, frente a 84 de PCManFM, 91 de Thunar y 273 de Dolphin.
- **No sale de tu equipo.** No contiene código de red, telemetría ni cuentas. El historial de [visitas](#visitas) se guarda en tu carpeta personal y puedes pausarlo o borrarlo.

**Limitaciones.** Solo funciona en Linux x86-64. No expone sus controles a los lectores de pantalla (AT-SPI); para ellos se conserva una [interfaz GTK](#compatibilidad) aparte. No navega por recursos de red (SMB, SFTP) ni dentro de archivos comprimidos. No guarda miniaturas en disco. **Abrir terminal aquí** usa Konsole.

## Qué puedes hacer

- Navegar con pestañas (hasta ocho) y dividir cada una en dos paneles para copiar entre carpetas. Consulta [Trabajar con dos carpetas](#trabajar-con-dos-carpetas).
- Ver las fotos en el [visor](#ver-imágenes), con zoom, giro y pantalla completa, o todas juntas en la [galería](#galería-de-imágenes), con un tope de subcarpetas.
- Filtrar la carpeta o [buscar en subcarpetas](#buscar-y-personalizar) sin distinguir mayúsculas ni tildes, y saltar a un archivo escribiendo su inicial.
- Copiar, mover, renombrar y enviar a la papelera, con progreso, cancelación y [deshacer](#transferencias-y-deshacer). Intercambiar archivos con otras aplicaciones mediante arrastre y portapapeles.
- Consultar dónde pasas el tiempo en [Visitas](#visitas) y [Recientes](#visitas), guardar [accesos directos](#accesos-directos) y favoritos, y montar discos desde **Equipo**.
- Elegir tema claro u oscuro, cuatro colores de acento, tres densidades y cinco tamaños de iconos. Todo se maneja también con el [teclado](#teclado-y-ratón).
- Usar Faro en cualquiera de los diez [idiomas](#idiomas) más hablados del mundo. Arranca en el idioma del sistema y se cambia desde el menú.

## Formatos

| Formato | En el visor de Faro | Miniatura en la carpeta |
| --- | --- | --- |
| JPEG | Rust | Rust, decodificada ya reducida (de 1/2 a 1/8) |
| PNG, WebP | Rust, también WebP animado | GdkPixbuf, WebP solo estático |
| GIF animado, BMP, TIFF, ICO | Rust | FFmpeg aislado |
| QOI, DDS (DXT1, DXT3 y DXT5), HDR, OpenEXR | Rust. HDR y OpenEXR se recortan al rango visible, en sRGB | FFmpeg aislado |
| PNM: PBM, PGM, PPM y PAM | Rust | FFmpeg aislado; los `.pnm`, Rust |
| Targa | Rust | Rust |
| RAW de cámara: DNG, CR2, CR3, NEF, ARW, RAF, ORF, RW2, PEF y 17 extensiones más | La vista previa JPEG que guarda la cámara, leída en Rust. Faro no revela el sensor | La menor vista previa que llena la celda, leída en Rust |
| SVG, SVGZ | librsvg en FFmpeg aislado, a 2048 px, con las fuentes del sistema | Igual, a 256 px |
| AVIF, HEIC, HEIF, JPEG XL, PSD, JPEG 2000 | FFmpeg aislado | FFmpeg aislado |
| PDF | Aplicación del sistema | Primera página, con `pdftoppm` aislado |
| Vídeo: MP4, MOV, M4V, 3GP, MKV, WebM, AVI, OGV, MPEG, MTS, M2TS, FLV y WMV | Aplicación del sistema | Primer fotograma, con FFmpeg aislado |
| Texto | Aplicación del sistema | Extracto de 12 líneas en **Detalles** |

«Aislado» significa dentro de `bubblewrap`, sin red y con límites de recursos. El visor admite archivos de hasta 256 MiB y 100 megapíxeles. Las miniaturas, hasta 24 MiB y 36 megapíxeles; de los RAW solo se leen los primeros 32 MiB. Fuera de esos límites, sin aislamiento disponible o sin el lector instalado, se muestra el icono del tipo de archivo. El visor no edita imágenes.

## Consumo medido

![Abrir una carpeta de 10.000 archivos: Faro tarda 73 ms, PCManFM 322 ms, Dolphin 420 ms y Thunar 510 ms](docs/infografias/apertura.gif)

Faro 1.0, PCManFM 1.4.0, Thunar 4.20.10 y Dolphin 26.08.3 se midieron en el mismo equipo el 31 de diciembre de 2026, en un servidor X virtual (Xvfb), con perfiles nuevos y una ventana de 1170 × 744. Las cifras son medianas de seis rondas para abrir carpetas y de cinco para las miniaturas. Cada explorador corre en su propio grupo de procesos, y se cuenta todo lo que arranca para él, como los `kioworker` de Dolphin o `tumblerd` de Thunar. El método completo y el rango de cada ronda están en [docs/comparativa.md](docs/comparativa.md).

**Abrir una carpeta.** Se mide el tiempo hasta ver los dos primeros nombres y el total de archivos, y la CPU gastada hasta ese momento. La memoria es la PSS de todos sus procesos: la memoria propia más la parte que le toca de la compartida con otros programas.

| Archivos | Medida | Faro | PCManFM | Thunar | Dolphin |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Visible | 54 ms | 139 ms | 206 ms | 392 ms |
| 100 | CPU al abrir | 43 ms | 158 ms | 239 ms | 238 ms |
| 100 | Memoria | 16,0 MiB | 38,5 MiB | 70,5 MiB | 88,6 MiB |
| 10.000 | Visible | 73 ms | 322 ms | 510 ms | 420 ms |
| 10.000 | CPU al abrir | 66 ms | 372 ms | 652 ms | 597 ms |
| 10.000 | Memoria | 19,0 MiB | 46,5 MiB | 102,2 MiB | 98,5 MiB |

En reposo, Faro gastó 1 ms de CPU cada 1,5 s; los demás, casi siempre 0.

![Miniaturas de 48 fotos: Faro gasta 28 ms de CPU por miniatura, con 24 a la vista, 26,5 MiB y un proceso; Thunar 26 ms con 74,3 MiB; Dolphin 29 ms con 118,7 MiB; PCManFM 125 ms con 39,8 MiB](docs/infografias/miniaturas.gif)

**Miniaturas de 48 fotos JPEG de 12 megapíxeles**, sin caché previa. Cada explorador muestra las que caben con su tamaño de icono de fábrica, así que se compara la CPU por miniatura. La memoria no es a igual número: Faro tenía 24 a la vista y los demás 48.

| Medida | Faro | PCManFM | Thunar | Dolphin |
| --- | ---: | ---: | ---: | ---: |
| Miniaturas a la vista | 24 | 48 | 48 | 48 |
| CPU total | 0,68 s | 5,99 s | 1,23 s | 1,40 s |
| CPU por miniatura | 28 ms | 125 ms | 26 ms | 29 ms |
| Memoria de todos sus procesos | 26,5 MiB | 39,8 MiB | 74,3 MiB | 118,7 MiB |
| Procesos | 1 | 7 | 12 | 8 |

Dolphin y Thunar guardan las miniaturas en disco: al volver a la carpeta con el mismo perfil gastaron 0,35 y 0,37 s de CPU. PCManFM volvió a gastar 6 s. Faro no escribe miniaturas en disco: las conserva en memoria, con un tope de 8 MiB, mientras sigue abierto, y al volver gastó 0,71 s. Las cifras dependen del equipo, de la carga y de las bibliotecas instaladas.

## Abrir

Busca **Faro** en el menú de aplicaciones. Abre una carpeta con doble clic o selecciona un elemento y pulsa **Intro**. Las imágenes se abren en el [visor de Faro](#ver-imágenes). Los demás archivos se entregan a la aplicación asociada a su tipo en el escritorio. El botón derecho sobre un elemento abre sus acciones. En la galería, en los resultados de una búsqueda en subcarpetas y sobre un enlace simbólico, **Abrir ubicación** va a la carpeta que contiene el archivo, o a la de su destino si es un enlace, y lo deja seleccionado. **Abrir con Code** envía los archivos y carpetas seleccionados a `code`. Para una sola carpeta, **Abrir terminal aquí** inicia Konsole en ella. Al pulsar el botón derecho sobre el fondo, ambas opciones usan la carpeta actual del panel. Ahí también puedes mostrar archivos ocultos y actualizar la vista.

También puedes iniciar Faro desde una terminal. Sin argumentos abre tu carpeta personal. Si recibe un archivo, muestra la carpeta que lo contiene.

```sh
faro
faro ~/Descargas
```

### Ver imágenes

Selecciona una imagen y pulsa **Espacio** para verla en una tarjeta sobre la carpeta. **Intro** o doble clic la abren en el visor, que ocupa la ventana de Faro. Las flechas, Re Pág y Av Pág recorren las imágenes en el orden y con el filtro de la carpeta. Inicio y Fin van a la primera y a la última. **Esc** vuelve a la carpeta con la imagen vista seleccionada. En la tarjeta, **Espacio** también la cierra. Abrir y cerrar la tarjeta sin recorrer conserva la selección que tenías. Para marcar un archivo sin abrir la tarjeta usa **Ctrl + Espacio**.

En el visor la rueda amplía hacia el puntero y al arrastrar se desplaza la imagen ampliada. **0** ajusta la imagen a la ventana, **1** la muestra a tamaño real y **+** y **−** cambian el zoom. **R** gira a la derecha y **Mayús + R** a la izquierda. El giro solo afecta a la pantalla. **F** o **F11** alternan la pantalla completa y **Esc** la quita antes de cerrar. Las zonas transparentes se ven sobre un damero.

Las acciones de archivo se aplican a la imagen visible, también si tenías varias seleccionadas. **Supr** pide confirmación y pasa a la siguiente. Si cambias el nombre, el visor sigue mostrando la misma foto. **Ctrl + C**, **Ctrl + X**, **F2** y **Ctrl + Z** funcionan igual que en la carpeta. El botón derecho abre el menú del archivo. **Abrir con otra aplicación** la entrega a la aplicación predeterminada del escritorio.

El visor abre los formatos de la [tabla](#formatos). Dos hilos leen en segundo plano y preparan también la imagen anterior y la siguiente a la escala de la ventana. Solo la imagen actual conserva su resolución completa. Las ya vistas se guardan ajustadas a la ventana, con un tope de 128 MiB, y la memoria se libera al cerrar el visor. Las lecturas simultáneas comparten un presupuesto de 1 GiB. El límite es de 256 MiB por archivo, 100 megapíxeles y 32 767 píxeles por lado. Las animaciones admiten hasta 192 MiB y 4 096 fotogramas. El visor no sigue enlaces simbólicos. **Intro** sobre una imagen enlazada usa la aplicación del sistema.

### Galería de imágenes

Para ver juntas las imágenes de una carpeta y de sus subcarpetas, pulsa el botón derecho sobre la carpeta y elige **Ver imágenes**. Faro entra en ella y muestra solo las imágenes que puede abrir el visor, en iconos y con su ruta relativa. Las carpetas, los demás archivos y los enlaces simbólicos quedan fuera. Para la carpeta actual usa el botón **Imágenes**, el tercero de los botones de vista de arriba a la derecha, junto a **Iconos** y **Lista**, o bien **Ctrl + 3**, **Ctrl + G** o **Ver imágenes** en el menú del fondo. **Ctrl + G** también sirve para salir. **Iconos** y **Lista** (**Ctrl + 1** y **Ctrl + 2**) salen de la galería. El pie indica cuántas imágenes hay.

Cada galería empieza con **Todas** las subcarpetas. El control **Subcarpetas** de la barra fija cuántos niveles se recorren: **Ninguna** muestra solo la carpeta, **1 nivel** añade sus subcarpetas directas, y así sucesivamente. Usa **−** y **+** o **Alt + −** y **Alt + +**. Desde **Todas**, **−** pasa al nivel inmediatamente superior a la imagen más profunda. Cuando el tope ya no deja fuera ninguna carpeta, el control vuelve a **Todas**. Un tope menor también reduce la lectura. Si falta sitio, el control muestra solo la cifra, y en la barra más estrecha prescinde del rótulo y de la **×**.

Con el orden por **Nombre**, la galería va carpeta a carpeta: primero las imágenes de la carpeta y después las de cada subcarpeta, en orden alfabético. Cada imagen de una subcarpeta muestra su carpeta en una línea y el nombre del archivo debajo. Si no caben, la carpeta conserva su parte final y el nombre su principio y su extensión. **Espacio**, **Intro** y el visor recorren las imágenes de la galería en su orden, y las acciones de archivo funcionan igual que en una carpeta. **Ctrl + F** filtra por la ruta que se ve. **Ctrl + rueda** agranda las miniaturas. **Esc** quita primero el aviso o la selección y después sale de la galería. **Ctrl + G** y la **×** del control también salen. Al salir se recupera la vista anterior, en iconos o en lista, que también heredan las pestañas abiertas desde la galería. Cada pestaña tiene su galería, y cambiar de carpeta la termina. La página **Imágenes** de la guía (**F1**) resume los atajos del visor y de la galería.

Para crear carpetas o archivos, sal antes de la galería: dentro de ella solo se verían si fueran imágenes. **Pegar** sí funciona. La galería se actualiza cuando una imagen se crea, se mueve, se borra o termina de escribirse. Rige el mismo límite que la búsqueda en subcarpetas: no sigue enlaces, y cada lectura admite hasta 100.000 entradas y 8.192 subcarpetas.

### Visitas

Pulsa **Ctrl + J** o elige **Visitas** en la barra lateral. Con las flechas izquierda y derecha o **Tab** alternas entre cuatro vistas.

- **Últimos 7 días** agrupa las visitas de las últimas 168 horas por carpeta.
- **Por carpeta** cuenta todas las visitas guardadas, sin límite de antigüedad.
- **Historial** muestra cada entrada con su ruta y su hora local, de la más reciente a la más antigua.
- **Lugares → Papelera** abre dentro de Faro la carpeta local `$XDG_DATA_HOME/Trash/files` (normalmente `~/.local/share/Trash/files`). No reúne las papeleras de otros discos ni restaura automáticamente a la ubicación original.
- **Recientes** también se abre desde **Lugares → Recientes**, debajo de **Accesos directos**. Muestra cada carpeta una vez, en orden de última visita. Comparte el límite, la pausa y el borrado con Visitas.

Haz clic en una fila o selecciónala con las flechas y pulsa **Intro** para ir a esa carpeta. También puedes usar la rueda, la barra de desplazamiento, Inicio, Fin, Re Pág y Av Pág. **F5** vuelve a leer el historial. **Esc** cierra el cuadro.

Faro cuenta una visita al terminar de abrir una carpeta, incluida la de inicio. Volver atrás o adelante y abrir otra carpeta en una pestaña nueva cuenta. Recargar la vista, cambiar de pestaña, duplicar el panel, filtrar, ordenar y recibir cambios del disco conservan el recuento. Las rutas distintas se contabilizan por separado. El registro se limita a navegaciones de Faro y empieza cuando se usa esta versión.

El botón **Límite** o **Ctrl + L** dentro de Visitas permite escribir una cifra de 1 a 1.000.000. El valor inicial es **50.000 registros**. Al llegar al límite, cada visita nueva desplaza la más antigua. Si reducirlo elimina registros, se pide confirmación. Aumentarlo después no recupera los descartados. En historiales muy grandes la consulta y el recorte pueden tardar.

**Pausar** o **P** detiene el registro y conserva las entradas anteriores. **Reanudar** lo activa de nuevo. **Borrar historial** o **Supr** pide confirmación y conserva los ajustes. Las ventanas comparten la configuración. La base SQLite local contiene rutas y fechas, sin cifrado propio, en `$XDG_STATE_HOME/faro/visits.sqlite3` o `~/.local/state/faro/visits.sqlite3`. Cerrar o desinstalar Faro conserva estos datos.

### Seleccionar al escribir

En la vista de archivos pulsa una inicial para seleccionar la siguiente coincidencia, sin filtrar la lista. Por ejemplo, si ya seleccionaste **Álbum**, pulsa **A** para pasar a **Archivo**. Repite la letra para recorrer las coincidencias de forma circular. Escribe varias letras con menos de un segundo entre ellas para buscar un prefijo. La comparación ignora mayúsculas y tildes. Sin coincidencias, la selección se conserva. Pulsa **Intro** para abrir. En los campos de texto puedes seguir escribiendo normalmente.

### Accesos directos

En **Lugares → Accesos directos** se reúnen los enlaces creados en Faro. Selecciona una carpeta o varios elementos, pulsa el botón derecho y elige **Agregar a accesos directos**. Para abrir una carpeta en otra pestaña también puedes usar el clic central.

Los enlaces se guardan en `$XDG_DATA_HOME/faro/Accesos directos`, normalmente `~/.local/share/faro/Accesos directos`. No hace falta copiar los archivos. Si dos nombres coinciden, Faro añade un número al nuevo enlace. **F2** cambia el nombre del acceso y **Supr** permite enviarlo a la papelera. El original se conserva. Si mueves el original, quita el acceso antiguo y vuelve a agregarlo en su ubicación nueva. **Abrir ubicación** sobre un acceso muestra el original en su carpeta. La estrella de Favoritos sigue fijando carpetas individuales en el panel lateral.

### Discos

En **Equipo**, los volúmenes disponibles sin montar aparecen con el estado **No montado**. Pulsa uno para montarlo y abrirlo. Si el sistema rechaza la operación, Faro muestra el error.

### Selección con el ratón

Arrastra desde el fondo o desde el espacio libre entre elementos para dibujar un rectángulo. En lista también puedes empezar a la derecha de los nombres. Mantén **Ctrl** para sumar a la selección o empezar sobre un icono. Acerca el puntero al borde superior o inferior para desplazar la vista. **Esc** recupera la selección anterior. Si quieres copiar arrastrando, empieza sobre el icono o el nombre del archivo.

### Trabajar con dos carpetas

Usa **Nueva pestaña** junto a **Nuevo** para duplicar la ubicación activa. En ventanas pequeñas el botón se abrevia a **Pestaña** o al icono de pestaña con un signo más.

1. Abre la carpeta de origen y pulsa **F3** para dividir la pestaña. En el segundo panel usa **Ctrl + L** para ir al destino.
2. Con **F6** regresa al origen. Selecciona los archivos y arrástralos al otro panel. También puedes usar **Ctrl + C**, **F6** y **Ctrl + V**.
3. Si un nombre está ocupado, elige **Cancelar**, **Omitir** o **Conservar ambos**. La tercera opción crea un nombre libre como `foto (copia 2).jpg`. El archivo que ya estaba en el destino se conserva.
4. **Ctrl + Z** deshace el último elemento completado. **F3** cierra la división y deja visible el panel con foco.

La línea de color identifica el panel activo. Cada pestaña conserva sus carpetas, filtros, selecciones, modo de vista, historial y desplazamiento. Puedes abrir hasta ocho pestañas, cada una con uno o dos paneles. El clic central sobre una carpeta la abre en otra pestaña. Sobre una pestaña, la cierra.

### Teclado y ratón

| Acción | Atajo |
| --- | --- |
| Duplicar la ubicación en una pestaña nueva | Ctrl + T |
| Cambiar de pestaña | Ctrl + Tab o Ctrl + Mayús + Tab |
| Cerrar pestaña, o la ventana si es la última | Ctrl + W |
| Dividir o unir la vista | F3 |
| Activar el otro panel | F6 o clic sobre el panel |
| Editar la ruta, incluidas rutas relativas y `~/` | Ctrl + L |
| Recorrer los controles visibles en ambos sentidos | Tab o Mayús + Tab |
| Mover la selección por la carpeta | Flechas, Inicio, Fin, Re Pág y Av Pág |
| Pasar del filtro a sus resultados | Tab o ↓ |
| Ver recuentos, historial y configuración de visitas | Ctrl + J |
| Saltar a la siguiente coincidencia | Inicial o prefijo |
| Filtrar por nombre en la carpeta actual | Ctrl + F |
| Buscar también en subcarpetas | Ctrl + Mayús + F |
| Abrir el único resultado del filtro | Intro |
| Atrás, adelante y subir un nivel | Alt + ←, Alt + →, Alt + ↑ |
| Ir a Inicio | Alt + Inicio |
| Iconos, lista con tamaño y fecha, o solo imágenes | Ctrl + 1, Ctrl + 2, Ctrl + 3 |
| Mostrar u ocultar archivos ocultos | Ctrl + H |
| Guardar o quitar la carpeta actual de Favoritos | Ctrl + D |
| Ver detalles y previsualización | F4 |
| Actualizar la carpeta | F5 |
| Mostrar u ocultar Lugares | F9 |
| Crear una carpeta o un archivo vacío | Ctrl + Mayús + N, Ctrl + N |
| Cambiar el nombre del elemento seleccionado | F2 |
| Seleccionar todo o quitar la selección | Ctrl + A, Ctrl + Mayús + A |
| Copiar, cortar y pegar entre ventanas y aplicaciones | Ctrl + C, Ctrl + X, Ctrl + V |
| Deshacer la última operación de archivo | Ctrl + Z |
| Abrir Apariencia | Ctrl + coma |
| Ampliar, reducir o restablecer los iconos | Ctrl + rueda, Ctrl + más, Ctrl + menos o Ctrl + 0 |
| Copiar rutas como texto al portapapeles del escritorio | Ctrl + Mayús + C |
| Pedir confirmación para mover a la papelera | Supr |
| Vista previa de una imagen o abrirla en el visor | Espacio, Intro |
| Abrir o cerrar la galería de imágenes de la carpeta | Ctrl + G |
| Cambiar los niveles de subcarpetas de la galería | Alt + −, Alt + + |
| Marcar o desmarcar el elemento con el foco | Ctrl + Espacio |
| Salir de la edición o filtro, cancelar la transferencia, quitar la selección o salir de la galería | Esc |
| Ver atajos de teclado | F1 |
| Cerrar la ventana completa | Ctrl + Q |

La rueda desplaza la zona bajo el puntero, incluidos Lugares y Detalles. En una ventana pequeña, F9 y F4 dan espacio al panel solicitado. Los botones muestran sus atajos al detener el puntero sobre ellos. El menú **Nombre** permite ordenar por nombre, fecha o tamaño. Las carpetas aparecen primero. Ctrl y Mayús permiten seleccionar varios elementos. La estrella guarda el favorito en `$XDG_CONFIG_HOME/faro/favorites.v1`, normalmente `~/.config/faro/favorites.v1`. La × de un favorito solo quita su acceso directo.

## Buscar y personalizar

**Ctrl + F** filtra la carpeta visible. **Ctrl + Mayús + F** recorre subcarpetas en segundo plano. Ambos ignoran mayúsculas y tildes. Por ejemplo, `fotografia` encuentra `Fotografía`. Una consulta con `/` busca en la ruta relativa. Los resultados muestran esa ruta para distinguir nombres repetidos. Pulsa **Tab** o **↓** para pasar a los archivos y **Esc** para salir de la búsqueda.

La búsqueda recursiva evita seguir enlaces y limita cada recorrido a 100.000 entradas, 8.192 subcarpetas, 32 niveles y unos 48 MiB estimados de índice. Si la lectura queda incompleta se muestra un aviso. El coste depende del tamaño de cada árbol abierto. **F5** actualiza los resultados.

En **Más opciones → Apariencia** elige tema claro u oscuro, acento menta, azul, lila o coral, tres densidades y cinco tamaños de iconos. Usa las flechas para probarlos, **Intro** para guardar y **Esc** para cancelar. Las preferencias se guardan en `$XDG_CONFIG_HOME/faro/appearance.v1`, normalmente `~/.config/faro/appearance.v1`. Los ajustes rápidos de zoom se guardan al instante.

## Idiomas

Faro habla inglés, chino simplificado, hindi, español, árabe, francés, bengalí, portugués de Brasil, ruso e indonesio, los diez idiomas más hablados según Ethnologue (2025). El primer arranque usa el idioma del sistema: `LC_ALL`, `LC_MESSAGES` o `LANG`, y la lista de preferencias de `LANGUAGE`. Con el locale `C` o `POSIX` queda en español, el idioma original. Si el sistema pide un idioma que Faro no tiene, usa el inglés.

Para cambiarlo, abre **Más opciones → Idioma**. Cada idioma aparece con su propio nombre. El cambio se aplica al instante y se guarda en `~/.config/faro/language.v1`. Ese archivo manda sobre el entorno en los siguientes arranques; si lo borras, Faro vuelve a seguir al sistema.

- Las traducciones están en [i18n/](i18n/), en formato PO. `make pot` extrae del ejecutable los 517 textos de la interfaz a `i18n/faro.pot`. Al compilar, [catalogo.py](tools/i18n/catalogo.py) convierte los `.po` en tablas dentro del propio ejecutable: no hay archivos que instalar ni gettext en tiempo de ejecución. Si falta una traducción, se muestra el texto en español.
- Las fechas, los tamaños y los mensajes de error del sistema siguen el locale del sistema, no el idioma elegido en Faro.
- El árabe se lee de derecha a izquierda dentro de cada línea, pero la disposición de la ventana no se refleja en espejo.
- La interfaz GTK anterior y los nombres de los accesos directos guardados en disco siguen en español.

## Transferencias y deshacer

- El arrastre ofrece copia, tanto entre paneles como con otras aplicaciones. Suelta sobre el fondo del panel o directamente en una carpeta. Para mover usa **Ctrl + X** y **Ctrl + V**. El receptor externo decide qué opciones presenta.
- El portapapeles intercambia rutas locales mediante `text/uri-list`, el formato de GNOME y el marcador de corte de KDE. Si el gestor de portapapeles pierde ese marcador, se recibe una copia. El texto plano nunca se interpreta como una lista de archivos. **Ctrl + Mayús + C** copia las rutas como texto.
- En trabajos largos, Faro muestra el avance y permite cancelar. Cuando conoce el total de bytes calcula el porcentaje, la velocidad y el tiempo restante. En árboles sin tamaño total conocido indica los elementos y los bytes procesados.
- Cada ventana recuerda hasta **24 elementos** completados. En un lote se deshacen uno a uno en orden inverso. Deshacer una copia o creación envía el resultado a la papelera. Deshacer un movimiento o renombrado intenta recuperar el nombre original sin reemplazar nada. Si está ocupado, despeja la ubicación y vuelve a pulsar **Ctrl + Z**.
- Faro verifica identidad y metadatos antes de actuar. Si el elemento cambió o no hay datos suficientes, no lo retira. En árboles de más de 32.768 nodos o 128 niveles se desactiva esa reversión. El historial conserva descriptores que pueden mantener ocupada una unidad hasta cerrar la ventana. **Ctrl + Z** se ignora mientras escribes en un campo y **Ctrl + Mayús + Z** no ejecuta otro deshacer.
- Para recuperar desde la papelera local XDG, Faro comprueba el objeto retenido y la información de restauración. En papeleras de otros volúmenes y en casos ambiguos, usa la papelera del escritorio.

## Protección de los datos y límites

- La copia se prepara en el destino y se publica con `renameat2(RENAME_NOREPLACE)`. Si el nombre ya existe, se conserva el archivo existente. La copia de árboles respeta los enlaces simbólicos, incluidos los rotos. El límite es de 128 niveles de directorios.
- Los movimientos y renombrados se limitan al mismo sistema de archivos. Entre volúmenes puedes copiar y verificar el resultado antes de decidir qué hacer con el original.
- Un lote se detiene en el primer error y conserva las operaciones que ya terminaron. Esc solicita la cancelación. No interrumpe una publicación ya completada.
- La papelera requiere confirmación y deja **Cancelar** como respuesta predeterminada. Si no hay papelera disponible, Faro conserva el original e indica el error.
- La copia conserva datos y permisos básicos de archivos ordinarios. No replica ACL, atributos extendidos ni relaciones de enlaces duros. Un árbol en edición concurrente no constituye una instantánea.
- Las miniaturas se calculan en segundo plano, con límites de 24 MiB por archivo, 36 megapíxeles y 16 384 píxeles por lado. De un RAW solo se leen los primeros 32 MiB. La caché de miniaturas y extractos tiene un presupuesto de 8 MiB. En cuadrículas muy grandes se ajusta la resolución de las miniaturas. La memoria de decodificación transitoria se contabiliza aparte. El extracto de texto se limita a 12 líneas y 1 024 bytes. El panel evita seguir enlaces y abrir archivos especiales.
- Al abrir o modificar una entrada, Faro contrasta su identidad en disco con la selección visible. Al crear, mover, copiar o renombrar también comprueba la carpeta de destino. Si una carpeta se reemplaza durante un diálogo, la operación se cancela. Una copia o corte fallidos descartan el portapapeles interno anterior.

### Miniaturas y vista previa

Los JPEG se decodifican en Rust ya reducidos. De los RAW de cámara se usa la vista previa incrustada menor que aún llena la celda, orientada como la foto. Targa y PNM también los lee la biblioteca Rust del visor, sin procesos auxiliares. PNG y WebP estático pasan por GdkPixbuf. Los demás formatos de la [tabla](#formatos) usan `ffmpeg` o `pdftoppm` de Poppler dentro de `bubblewrap`, solo cuando hacen falta. Los lectores reciben un descriptor de archivo, trabajan sin red y tienen límites de recursos. Si el sistema impide el aislamiento o falta un lector, se conserva el icono. Se omiten vídeos de más de 64 GiB y PDF de más de 64 MiB.

## Compilar e instalar

En CachyOS y Arch se necesitan NASM, Make, GCC para el enlace, Rust ≥ 1.85 con Cargo, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, libX11, Cairo, Pango, GLib/GIO ≥ 2.72, SQLite ≥ 3.38 y GdkPixbuf. El comando `rsvg-convert` de librsvg convierte los iconos en PNG al compilar. El ejecutable lleva los recursos incorporados. La primera compilación descarga las bibliotecas de Rust fijadas en `visor/Cargo.lock`. Python solo participa en las pruebas. Para soltar en subcarpetas y operar sobre descendientes de una búsqueda se usa `openat2`. Si el núcleo no permite la resolución restringida, la operación se rechaza.

```sh
make -j
./build/faro .
make install
```

Para las miniaturas y el visor de los formatos aislados hacen falta `bubblewrap` y `ffmpeg` con librsvg; para los PDF, `pdftoppm` de Poppler. Sin ellos, esos archivos se muestran con su icono y el visor avisa de que no puede abrirlos.

La instalación por usuario reemplaza el ejecutable de `~/.local/bin/faro` y actualiza la entrada de menú y su icono. No modifica la aplicación predeterminada ni el archivo de favoritos. Si había ventanas abiertas, inicia otra para usar el ejecutable nuevo. `make uninstall` retira los tres archivos instalados y conserva los favoritos.

### Compatibilidad

El cliente ligero dibuja sus propios controles. Permite usar teclado, texto UTF-8, selección por arrastre y portapapeles de texto. No proporciona el árbol de accesibilidad AT-SPI de los widgets GTK. Para usuarios de lectores de pantalla y para comparar ambas versiones se conserva la interfaz anterior como opción separada. Comparte los favoritos y el motor de operaciones. El objetivo normal de compilación e instalación solo necesita las bibliotecas del cliente ligero.

```sh
make gtk
./build/faro-gtk .
```

La variante anterior requiere GTK 4.12 o superior y `glib-compile-resources`. En algunos directorios grandes su cuadrícula puede iniciarse a mitad del listado. La tecla Inicio la devuelve al principio. En el cliente ligero se comprueba la primera fila antes de enviar esa tecla.

## Pruebas

`make test` valida el ELF, su enlace sin GTK ni Qt, el lanzador y las pruebas del cliente ligero. Requiere Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`) y las dependencias de compilación. Las operaciones usan perfiles y archivos temporales. `make test-gtk` prueba la interfaz anterior con sus dependencias adicionales, incluido PyGObject.

| Prueba | Qué observa |
| --- | --- |
| `tests/fs.py` | Colisiones, árboles, enlaces, archivos dispersos, cancelación y recuperación de la papelera. |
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
| `tests/volumes.py` | Montaje desde **Equipo** sin modificar dispositivos del equipo. |
| `tests/gallery.py` | Menú de carpeta, filtro de imágenes, tope de niveles, visor y papelera en subcarpetas, Esc, Ctrl+G, fin al navegar y **Abrir ubicación** desde la galería, la búsqueda y un enlace. |
| `tests/viewer.py` y `make test-visor` | Orientación EXIF, zoom hacia el puntero, recorrido, GIF animado, formatos aislados, enlaces, papelera, renombrado, pantalla completa y vista previa. |
| `tests/open.py` | Asociación de prueba en una sesión privada, rutas exactas y contenido por SHA-256, incluidos espacios y porcentajes literales. |

### Medir el consumo y la respuesta

[Faro 1.0 frente a PCManFM, Thunar y Dolphin](docs/comparativa.md) · [Comparación de Faro 0.2.1 y 0.2.2 con Dolphin](docs/dolphin.md) · [Mediciones de Faro 0.2.1 y de la migración](docs/rendimiento.md).

Se necesita Tesseract con español. `make bench` mide el cliente ligero. Para comparar con GTK y con su variante sin GL/Vulkan, ejecuta ambas compilaciones y alterna el orden de las seis rondas.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

Para comparar con otros exploradores, `tests/bench_dolphin.py` mide la apertura de carpetas y `tests/bench_imagenes.py` las miniaturas de 48 fotos, frente a Dolphin o a los exploradores que indiques con `--app Nombre=ruta`. `make infografias` regenera los GIF de `docs/infografias` a partir de las cifras de `tools/infografias/datos.json`; necesita `rsvg-convert` y `ffmpeg`.

Cada proceso usa un perfil nuevo en Xvfb, la misma ventana de 1170 × 744 y carpetas temporales con 100 y 10.000 archivos. El cronómetro distingue el primer nombre visible del momento en que se ven los dos primeros nombres ordenados y el total exacto. La calibración por OCR ocurre fuera del intervalo. La memoria RSS y la proporcional PSS proceden de `/proc/PID/smaps_rollup` del proceso de la ventana. Frente a otros exploradores también se suman los procesos que cada uno arranca, y los servicios que el escritorio ya tendría en marcha se arrancan antes del cronómetro ([método](docs/comparativa.md)). La prueba deja las cachés del sistema intactas. Los resultados dependen de las bibliotecas compartidas, el tamaño de la ventana y la carga del equipo. El escritorio Wayland y el almacenamiento en frío se evalúan por separado.

## Documentación

- [Faro 1.0 frente a PCManFM, Thunar y Dolphin](docs/comparativa.md): versiones, método, cifras con su rango, límites de la comparación y cómo repetirla.
- [Faro y Dolphin en el mismo equipo](docs/dolphin.md): la comparación de Faro 0.2.1 y 0.2.2 con Dolphin y el arnés de medida.
- [Rendimiento de Faro](docs/rendimiento.md): Faro 0.2.1 frente a su variante GTK y a la migración al cliente ligero.
- [Cambios](CHANGELOG.md): qué trae cada versión.
- [Infografías](docs/infografias/): los GIF de este documento. `make infografias` los regenera con [tools/infografias](tools/infografias/) a partir de `datos.json`.
- [Integración con KDE](integration/README.md): el puente `org.freedesktop.FileManager1` y el selector de archivos del portal, ambos opcionales.
- Dentro de Faro, **F1** abre la guía de atajos, con una página para el visor y la galería.

## Código

- [visits.asm](src/light/visits.asm) almacena los eventos y genera los recuentos de [Visitas](src/light/activity.inc).
- [typeahead.inc](src/light/typeahead.inc) salta a la siguiente coincidencia sobre los nombres ya normalizados.
- [shortcuts.asm](src/light/shortcuts.asm) crea los enlaces sin reemplazar archivos existentes.
- [marquee.inc](src/light/marquee.inc) calcula y pinta la selección rectangular, con desplazamiento al llegar a los bordes y cancelación con **Esc**.
- [workspaces.inc](src/light/workspaces.inc) coordina las pestañas y los paneles con el modelo y la vista de cada ubicación.
- [search.inc](src/light/search.inc) enumera subcarpetas y comprueba la identidad de cada padre.
- [drop.inc](src/light/drop.inc), [drag_wl.asm](src/light/drag_wl.asm), [drag_x.asm](src/light/drag_x.asm) y [clipboard.asm](src/light/clipboard.asm) intercambian archivos con el escritorio.
- [undo.asm](src/light/undo.asm) gestiona el historial y [transfer.asm](src/light/transfer.asm) presenta el progreso y los conflictos.
- [appearance.asm](src/light/appearance.asm) conserva los ajustes de apariencia.
- [i18n.asm](src/light/i18n.asm) elige el idioma y traduce cada texto de la interfaz con las tablas que genera [tools/i18n](tools/i18n/) a partir de [i18n/](i18n/).
- [main.asm](src/light/main.asm), [wayland.asm](src/light/wayland.asm) y [window.inc](src/light/window.inc) gestionan la ventana, el intercambio de búferes y la entrega de eventos.
- [gallery.inc](src/light/gallery.inc) presenta la galería de imágenes con su tope de subcarpetas.
- [viewer.inc](src/light/viewer.inc) integra el visor en la ventana. [visor/](visor/src/) lee, escala y pinta las imágenes en Rust, y decodifica las miniaturas de JPEG, RAW, Targa y PNM.
- [paint.asm](src/light/paint.asm), [chrome.inc](src/light/chrome.inc), [pointer.inc](src/light/pointer.inc) y [views.asm](src/light/views.asm) dibujan el explorador y gestionan el foco.
- [model.asm](src/light/model.asm) enumera y vigila el directorio, procesa los filtros Unicode y conserva la selección por identidad.
- [nav_light.inc](src/light/nav_light.inc), [commands.inc](src/light/commands.inc), [editor.asm](src/light/editor.asm) y [menu.asm](src/light/menu.asm) implementan navegación, acciones, edición y menús.
- [inspector.asm](src/light/inspector.asm) y [preview.asm](src/light/preview.asm) muestran los detalles, el texto y las miniaturas.
- [actions.asm](src/light/actions.asm) prepara las operaciones que ejecuta el [motor común](src/fs.asm).
- [sidebar.asm](src/light/sidebar.asm) y [favorites.asm](src/light/favorites.asm) gestionan los accesos, los discos y el espacio disponible.
- [assets/icons](assets/icons) y [assets/ui](assets/ui) contienen los iconos originales. La interfaz GTK anterior conserva su [descripción](assets/window.ui) y [estilo](assets/faro.css).
