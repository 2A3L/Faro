**English** · [中文](dolphin.zh-CN.md) · [हिन्दी](dolphin.hi.md) · [Español](dolphin.md) · [العربية](dolphin.ar.md) · [Français](dolphin.fr.md) · [বাংলা](dolphin.bn.md) · [Português](dolphin.pt-BR.md) · [Русский](dolphin.ru.md) · [Bahasa Indonesia](dolphin.id.md)

# Faro and Dolphin on the same machine

## Faro 0.2.2 and Dolphin 26.08.3

Medians from December 12, 2026. With 10,000 files, Faro 0.2.2 used **59.22 MiB less proportional memory** than Dolphin, a reduction of 78.6%. Faro's PSS ranged between 16.08 and 16.19 MiB and Dolphin's between 75.29 and 75.42 MiB.

| Files | Application | PSS (MiB) | RSS (MiB) | Initial CPU (ms) | Idle CPU | Visible (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.2 | 13.20 | 34.36 | 30 | 0% | 46.02 |
| 100 | Dolphin | 65.47 | 116.88 | 170 | 0% | 224.48 |
| 10,000 | Faro 0.2.2 | 16.14 | 37.36 | 40 | 0% | 44.84 |
| 10,000 | Dolphin | 75.36 | 126.62 | 525 | 0% | 294.17 |

The SHA-256 of Faro 0.2.2 was `b720806d681dc800d9ac067109d27b0379764256486fb068a5485c7712dfa624`. The same Dolphin executable was used in both runs.

## Before the changes · Faro 0.2.1 and Dolphin 26.08.3

Medians from December 12, 2026. With 10,000 files, the difference between medians was **58.19 MiB of PSS** in Faro's favor, 78.5% less. Faro's four processes occupied between 15.28 and 16.03 MiB of proportional memory and Dolphin's four between 73.88 and 75.44 MiB.

| Files | Application | PSS (MiB) | RSS (MiB) | Initial CPU (ms) | Idle CPU | Visible (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.1 | 13.05 | 34.36 | 30 | 0% | 52.12 |
| 100 | Dolphin | 64.11 | 116.27 | 180 | 0% | 241.75 |
| 10,000 | Faro 0.2.1 | 15.97 | 37.20 | 45 | 0% | 49.69 |
| 10,000 | Dolphin | 74.16 | 126.37 | 525 | 0% | 304.08 |

SHA-256 fingerprints of the measured executables

- Faro 0.2.1, revision `d427749` · `df5e72db6f6e49999698ff71ec7b4e7067b830d6d927aa87275d8d3277313f8b`
- Dolphin 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`

## Method

We used CachyOS x86-64 and Dolphin 26.08.3. Each run contains 16 new processes, four per application and folder size. The rounds reverse both the order of the sizes and that of the applications at each size. There are also four calibration processes per run. The profiles are temporary and the D-Bus session is isolated. The 1170 × 744 pixel windows start in icon view on a 1440 × 960 Xvfb, without a compositor. Both applications read the same folders with 100 or 10,000 empty text files on tmpfs, created in reverse order. The system caches are kept warm.

- **Visible** measures from before starting the process until the names ALFA.txt and BETA.txt and the total counter appear together. Calibration locates or checks the crops with OCR outside the timed interval. During the rounds, pixels are compared approximately every 2 ms. Position and size, the PID that owns the window, the SHA-256 of `/proc/PID/exe`, the graphics library and the persistence of the content are checked.
- **Initial CPU** adds up the user and kernel time of all the process's threads up to that same frame. It can exceed wall-clock time because of work done in parallel. It is measured in `/proc/PID/stat` with a resolution of 10 ms per counter.
- **Idle CPU** uses the difference between counters after waiting 0.8 s and over about 1.5 s. 100% equals one core. A zero indicates that no increment was observed at that resolution.
- **PSS** divides shared memory among processes. **RSS** counts it in full for each process. Both come from three readings of `/proc/PID/smaps_rollup` spaced 0.5 s apart. The median is taken for each process and then the median across rounds.

The figures cover the window process. Auxiliary services, the GPU, KWin, personal configuration, cold disk reads, real thumbnails and network operations are left out. Shared pages and the load from other programs can change the results. Compare the two applications within each run.

## How to repeat it

You need Python 3, Pillow, Tesseract with Spanish language data, Xvfb, xauth, xdotool, dbus-run-session, a systemd user service manager and the applications.

```sh
python3 -B tests/bench_dolphin.py build/faro --app Dolphin=/usr/bin/dolphin --rondas 4
```

Without `--app` it compares with Dolphin. It accepts several `--app Nombre=ruta`; there is a specific profile for Dolphin, PCManFM-Qt, PCManFM and Thunar (`tests/bench_apps.py`). The calibration screenshots are left in `faro-bench-listado`, inside the system's temporary directory.

The current harness does not measure the same way as the runs above, so its figures cannot be compared with them:

- Each process runs in its own control group, with a private D-Bus bus inside. The CPU is that of the whole group, with the services the application activates: Dolphin's `kioworker` processes, Thunar's `tumblerd` and `xfconfd`, etc.
- Before the stopwatch starts, that bus launches what a desktop already has running: the portals (`xdg-desktop-portal`, the document portal and the permission portal) and the accessibility bus. Their startup and memory are not counted; the CPU they spend afterwards serving the application is.
- In addition to the PSS and RSS of the window process, `pss_grupo_MiB` adds up the PSS of the rest of the group. `comm` lists the measured processes and `servicios_sesion` the services excluded from the count.
- The two names and the total are located by OCR anywhere in the window, without fixed positions per application.
