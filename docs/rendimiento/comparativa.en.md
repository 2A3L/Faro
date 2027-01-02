**English** · [中文](comparativa.zh-CN.md) · [हिन्दी](comparativa.hi.md) · [Español](comparativa.md) · [العربية](comparativa.ar.md) · [Français](comparativa.fr.md) · [বাংলা](comparativa.bn.md) · [Português](comparativa.pt-BR.md) · [Русский](comparativa.ru.md) · [Bahasa Indonesia](comparativa.id.md)

# Faro 1.1.1 versus PCManFM, Thunar, Dolphin and rustyfiles · January 2, 2027

The five file managers, on the same machine, the same day and with the same method (each test states its runs): fresh profiles and a virtual X server (Xvfb) at 1440 × 960, without a compositor or GPU, with windows of 1170 × 744. The figures are medians; in square brackets, the minimum and maximum across rounds.

![Opening a folder of 10,000 files](../infografias/apertura.gif)

- Machine: CachyOS x86-64, 20 threads, 6.18 LTS kernel, SDL 3.4.20, Cairo 1.18.6, GdkPixbuf 2.44.8 with glycin 2.2.6, FFmpeg 9.0.2 and bubblewrap 0.13.1. Disks: an NVMe SSD with ext4, and tmpfs.
- Faro 1.1.1 · SHA-256 `b0e1b8702aff18ca63ca9046d75778b4537c5d594480e5a55e4cf70e6d0e2f7a` · 5,348,496 bytes. It is the local `make` build, with debug symbols; the released one is compiled from the same source code and has no symbols (`strip`): about 4.3 MB.
- PCManFM 1.4.0 (GTK 3, LXDE) · `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`.
- Thunar 4.20.10 (GTK 3, Xfce) with tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`.
- Dolphin 26.08.3 with kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`.
- [rustyfiles](https://github.com/gelenmedya/rustyfiles) 1.3.5 for Linux x86-64 · AppImage `fd18258de50565f97e1404b0da839b9158c31ed64d4e78282a43f6ff250cd618` · executable inside it `a5cfbad26b84cf33f56e0c11a903888db4f16d08ac8c184e2a3d8e521849a7ed`.

## Where Faro does not win

- **Copying from the window.** In the medians of three rounds, with heavily overlapping ranges, Faro was the slowest of the five with 150 files of 22 MiB until they were on disk (40.7 s), and with 10,000 small files it only beat rustyfiles. Faro secures each file with `fsync`; PCManFM, Thunar and Dolphin do not.
- **CPU per thumbnail.** Thunar (23 ms) and Dolphin (25 ms) spent less than Faro (27 ms).
- **Second visit to the photos.** Faro does not store thumbnails on disk: 640 ms of CPU, compared with 222 for Dolphin, 264 for Thunar and 341 for rustyfiles.
- **Searching in subfolders.** This test does not tell Faro apart from rustyfiles (230 and 232 ms, with overlapping ranges): about 207 ms are the wait and the keystrokes, and Faro already walks the tree during that wait. In another run on the same day rustyfiles was ahead (231 versus 249 ms). In addition, Faro cuts off the search at 100,000 entries.
- **A folder that keeps changing.** rustyfiles and Dolphin spent less CPU during the renames, although Dolphin was not yet showing the new names. PCManFM and Thunar showed a new file sooner.
- **PgDn.** Dolphin responded sooner than Faro (a median of 5.9 versus 8.5 ms, with overlapping ranges).

## How it is measured

- **Own group.** Each file manager runs in its own control group (`systemd-run --user --scope`) with a private D-Bus bus inside. CPU and memory include the processes that detach from its tree, such as Dolphin's `kioworker` processes, and the services it activates: `tumblerd` and `xfconfd` in Thunar, and the `glycin` loaders in PCManFM and Thunar.
- **rustyfiles** is a downloaded binary: it was only run inside `bubblewrap`, without network and without a D-Bus bus within its reach. Inside, it sees `/usr` and `/etc` read-only, its extracted AppImage, the test's temporary folder and the Xvfb socket. Its memory figures include the two `bubblewrap` processes. Without a GPU it draws with llvmpipe, which costs it time, CPU and memory: **its figures do not hold for a desktop with a GPU**.
- **Session services.** Before the stopwatch starts, the bus launches what a desktop already has running: the portals and the accessibility bus. Their startup and memory are not counted; the CPU they spend afterwards serving the file manager is.
- **Memory.** PSS: the private memory plus its share of the shared memory. It is the sum of the live processes in the group.
- **Profiles.** Icon view and thumbnails of local files with no size limit; the icon size is the factory default. For daily use, the Plasma welcome screen, which opened on top of the search, was disabled in Dolphin's profile; it did not appear in the other tests. The configuration is in `tests/bench_apps.py`.

## Opening a folder

Six rounds per cell with `tests/bench_dolphin.py`, alternating the order. They are folders of empty text files on tmpfs. **Visible** is the time until the first two names and the total number of files can be seen; **CPU** is what was spent up to that frame. RSS is that of the window process.

| Files | File manager | Visible (ms) | CPU to open (ms) | Group PSS (MiB) | Window RSS (MiB) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro | 49 [46–54] | 43 [39–46] | 18.4 | 37.3 |
| 100 | PCManFM | 107 [93–282] | 144 [122–161] | 41.0 | 51.5 |
| 100 | Thunar | 192 [170–295] | 221 [190–243] | 74.2 | 52.6 |
| 100 | Dolphin | 251 [214–612] | 222 [189–248] | 97.7 | 115.3 |
| 100 | rustyfiles | 326 [309–1363] | 436 [400–541] | 194.0 | 242.8 |
| 1,000 | Faro | 52 [49–161] | 47 [44–62] | 18.2 | 37.6 |
| 1,000 | PCManFM | 113 [99–1077] | 158 [142–179] | 41.7 | 52.5 |
| 1,000 | Thunar | 208 [175–380] | 260 [223–295] | 76.2 | 55.7 |
| 1,000 | Dolphin | 253 [226–712] | 252 [230–262] | 98.6 | 116.3 |
| 1,000 | rustyfiles | 363 [308–5048] | 457 [404–473] | 191.4 | 241.2 |
| 10,000 | Faro | 59 [48–410] | 60 [53–74] | 20.8 | 40.3 |
| 10,000 | PCManFM | 291 [284–329] | 343 [334–372] | 48.1 | 59.5 |
| 10,000 | Thunar | 488 [468–1107] | 609 [579–630] | 105.4 | 84.3 |
| 10,000 | Dolphin | 299 [287–3375] | 562 [554–594] | 108.2 | 125.3 |
| 10,000 | rustyfiles | 318 [305–1392] | 430 [414–516] | 195.1 | 245.1 |
| 100,000 | Faro | 134 [125–248] | 155 [142–169] | 47.0 | 66.2 |
| 100,000 | PCManFM | 2197 [2116–2470] | 2226 [2170–2355] | 121.6 | 132.7 |
| 100,000 | Thunar | 3777 [3640–4486] | 4196 [4150–4322] | 384.6 | 363.4 |
| 100,000 | Dolphin | 928 [881–3928] | 3756 [3691–3818] | 197.1 | 214.6 |
| 100,000 | rustyfiles | 331 [309–1114] | 542 [502–704] | 214.5 | 264.7 |

The isolated maximums of **Visible** are very slow one-off rounds; the median leaves them out. With 10,000 files, Faro showed the folder 4.9 times faster than PCManFM, the next one, with 17% of its CPU and 43% of its memory.

**At idle**, during 1.5 s after opening, Faro spent at most 1 ms of CPU. PCManFM and Dolphin, 0 or 1 ms; Thunar, 0 ms except for one round of 33 ms; rustyfiles, from 1 to 4 ms in all of them.

## Photo thumbnails

Five rounds per file manager with `tests/bench_imagenes.py`, alternating the order, plus a warm-up round that is not counted. The folder has 48 JPEGs of 4000 × 3000 (92 MiB), with noise so that they weigh as much as photos, and without an EXIF thumbnail. **Complete** is the last change in the window before two seconds without changes. The CPU is that of the whole session up to then, startup included.

![Thumbnails of 48 photos](../infografias/miniaturas.gif)

| File manager | In view | Complete (ms) | CPU (ms) | CPU per thumbnail | Group PSS (MiB) | Processes | CPU on the second visit (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro | 24 | 507 [506–507] | 654 [615–817] | 27 ms | 29.1 [26.8–33.1] | 1 | 640 |
| PCManFM | 48 | 5818 [5367–5957] | 5979 [5473–6132] | 125 ms | 42.8 [41.3–43.1] | 7 | 5547 |
| Thunar | 48 | 1024 [1007–1074] | 1092 [1060–1176] | 23 ms | 78.9 [78.5–79.0] | 12 | 264 |
| Dolphin | 48 | 611 [606–664] | 1190 [1132–1416] | 25 ms | 132.3 [131.7–132.7] | 8 | 222 |
| rustyfiles | 16 | 572 [552–586] | 1417 [1363–1481] | 89 ms | 184.2 [183.6–198.6] | 4 | 341 |

Each one shows a different number of thumbnails with its factory default icon, so **neither the time nor the memory is for equal work**; that is why CPU per thumbnail is what is compared. In rustyfiles that figure also carries its startup without a GPU spread over only 16 photos. The second visit reopens the same profile and is a single round.

## Copying from the window

Three rounds with `tests/bench_copia_ventana.py`, alternating the order. On ext4, on the NVMe, with the source in the system cache. In each file manager a folder is copied with **Ctrl + A**, **Ctrl + C**, **Ctrl + L** to the destination and **Ctrl + V**. **Visible** is until all the files are there with their final name and size. **On disk** is until, in addition, a `sync` returns. Faro does `fsync` on each file before publishing it; PCManFM, Thunar and Dolphin do not, so their visible figure leaves data only in memory: **compare the “On disk” column**. rustyfiles does one `fsync` per file according to its code (`crates/rf-linux/src/ops.rs`).

| File manager | 10,000 × 4 KiB: visible (s) | 10,000 × 4 KiB: on disk (s) | 150 × 22 MiB: visible (s) | 150 × 22 MiB: on disk (s) |
| --- | ---: | ---: | ---: | ---: |
| Faro | 3.8 [1.4–23.5] | 3.9 [1.4–23.5] | 36.2 [30.8–42.2] | 40.7 [31.4–70.0] |
| PCManFM | 0.3 [0.3–0.4] | 0.3 [0.3–0.4] | 0.7 [0.7–17.5] | 21.1 [16.9–38.9] |
| Thunar | 1.0 [1.0–1.3] | 1.1 [1.0–2.7] | 7.0 [2.0–9.8] | 30.7 [25.0–36.9] |
| Dolphin | 1.4 [1.4–1.7] | 1.4 [1.4–1.8] | 16.0 [15.3–18.7] | 32.7 [32.0–42.7] |
| rustyfiles | 6.7 [6.6–26.5] | 6.8 [6.6–26.5] | 36.2 [17.2–43.5] | 39.0 [17.2–51.2] |

They are medians of only three rounds and the ranges are very wide. With the large files, Faro's on-disk range overlaps those of the other four, PCManFM included; with the small ones, those of Thunar, Dolphin and rustyfiles. They are not enough to establish an order. The machine had a load of 2.6 to 7.7. The names and sizes of all the files were checked, and the content of three per copy.

### The copy engine versus `cp`

An earlier run, without a window, with `tests/bench_copia.py` and Faro 1.1.0 plus the copy with grouped `fsync` that 1.1.1 releases (SHA-256 `8dbfe752637f81632e7705e5a3da70a3eb0195b69164ba35a8bfb39bc9eca0ba`). Medians of three rounds. Do not compare its times with those of the previous table.

Before publishing a copy, Faro secures each file to disk with `fsync`. Up to 1.1.0 it did so one at a time; now it starts the writeback and secures them in groups of 32. `cp` secures nothing, so the comparable thing is `cp` followed by `sync`.

| Case, with the windowless copy engine | Faro | `cp` | `cp` + `sync` |
| --- | ---: | ---: | ---: |
| 10,000 files of 4 KiB in one folder | 1.6 s [1.6–1.8] | 0.15 s [0.14–0.22] | 0.21 s [0.18–0.24] |
| 150 files of 22 MiB | 70.9 s [69.3–72.6] | 25.8 s [19.7–26.5] | 64.2 s [60.9–64.9] |
| One 4 GiB file | 68.3 s [67.6–76.5] | 70.2 s [52.2–88.0] | 85.1 s [71.6–101.3] |
| 20 folders of 1,000 files to the trash | 0.05 s [0.03–0.06] | — | 0.06 s [0.05–0.07] with `gio trash` |

For the 4 GiB file and for the trash the ranges overlap: there is no demonstrated difference. The improvement applies when copying **folders**. If you select many loose files, each one is published separately and waits for its own `fsync`.

## Daily use

Five rounds with `tests/bench_uso.py`, on ext4, in three runs on the same day: scrolling, tabs and preview in one; search in another, and the changing folder in another. Each time goes from the key press, sent without the pause that xdotool adds by default, to the change on screen. In the search, all of them wait 0.2 s between the shortcut and the text, and that wait is included. For the search and for the new file, up to the first frame in which the OCR reads the name. The duration of each frame is not measured.

| Test | Faro | PCManFM | Thunar | Dolphin | rustyfiles |
| --- | ---: | ---: | ---: | ---: | ---: |
| **PgDn** in 10,000 files (ms) | 8.5 [4.7–12.1] | 14.3 [4.2–28.5] | 13.9 [8.2–56.5] | 5.9 [4.2–9.9] | 21.0 [7.6–28.4] |
| New tab over 10,000 files (ms) | 27 [22–38] | 184 [173–242] | 321 [307–407] | 130 [117–177] | 132 [96–150] ¹ |
| Memory with 1 tab (MiB) | 22.1 [20.9–22.3] | 49.7 [49.5–49.8] | 106.0 [106.0–106.5] | 113.6 [112.1–113.9] | 174.9 [158.5–196.3] |
| Memory with 6 tabs (MiB) | 36.7 [35.6–36.9] | 67.9 [67.7–68.0] | 119.8 [119.3–119.8] | 131.4 [130.1–131.9] | 175.4 [158.8–197.0] ¹ |
| Preview of a 12 MP JPEG with **Space** (ms) | 78 [78–85] | none ² | none ² | none ² | 280 [276–285] |
| Search in subfolders among 100,000 files (ms) | 230 [218–235] ³ | 803 [753–1030] ⁴ | 483 [463–516] | 1745 [1486–42649] ⁶ | 232 [230–240] |
| 5 s with 1,000 renames per second: CPU (ms) | 602 [589–696] | 4887 [4870–4917] ⁵ | 1910 [1513–2234] | 518 [444–617] ⁵ | 273 [202–310] |
| Seeing a new file one second later (ms) | 170 [162–224] | 25 [23–40] | 37 [35–46] | 746 [738–769] | 166 [162–170] |

1. rustyfiles opens **Home** in the new tab, not the current folder: neither its time nor its memory with six tabs is comparable.
2. In PCManFM and Thunar, **Space** opens the file with the default application; in Dolphin it activates selection mode.
3. **Faro stops the search at 100,000 entries** and warns that the results are partial. The tree has 100,000 files in 100 folders, and the one searched for appeared before the limit. The others did not warn of any limit.
4. PCManFM has no search bar: libfm's `search://` address was typed into the path bar, and its time includes typing it.
5. One second after the renames, PCManFM and Dolphin were still showing the previous names. In one Thunar round there was only time for 4,326 renames.
6. Dolphin took more than 40 s in one round of each of the two search runs. In the other run, whose medians are not in the table, Faro took 6.6 s and PCManFM 7.1 s in one round. The table uses the run devoted only to search. The load at the end of the slow rounds was 8.8 and 11.2.

## Libraries and size on disk

Shared libraries loaded in the window process with the 48 photos open; those of its helpers do not count. For the three system file managers, the installed size is what `pacman` declares for the listed packages, converted to MB and **without their dependencies** (GTK, Qt, KDE), so it does not measure what it costs to install each one from scratch.

| File manager | Libraries | Executable | Installed |
| --- | ---: | ---: | --- |
| Faro | 55 | 4.3 MB | 4.3 MB: the executable with `strip` |
| PCManFM | 84 | 0.27 MB | 6.3 MB: `pcmanfm`, `libfm` and `libfm-gtk3` |
| Thunar | 91 | 1.0 MB | 11.1 MB: `thunar` and `tumbler` |
| Dolphin | 273 | 1.5 MB | 25.4 MB: `dolphin` and `kio-extras` |
| rustyfiles | 64 | 103.9 MB | 37.5 MB the AppImage (37,497,336 bytes); 104 MB extracted |

![Faro in figures](../infografias/resumen.gif)

## Windows

There are no figures for Faro on Windows because Faro does not run on Windows: it is written for Linux x86-64 and calls its kernel directly. Under WSL2 one would be measuring Linux inside a virtual machine, which is not comparable with Windows file managers. rustyfiles publishes its figures on Windows 11, which uses a different copy engine; here only its Linux version was measured.

## Limitations

- Synthetic photos without an EXIF thumbnail. With camera photos, other file managers can use the embedded thumbnail.
- Warm system caches. Reading from a cold disk is not measured.
- “On disk” uses `sync`, which flushes everything pending on the machine, not just the copy: it carries the writes of other programs. In one round, Faro finished copying at 42.2 s and `sync` did not return until 70.0 s.
- Xvfb without a GPU or compositor. On a Wayland desktop, KWin or another compositor is involved.
- During the run there were other processes active on the machine. The rounds alternate the order; absolute times may vary from one run to another.
- PCManFM-Qt was not measured: its `libfm-qt` library could not be downloaded without upgrading the whole system.
- Faro decodes sequential JPEGs with up to four scans, in RGB or grayscale, in its own process. Progressive, CMYK and incomplete ones still go through glycin, sandboxed.

## How to reproduce it

You need Python 3, Pillow, Tesseract with Spanish language data, Xvfb, xauth, xdotool, dbus-run-session, `gdbus`, `bubblewrap`, a systemd user service manager and the file managers.

```sh
make
# "--appimage-extract" runs the downloaded AppImage: do it inside bubblewrap and without network.
# rf-in contains only the AppImage. This is how it was extracted for this measurement.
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

`bench_copia_ventana.py`, `bench_uso.py` and `bench_copia.py` write to `~/.cache` and need about 10 GiB free.

There is also a profile for PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), still untested. The screenshots show the machine's disks in the sidebar: review them before sharing them.

The infographics come from `tools/infografias/datos.json` with `make infografias`, which needs `rsvg-convert` and `ffmpeg`. The figures are copied from the medians of the run and the conclusions are written from them. `generar.py` draws the SVGs and `animar.py` animates them: it grows the bars, counts up the numbers and leaves the last frame identical to the SVG.
