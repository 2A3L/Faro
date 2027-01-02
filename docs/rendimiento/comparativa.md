[English](comparativa.en.md) · [中文](comparativa.zh-CN.md) · [हिन्दी](comparativa.hi.md) · **Español** · [العربية](comparativa.ar.md) · [Français](comparativa.fr.md) · [বাংলা](comparativa.bn.md) · [Português](comparativa.pt-BR.md) · [Русский](comparativa.ru.md) · [Bahasa Indonesia](comparativa.id.md)

# Faro 1.0 frente a otros exploradores · 31 de diciembre de 2026

Dos pruebas en el mismo equipo, con perfiles nuevos y en un servidor X virtual (Xvfb) de 1440 × 960, sin compositor. Las ventanas miden 1170 × 744. Las cifras son medianas; entre corchetes, el mínimo y el máximo de las rondas.

![Abrir una carpeta de 10.000 archivos](../infografias/apertura.gif)

- Equipo: CachyOS x86-64, núcleo 6.18 LTS, SDL 3.4.20, Cairo 1.18.6, GdkPixbuf 2.44.8 con glycin 2.2.6, FFmpeg 9.0.2 y bubblewrap 0.13.1.
- Faro 1.0 en desarrollo, sobre `8ee60c5` · SHA-256 `53e6e4b560ac96df74f49757b0259a9ee64a002c5d1a4a03967396e2116c45f2` · 4 891 392 bytes.
- PCManFM 1.4.0 (GTK 3, LXDE) · `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`.
- Thunar 4.20.10 (GTK 3, Xfce) con tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`.
- Dolphin 26.08.3 con kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`.

## Cómo se mide

- **Grupo propio.** Cada explorador corre en su propio grupo de control (`systemd-run --user --scope`) con un bus D-Bus privado dentro. La CPU y la memoria incluyen los procesos que se separan de su árbol, como los `kioworker` de Dolphin, que quedan colgados de init, y los servicios que el explorador activa: `tumblerd` y `xfconfd` en Thunar, y los lectores `glycin` de GdkPixbuf, aislados con `bwrap`, en PCManFM y Thunar.
- **Servicios de sesión.** Antes del cronómetro, el bus arranca lo que un escritorio ya tiene en marcha: los portales y el bus de accesibilidad. Su arranque y su memoria no se cuentan; la CPU que gasten después atendiendo al explorador, sí.
- **Memoria.** PSS: la memoria propia más la parte que le toca de la compartida con otros programas. Es la suma de los procesos vivos del grupo.
- **Perfiles.** Vista de iconos y miniaturas de archivos locales sin tope de tamaño. PCManFM trae un tope de 2 MiB, justo por encima de estas fotos, y Thunar delega en `tumbler`, al que también se le quita el tope. El tamaño de icono es el de fábrica de cada uno. La configuración está en `tests/bench_apps.py`.

## Abrir una carpeta

Seis rondas por fila con `tests/bench_dolphin.py`, alternando el orden. Son carpetas de archivos de texto vacíos en tmpfs. **Visible** es el tiempo hasta ver los dos primeros nombres y el total de archivos; **CPU** es la gastada hasta ese fotograma. La RSS es la del proceso de la ventana, con la memoria compartida entera.

| Archivos | Explorador | Visible (ms) | CPU al abrir (ms) | PSS del grupo (MiB) | RSS de la ventana (MiB) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro 1.0 | 54 [47–69] | 43 [41–53] | 16,0 | 37,1 |
| 100 | PCManFM | 139 [102–207] | 158 [143–162] | 38,5 | 51,7 |
| 100 | Thunar | 206 [194–211] | 239 [234–266] | 70,5 | 52,8 |
| 100 | Dolphin | 392 [236–644] | 238 [208–263] | 88,6 | 115,2 |
| 10.000 | Faro 1.0 | 73 [57–104] | 66 [61–70] | 19,0 | 40,0 |
| 10.000 | PCManFM | 322 [300–366] | 372 [362–393] | 46,5 | 59,7 |
| 10.000 | Thunar | 510 [493–675] | 652 [627–679] | 102,2 | 84,4 |
| 10.000 | Dolphin | 420 [310–883] | 597 [592–672] | 98,5 | 125,0 |

La PSS apenas varió entre rondas: menos de 0,5 MiB en cada fila. Con 10.000 archivos, Faro mostró la carpeta 4,4 veces antes que PCManFM, el siguiente, con el 18 % de su CPU y el 41 % de su memoria. PCManFM y Thunar arrancan lectores `glycin` aunque la carpeta solo tenga texto: cargan así sus iconos SVG.

**En reposo**, durante 1,5 s tras abrir, Faro gastó 1 ms de CPU en 10 de las 12 rondas. PCManFM y Thunar gastaron 0 ms en todas, y Dolphin 1 ms en dos. Faro se despierta periódicamente aunque no haya trabajo.

