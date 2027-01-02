[English](comparativa.en.md) · [中文](comparativa.zh-CN.md) · [हिन्दी](comparativa.hi.md) · **Español** · [العربية](comparativa.ar.md) · [Français](comparativa.fr.md) · [বাংলা](comparativa.bn.md) · [Português](comparativa.pt-BR.md) · [Русский](comparativa.ru.md) · [Bahasa Indonesia](comparativa.id.md)

# Faro 1.1.1 frente a PCManFM, Thunar, Dolphin y rustyfiles · 2 de enero de 2027

Los cinco exploradores, en el mismo equipo, el mismo día y con el mismo método (cada prueba indica sus tandas): perfiles nuevos y un servidor X virtual (Xvfb) de 1440 × 960, sin compositor ni GPU, con ventanas de 1170 × 744. Las cifras son medianas; entre corchetes, el mínimo y el máximo de las rondas.

![Abrir una carpeta de 10.000 archivos](../infografias/apertura.gif)

- Equipo: CachyOS x86-64, 20 hilos, núcleo 6.18 LTS, SDL 3.4.20, Cairo 1.18.6, GdkPixbuf 2.44.8 con glycin 2.2.6, FFmpeg 9.0.2 y bubblewrap 0.13.1. Discos: un SSD NVMe con ext4 y tmpfs.
- Faro 1.1.1 · SHA-256 `b0e1b8702aff18ca63ca9046d75778b4537c5d594480e5a55e4cf70e6d0e2f7a` · 5 348 496 bytes. Es la compilación local de `make`, con símbolos de depuración; el publicado se compila del mismo código fuente y va sin símbolos (`strip`): unos 4,3 MB.
- PCManFM 1.4.0 (GTK 3, LXDE) · `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`.
- Thunar 4.20.10 (GTK 3, Xfce) con tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`.
- Dolphin 26.08.3 con kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`.
- [rustyfiles](https://github.com/gelenmedya/rustyfiles) 1.3.5 para Linux x86-64 · AppImage `fd18258de50565f97e1404b0da839b9158c31ed64d4e78282a43f6ff250cd618` · ejecutable de dentro `a5cfbad26b84cf33f56e0c11a903888db4f16d08ac8c184e2a3d8e521849a7ed`.

## Dónde Faro no gana

- **Copiar desde la ventana.** En las medianas de tres rondas, con rangos muy solapados, Faro fue el más lento de los cinco con 150 archivos de 22 MiB hasta estar en disco (40,7 s), y con 10.000 archivos pequeños solo superó a rustyfiles. Faro asegura cada archivo con `fsync`; PCManFM, Thunar y Dolphin no.
- **CPU por miniatura.** Thunar (23 ms) y Dolphin (25 ms) gastaron menos que Faro (27 ms).
- **Segunda visita a las fotos.** Faro no guarda miniaturas en disco: 640 ms de CPU, frente a 222 de Dolphin, 264 de Thunar y 341 de rustyfiles.
- **Buscar en subcarpetas.** Esta prueba no distingue a Faro de rustyfiles (230 y 232 ms, con rangos que se solapan): unos 207 ms son la espera y las teclas, y Faro ya recorre el árbol durante esa espera. En otra tanda del mismo día rustyfiles fue por delante (231 frente a 249 ms). Además, Faro corta la búsqueda a las 100.000 entradas.
- **Carpeta que cambia.** rustyfiles y Dolphin gastaron menos CPU durante los renombrados, aunque Dolphin todavía no mostraba los nombres nuevos. PCManFM y Thunar mostraron antes un archivo nuevo.
- **Av Pág.** Dolphin respondió antes que Faro (5,9 frente a 8,5 ms de mediana, con rangos que se solapan).

## Cómo se mide

- **Grupo propio.** Cada explorador corre en su propio grupo de control (`systemd-run --user --scope`) con un bus D-Bus privado dentro. La CPU y la memoria incluyen los procesos que se separan de su árbol, como los `kioworker` de Dolphin, y los servicios que activa: `tumblerd` y `xfconfd` en Thunar, y los lectores `glycin` en PCManFM y Thunar.
- **rustyfiles** es un binario descargado: solo se ejecutó dentro de `bubblewrap`, sin red y sin bus D-Bus a su alcance. Dentro ve `/usr` y `/etc` en solo lectura, su AppImage extraído, la carpeta temporal de la prueba y el zócalo de Xvfb. Sus cifras de memoria incluyen los dos procesos de `bubblewrap`. Sin GPU dibuja con llvmpipe, que le cuesta tiempo, CPU y memoria: **sus cifras no valen para un escritorio con GPU**.
- **Servicios de sesión.** Antes del cronómetro, el bus arranca lo que un escritorio ya tiene en marcha: los portales y el bus de accesibilidad. Su arranque y su memoria no se cuentan; la CPU que gasten después atendiendo al explorador, sí.
- **Memoria.** PSS: la memoria propia más la parte que le toca de la compartida. Es la suma de los procesos vivos del grupo.
- **Perfiles.** Vista de iconos y miniaturas de archivos locales sin tope de tamaño; el tamaño de icono es el de fábrica. Para el uso diario se desactivó en el perfil de Dolphin la bienvenida de Plasma, que se abría encima de la búsqueda; en las otras pruebas no apareció. La configuración está en `tests/bench_apps.py`.

## Abrir una carpeta

Seis rondas por celda con `tests/bench_dolphin.py`, alternando el orden. Son carpetas de archivos de texto vacíos en tmpfs. **Visible** es el tiempo hasta ver los dos primeros nombres y el total de archivos; **CPU** es la gastada hasta ese fotograma. La RSS es la del proceso de la ventana.

| Archivos | Explorador | Visible (ms) | CPU al abrir (ms) | PSS del grupo (MiB) | RSS de la ventana (MiB) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro | 49 [46–54] | 43 [39–46] | 18,4 | 37,3 |
| 100 | PCManFM | 107 [93–282] | 144 [122–161] | 41,0 | 51,5 |
| 100 | Thunar | 192 [170–295] | 221 [190–243] | 74,2 | 52,6 |
| 100 | Dolphin | 251 [214–612] | 222 [189–248] | 97,7 | 115,3 |
| 100 | rustyfiles | 326 [309–1363] | 436 [400–541] | 194,0 | 242,8 |
| 1.000 | Faro | 52 [49–161] | 47 [44–62] | 18,2 | 37,6 |
| 1.000 | PCManFM | 113 [99–1077] | 158 [142–179] | 41,7 | 52,5 |
| 1.000 | Thunar | 208 [175–380] | 260 [223–295] | 76,2 | 55,7 |
| 1.000 | Dolphin | 253 [226–712] | 252 [230–262] | 98,6 | 116,3 |
| 1.000 | rustyfiles | 363 [308–5048] | 457 [404–473] | 191,4 | 241,2 |
| 10.000 | Faro | 59 [48–410] | 60 [53–74] | 20,8 | 40,3 |
| 10.000 | PCManFM | 291 [284–329] | 343 [334–372] | 48,1 | 59,5 |
| 10.000 | Thunar | 488 [468–1107] | 609 [579–630] | 105,4 | 84,3 |
| 10.000 | Dolphin | 299 [287–3375] | 562 [554–594] | 108,2 | 125,3 |
| 10.000 | rustyfiles | 318 [305–1392] | 430 [414–516] | 195,1 | 245,1 |
| 100.000 | Faro | 134 [125–248] | 155 [142–169] | 47,0 | 66,2 |
| 100.000 | PCManFM | 2197 [2116–2470] | 2226 [2170–2355] | 121,6 | 132,7 |
| 100.000 | Thunar | 3777 [3640–4486] | 4196 [4150–4322] | 384,6 | 363,4 |
| 100.000 | Dolphin | 928 [881–3928] | 3756 [3691–3818] | 197,1 | 214,6 |
| 100.000 | rustyfiles | 331 [309–1114] | 542 [502–704] | 214,5 | 264,7 |

Los máximos aislados de **Visible** son rondas sueltas muy lentas; la mediana las deja fuera. Con 10.000 archivos, Faro mostró la carpeta 4,9 veces antes que PCManFM, el siguiente, con el 17 % de su CPU y el 43 % de su memoria.

**En reposo**, durante 1,5 s tras abrir, Faro gastó como mucho 1 ms de CPU. PCManFM y Dolphin, 0 o 1 ms; Thunar, 0 ms salvo una ronda de 33 ms; rustyfiles, de 1 a 4 ms en todas.

## Miniaturas de fotos

Cinco rondas por explorador con `tests/bench_imagenes.py`, alternando el orden, más una de calentamiento que no se cuenta. La carpeta tiene 48 JPEG de 4000 × 3000 (92 MiB), con ruido para que pesen como fotos y sin miniatura EXIF. **Completo** es el último cambio de la ventana antes de dos segundos sin cambios. La CPU es la de toda la sesión hasta entonces, arranque incluido.

![Miniaturas de 48 fotos](../infografias/miniaturas.gif)

| Explorador | A la vista | Completo (ms) | CPU (ms) | CPU por miniatura | PSS del grupo (MiB) | Procesos | CPU en la segunda visita (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro | 24 | 507 [506–507] | 654 [615–817] | 27 ms | 29,1 [26,8–33,1] | 1 | 640 |
| PCManFM | 48 | 5818 [5367–5957] | 5979 [5473–6132] | 125 ms | 42,8 [41,3–43,1] | 7 | 5547 |
| Thunar | 48 | 1024 [1007–1074] | 1092 [1060–1176] | 23 ms | 78,9 [78,5–79,0] | 12 | 264 |
| Dolphin | 48 | 611 [606–664] | 1190 [1132–1416] | 25 ms | 132,3 [131,7–132,7] | 8 | 222 |
| rustyfiles | 16 | 572 [552–586] | 1417 [1363–1481] | 89 ms | 184,2 [183,6–198,6] | 4 | 341 |

Cada uno enseña un número distinto de miniaturas con su icono de fábrica, así que **ni el tiempo ni la memoria son a igual trabajo**; por eso se compara la CPU por miniatura. En rustyfiles esa cifra carga además su arranque sin GPU entre solo 16 fotos. La segunda visita reabre el mismo perfil y es una sola ronda.

## Copiar desde la ventana

Tres rondas con `tests/bench_copia_ventana.py`, alternando el orden. En ext4, sobre el NVMe, con el origen en la caché del sistema. En cada explorador se copia una carpeta con **Ctrl + A**, **Ctrl + C**, **Ctrl + L** al destino y **Ctrl + V**. **Visible** es hasta que están todos los archivos con su nombre y tamaño finales. **En disco** es hasta que además vuelve un `sync`. Faro hace `fsync` de cada archivo antes de publicarlo; PCManFM, Thunar y Dolphin no, así que su cifra visible deja datos solo en memoria: **compara la columna «En disco»**. rustyfiles hace un `fsync` por archivo según su código (`crates/rf-linux/src/ops.rs`).

| Explorador | 10.000 × 4 KiB: visible (s) | 10.000 × 4 KiB: en disco (s) | 150 × 22 MiB: visible (s) | 150 × 22 MiB: en disco (s) |
| --- | ---: | ---: | ---: | ---: |
| Faro | 3,8 [1,4–23,5] | 3,9 [1,4–23,5] | 36,2 [30,8–42,2] | 40,7 [31,4–70,0] |
| PCManFM | 0,3 [0,3–0,4] | 0,3 [0,3–0,4] | 0,7 [0,7–17,5] | 21,1 [16,9–38,9] |
| Thunar | 1,0 [1,0–1,3] | 1,1 [1,0–2,7] | 7,0 [2,0–9,8] | 30,7 [25,0–36,9] |
| Dolphin | 1,4 [1,4–1,7] | 1,4 [1,4–1,8] | 16,0 [15,3–18,7] | 32,7 [32,0–42,7] |
| rustyfiles | 6,7 [6,6–26,5] | 6,8 [6,6–26,5] | 36,2 [17,2–43,5] | 39,0 [17,2–51,2] |

Son medianas de solo tres rondas y los rangos son muy anchos. Con los archivos grandes, el de Faro en disco se solapa con los de los otros cuatro, PCManFM incluido; con los pequeños, con los de Thunar, Dolphin y rustyfiles. No bastan para fijar un orden. El equipo tenía una carga de 2,6 a 7,7. Se comprobaron los nombres y los tamaños de todos los archivos, y el contenido de tres por copia.

### El motor de copia frente a `cp`

Tanda anterior, sin ventana, con `tests/bench_copia.py` y Faro 1.1.0 más la copia con `fsync` agrupados que publica la 1.1.1 (SHA-256 `8dbfe752637f81632e7705e5a3da70a3eb0195b69164ba35a8bfb39bc9eca0ba`). Medianas de tres rondas. No compares sus tiempos con los de la tabla anterior.

Antes de publicar una copia, Faro asegura cada archivo en el disco con `fsync`. Hasta la 1.1.0 lo hacía de uno en uno; ahora deja en marcha la escritura y los asegura en grupos de 32. `cp` no asegura nada, así que lo comparable es `cp` seguido de `sync`.

| Caso, con el motor de copia sin ventana | Faro | `cp` | `cp` + `sync` |
| --- | ---: | ---: | ---: |
| 10.000 archivos de 4 KiB en una carpeta | 1,6 s [1,6–1,8] | 0,15 s [0,14–0,22] | 0,21 s [0,18–0,24] |
| 150 archivos de 22 MiB | 70,9 s [69,3–72,6] | 25,8 s [19,7–26,5] | 64,2 s [60,9–64,9] |
| Un archivo de 4 GiB | 68,3 s [67,6–76,5] | 70,2 s [52,2–88,0] | 85,1 s [71,6–101,3] |
| 20 carpetas de 1.000 archivos a la papelera | 0,05 s [0,03–0,06] | — | 0,06 s [0,05–0,07] con `gio trash` |

En el archivo de 4 GiB y en la papelera los rangos se solapan: no hay una diferencia demostrada. La mejora vale al copiar **carpetas**. Si seleccionas muchos archivos sueltos, cada uno se publica por separado y espera su propio `fsync`.

## Uso diario

Cinco rondas con `tests/bench_uso.py`, en ext4, en tres tandas del mismo día: desplazamiento, pestañas y vista previa en una; la búsqueda en otra, y la carpeta que cambia en otra. Cada tiempo va desde la tecla, enviada sin la pausa que xdotool añade por omisión, hasta el cambio en pantalla. En la búsqueda, todos esperan 0,2 s entre el atajo y el texto, y esa espera va incluida. En la búsqueda y en el archivo nuevo, hasta el primer fotograma en el que el OCR lee el nombre. No se mide la duración de cada fotograma.

| Prueba | Faro | PCManFM | Thunar | Dolphin | rustyfiles |
| --- | ---: | ---: | ---: | ---: | ---: |
| **Av Pág** en 10.000 archivos (ms) | 8,5 [4,7–12,1] | 14,3 [4,2–28,5] | 13,9 [8,2–56,5] | 5,9 [4,2–9,9] | 21,0 [7,6–28,4] |
| Pestaña nueva sobre 10.000 archivos (ms) | 27 [22–38] | 184 [173–242] | 321 [307–407] | 130 [117–177] | 132 [96–150] ¹ |
| Memoria con 1 pestaña (MiB) | 22,1 [20,9–22,3] | 49,7 [49,5–49,8] | 106,0 [106,0–106,5] | 113,6 [112,1–113,9] | 174,9 [158,5–196,3] |
| Memoria con 6 pestañas (MiB) | 36,7 [35,6–36,9] | 67,9 [67,7–68,0] | 119,8 [119,3–119,8] | 131,4 [130,1–131,9] | 175,4 [158,8–197,0] ¹ |
| Vista previa de un JPEG de 12 MP con **Espacio** (ms) | 78 [78–85] | no tiene ² | no tiene ² | no tiene ² | 280 [276–285] |
| Buscar en subcarpetas entre 100.000 archivos (ms) | 230 [218–235] ³ | 803 [753–1030] ⁴ | 483 [463–516] | 1745 [1486–42649] ⁶ | 232 [230–240] |
| 5 s con 1.000 renombrados por segundo: CPU (ms) | 602 [589–696] | 4887 [4870–4917] ⁵ | 1910 [1513–2234] | 518 [444–617] ⁵ | 273 [202–310] |
| Ver un archivo nuevo un segundo después (ms) | 170 [162–224] | 25 [23–40] | 37 [35–46] | 746 [738–769] | 166 [162–170] |

1. rustyfiles abre **Inicio** en la pestaña nueva, no la carpeta actual: ni su tiempo ni su memoria con seis pestañas son comparables.
2. En PCManFM y Thunar, **Espacio** abre el archivo con la aplicación predeterminada; en Dolphin activa el modo de selección.
3. **Faro detiene la búsqueda a las 100.000 entradas** y avisa de que los resultados son parciales. El árbol tiene 100.000 archivos en 100 carpetas, y el buscado apareció antes del tope. Los demás no avisaron de ningún límite.
4. PCManFM no tiene barra de búsqueda: se escribió la dirección `search://` de libfm en la barra de ruta, y su tiempo incluye escribirla.
5. Un segundo después de los renombrados, PCManFM y Dolphin seguían mostrando los nombres anteriores. En una ronda de Thunar solo dio tiempo a 4.326 renombrados.
6. Dolphin tardó más de 40 s en una ronda de cada una de las dos tandas de búsqueda. En la otra tanda, cuyas medianas no están en la tabla, Faro tardó 6,6 s y PCManFM 7,1 s en una ronda. La tabla usa la tanda dedicada solo a la búsqueda. La carga al terminar las rondas lentas era de 8,8 y 11,2.

## Bibliotecas y tamaño en disco

Bibliotecas compartidas cargadas en el proceso de la ventana con las 48 fotos abiertas; no cuentan las de sus ayudantes. En los tres exploradores del sistema, el tamaño instalado es el que declara `pacman` para los paquetes indicados, pasado a MB y **sin sus dependencias** (GTK, Qt, KDE), así que no mide lo que cuesta instalar cada uno desde cero.

| Explorador | Bibliotecas | Ejecutable | Instalado |
| --- | ---: | ---: | --- |
| Faro | 55 | 4,3 MB | 4,3 MB: el ejecutable con `strip` |
| PCManFM | 84 | 0,27 MB | 6,3 MB: `pcmanfm`, `libfm` y `libfm-gtk3` |
| Thunar | 91 | 1,0 MB | 11,1 MB: `thunar` y `tumbler` |
| Dolphin | 273 | 1,5 MB | 25,4 MB: `dolphin` y `kio-extras` |
| rustyfiles | 64 | 103,9 MB | 37,5 MB el AppImage (37 497 336 bytes); 104 MB extraído |

![Faro en cifras](../infografias/resumen.gif)

## Windows

No hay cifras de Faro en Windows porque Faro no funciona en Windows: está escrito para Linux x86-64 y llama directamente a su núcleo. Bajo WSL2 se mediría Linux dentro de una máquina virtual, que no es comparable con los exploradores de Windows. rustyfiles publica sus cifras en Windows 11, que usa otro motor de copia; aquí solo se midió su versión de Linux.

## Límites

- Fotos sintéticas sin miniatura EXIF. Con fotos de cámara, otros exploradores pueden usar la miniatura incrustada.
- Cachés del sistema calientes. No se mide la lectura de un disco en frío.
- «En disco» usa `sync`, que vacía todo lo pendiente del equipo, no solo la copia: carga con la escritura de otros programas. En una ronda, Faro terminó de copiar a los 42,2 s y `sync` no volvió hasta los 70,0 s.
- Xvfb sin GPU ni compositor. En un escritorio Wayland intervienen KWin u otro compositor.
- Durante la tanda había otros procesos activos en el equipo. Las rondas alternan el orden; los tiempos absolutos pueden variar de una tanda a otra.
- PCManFM-Qt no se midió: su biblioteca `libfm-qt` no se pudo descargar sin actualizar todo el sistema.
- Faro decodifica en su proceso los JPEG secuenciales de hasta cuatro barridos, en RGB o gris. Los progresivos, los CMYK y los incompletos siguen con glycin, aislado.

## Cómo repetirlo

Se necesitan Python 3, Pillow, Tesseract con español, Xvfb, xauth, xdotool, dbus-run-session, `gdbus`, `bubblewrap`, un gestor de servicios de usuario de systemd y los exploradores.

```sh
make
# «--appimage-extract» ejecuta el AppImage descargado: hazlo dentro de bubblewrap y sin red.
# rf-in contiene solo el AppImage. Así se extrajo para esta medida.
mkdir -p rf-out
bwrap --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib /lib64 --symlink usr/bin /bin \
  --ro-bind "$PWD/rf-in" /in --bind "$PWD/rf-out" /out --chdir /out \
  --unshare-all --die-with-parent --proc /proc --dev /dev \
  /in/rustyfiles-linux-x86_64.AppImage --appimage-extract
apps="--app PCManFM=/usr/bin/pcmanfm --app Thunar=/usr/bin/thunar --app Dolphin=/usr/bin/dolphin \
  --app rustyfiles=$PWD/rf-out/squashfs-root/usr/bin/rustyfiles"
python3 -B tests/bench_dolphin.py build/faro $apps --tamanos 100,1000,10000,100000 --rondas 6
python3 -B tests/bench_imagenes.py build/faro $apps --rondas 5
python3 -B tests/bench_copia_ventana.py build/faro $apps --rondas 3
python3 -B tests/bench_uso.py build/faro $apps --rondas 5
python3 -B tests/bench_copia.py build/fs.o
```

`bench_copia_ventana.py`, `bench_uso.py` y `bench_copia.py` escriben en `~/.cache` y necesitan unos 10 GiB libres.

También hay perfil para PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), aún sin probar. Las capturas muestran los discos del equipo en la barra lateral: revísalas antes de compartirlas.

Las infografías salen de `tools/infografias/datos.json` con `make infografias`, que necesita `rsvg-convert` y `ffmpeg`. Las cifras se copian de las medianas de la tanda y las conclusiones se escriben a partir de ellas. `generar.py` dibuja los SVG y `animar.py` los anima: hace crecer las barras, cuenta los números y deja el último fotograma igual al SVG.
