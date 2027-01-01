**English** · [中文](README.zh-CN.md) · [हिन्दी](README.hi.md) · [Español](README.md) · [العربية](README.ar.md) · [Français](README.fr.md) · [বাংলা](README.bn.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Bahasa Indonesia](README.id.md)

# Faro 1.0.1

A file manager for Linux x86-64, written in NASM assembly, with an image viewer in Rust in the same executable. It opens a folder of 10,000 files in about 70 ms and takes up about 20 MiB of memory. It has tabs, dual pane, an image gallery with subfolders, a built-in viewer, search in subfolders, and undo.

The interface, the “light client”, uses SDL3 for the window and input, Cairo for drawing, and Pango for text. It runs on native Wayland, through shared memory, and on X11 with a CPU surface. GIO takes care of file associations, volumes, and the trash.

![Faro in figures: 4.9 MB executable, opens 10,000 files in 73 ms, reads more than 20 image formats and loads 55 libraries, compared with 84 for PCManFM, 91 for Thunar, and 273 for Dolphin](docs/infografias/resumen.gif)

**Contents:** [Why Faro](#why-faro) · [What you can do](#what-you-can-do) · [Formats](#formats) · [Measured resource use](#measured-resource-use) · [Open](#open) · [Keyboard and mouse](#keyboard-and-mouse) · [Search and customize](#search-and-customize) · [Languages](#languages) · [Transfers and undo](#transfers-and-undo) · [Data protection](#data-protection-and-limits) · [Build and install](#build-and-install) · [Tests](#tests) · [Documentation](#documentation) · [Code](#code)

## Why Faro

- **It opens folders fast and uses little memory.** With 10,000 files it showed the contents in 73 ms, 4.4 times faster than PCManFM, the next of the four file managers measured, and took up 19 MiB, less than half of what PCManFM did. The figures are [further below](#measured-resource-use).
- **It makes thumbnails without waste.** Each thumbnail of a 12-megapixel photo costs 28 ms of CPU, similar to Thunar (26 ms) and Dolphin (29 ms); PCManFM spends 125 ms. With its 24 thumbnails in view, Faro takes up 26.5 MiB in a single process; the others, with 48, from 40 to 119 MiB. JPEGs are decoded already scaled down, without decoding the full-size photo.
- **Images are viewed inside the file manager.** It has a viewer and a [gallery](#image-gallery) that also gathers the photos from subfolders. You can delete, copy, or rename without leaving them. It reads more than 20 image formats, camera RAW included. See the [format table](#formats).
- **It isolates the readers of the riskiest formats.** PDF, video, SVG, AVIF, HEIC, JPEG XL, PSD, and JPEG 2000 are opened with `ffmpeg` or `pdftoppm` inside `bubblewrap`, an environment isolated from the rest of the system. There they have no network, receive only the file, and work with memory, CPU, and time limits. The rest is read by Rust code with size caps.
- **It does not overwrite your files.** A copy never replaces a file that already exists. Undo checks that the item is still the same before touching it. The trash asks for confirmation. See [Data protection](#data-protection-and-limits).
- **It is a single 4.9 MB executable** that does not need GTK, Qt, or the KDE libraries. Once open it has 55 shared libraries loaded, compared with 84 for PCManFM, 91 for Thunar, and 273 for Dolphin.
- **Nothing leaves your computer.** It contains no network code, telemetry, or accounts. The [visit](#visits) history is saved in your home folder and you can pause or delete it.

**Limitations.** It only works on Linux x86-64. It does not expose its controls to screen readers (AT-SPI); for them a separate [GTK interface](#compatibility) is kept. It does not browse network resources (SMB, SFTP) or inside compressed files. It does not save thumbnails to disk. **Open Terminal Here** uses Konsole.

## What you can do

- Navigate with tabs (up to eight) and split each one into two panes to copy between folders. See [Working with two folders](#working-with-two-folders).
- View photos in the [viewer](#view-images), with zoom, rotation, and full screen, or all together in the [gallery](#image-gallery), with a subfolder depth limit.
- Filter the folder or [search in subfolders](#search-and-customize) ignoring case and accents, and jump to a file by typing its initial.
- Copy, move, rename, and send to the trash, with progress, cancellation, and [undo](#transfers-and-undo). Exchange files with other applications through drag and drop and the clipboard.
- See where you spend your time in [Visits](#visits) and [Recent](#visits), save [shortcuts](#shortcuts) and favorites, and mount disks from **Computer**.
- Choose a light or dark theme, four accent colors, three densities, and five icon sizes. Everything can also be operated with the [keyboard](#keyboard-and-mouse).
- Use Faro in any of the ten most spoken [languages](#languages) in the world. It starts in the system language and can be changed from the menu.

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

“Isolated” means inside `bubblewrap`, without network and with resource limits. The viewer accepts files of up to 256 MiB and 100 megapixels. Thumbnails, up to 24 MiB and 36 megapixels; of RAW files only the first 32 MiB are read. Outside those limits, without isolation available, or without the reader installed, the file type icon is shown. The viewer does not edit images.

## Measured resource use

![Opening a folder of 10,000 files: Faro takes 73 ms, PCManFM 322 ms, Dolphin 420 ms, and Thunar 510 ms](docs/infografias/apertura.gif)

Faro 1.0, PCManFM 1.4.0, Thunar 4.20.10, and Dolphin 26.08.3 were measured on the same computer on December 31, 2026, on a virtual X server (Xvfb), with fresh profiles and a 1170 × 744 window. The figures are medians of six rounds for opening folders and of five for thumbnails. Each file manager runs in its own control group (cgroup), and everything that starts up for it is counted, such as Dolphin’s `kioworker` processes or Thunar’s `tumblerd`. The full method and the range of each round are in [docs/comparativa.en.md](docs/comparativa.en.md).

**Opening a folder.** What is measured is the time until the first two names and the total number of files are visible, and the CPU spent up to that moment. Memory is the PSS of all its processes: its own memory plus its share of the memory shared with other programs.

| Files | Measure | Faro | PCManFM | Thunar | Dolphin |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Visible | 54 ms | 139 ms | 206 ms | 392 ms |
| 100 | CPU to open | 43 ms | 158 ms | 239 ms | 238 ms |
| 100 | Memory | 16.0 MiB | 38.5 MiB | 70.5 MiB | 88.6 MiB |
| 10,000 | Visible | 73 ms | 322 ms | 510 ms | 420 ms |
| 10,000 | CPU to open | 66 ms | 372 ms | 652 ms | 597 ms |
| 10,000 | Memory | 19.0 MiB | 46.5 MiB | 102.2 MiB | 98.5 MiB |

At idle, Faro spent 1 ms of CPU every 1.5 s; the others, almost always 0.

![Thumbnails of 48 photos: Faro spends 28 ms of CPU per thumbnail, with 24 in view, 26.5 MiB and one process; Thunar 26 ms with 74.3 MiB; Dolphin 29 ms with 118.7 MiB; PCManFM 125 ms with 39.8 MiB](docs/infografias/miniaturas.gif)

**Thumbnails of 48 12-megapixel JPEG photos**, without a previous cache. Each file manager shows as many as fit with its default icon size, so CPU per thumbnail is compared. Memory is not compared at an equal number of thumbnails: Faro had 24 in view and the others 48.

| Measure | Faro | PCManFM | Thunar | Dolphin |
| --- | ---: | ---: | ---: | ---: |
| Thumbnails in view | 24 | 48 | 48 | 48 |
| Total CPU | 0.68 s | 5.99 s | 1.23 s | 1.40 s |
| CPU per thumbnail | 28 ms | 125 ms | 26 ms | 29 ms |
| Memory of all its processes | 26.5 MiB | 39.8 MiB | 74.3 MiB | 118.7 MiB |
| Processes | 1 | 7 | 12 | 8 |

Dolphin and Thunar save thumbnails to disk: on returning to the folder with the same profile they spent 0.35 and 0.37 s of CPU. PCManFM spent 6 s again. Faro does not write thumbnails to disk: it keeps them in memory, with a cap of 8 MiB, while it stays open, and on returning it spent 0.71 s. The figures depend on the computer, the load, and the installed libraries.

## Open

Look for **Faro** in the application menu. Open a folder with a double click or select an item and press **Enter**. Images open in the [Faro viewer](#view-images). Other files are handed to the application associated with their type in the desktop. Right-clicking an item opens its actions. In the gallery, in the results of a search in subfolders, and on a symbolic link, **Open Containing Folder** goes to the folder that contains the file, or to that of its target if it is a link, and leaves it selected. **Open with Code** sends the selected files and folders to `code`. For a single folder, **Open Terminal Here** starts Konsole in it. When right-clicking on the background, both options use the current folder of the pane. There you can also show hidden files and refresh the view.

You can also start Faro from a terminal. Without arguments it opens your home folder. If it receives a file, it shows the folder that contains it.

```sh
faro
faro ~/Descargas
```

### View images

Select an image and press **Space** to view it in a card over the folder. **Enter** or a double click opens it in the viewer, which occupies the Faro window. The arrows, PgUp, and PgDn go through the images in the order and with the filter of the folder. Home and End go to the first and the last. **Esc** returns to the folder with the viewed image selected. In the card, **Space** also closes it. Opening and closing the card without browsing keeps the selection you had. To mark a file without opening the card use **Ctrl + Space**.

In the viewer the wheel zooms toward the pointer and dragging moves the zoomed image. **0** fits the image to the window, **1** shows it at actual size, and **+** and **−** change the zoom. **R** rotates to the right and **Shift + R** to the left. Rotation only affects the screen. **F** or **F11** toggle full screen and **Esc** leaves it before closing. Transparent areas are shown over a checkerboard.

File actions apply to the visible image, even if you had several selected. **Delete** asks for confirmation and moves on to the next one. If you rename it, the viewer keeps showing the same photo. **Ctrl + C**, **Ctrl + X**, **F2**, and **Ctrl + Z** work the same as in the folder. Right-clicking opens the file menu. **Open with Another App** hands it to the desktop’s default application.

The viewer opens the formats in the [table](#formats). Two threads read in the background and also prepare the previous and next images at the window’s scale. Only the current image keeps its full resolution. Those already seen are kept fitted to the window, with a cap of 128 MiB, and the memory is freed when the viewer is closed. Simultaneous reads share a budget of 1 GiB. The limit is 256 MiB per file, 100 megapixels, and 32,767 pixels per side. Animations allow up to 192 MiB and 4,096 frames. The viewer does not follow symbolic links. **Enter** on a linked image uses the system application.

### Image gallery

To see together the images of a folder and its subfolders, right-click the folder and choose **View Images**. Faro enters it and shows only the images that the viewer can open, as icons and with their relative path. Folders, other files, and symbolic links are left out. For the current folder use the **Images** button, the third of the view buttons at the top right, next to **Icons** and **List**, or else **Ctrl + 3**, **Ctrl + G**, or **View Images** in the background menu. **Ctrl + G** also serves to exit. **Icons** and **List** (**Ctrl + 1** and **Ctrl + 2**) leave the gallery. The footer indicates how many images there are.

Each gallery starts with **All** subfolders. The **Subfolders** control in the bar sets how many levels are traversed: **None** shows only the folder, **1 level** adds its direct subfolders, and so on. Use **−** and **+** or **Alt + −** and **Alt + +**. From **All**, **−** goes to the level immediately above the deepest image. When the limit no longer leaves out any folder, the control returns to **All**. A lower limit also reduces disk reads. If space is lacking, the control shows only the figure, and in the narrowest bar it does without the label and the **×**.

With sorting by **Name**, the gallery goes folder by folder: first the images of the folder and then those of each subfolder, in alphabetical order. Each image from a subfolder shows its folder on one line and the file name below. If they do not fit, the folder keeps its final part and the name its beginning and its extension. **Space**, **Enter**, and the viewer go through the gallery images in their order, and file actions work the same as in a folder. **Ctrl + F** filters by the path that is shown. **Ctrl + wheel** enlarges the thumbnails. **Esc** first removes the notice or the selection and then leaves the gallery. **Ctrl + G** and the control’s **×** also exit. On exiting, the previous view is restored, in icons or list, which is also inherited by the tabs opened from the gallery. Each tab has its own gallery, and changing folders ends it. The **Images** page of the guide (**F1**) summarizes the viewer and gallery hotkeys.

To create folders or files, leave the gallery first: inside it they would only be seen if they were images. **Paste** does work. The gallery updates when an image is created, moved, deleted, or finishes being written. The same limit as for search in subfolders applies: it does not follow links, and each read allows up to 100,000 entries and 8,192 subfolders.

### Visits

Press **Ctrl + J** or choose **Visits** in the sidebar. With the left and right arrows or **Tab** you switch between four views.

- **Last 7 Days** groups the visits of the last 168 hours by folder.
- **By Folder** counts all saved visits, with no age limit.
- **History** shows each entry with its path and local time, from the most recent to the oldest.
- **Places → Trash** opens inside Faro the local folder `$XDG_DATA_HOME/Trash/files` (normally `~/.local/share/Trash/files`). It does not gather the trashes of other disks or restore automatically to the original location.
- **Recent** also opens from **Places → Recent**, below **Shortcuts**. It shows each folder once, in order of last visit. It shares the limit, pause, and deletion with Visits.

Click a row or select it with the arrows and press **Enter** to go to that folder. You can also use the wheel, the scrollbar, Home, End, PgUp, and PgDn. **F5** reads the history again. **Esc** closes the dialog.

Faro counts a visit when it finishes opening a folder, including the one it starts in. Going back or forward and opening another folder in a new tab counts. Reloading the view, switching tabs, duplicating the pane, filtering, sorting, and receiving changes from disk keep the count. Different paths are counted separately. The record is limited to Faro navigations and starts when this version is used.

The **Limit** button or **Ctrl + L** inside Visits lets you type a figure from 1 to 1,000,000. The initial value is **50,000 records**. On reaching the limit, each new visit displaces the oldest. If lowering it deletes records, confirmation is requested. Raising it later does not recover the discarded ones. In very large histories the query and trimming may take a while.

**Pause** or **P** stops recording and keeps the previous entries. **Resume** turns it on again. **Clear History** or **Delete** asks for confirmation and keeps the settings. Windows share the configuration. The local SQLite database contains paths and dates, without encryption of its own, in `$XDG_STATE_HOME/faro/visits.sqlite3` or `~/.local/state/faro/visits.sqlite3`. Closing or uninstalling Faro keeps this data.

### Select by typing

In the file view press an initial to select the next match, without filtering the list. For example, if you have already selected **Album**, press **A** to move to **Archive**. Repeat the letter to cycle through the matches. Type several letters with less than a second between them to search for a prefix. The comparison ignores case and accents. With no matches, the selection is kept. Press **Enter** to open. In text fields you can keep typing normally.

### Shortcuts

**Places → Shortcuts** gathers the links created in Faro. Select a folder or several items, right-click, and choose **Add to Shortcuts**. To open a folder in another tab you can also use the middle click.

The links are saved in `$XDG_DATA_HOME/faro/Accesos directos`, normally `~/.local/share/faro/Accesos directos`. There is no need to copy the files. If two names clash, Faro adds a number to the new link. **F2** renames the shortcut and **Delete** lets you send it to the trash. The original is kept. If you move the original, remove the old shortcut and add it again at its new location. **Open Containing Folder** on a shortcut shows the original in its folder. The Favorites star still pins individual folders in the side panel.

### Disks

In **Computer**, the available unmounted volumes appear with the status **Not Mounted**. Click one to mount it and open it. If the system rejects the operation, Faro shows the error.

### Mouse selection

Drag from the background or from the free space between items to draw a rectangle. In list view you can also start to the right of the names. Hold **Ctrl** to add to the selection or to start on an icon. Bring the pointer near the top or bottom edge to scroll the view. **Esc** restores the previous selection. If you want to copy by dragging, start on the file’s icon or name.

### Working with two folders

Use **New Tab** next to **New** to duplicate the active location. In small windows the button is abbreviated to **Tab** or to the tab icon with a plus sign.

1. Open the source folder and press **F3** to split the tab. In the second pane use **Ctrl + L** to go to the destination.
2. With **F6** return to the source. Select the files and drag them to the other pane. You can also use **Ctrl + C**, **F6**, and **Ctrl + V**.
3. If a name is taken, choose **Cancel**, **Skip**, or **Keep Both**. The third option creates a free name such as `photo (copy 2).jpg`. The file that was already at the destination is kept.
4. **Ctrl + Z** undoes the last completed item. **F3** closes the split and leaves the focused pane visible.

The colored line identifies the active pane. Each tab keeps its folders, filters, selections, view mode, history, and scroll position. You can open up to eight tabs, each with one or two panes. The middle click on a folder opens it in another tab. On a tab, it closes it.

### Keyboard and mouse

| Action | Shortcut |
| --- | --- |
| Duplicate the location in a new tab | Ctrl + T |
| Switch tabs | Ctrl + Tab or Ctrl + Shift + Tab |
| Close tab, or the window if it is the last one | Ctrl + W |
| Split or join the view | F3 |
| Activate the other pane | F6 or click on the pane |
| Edit the path, including relative paths and `~/` | Ctrl + L |
| Cycle through the visible controls in both directions | Tab or Shift + Tab |
| Move the selection through the folder | Arrows, Home, End, PgUp, and PgDn |
| Go from the filter to its results | Tab or ↓ |
| View counts, history, and visit settings | Ctrl + J |
| Jump to the next match | Initial or prefix |
| Filter by name in the current folder | Ctrl + F |
| Search in subfolders too | Ctrl + Shift + F |
| Open the only filter result | Enter |
| Back, forward, and up one level | Alt + ←, Alt + →, Alt + ↑ |
| Go Home | Alt + Home |
| Icons, list with size and date, or images only | Ctrl + 1, Ctrl + 2, Ctrl + 3 |
| Show or hide hidden files | Ctrl + H |
| Save or remove the current folder from Favorites | Ctrl + D |
| View details and preview | F4 |
| Refresh the folder | F5 |
| Show or hide Places | F9 |
| Create a folder or an empty file | Ctrl + Shift + N, Ctrl + N |
| Rename the selected item | F2 |
| Select all or clear the selection | Ctrl + A, Ctrl + Shift + A |
| Copy, cut, and paste between windows and applications | Ctrl + C, Ctrl + X, Ctrl + V |
| Undo the last file operation | Ctrl + Z |
| Open Appearance | Ctrl + comma |
| Enlarge, shrink, or reset the icons | Ctrl + wheel, Ctrl + plus, Ctrl + minus, or Ctrl + 0 |
| Copy paths as text to the desktop clipboard | Ctrl + Shift + C |
| Ask for confirmation to move to the trash | Delete |
| Preview an image or open it in the viewer | Space, Enter |
| Open or close the folder’s image gallery | Ctrl + G |
| Change the gallery’s subfolder levels | Alt + −, Alt + + |
| Mark or unmark the focused item | Ctrl + Space |
| Leave editing or filter, cancel the transfer, clear the selection, or leave the gallery | Esc |
| View keyboard shortcuts | F1 |
| Close the whole window | Ctrl + Q |

The wheel scrolls the area under the pointer, including Places and Details. In a small window, F9 and F4 give space to the requested panel. Buttons show their shortcuts when the pointer rests on them. The **Name** menu lets you sort by name, date, or size. Folders appear first. Ctrl and Shift let you select several items. The star saves the favorite in `$XDG_CONFIG_HOME/faro/favorites.v1`, normally `~/.config/faro/favorites.v1`. The × on a favorite only removes its entry from the sidebar.

## Search and customize

**Ctrl + F** filters the visible folder. **Ctrl + Shift + F** traverses subfolders in the background. Both ignore case and accents. For example, `fotografia` finds `Fotografía`. A query with `/` searches in the relative path. The results show that path to distinguish repeated names. Press **Tab** or **↓** to move to the files and **Esc** to leave the search.

Recursive search avoids following links and limits each traversal to 100,000 entries, 8,192 subfolders, 32 levels, and about 48 MiB of estimated index. If the read is left incomplete a notice is shown. The cost depends on the size of each opened tree. **F5** updates the results.

In **More Options → Appearance** choose a light or dark theme, a mint, blue, lilac, or coral accent, three densities, and five icon sizes. Use the arrows to try them, **Enter** to save, and **Esc** to cancel. Preferences are saved in `$XDG_CONFIG_HOME/faro/appearance.v1`, normally `~/.config/faro/appearance.v1`. Quick zoom adjustments are saved instantly.

## Languages

Faro speaks English, Simplified Chinese, Hindi, Spanish, Arabic, French, Bengali, Brazilian Portuguese, Russian, and Indonesian, the ten most spoken languages according to Ethnologue (2025). The first start uses the system language: `LC_ALL`, `LC_MESSAGES`, or `LANG`, and the `LANGUAGE` preference list. With the `C` or `POSIX` locale it stays in Spanish, the original language. If the system asks for a language that Faro does not have, it uses English.

To change it, open **More Options → Language**. Each language appears with its own name. The change applies instantly and is saved in `~/.config/faro/language.v1`. That file takes precedence over the environment on later starts; if you delete it, Faro follows the system again.

- The translations are in [i18n/](i18n/), in PO format. `make pot` extracts the 517 interface texts from the executable into `i18n/faro.pot`. At build time, [catalogo.py](tools/i18n/catalogo.py) converts the `.po` files into tables inside the executable itself: there are no files to install and no gettext at run time. If a translation is missing, the Spanish text is shown.
- Dates, sizes, and system error messages follow the system locale, not the language chosen in Faro.
- Arabic is read from right to left within each line, but the window layout is not mirrored.
- The previous GTK interface and the names of the shortcuts saved on disk remain in Spanish.

## Transfers and undo

- Dragging offers copying, both between panes and with other applications. Drop on the pane background or directly on a folder. To move use **Ctrl + X** and **Ctrl + V**. The external receiver decides which options it presents.
- The clipboard exchanges local paths through `text/uri-list`, the GNOME format, and the KDE cut marker. If the clipboard manager loses that marker, a copy is received. Plain text is never interpreted as a file list. **Ctrl + Shift + C** copies the paths as text.
- In long jobs, Faro shows progress and allows cancelling. When it knows the total number of bytes it calculates the percentage, the speed, and the remaining time. In trees with no known total size it indicates the items and bytes processed.
- Each window remembers up to **24 items** completed. In a batch they are undone one by one in reverse order. Undoing a copy or creation sends the result to the trash. Undoing a move or rename tries to recover the original name without replacing anything. If it is taken, clear the location and press **Ctrl + Z** again.
- Faro verifies identity and metadata before acting. If the item changed or there is not enough data, it does not remove it. In trees of more than 32,768 nodes or 128 levels that reversal is disabled. The history keeps file descriptors that can keep a drive busy until the window is closed. **Ctrl + Z** is ignored while you type in a field and **Ctrl + Shift + Z** does not run another undo.
- To recover from the local XDG trash, Faro checks the retained object and the restore information. In trashes of other volumes and in ambiguous cases, use the desktop’s trash.

## Data protection and limits

- The copy is prepared at the destination and published with `renameat2(RENAME_NOREPLACE)`. If the name already exists, the existing file is kept. Tree copying respects symbolic links, including broken ones. The limit is 128 directory levels.
- Moves and renames are limited to the same file system. Between volumes you can copy and verify the result before deciding what to do with the original.
- A batch stops at the first error and keeps the operations that already finished. Esc requests cancellation. It does not interrupt a publication already completed.
- The trash requires confirmation and leaves **Cancel** as the default answer. If there is no trash available, Faro keeps the original and indicates the error.
- The copy preserves data and basic permissions of ordinary files. It does not replicate ACLs, extended attributes, or hard link relationships. A tree being concurrently edited does not constitute a snapshot.
- Thumbnails are computed in the background, with limits of 24 MiB per file, 36 megapixels, and 16,384 pixels per side. Of a RAW file only the first 32 MiB are read. The cache of thumbnails and excerpts has a budget of 8 MiB. In very large grids the thumbnail resolution is adjusted. Transient decoding memory is accounted for separately. The text excerpt is limited to 12 lines and 1,024 bytes. The panel avoids following links and opening special files.
- When opening or modifying an entry, Faro checks its identity on disk against the visible selection. When creating, moving, copying, or renaming it also checks the destination folder. If a folder is replaced during a dialog, the operation is cancelled. A failed copy or cut discards the previous internal clipboard.

### Thumbnails and preview

JPEGs are decoded in Rust already scaled down. For camera RAW files the smallest embedded preview that still fills the cell is used, oriented like the photo. Targa and PNM are also read by the viewer’s Rust library, without auxiliary processes. PNG and static WebP go through GdkPixbuf. The other formats in the [table](#formats) use `ffmpeg` or Poppler’s `pdftoppm` inside `bubblewrap`, only when needed. The readers receive a file descriptor, work without network, and have resource limits. If the system prevents isolation or a reader is missing, the icon is kept. Videos larger than 64 GiB and PDFs larger than 64 MiB are skipped.

## Build and install

On CachyOS and Arch you need NASM, Make, GCC for linking, Rust ≥ 1.85 with Cargo, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, libX11, Cairo, Pango, GLib/GIO ≥ 2.72, SQLite ≥ 3.38, and GdkPixbuf. The `rsvg-convert` command from librsvg converts the icons to PNG at build time. The executable carries the resources embedded. The first build downloads the Rust libraries pinned in `visor/Cargo.lock`. Python only takes part in the tests. To drop into subfolders and operate on descendants from a search `openat2` is used. If the kernel does not allow restricted path resolution, the operation is rejected.

```sh
make -j
./build/faro .
make install
```

Thumbnails and the viewer for the isolated formats require `bubblewrap` and `ffmpeg` with librsvg; for PDFs, Poppler’s `pdftoppm`. Without them, those files are shown with their icon and the viewer warns that it cannot open them.

The per-user installation replaces the executable at `~/.local/bin/faro` and updates the menu entry and its icon. It does not modify the default application or the favorites file. If there were open windows, start another to use the new executable. `make uninstall` removes the three installed files and keeps the favorites.

### Compatibility

The light client draws its own controls. It allows using the keyboard, UTF-8 text, drag selection, and the text clipboard. It does not provide the AT-SPI accessibility tree of GTK widgets. For screen reader users and to compare both versions, the previous interface is kept as a separate option. It shares the favorites and the operations engine. The normal build and install target only needs the light client’s libraries.

```sh
make gtk
./build/faro-gtk .
```

The previous variant requires GTK 4.12 or later and `glib-compile-resources`. In some large directories its grid may start halfway through the listing. The Home key returns it to the beginning. In the light client the first row is checked before sending that key.

## Tests

`make test` validates the ELF, its linking without GTK or Qt, the launcher, and the light client tests. It requires Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`), and the build dependencies. The operations use temporary profiles and files. `make test-gtk` tests the previous interface with its additional dependencies, including PyGObject.

| Test | What it observes |
| --- | --- |
| `tests/fs.py` | Collisions, trees, links, sparse files, cancellation, and trash recovery. |
| `tests/light_preview.py` | Pixels, proportions, EXIF rotation, UTF-8, invalidation, cache, thumbnail queue, and formats without an external reader. |
| `tests/light_ui.py` | Real windows in Xvfb, first item of 10,000, selection, external changes, history, favorites, operations, and filters. |
| `tests/workspaces.py` | Tabs, panes, dragging, collisions, editing focus, concurrent search, and opening files with the same name. |
| `tests/visits.py` and `tests/activity.py` | Persistence, capacity, pause, deletion, concurrent access, and real visits versus reloads. |
| `tests/typeahead.py` | Initial, prefixes, Spanish keyboard, editing, scrolling, and pane separation. |
| `tests/shortcuts.py` | Links after restarting, double click and middle click, collisions, special names, folder changes, and preservation of originals. |
| `tests/marquee.py` | Visible border while dragging, copied set, cancellation, wheel, and pane isolation. |
| `tests/undo.py` | Identities, receipts, substitutions, changes in descendants, retries, and history limits. |
| `tests/clipboard.py` and `tests/foreign_actions.py` | Desktop MIME, 9,000 paths, foreign content, and transfer between two processes. |
| `tests/appearance.py` | Themes, density, zoom, damaged configuration, restart, and cancellation. |
| `tests/i18n.py` | The template matches the executable’s texts; each language translates all of them, with the same format placeholders and key names, and passes `msgfmt --check`. Desktop entry in the ten languages. |
| `tests/language.py` | Language change from the menu, saved profile and restart, exact return to Spanish, rejection of links and unknown contents, and choice by `LANG` and `LANGUAGE`. |
| `tests/context.py` | Code and Konsole from an item’s menu and the background menu, literal paths, multiple selection, and local Trash without launching other applications. |
| `tests/volumes.py` | Mounting from **Computer** without modifying the computer’s devices. |
| `tests/gallery.py` | Folder menu, image filter, level limit, viewer and trash in subfolders, Esc, Ctrl+G, exit on navigation, and **Open Containing Folder** from the gallery, the search, and a link. |
| `tests/viewer.py` and `make test-visor` | EXIF orientation, zoom toward the pointer, browsing, animated GIF, isolated formats, links, trash, renaming, full screen, and preview. |
| `tests/open.py` | Test association in a private session, exact paths, and content by SHA-256, including literal spaces and percent signs. |

### Measure resource use and responsiveness

[Faro 1.0 versus PCManFM, Thunar, and Dolphin](docs/comparativa.en.md) · [Comparison of Faro 0.2.1 and 0.2.2 with Dolphin](docs/dolphin.en.md) · [Measurements of Faro 0.2.1 and of the migration](docs/rendimiento.en.md).

Tesseract with Spanish language data is required. `make bench` measures the light client. To compare with GTK and with its variant without GL/Vulkan, run both builds and alternate the order of the six rounds.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

To compare with other file managers, `tests/bench_dolphin.py` measures folder opening and `tests/bench_imagenes.py` the thumbnails of 48 photos, against Dolphin or against the file managers you indicate with `--app Nombre=ruta`. `make infografias` regenerates the GIFs in `docs/infografias` from the figures in `tools/infografias/datos.json`; it needs `rsvg-convert` and `ffmpeg`.

Each process uses a fresh profile in Xvfb, the same 1170 × 744 window, and temporary folders with 100 and 10,000 files. The stopwatch distinguishes the first visible name from the moment when the first two sorted names and the exact total are visible. The OCR calibration happens outside the interval. The RSS memory and the proportional PSS come from `/proc/PID/smaps_rollup` of the window’s process. Against other file managers the processes that each one starts are also added, and the services the desktop would already have running are started before the stopwatch ([method](docs/comparativa.en.md)). The test leaves the system caches intact. The results depend on the shared libraries, the window size, and the computer’s load. The Wayland desktop and cold storage are evaluated separately.

## Documentation

- [Faro 1.0 versus PCManFM, Thunar, and Dolphin](docs/comparativa.en.md): versions, method, figures with their range, limits of the comparison, and how to repeat it.
- [Faro and Dolphin on the same machine](docs/dolphin.en.md): the comparison of Faro 0.2.1 and 0.2.2 with Dolphin and the measurement harness.
- [Faro performance](docs/rendimiento.en.md): Faro 0.2.1 versus its GTK variant and the migration to the light client.
- [Changes](CHANGELOG.en.md): what each version brings.
- [Infographics](docs/infografias/): the GIFs in this document. `make infografias` regenerates them with [tools/infografias](tools/infografias/) from `datos.json`.
- [KDE integration](integration/README.md): the `org.freedesktop.FileManager1` bridge and the portal file chooser, both optional.
- Inside Faro, **F1** opens the Hotkeys & Gestures guide, with a page for the viewer and the gallery.

## Code

- [visits.asm](src/light/visits.asm) stores the events and generates the counts of [Visits](src/light/activity.inc).
- [typeahead.inc](src/light/typeahead.inc) jumps to the next match over the already normalized names.
- [shortcuts.asm](src/light/shortcuts.asm) creates the links without replacing existing files.
- [marquee.inc](src/light/marquee.inc) computes and paints the rectangular selection, with scrolling on reaching the edges and cancellation with **Esc**.
- [workspaces.inc](src/light/workspaces.inc) coordinates the tabs and panes with the model and view of each location.
- [search.inc](src/light/search.inc) enumerates subfolders and checks the identity of each parent.
- [drop.inc](src/light/drop.inc), [drag_wl.asm](src/light/drag_wl.asm), [drag_x.asm](src/light/drag_x.asm), and [clipboard.asm](src/light/clipboard.asm) exchange files with the desktop.
- [undo.asm](src/light/undo.asm) manages the history and [transfer.asm](src/light/transfer.asm) presents progress and conflicts.
- [appearance.asm](src/light/appearance.asm) preserves the appearance settings.
- [i18n.asm](src/light/i18n.asm) chooses the language and translates each interface text with the tables that [tools/i18n](tools/i18n/) generates from [i18n/](i18n/).
- [main.asm](src/light/main.asm), [wayland.asm](src/light/wayland.asm), and [window.inc](src/light/window.inc) manage the window, buffer swapping, and event delivery.
- [gallery.inc](src/light/gallery.inc) presents the image gallery with its subfolder limit.
- [viewer.inc](src/light/viewer.inc) integrates the viewer into the window. [visor/](visor/src/) reads, scales, and paints images in Rust, and decodes JPEG, RAW, Targa, and PNM thumbnails.
- [paint.asm](src/light/paint.asm), [chrome.inc](src/light/chrome.inc), [pointer.inc](src/light/pointer.inc), and [views.asm](src/light/views.asm) draw the file manager and manage focus.
- [model.asm](src/light/model.asm) enumerates and watches the directory, processes Unicode filters, and keeps the selection by identity.
- [nav_light.inc](src/light/nav_light.inc), [commands.inc](src/light/commands.inc), [editor.asm](src/light/editor.asm), and [menu.asm](src/light/menu.asm) implement navigation, actions, editing, and menus.
- [inspector.asm](src/light/inspector.asm) and [preview.asm](src/light/preview.asm) show details, text, and thumbnails.
- [actions.asm](src/light/actions.asm) prepares the operations run by the [common engine](src/fs.asm).
- [sidebar.asm](src/light/sidebar.asm) and [favorites.asm](src/light/favorites.asm) manage the shortcuts, disks, and available space.
- [assets/icons](assets/icons) and [assets/ui](assets/ui) contain the original icons. The previous GTK interface keeps its [description](assets/window.ui) and [style](assets/faro.css).