## Miniaturas de fotos

Cinco rondas por explorador con `tests/bench_imagenes.py`, alternando el orden, más una ronda de calentamiento que no se cuenta. La carpeta tiene 48 JPEG de 4000 × 3000 (92 MiB en total), con ruido para que pesen como fotos y sin miniatura EXIF. **Completo** es el último cambio de la ventana antes de dos segundos sin cambios, con las miniaturas a la vista. No cuentan los cambios de 600 píxeles o menos, como un cursor que parpadea.

![Miniaturas de 48 fotos](../infografias/miniaturas.gif)

| Explorador | A la vista | Completo (ms) | CPU (ms) | CPU por miniatura | PSS del grupo (MiB) | Procesos |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro 1.0 | 24 | 507 [506–548] | 675 [639–690] | 28 ms | 26,5 [25,5–28,9] | 1 |
| PCManFM | 48 | 5946 [5786–6120] | 5986 [5875–6241] | 125 ms | 39,8 [39,1–40,3] | 7 |
| Thunar | 48 | 1195 [1141–1761] | 1232 [1176–1742] | 26 ms | 74,3 [71,9–75,0] | 12 |
| Dolphin | 48 | 1131 [1111–1402] | 1403 [1267–1488] | 29 ms | 118,7 [113,2–122,8] | 8 |

Con su tamaño de icono de fábrica, los demás muestran el doble de miniaturas que Faro; en Thunar, la última fila queda cortada por el borde. Por eso se compara la CPU por miniatura. Thunar gastó 2 ms menos que Faro y Dolphin 1 ms más. PCManFM, que decodifica cada foto entera con `glycin`, gastó 4,4 veces más. Faro ocupó la menor memoria del grupo, en un solo proceso, pero con la mitad de miniaturas a la vista: esa comparación no es a igual número. Solo el proceso principal de Thunar (25,2 MiB) ocupó algo menos que Faro (26,5 MiB). Sus procesos:

- PCManFM: `pcmanfm` y lectores `glycin` dentro de `bwrap`.
- Thunar: `thunar`, `tumblerd`, `xfconfd` y lectores `glycin` dentro de `bwrap`.
- Dolphin: `dolphin` y siete `kioworker`.

Con el método anterior, la versión de Faro previa a estos cambios (`8ee60c5`) gastaba 90 ms por miniatura, porque entregaba la foto entera a glycin.

**Segunda visita.** Al reabrir con el mismo perfil, Dolphin y Thunar leyeron las miniaturas de su caché en disco: 351 y 373 ms de CPU. PCManFM volvió a gastar 6045 ms. Faro no guarda miniaturas en disco y gastó 708 ms.

![Faro en cifras](../infografias/resumen.gif)

## Límites

- Fotos sintéticas sin miniatura EXIF. Con fotos de cámara, otros exploradores pueden usar la miniatura incrustada.
- Cachés del sistema calientes y archivos en tmpfs: no se mide la lectura de un disco en frío.
- Xvfb sin GPU ni compositor. En un escritorio Wayland intervienen KWin u otro compositor.
- Durante la tanda había otros procesos activos en el equipo, de 20 hilos. Las rondas alternan el orden de los exploradores; los tiempos absolutos pueden variar de una tanda a otra, y las cifras solo son comparables dentro de la misma tanda.
- PCManFM-Qt no se midió: su biblioteca `libfm-qt` no se pudo descargar sin actualizar todo el sistema.
- Faro 1.0 decodifica en su proceso los JPEG secuenciales de hasta cuatro barridos, en RGB o gris. Los progresivos, los CMYK y los incompletos siguen con glycin, aislado.

## Cómo repetirlo

Se necesitan Python 3, Pillow, Tesseract con español, Xvfb, xauth, xdotool, dbus-run-session, `gdbus`, un gestor de servicios de usuario de systemd y los exploradores.

```sh
make
apps="--app Dolphin=/usr/bin/dolphin --app PCManFM=/usr/bin/pcmanfm --app Thunar=/usr/bin/thunar"
python3 -B tests/bench_dolphin.py build/faro $apps --rondas 6
python3 -B tests/bench_imagenes.py build/faro $apps --rondas 5
```

También hay perfil para PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), aún sin probar. Las capturas quedan en `faro-bench-listado` y `faro-bench-imagenes`, dentro del directorio temporal del sistema, o donde indique `--capturas`. Muestran los discos del equipo en la barra lateral: revísalas antes de compartirlas.

Las infografías salen de `tools/infografias/datos.json` con `make infografias`, que necesita `rsvg-convert` y `ffmpeg`. Las cifras se copian de las medianas de la tanda y las conclusiones se escriben a partir de ellas. `generar.py` dibuja los SVG y `animar.py` los anima: hace crecer las barras, cuenta los números y deja el último fotograma igual al SVG.
