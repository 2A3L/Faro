[English](docs/readme/README.en.md) · [中文](docs/readme/README.zh-CN.md) · [हिन्दी](docs/readme/README.hi.md) · **Español** · [العربية](docs/readme/README.ar.md) · [Français](docs/readme/README.fr.md) · [বাংলা](docs/readme/README.bn.md) · [Português](docs/readme/README.pt-BR.md) · [Русский](docs/readme/README.ru.md) · [Bahasa Indonesia](docs/readme/README.id.md)

# Faro 1.1.1

Explorador de archivos para Linux x86-64, escrito en ensamblador NASM, con gestión de discos en C y un visor de imágenes en Rust en el mismo ejecutable. Abre una carpeta de 10.000 archivos en unos 60 ms y ocupa unos 20 MiB de memoria. Tiene pestañas, doble panel, galería de imágenes con subcarpetas, visor integrado, búsqueda en subcarpetas y deshacer.

La interfaz, el «cliente ligero», usa SDL3 para la ventana y la entrada, Cairo para el dibujo y Pango para el texto. Funciona en Wayland nativo, mediante memoria compartida, y en X11 con una superficie de CPU. GIO se ocupa de las asociaciones de archivos, los volúmenes y la papelera.

![Faro en cifras: ejecutable de 4,3 MB, abre 10.000 archivos en 59 ms, lee más de 20 formatos de imagen y carga 55 bibliotecas, frente a 64 de rustyfiles, 84 de PCManFM, 91 de Thunar y 273 de Dolphin](docs/infografias/resumen.gif)

