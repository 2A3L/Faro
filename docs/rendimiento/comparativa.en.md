**English** · [中文](comparativa.zh-CN.md) · [हिन्दी](comparativa.hi.md) · [Español](comparativa.md) · [العربية](comparativa.ar.md) · [Français](comparativa.fr.md) · [বাংলা](comparativa.bn.md) · [Português](comparativa.pt-BR.md) · [Русский](comparativa.ru.md) · [Bahasa Indonesia](comparativa.id.md)

# Faro 1.0 versus other file managers · December 31, 2026

Two tests on the same machine, with fresh profiles and on a virtual X server (Xvfb) at 1440 × 960, without a compositor. The windows measure 1170 × 744. The figures are medians; in square brackets, the minimum and maximum across rounds.

![Opening a folder of 10,000 files](../infografias/apertura.gif)

- Machine: CachyOS x86-64, 6.18 LTS kernel, SDL 3.4.20, Cairo 1.18.6, GdkPixbuf 2.44.8 with glycin 2.2.6, FFmpeg 9.0.2 and bubblewrap 0.13.1.
- Faro 1.0 in development, on `8ee60c5` · SHA-256 `53e6e4b560ac96df74f49757b0259a9ee64a002c5d1a4a03967396e2116c45f2` · 4,891,392 bytes.
- PCManFM 1.4.0 (GTK 3, LXDE) · `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`.
- Thunar 4.20.10 (GTK 3, Xfce) with tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`.
- Dolphin 26.08.3 with kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`.

## How it is measured

- **Own group.** Each file manager runs in its own control group (`systemd-run --user --scope`) with a private D-Bus bus inside. CPU and memory include the processes that detach from its tree, such as Dolphin's `kioworker` processes, which get reparented to init, and the services the file manager activates: `tumblerd` and `xfconfd` in Thunar, and GdkPixbuf's `glycin` loaders, sandboxed with `bwrap`, in PCManFM and Thunar.
- **Session services.** Before the stopwatch starts, the bus launches what a desktop already has running: the portals and the accessibility bus. Their startup and memory are not counted; the CPU they spend afterwards serving the file manager is.
- **Memory.** PSS: the private memory plus the program's proportional share of the memory shared with other programs. It is the sum of the live processes in the group.
- **Profiles.** Icon view and thumbnails of local files with no size limit. PCManFM ships with a 2 MiB limit, just above these photos, and Thunar delegates to `tumbler`, whose limit is also removed. The icon size is each one's factory default. The configuration is in `tests/bench_apps.py`.

## Opening a folder

Six rounds per row with `tests/bench_dolphin.py`, alternating the order. They are folders of empty text files on tmpfs. **Visible** is the time until the first two names and the total number of files can be seen; **CPU** is what was spent up to that frame. RSS is that of the window process, with shared memory counted in full.

| Files | File manager | Visible (ms) | CPU to open (ms) | Group PSS (MiB) | Window RSS (MiB) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro 1.0 | 54 [47–69] | 43 [41–53] | 16.0 | 37.1 |
| 100 | PCManFM | 139 [102–207] | 158 [143–162] | 38.5 | 51.7 |
| 100 | Thunar | 206 [194–211] | 239 [234–266] | 70.5 | 52.8 |
| 100 | Dolphin | 392 [236–644] | 238 [208–263] | 88.6 | 115.2 |
| 10,000 | Faro 1.0 | 73 [57–104] | 66 [61–70] | 19.0 | 40.0 |
| 10,000 | PCManFM | 322 [300–366] | 372 [362–393] | 46.5 | 59.7 |
| 10,000 | Thunar | 510 [493–675] | 652 [627–679] | 102.2 | 84.4 |
| 10,000 | Dolphin | 420 [310–883] | 597 [592–672] | 98.5 | 125.0 |

PSS barely varied between rounds: less than 0.5 MiB in each row. With 10,000 files, Faro showed the folder 4.4 times faster than PCManFM, the next one, with 18% of its CPU and 41% of its memory. PCManFM and Thunar launch `glycin` loaders even if the folder only contains text: that is how they load their SVG icons.

**At idle**, during 1.5 s after opening, Faro spent 1 ms of CPU in 10 of the 12 rounds. PCManFM and Thunar spent 0 ms in all of them, and Dolphin 1 ms in two. Faro wakes up periodically even when there is no work.

