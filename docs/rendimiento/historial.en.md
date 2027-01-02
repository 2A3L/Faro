**English** · [中文](historial.zh-CN.md) · [हिन्दी](historial.hi.md) · [Español](historial.md) · [العربية](historial.ar.md) · [Français](historial.fr.md) · [বাংলা](historial.bn.md) · [Português](historial.pt-BR.md) · [Русский](historial.ru.md) · [Bahasa Indonesia](historial.id.md)

# Previous measurements · Faro 0.2.x

Measurements from December 12, 2026, prior to the [current comparison](comparativa.en.md). They are kept as a record; the current figures are in that comparison. They use a different method from the current one, described in [How it is measured](comparativa.en.md#how-it-is-measured), so their figures are not comparable with those of that comparison.

## Faro and Dolphin on the same machine

### Faro 0.2.2 and Dolphin 26.08.3

Medians from December 12, 2026. With 10,000 files, Faro 0.2.2 used **59.22 MiB less proportional memory** than Dolphin, a reduction of 78.6%. Faro's PSS ranged between 16.08 and 16.19 MiB and Dolphin's between 75.29 and 75.42 MiB.

| Files | Application | PSS (MiB) | RSS (MiB) | Initial CPU (ms) | Idle CPU | Visible (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.2 | 13.20 | 34.36 | 30 | 0% | 46.02 |
| 100 | Dolphin | 65.47 | 116.88 | 170 | 0% | 224.48 |
| 10,000 | Faro 0.2.2 | 16.14 | 37.36 | 40 | 0% | 44.84 |
| 10,000 | Dolphin | 75.36 | 126.62 | 525 | 0% | 294.17 |

The SHA-256 of Faro 0.2.2 was `b720806d681dc800d9ac067109d27b0379764256486fb068a5485c7712dfa624`. The same Dolphin executable was used in both runs.

### Before the changes · Faro 0.2.1 and Dolphin 26.08.3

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

### Method

We used CachyOS x86-64 and Dolphin 26.08.3. Each run contains 16 new processes, four per application and folder size. The rounds reverse both the order of the sizes and that of the applications at each size. There are also four calibration processes per run. The profiles are temporary and the D-Bus session is isolated. The 1170 × 744 pixel windows start in icon view on a 1440 × 960 Xvfb, without a compositor. Both applications read the same folders with 100 or 10,000 empty text files on tmpfs, created in reverse order. The system caches are kept warm.

- **Visible** measures from before starting the process until the names ALFA.txt and BETA.txt and the total counter appear together. Calibration locates or checks the crops with OCR outside the timed interval. During the rounds, pixels are compared approximately every 2 ms. Position and size, the PID that owns the window, the SHA-256 of `/proc/PID/exe`, the graphics library and the persistence of the content are checked.
- **Initial CPU** adds up the user and kernel time of all the process's threads up to that same frame. It can exceed wall-clock time because of work done in parallel. It is measured in `/proc/PID/stat` with a resolution of 10 ms per counter.
- **Idle CPU** uses the difference between counters after waiting 0.8 s and over about 1.5 s. 100% equals one core. A zero indicates that no increment was observed at that resolution.
- **PSS** divides shared memory among processes. **RSS** counts it in full for each process. Both come from three readings of `/proc/PID/smaps_rollup` spaced 0.5 s apart. The median is taken for each process and then the median across rounds.

The figures cover the window process. Auxiliary services, the GPU, KWin, personal configuration, cold disk reads, real thumbnails and network operations are left out. Shared pages and the load from other programs can change the results. Compare the two applications within each run.

## Faro performance · December 12, 2026

Measurements of Faro 0.2.1 against its own variants.

### Faro 0.2.1 with tabs and dual pane

With 10,000 files, Faro 0.2.1 used **18.91 MiB of proportional memory (PSS)**. The new features added 0.28 MiB compared with the previous lightweight version in that test. The variation between rounds of the two SDL3 clients overlaps. The times do not allow us to state that one is faster than the other. Both GTK variants took longer and occupied more memory in all eight rounds with 10,000 files.

Medians of 64 runs on Xvfb, eight per row. We alternated the order of the four clients at each folder size. The Startup and Enter times include the exact file counter on screen. Times are in milliseconds and memory in MiB.

| Files | Variant | Startup | Enter | Filter | RSS | PSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.1 | 58.03 | 8.18 | 4.31 | 34.41 | 15.96 |
| 100 | SDL3 `b6679d8` | 56.45 | 10.58 | 4.30 | 34.25 | 15.86 |
| 100 | GTK 4 with Cairo | 207.51 | 34.61 | 14.57 | 177.70 | 130.44 |
| 100 | GTK 4 without GL or Vulkan | 138.46 | 35.17 | 21.33 | 59.78 | 35.14 |
| 10,000 | Faro 0.2.1 | 54.27 | 24.30 | 4.40 | 37.35 | 18.91 |
| 10,000 | SDL3 `b6679d8` | 58.98 | 26.40 | 4.36 | 37.03 | 18.63 |
| 10,000 | GTK 4 with Cairo | 287.25 | 105.76 | 40.61 | 197.27 | 149.95 |
| 10,000 | GTK 4 without GL or Vulkan | 226.19 | 111.69 | 40.20 | 78.79 | 54.34 |

The main process was measured in a 1170 × 744 window with empty files on tmpfs and warm system caches. Compare rows from the same run. The load on the machine and the distribution of shared pages change between tests.

#### Two folders of 10,000 files

In five cycles within the same process, the two visible panes used a median of **26.46 MiB PSS** and 44.59 MiB RSS. In five two-second idle intervals no CPU ticks were recorded. When the views were closed, the folder monitors went back from six to four and the file descriptors stayed at thirteen. Proportional memory stabilized around 26.5 MiB in the last three cycles and remained above the 16.15 MiB of the control tab at the start. On exit, the process was released.

#### File exchange

Copying via the clipboard was checked in both directions with Dolphin 26.08.3 on virtual KWin. Dragging in both directions was tested on Sway over Wayland and on X11. These tests check interoperability. They do not measure the performance of Dolphin or that of the personal KDE session.

---

### First migration to SDL3, revision `b6679d8`

In the test with 10,000 files, the SDL3 client used **15.18 MiB of proportional memory** compared with 143.05 MiB for the GTK 4 client with Cairo. The additional GTK control with GL and Vulkan disabled used 52.91 MiB. The difference held in all six rounds against both variants.

### Results on isolated X11

Medians of six new processes per row. Each round changed the order of the three clients. There were 36 valid runs, in addition to the calibrations. Times are in milliseconds and memory figures in MiB.

| Files | Variant | Startup | Enter | Filter | RSS | PSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | SDL3 | 46.72 | 8.50 | 4.33 | 34.20 | 14.16 |
| 100 | GTK 4 with Cairo | 150.28 | 27.78 | 11.75 | 177.74 | 126.78 |
| 100 | GTK 4 without GL or Vulkan | 107.01 | 29.25 | 10.55 | 59.95 | 34.36 |
| 10,000 | SDL3 | 46.69 | 20.02 | 4.26 | 36.95 | 15.18 |
| 10,000 | GTK 4 with Cairo | 220.99 | 82.00 | 40.81 | 197.28 | 143.05 |
| 10,000 | GTK 4 without GL or Vulkan | 178.44 | 91.39 | 40.81 | 79.21 | 52.91 |

With 10,000 entries, the six measurements of the lightweight client gave between 43.02 and 51.50 ms for startup, 18.14 and 25.67 ms on entering, and 3.78 and 4.83 ms on filtering. Its RSS ranged between 36.84 and 37.11 MiB and PSS between 15.12 and 18.75 MiB. Proportional memory divides the shared pages among processes and can vary with other applications open.

### Method

- CachyOS x86-64, SDL 3.4.20, GTK 4.24.1. Xvfb at 1440 × 960 with 24-bit color depth and a 1170 × 744 window. Each process opened a clean temporary profile. The test files were empty on a tmpfs and the system caches were kept.
- The Startup and Enter times end when the first two sorted names and the exact total are seen on screen. The reference is calibrated by OCR outside the timed interval. Filtering ends when a single result and its counter are seen. The script also reports when the first name appears.
- Each memory figure uses three samples of the main process taken at idle. Auxiliary services, the complete desktop, real image libraries and cold storage are outside this comparison.
- The 10,000-file functional test also checks the first visible label before moving the focus, on pressing Home and on returning from another folder. A control folder with a single file provides the reference.

### Wayland

In an isolated wlroots compositor on Xvfb with Pixman, the native Wayland client opened a folder, resized, navigated by keyboard and closed with the window button at 100% and at 150%. After navigating in a folder with one file, 14.25 and 21.39 MiB of PSS were observed respectively. The process maps did not contain GTK, Qt, libdecor, GL, LLVM or Vulkan. This check does not measure times on KWin or the consumption of an image gallery.

### Checked executables

| Client | SHA-256 of the executable |
| --- | --- |
| SDL3 from the migration, revision `b6679d8` | `102a9e68683f95de823699b6d6f9c0dc5ba516ff5ec34654fd58afd89e4cda67` |
| Previous GTK, revision `dd30b9a` | `e2adbc5c5b6ca51d69c10a88d00babe744384544a2685694bad2c0836b2d7a85` |

The hashes identify the measured binaries. A build at another path or with other tools may include different debug symbols.