**Contenido:** [Por qué Faro](#por-qué-faro) · [Qué puedes hacer](#qué-puedes-hacer) · [Formatos](#formatos) · [Consumo medido](#consumo-medido) · [Compilar e instalar](#compilar-e-instalar) · [Versionado](#versionado) · [Documentación](#documentación)

## Por qué Faro

- **Abre las carpetas rápido y gasta poca memoria.** Con 10.000 archivos mostró el contenido en 59 ms, 4,9 veces antes que PCManFM, el siguiente de los cinco exploradores medidos, y ocupó 21 MiB, menos de la mitad que PCManFM. Las cifras están [más abajo](#consumo-medido).
- **Hace miniaturas con poca memoria.** Cada miniatura de una foto de 12 megapíxeles cuesta 27 ms de CPU, algo más que en Thunar (23 ms) y Dolphin (25 ms); PCManFM gasta 125 ms y rustyfiles, sin GPU, 89 ms. Con sus 24 miniaturas a la vista, Faro ocupa 29 MiB en un solo proceso; los demás, con 16 o 48, de 43 a 184 MiB. Los JPEG se decodifican ya reducidos, sin pasar por la foto entera.
- **Las imágenes se ven dentro del explorador.** Tiene un visor y una [galería](docs/guia/guia.md#galería-de-imágenes) que reúne también las fotos de las subcarpetas. Puedes borrar, copiar o renombrar sin salir de ellos. Lee más de 20 formatos de imagen, RAW de cámara incluidos. Mira la [tabla de formatos](#formatos).
- **Aísla a los lectores de los formatos con más riesgo.** PDF, vídeo, SVG, AVIF, HEIC, JPEG XL, PSD y JPEG 2000 se abren con `ffmpeg` o `pdftoppm` dentro de `bubblewrap`, un entorno aislado del resto del sistema. Ahí no tienen red, reciben solo el archivo y trabajan con límites de memoria, CPU y tiempo. El resto lo lee código Rust con topes de tamaño.
- **No pisa tus archivos.** Una copia nunca reemplaza un archivo que ya existe. Deshacer comprueba que el elemento sigue siendo el mismo antes de tocarlo. La papelera pide confirmación. Consulta [Protección de los datos](docs/guia/guia.md#protección-de-los-datos-y-límites).
- **Es un solo ejecutable de 4,3 MB** que no necesita GTK, Qt ni las bibliotecas de KDE. Una vez abierto tiene cargadas 55 bibliotecas compartidas, frente a 64 de rustyfiles, 84 de PCManFM, 91 de Thunar y 273 de Dolphin.
- **No sale de tu equipo.** No contiene código de red, telemetría ni cuentas. El historial de [visitas](docs/guia/guia.md#visitas) se guarda en tu carpeta personal y puedes pausarlo o borrarlo.

**Limitaciones.** Solo funciona en Linux x86-64. No expone sus controles a los lectores de pantalla (AT-SPI); para ellos se conserva una [interfaz GTK](docs/desarrollo/desarrollo.md#compatibilidad) aparte. No navega por recursos de red (SMB, SFTP) ni dentro de archivos comprimidos. No guarda miniaturas en disco. **Abrir terminal aquí** usa Konsole.

## Qué puedes hacer

- Navegar con pestañas (hasta ocho) y dividir cada una en dos paneles para copiar entre carpetas. Consulta [Trabajar con dos carpetas](docs/guia/guia.md#trabajar-con-dos-carpetas).
- Ver las fotos en el [visor](docs/guia/guia.md#ver-imágenes), con zoom, giro y pantalla completa, o todas juntas en la [galería](docs/guia/guia.md#galería-de-imágenes), con un tope de subcarpetas.
- Filtrar la carpeta o [buscar en subcarpetas](docs/guia/guia.md#buscar-y-personalizar) sin distinguir mayúsculas ni tildes, y saltar a un archivo escribiendo su inicial.
- Copiar, mover, renombrar y enviar a la papelera, con progreso, cancelación y [deshacer](docs/guia/guia.md#transferencias-y-deshacer). Intercambiar archivos con otras aplicaciones mediante arrastre y portapapeles.
- Consultar dónde pasas el tiempo en [Visitas](docs/guia/guia.md#visitas) y [Recientes](docs/guia/guia.md#visitas), guardar [accesos directos](docs/guia/guia.md#accesos-directos) y favoritos, y [montar, desmontar y reparar discos](docs/guia/guia.md#discos) desde **Equipo**.
- Elegir tema claro u oscuro, cuatro colores de acento, tres densidades y cinco tamaños de iconos. Todo se maneja también con el [teclado](docs/guia/guia.md#teclado-y-ratón).
- Usar Faro en cualquiera de los diez [idiomas](docs/guia/guia.md#idiomas) más hablados del mundo. Arranca en el idioma del sistema y se cambia desde el menú.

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

«Aislado» significa dentro de `bubblewrap`, sin red y con límites de recursos. Si un archivo supera los límites de tamaño del [visor](docs/guia/guia.md#ver-imágenes) o de las [miniaturas](docs/guia/guia.md#protección-de-los-datos-y-límites), no hay aislamiento disponible o falta el lector, se muestra el icono del tipo de archivo. El visor no edita imágenes.

## Consumo medido

![Abrir una carpeta de 10.000 archivos: Faro tarda 59 ms, PCManFM 291 ms, Dolphin 299 ms, rustyfiles 318 ms y Thunar 488 ms](docs/infografias/apertura.gif)

Faro 1.1.1, PCManFM 1.4.0, Thunar 4.20.10, Dolphin 26.08.3 y rustyfiles 1.3.5 se midieron en el mismo equipo el 2 de enero de 2027, en una sola tanda, en un servidor X virtual (Xvfb) sin GPU, con perfiles nuevos y una ventana de 1170 × 744. La falta de GPU perjudica a rustyfiles. Las cifras son medianas de seis rondas para abrir carpetas y de cinco para las miniaturas. Cada explorador corre en su propio grupo de procesos, y se cuenta todo lo que arranca para él, como los `kioworker` de Dolphin o `tumblerd` de Thunar.

Faro no gana en todo: **al copiar desde la ventana tuvo la peor mediana de los cinco con archivos grandes** y solo superó a rustyfiles con 10.000 pequeños (Faro asegura cada archivo en disco; PCManFM, Thunar y Dolphin no). Son medianas de tres rondas con rangos solapados, también con PCManFM en los archivos grandes. El método, los rangos y el resto de pruebas están en [docs/rendimiento/comparativa.md](docs/rendimiento/comparativa.md).

![Miniaturas de 48 fotos: CPU por miniatura, Thunar 23 ms, Dolphin 25 ms, Faro 27 ms, rustyfiles 89 ms y PCManFM 125 ms; Faro ocupa 29,1 MiB en un proceso](docs/infografias/miniaturas.gif)

## Compilar e instalar

En CachyOS y Arch se necesitan NASM, Make, GCC, Rust ≥ 1.85 con Cargo, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, libX11, Cairo, Pango, GLib/GIO ≥ 2.72, SQLite ≥ 3.38 y GdkPixbuf. El comando `rsvg-convert` de librsvg convierte los iconos en PNG al compilar. El ejecutable lleva los recursos incorporados. La primera compilación descarga las bibliotecas de Rust fijadas en `visor/Cargo.lock`. Python genera los catálogos de idiomas y ejecuta las pruebas. Para soltar en subcarpetas y operar sobre descendientes de una búsqueda se usa `openat2`. Si el núcleo no permite la resolución restringida, la operación se rechaza.

```sh
make -j
./build/faro .
make install
```

El menú de discos usa UDisks2 y el agente de autorización de Polkit del escritorio. Para comprobar y reparar NTFS se necesitan las utilidades de `ntfs-3g`.

Para las miniaturas y el visor de los formatos aislados hacen falta `bubblewrap` y `ffmpeg` con librsvg; para los PDF, `pdftoppm` de Poppler. Sin ellos, esos archivos se muestran con su icono y el visor avisa de que no puede abrirlos.

La instalación por usuario reemplaza el ejecutable de `~/.local/bin/faro` y actualiza la entrada de menú y su icono. No modifica la aplicación predeterminada ni el archivo de favoritos. Si había ventanas abiertas, inicia otra para usar el ejecutable nuevo. `make uninstall` retira los tres archivos instalados y conserva los favoritos.

Para que otras aplicaciones de KDE abran las carpetas con Faro y usen su selector de archivos, consulta la [integración con KDE](docs/desarrollo/desarrollo.md#integración-de-faro-con-el-escritorio-kde).

## Versionado

Faro usa el formato `X.Y.Z`. Cada número indica el alcance de la entrega.

- **`X` · Arquitectura o sistema.** Sube cuando cambia la arquitectura de Faro o el sistema en que se basa. `Y` y `Z` vuelven a cero.
- **`X.Y` · Funciones.** Sube `Y` al añadir una función. `Z` vuelve a cero.
- **`X.Y.Z` · Mantenimiento.** Sube `Z` para cambios de documentación, organización, correcciones menores y otros ajustes sin funciones nuevas.

Por ejemplo, el menú de discos es una función nueva y lleva Faro de `1.0.1` a `1.1.0`. Una entrega posterior dedicada a la documentación sería `1.1.1`.

## Documentación

- [Guía de uso](docs/guia/guia.md): abrir, ver imágenes, pestañas y paneles, atajos de teclado, idiomas y protección de los datos.
- [Desarrollo](docs/desarrollo/desarrollo.md): la interfaz GTK, la integración con KDE, las pruebas, cómo medir y un mapa del código.
- [Faro frente a PCManFM, Thunar, Dolphin y rustyfiles](docs/rendimiento/comparativa.md): versiones, método, cifras con su rango, límites de la comparación y cómo repetirla.
- [Mediciones anteriores](docs/rendimiento/historial.md): Faro 0.2.x frente a Dolphin, frente a la variante GTK de Faro y durante la migración a SDL3.
- [Cambios](docs/changelog/CHANGELOG.md): qué trae cada versión.
- [Infografías](docs/infografias/): los GIF de este documento. `make infografias` los regenera con [tools/infografias](tools/infografias/) a partir de `datos.json`.
- Dentro de Faro, **F1** abre la guía de atajos, con una página para el visor y la galería.