## Photo thumbnails

Five rounds per file manager with `tests/bench_imagenes.py`, alternating the order, plus a warm-up round that is not counted. The folder has 48 JPEGs of 4000 × 3000 (92 MiB in total), with noise so that their file size matches real photos, and without an EXIF thumbnail. **Complete** is the last change in the window before two seconds without changes, with the thumbnails in view. Changes of 600 pixels or fewer, such as a blinking cursor, do not count.

![Thumbnails of 48 photos](../infografias/miniaturas.gif)

| File manager | In view | Complete (ms) | CPU (ms) | CPU per thumbnail | Group PSS (MiB) | Processes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro 1.0 | 24 | 507 [506–548] | 675 [639–690] | 28 ms | 26.5 [25.5–28.9] | 1 |
| PCManFM | 48 | 5946 [5786–6120] | 5986 [5875–6241] | 125 ms | 39.8 [39.1–40.3] | 7 |
| Thunar | 48 | 1195 [1141–1761] | 1232 [1176–1742] | 26 ms | 74.3 [71.9–75.0] | 12 |
| Dolphin | 48 | 1131 [1111–1402] | 1403 [1267–1488] | 29 ms | 118.7 [113.2–122.8] | 8 |

With their factory default icon size, the others show twice as many thumbnails as Faro; in Thunar, the last row is cut off by the edge. That is why CPU per thumbnail is what is compared. Thunar spent 2 ms less than Faro and Dolphin 1 ms more. PCManFM, which decodes each whole photo with `glycin`, spent 4.4 times more. Faro occupied the least group memory, in a single process, but with half as many thumbnails in view: so that comparison is not like for like. Only Thunar's main process (25.2 MiB) occupied slightly less than Faro (26.5 MiB). Their processes:

- PCManFM: `pcmanfm` and `glycin` loaders inside `bwrap`.
- Thunar: `thunar`, `tumblerd`, `xfconfd` and `glycin` loaders inside `bwrap`.
- Dolphin: `dolphin` and seven `kioworker`.

With the previous method, the version of Faro prior to these changes (`8ee60c5`) spent 90 ms per thumbnail, because it handed the whole photo to glycin.

**Second visit.** On reopening with the same profile, Dolphin and Thunar read the thumbnails from their disk cache: 351 and 373 ms of CPU. PCManFM spent 6045 ms again. Faro does not store thumbnails on disk and spent 708 ms.

![Faro in figures](../infografias/resumen.gif)

## Limitations

- Synthetic photos without an EXIF thumbnail. With camera photos, other file managers can use the embedded thumbnail.
- Warm system caches and files on tmpfs: reading from a cold disk is not measured.
- Xvfb without a GPU or compositor. On a Wayland desktop, KWin or another compositor is involved.
- During the run there were other processes active on the machine, which has 20 threads. The rounds alternate the order of the file managers; absolute times may vary from one run to another, and the figures are only comparable within the same run.
- PCManFM-Qt was not measured: its `libfm-qt` library could not be downloaded without upgrading the whole system.
- Faro 1.0 decodes sequential JPEGs with up to four scans, in RGB or grayscale, in its own process. Progressive, CMYK and incomplete ones still go through glycin, sandboxed.

## How to reproduce it

You need Python 3, Pillow, Tesseract with Spanish language data, Xvfb, xauth, xdotool, dbus-run-session, `gdbus`, a systemd user service manager and the file managers.

```sh
make
apps="--app Dolphin=/usr/bin/dolphin --app PCManFM=/usr/bin/pcmanfm --app Thunar=/usr/bin/thunar"
python3 -B tests/bench_dolphin.py build/faro $apps --rondas 6
python3 -B tests/bench_imagenes.py build/faro $apps --rondas 5
```

There is also a profile for PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), still untested. The screenshots are left in `faro-bench-listado` and `faro-bench-imagenes`, inside the system's temporary directory, or wherever `--capturas` indicates. They show the machine's disks in the sidebar: review them before sharing them.

The infographics come from `tools/infografias/datos.json` with `make infografias`, which needs `rsvg-convert` and `ffmpeg`. The figures are copied from the medians of the run and the conclusions are written from them. `generar.py` draws the SVGs and `animar.py` animates them: it grows the bars, counts up the numbers and leaves the last frame identical to the SVG.
