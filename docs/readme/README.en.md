**English** · [中文](README.zh-CN.md) · [हिन्दी](README.hi.md) · [Español](../../README.md) · [العربية](README.ar.md) · [Français](README.fr.md) · [বাংলা](README.bn.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Bahasa Indonesia](README.id.md)

# Faro 1.1.1

A file manager for Linux x86-64, written in NASM assembly, with disk management in C and an image viewer in Rust in the same executable. It opens a folder of 10,000 files in about 60 ms and takes up about 20 MiB of memory. It has tabs, dual pane, an image gallery with subfolders, a built-in viewer, search in subfolders, and undo.

The interface, the “light client”, uses SDL3 for the window and input, Cairo for drawing, and Pango for text. It runs on native Wayland, through shared memory, and on X11 with a CPU surface. GIO takes care of file associations, volumes, and the trash.

![Faro in figures: 4.3 MB executable, opens 10,000 files in 59 ms, reads more than 20 image formats and loads 55 libraries, compared with 64 for rustyfiles, 84 for PCManFM, 91 for Thunar, and 273 for Dolphin](../infografias/resumen.gif)

**Contents:** [Why Faro](#why-faro) · [What you can do](#what-you-can-do) · [Formats](#formats) · [Measured resource use](#measured-resource-use) · [Build and install](#build-and-install) · [Documentation](#documentation)

## Why Faro

- **It opens folders fast and uses little memory.** With 10,000 files it showed the contents in 59 ms, 4.9 times faster than PCManFM, the next of the five file managers measured, and took up 21 MiB, less than half of what PCManFM did. The figures are [further below](#measured-resource-use).
- **It makes thumbnails with little memory.** Each thumbnail of a 12-megapixel photo costs 27 ms of CPU, somewhat more than in Thunar (23 ms) and Dolphin (25 ms); PCManFM spends 125 ms and rustyfiles, without a GPU, 89 ms. With its 24 thumbnails in view, Faro takes up 29 MiB in a single process; the others, with 16 or 48, from 43 to 184 MiB. JPEGs are decoded already scaled down, without decoding the full-size photo.
- **Images are viewed inside the file manager.** It has a viewer and a [gallery](../guia/guia.en.md#image-gallery) that also gathers the photos from subfolders. You can delete, copy, or rename without leaving them. It reads more than 20 image formats, camera RAW included. See the [format table](#formats).
- **It isolates the readers of the riskiest formats.** PDF, video, SVG, AVIF, HEIC, JPEG XL, PSD, and JPEG 2000 are opened with `ffmpeg` or `pdftoppm` inside `bubblewrap`, an environment isolated from the rest of the system. There they have no network, receive only the file, and work with memory, CPU, and time limits. The rest is read by Rust code with size caps.
- **It does not overwrite your files.** A copy never replaces a file that already exists. Undo checks that the item is still the same before touching it. The trash asks for confirmation. See [Data protection](../guia/guia.en.md#data-protection-and-limits).
- **It is a single 4.3 MB executable** that does not need GTK, Qt, or the KDE libraries. Once open it has 55 shared libraries loaded, compared with 64 for rustyfiles, 84 for PCManFM, 91 for Thunar, and 273 for Dolphin.
- **Nothing leaves your computer.** It contains no network code, telemetry, or accounts. The [visit](../guia/guia.en.md#visits) history is saved in your home folder and you can pause or delete it.

**Limitations.** It only works on Linux x86-64. It does not expose its controls to screen readers (AT-SPI); for them a separate [GTK interface](../desarrollo/desarrollo.en.md#compatibility) is kept. It does not browse network resources (SMB, SFTP) or inside compressed files. It does not save thumbnails to disk. **Open Terminal Here** uses Konsole.

## What you can do

- Navigate with tabs (up to eight) and split each one into two panes to copy between folders. See [Working with two folders](../guia/guia.en.md#working-with-two-folders).
- View photos in the [viewer](../guia/guia.en.md#view-images), with zoom, rotation, and full screen, or all together in the [gallery](../guia/guia.en.md#image-gallery), with a subfolder depth limit.
- Filter the folder or [search in subfolders](../guia/guia.en.md#search-and-customize) ignoring case and accents, and jump to a file by typing its initial.
- Copy, move, rename, and send to the trash, with progress, cancellation, and [undo](../guia/guia.en.md#transfers-and-undo). Exchange files with other applications through drag and drop and the clipboard.
- See where you spend your time in [Visits](../guia/guia.en.md#visits) and [Recent](../guia/guia.en.md#visits), save [shortcuts](../guia/guia.en.md#shortcuts) and favorites, and [mount, unmount, and repair disks](../guia/guia.en.md#disks) from **Computer**.
- Choose a light or dark theme, four accent colors, three densities, and five icon sizes. Everything can also be operated with the [keyboard](../guia/guia.en.md#keyboard-and-mouse).
- Use Faro in any of the ten most spoken [languages](../guia/guia.en.md#languages) in the world. It starts in the system language and can be changed from the menu.

## Formats

| Format | In the Faro viewer | Thumbnail in the folder |
| --- | --- | --- |
| JPEG | Rust | Rust, decoded already scaled down (from 1/2 to 1/8) |
| PNG, WebP | Rust, also animated WebP | GdkPixbuf, static WebP only |
| Animated GIF, BMP, TIFF, ICO | Rust | Isolated FFmpeg |
| QOI, DDS (DXT1, DXT3, and DXT5), HDR, OpenEXR | Rust. HDR and OpenEXR are clipped to the visible range, in sRGB | Isolated FFmpeg |
| PNM: PBM, PGM, PPM, and PAM | Rust | Isolated FFmpeg; `.pnm` files, Rust |
| Targa | Rust | Rust |
| Camera RAW: DNG, CR2, CR3, NEF, ARW, RAF, ORF, RW2, PEF, and 17 more extensions | The JPEG preview stored by the camera, read in Rust. Faro does not develop the sensor data | The smallest preview that fills the cell, read in Rust |
| SVG, SVGZ | librsvg in isolated FFmpeg, at 2048 px, with the system fonts | Same, at 256 px |
| AVIF, HEIC, HEIF, JPEG XL, PSD, JPEG 2000 | Isolated FFmpeg | Isolated FFmpeg |
| PDF | System application | First page, with isolated `pdftoppm` |
| Video: MP4, MOV, M4V, 3GP, MKV, WebM, AVI, OGV, MPEG, MTS, M2TS, FLV, and WMV | System application | First frame, with isolated FFmpeg |
| Text | System application | 12-line excerpt in **Details** |

“Isolated” means inside `bubblewrap`, without network and with resource limits. If a file exceeds the size limits of the [viewer](../guia/guia.en.md#view-images) or of the [thumbnails](../guia/guia.en.md#data-protection-and-limits), isolation is not available, or the reader is missing, the file type icon is shown. The viewer does not edit images.

## Measured resource use

![Opening a folder of 10,000 files: Faro takes 59 ms, PCManFM 291 ms, Dolphin 299 ms, rustyfiles 318 ms, and Thunar 488 ms](../infografias/apertura.gif)

Faro 1.1.1, PCManFM 1.4.0, Thunar 4.20.10, Dolphin 26.08.3, and rustyfiles 1.3.5 were measured on the same computer on January 2, 2027, in a single run, on a virtual X server (Xvfb) without a GPU, with fresh profiles and a 1170 × 744 window. The lack of a GPU puts rustyfiles at a disadvantage. The figures are medians of six rounds for opening folders and of five for thumbnails. Each file manager runs in its own control group (cgroup), and everything that starts up for it is counted, such as Dolphin’s `kioworker` processes or Thunar’s `tumblerd`.

Faro does not win at everything: **when copying from the window it had the worst median of the five with large files** and only beat rustyfiles with 10,000 small ones (Faro secures each file to disk; PCManFM, Thunar, and Dolphin do not). They are medians of three rounds with overlapping ranges, also with PCManFM on the large files. The method, the ranges, and the rest of the tests are in [docs/rendimiento/comparativa.en.md](../rendimiento/comparativa.en.md).

![Thumbnails of 48 photos: CPU per thumbnail, Thunar 23 ms, Dolphin 25 ms, Faro 27 ms, rustyfiles 89 ms, and PCManFM 125 ms; Faro takes up 29.1 MiB in one process](../infografias/miniaturas.gif)

## Build and install

On CachyOS and Arch, you need NASM, Make, GCC, Rust ≥ 1.85 with Cargo, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, libX11, Cairo, Pango, GLib/GIO ≥ 2.72, SQLite ≥ 3.38, and GdkPixbuf. The `rsvg-convert` command from librsvg converts icons to PNG during the build. Resources are embedded in the executable. The first build downloads the Rust libraries pinned in `visor/Cargo.lock`. Python generates language catalogs and runs the tests. `openat2` is used to drop files into subfolders and operate on search results’ descendants. If the kernel does not allow restricted resolution, the operation is rejected.

```sh
make -j
./build/faro .
make install
```

The disk menu uses UDisks2 and the desktop’s Polkit authorization agent. NTFS checks and repairs require the `ntfs-3g` utilities.
Thumbnails and the viewer for the isolated formats require `bubblewrap` and `ffmpeg` with librsvg; for PDFs, Poppler’s `pdftoppm`. Without them, those files are shown with their icon and the viewer warns that it cannot open them.

The per-user installation replaces the executable at `~/.local/bin/faro` and updates the menu entry and its icon. It does not modify the default application or the favorites file. If there were open windows, start another to use the new executable. `make uninstall` removes the three installed files and keeps the favorites.

So that other KDE applications open folders with Faro and use its file chooser, see the [KDE integration](../desarrollo/desarrollo.en.md#faro-integration-with-the-kde-desktop).

## Documentation

- [User guide](../guia/guia.en.md): opening, viewing images, tabs and panes, keyboard shortcuts, languages, and data protection.
- [Development](../desarrollo/desarrollo.en.md): the GTK interface, the KDE integration, the tests, how to measure, and a map of the code.
- [Faro versus PCManFM, Thunar, Dolphin, and rustyfiles](../rendimiento/comparativa.en.md): versions, method, figures with their range, limits of the comparison, and how to repeat it.
- [Previous measurements](../rendimiento/historial.en.md): Faro 0.2.x compared with Dolphin, compared with Faro’s GTK variant, and during the migration to SDL3.
- [Changes](../changelog/CHANGELOG.en.md): what each version brings.
- [Infographics](../infografias/): the GIFs in this document. `make infografias` regenerates them with [tools/infografias](../../tools/infografias/) from `datos.json`.
- Inside Faro, **F1** opens the Hotkeys & Gestures guide, with a page for the viewer and the gallery.
