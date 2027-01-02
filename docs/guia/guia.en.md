**English** · [中文](guia.zh-CN.md) · [हिन्दी](guia.hi.md) · [Español](guia.md) · [العربية](guia.ar.md) · [Français](guia.fr.md) · [বাংলা](guia.bn.md) · [Português](guia.pt-BR.md) · [Русский](guia.ru.md) · [Bahasa Indonesia](guia.id.md)

# User guide

How to use Faro: opening files, viewing images, working with tabs and panes, shortcuts, languages, and how it protects your data. To install it, see the [README](../readme/README.en.md).

**Contents:** [Open](#open) · [View images](#view-images) · [Image gallery](#image-gallery) · [Visits](#visits) · [Select by typing](#select-by-typing) · [Shortcuts](#shortcuts) · [Disks](#disks) · [Mouse selection](#mouse-selection) · [Working with two folders](#working-with-two-folders) · [Keyboard and mouse](#keyboard-and-mouse) · [Search and customize](#search-and-customize) · [Languages](#languages) · [Transfers and undo](#transfers-and-undo) · [Data protection and limits](#data-protection-and-limits)

## Open

Look for **Faro** in the application menu. Open a folder with a double click or select an item and press **Enter**. Images open in the [Faro viewer](#view-images). Other files are handed to the application associated with their type in the desktop. Right-clicking an item opens its actions. In the gallery, in the results of a search in subfolders, and on a symbolic link, **Open Containing Folder** goes to the folder that contains the file, or to that of its target if it is a link, and leaves it selected. **Open with Code** sends the selected files and folders to `code`. For a single folder, **Open Terminal Here** starts Konsole in it. When right-clicking on the background, both options use the current folder of the pane. There you can also show hidden files and refresh the view.

You can also start Faro from a terminal. Without arguments it opens your home folder. If it receives a file, it shows the folder that contains it.

```sh
faro
faro ~/Descargas
```

## View images

Select an image and press **Space** to view it in a card over the folder. **Enter** or a double click opens it in the viewer, which occupies the Faro window. The arrows, PgUp, and PgDn go through the images in the order and with the filter of the folder. Home and End go to the first and the last. **Esc** returns to the folder with the viewed image selected. In the card, **Space** also closes it. Opening and closing the card without browsing keeps the selection you had. To mark a file without opening the card use **Ctrl + Space**.

In the viewer the wheel zooms toward the pointer and dragging moves the zoomed image. **0** fits the image to the window, **1** shows it at actual size, and **+** and **−** change the zoom. **R** rotates to the right and **Shift + R** to the left. Rotation only affects the screen. **F** or **F11** toggle full screen and **Esc** leaves it before closing. Transparent areas are shown over a checkerboard.

File actions apply to the visible image, even if you had several selected. **Delete** asks for confirmation and moves on to the next one. If you rename it, the viewer keeps showing the same photo. **Ctrl + C**, **Ctrl + X**, **F2**, and **Ctrl + Z** work the same as in the folder. Right-clicking opens the file menu. **Open with Another App** hands it to the desktop’s default application.

The viewer opens the formats in the [table](../readme/README.en.md#formats). Two threads read in the background and also prepare the previous and next images at the window’s scale. Only the current image keeps its full resolution. Those already seen are kept fitted to the window, with a cap of 128 MiB, and the memory is freed when the viewer is closed. Simultaneous reads share a budget of 1 GiB. The limit is 256 MiB per file, 100 megapixels, and 32,767 pixels per side. Animations allow up to 192 MiB and 4,096 frames. The viewer does not follow symbolic links. **Enter** on a linked image uses the system application.

## Image gallery

To see together the images of a folder and its subfolders, right-click the folder and choose **View Images**. Faro enters it and shows only the images that the viewer can open, as icons and with their relative path. Folders, other files, and symbolic links are left out. For the current folder use the **Images** button, the third of the view buttons at the top right, next to **Icons** and **List**, or else **Ctrl + 3**, **Ctrl + G**, or **View Images** in the background menu. **Ctrl + G** also serves to exit. **Icons** and **List** (**Ctrl + 1** and **Ctrl + 2**) leave the gallery. The footer indicates how many images there are.

Each gallery starts with **All** subfolders. The **Subfolders** control in the bar sets how many levels are traversed: **None** shows only the folder, **1 level** adds its direct subfolders, and so on. Use **−** and **+** or **Alt + −** and **Alt + +**. From **All**, **−** goes to the level immediately above the deepest image. When the limit no longer leaves out any folder, the control returns to **All**. A lower limit also reduces disk reads. If space is lacking, the control shows only the figure, and in the narrowest bar it does without the label and the **×**.

With sorting by **Name**, the gallery goes folder by folder: first the images of the folder and then those of each subfolder, in alphabetical order. Each image from a subfolder shows its folder on one line and the file name below. If they do not fit, the folder keeps its final part and the name its beginning and its extension. **Space**, **Enter**, and the viewer go through the gallery images in their order, and file actions work the same as in a folder. **Ctrl + F** filters by the path that is shown. **Ctrl + wheel** enlarges the thumbnails. **Esc** first removes the notice or the selection and then leaves the gallery. **Ctrl + G** and the control’s **×** also exit. On exiting, the previous view is restored, in icons or list, which is also inherited by the tabs opened from the gallery. Each tab has its own gallery, and changing folders ends it. The **Images** page of the guide (**F1**) summarizes the viewer and gallery hotkeys.

To create folders or files, leave the gallery first: inside it they would only be seen if they were images. **Paste** does work. The gallery updates when an image is created, moved, deleted, or finishes being written. The same limit as for search in subfolders applies: it does not follow links, and each read allows up to 100,000 entries and 8,192 subfolders.

## Visits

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

## Select by typing

In the file view press an initial to select the next match, without filtering the list. For example, if you have already selected **Album**, press **A** to move to **Archive**. Repeat the letter to cycle through the matches. Type several letters with less than a second between them to search for a prefix. The comparison ignores case and accents. With no matches, the selection is kept. Press **Enter** to open. In text fields you can keep typing normally.

## Shortcuts

**Places → Shortcuts** gathers the links created in Faro. Select a folder or several items, right-click, and choose **Add to Shortcuts**. To open a folder in another tab you can also use the middle click.

The links are saved in `$XDG_DATA_HOME/faro/Accesos directos`, normally `~/.local/share/faro/Accesos directos`. There is no need to copy the files. If two names clash, Faro adds a number to the new link. **F2** renames the shortcut and **Delete** lets you send it to the trash. The original is kept. If you move the original, remove the old shortcut and add it again at its new location. **Open Containing Folder** on a shortcut shows the original in its folder. The Favorites star still pins individual folders in the side panel.

## Disks

In **Computer**, a click mounts and opens an available drive. To choose how to access it, right-click the local disk or focus it and press **Shift + F10**.

- **Mount** opens a dialog with **Read** selected. Also select **Write** to create, modify, or delete files. Click **Confirm** and authorize the operation if the system asks.
- **Unmount** asks for confirmation. Close any files you are using on the drive first.
- **Repair** checks the drive. If it is mounted, you can choose **Unmount and check**. When permission is needed, click **Check**. If no errors are found, Faro says so and does not offer to repair.

If mounting for writing fails, Faro opens **Repair**. You can try **Read only** to copy files when available. Repair never starts automatically. Back up your files, check that the selected drive is correct, select the risk checkbox, and click **Repair**.

Options depend on the format and installed tools. For NTFS, basic repair on Linux may reset the journal. **In Windows** explains how to run a full check with `chkdsk X: /f`, where `X` is that drive’s letter in Windows.

## Mouse selection

Drag from the background or from the free space between items to draw a rectangle. In list view you can also start to the right of the names. Hold **Ctrl** to add to the selection or to start on an icon. Bring the pointer near the top or bottom edge to scroll the view. **Esc** restores the previous selection. If you want to copy by dragging, start on the file’s icon or name.

## Working with two folders

Use **New Tab** next to **New** to duplicate the active location. In small windows the button is abbreviated to **Tab** or to the tab icon with a plus sign.

1. Open the source folder and press **F3** to split the tab. In the second pane use **Ctrl + L** to go to the destination.
2. With **F6** return to the source. Select the files and drag them to the other pane. You can also use **Ctrl + C**, **F6**, and **Ctrl + V**.
3. If a name is taken, choose **Cancel**, **Skip**, or **Keep Both**. The third option creates a free name such as `photo (copy 2).jpg`. The file that was already at the destination is kept.
4. **Ctrl + Z** undoes the last completed item. **F3** closes the split and leaves the focused pane visible.

The colored line identifies the active pane. Each tab keeps its folders, filters, selections, view mode, history, and scroll position. You can open up to eight tabs, each with one or two panes. The middle click on a folder opens it in another tab. On a tab, it closes it.

## Keyboard and mouse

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

**Ctrl + F** filters the visible folder. **Ctrl + Shift + F** traverses subfolders in the background, up to 100,000 entries; if there are more, it warns that the results are partial. Both ignore case and accents. For example, `fotografia` finds `Fotografía`. A query with `/` searches in the relative path. The results show that path to distinguish repeated names. Press **Tab** or **↓** to move to the files and **Esc** to leave the search.

Recursive search avoids following links and limits each traversal to 100,000 entries, 8,192 subfolders, 32 levels, and about 48 MiB of estimated index. If the read is left incomplete a notice is shown. The cost depends on the size of each opened tree. **F5** updates the results.

In **More Options → Appearance** choose a light or dark theme, a mint, blue, lilac, or coral accent, three densities, and five icon sizes. Use the arrows to try them, **Enter** to save, and **Esc** to cancel. Preferences are saved in `$XDG_CONFIG_HOME/faro/appearance.v1`, normally `~/.config/faro/appearance.v1`. Quick zoom adjustments are saved instantly.

## Languages

Faro speaks English, Simplified Chinese, Hindi, Spanish, Arabic, French, Bengali, Brazilian Portuguese, Russian, and Indonesian, the ten most spoken languages according to Ethnologue (2025). The first start uses the system language: `LC_ALL`, `LC_MESSAGES`, or `LANG`, and the `LANGUAGE` preference list. With the `C` or `POSIX` locale it stays in Spanish, the original language. If the system asks for a language that Faro does not have, it uses English.

To change it, open **More Options → Language**. Each language appears with its own name. The change applies instantly and is saved in `~/.config/faro/language.v1`. That file takes precedence over the environment on later starts; if you delete it, Faro follows the system again.

- The translations are in [i18n/](../../i18n/), in PO format. `make pot` extracts the 517 interface texts from the executable into `i18n/faro.pot`. At build time, [catalogo.py](../../tools/i18n/catalogo.py) converts the `.po` files into tables inside the executable itself: there are no files to install and no gettext at run time. If a translation is missing, the Spanish text is shown.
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
- A copy only appears at its destination when all its data is on the disk. When copying a folder, the data is secured in groups of 32 files and it can be cancelled between one file and the next; if a group fails, nothing is published. If you copy many loose files, each one is secured separately and takes longer than copying the folder that contains them.
- Moves and renames are limited to the same file system. Between volumes you can copy and verify the result before deciding what to do with the original.
- A batch stops at the first error and keeps the operations that already finished. Esc requests cancellation. It does not interrupt a publication already completed.
- The trash requires confirmation and leaves **Cancel** as the default answer. If there is no trash available, Faro keeps the original and indicates the error.
- The copy preserves data and basic permissions of ordinary files. It does not replicate ACLs, extended attributes, or hard link relationships. A tree being concurrently edited does not constitute a snapshot.
- Thumbnails are computed in the background, with limits of 24 MiB per file, 36 megapixels, and 16,384 pixels per side. Of a RAW file only the first 32 MiB are read. The cache of thumbnails and excerpts has a budget of 8 MiB. In very large grids the thumbnail resolution is adjusted. Transient decoding memory is accounted for separately. The text excerpt is limited to 12 lines and 1,024 bytes. The panel avoids following links and opening special files.
- When opening or modifying an entry, Faro checks its identity on disk against the visible selection. When creating, moving, copying, or renaming it also checks the destination folder. If a folder is replaced during a dialog, the operation is cancelled. A failed copy or cut discards the previous internal clipboard.

### Thumbnails and preview

For camera RAW files the embedded preview is used, oriented like the photo. The isolated readers are launched only when needed, receive a file descriptor, work without network, and have resource limits. Videos larger than 64 GiB and PDFs larger than 64 MiB are skipped. Which reader each format uses, and what is shown outside the limits, is in the [format table](../readme/README.en.md#formats).
