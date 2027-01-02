[English](desarrollo.en.md) · **中文** · [हिन्दी](desarrollo.hi.md) · [Español](desarrollo.md) · [العربية](desarrollo.ar.md) · [Français](desarrollo.fr.md) · [বাংলা](desarrollo.bn.md) · [Português](desarrollo.pt-BR.md) · [Русский](desarrollo.ru.md) · [Bahasa Indonesia](desarrollo.id.md)

# 开发

旧的 GTK 界面、与 KDE 的集成、测试、测量和代码地图。要编译和安装 Faro，请查阅 [README](../readme/README.zh-CN.md#编译与安装)。

## 兼容性

轻量客户端自行绘制控件。它支持键盘操作、UTF-8 文本、拖动选择和文本剪贴板。它不提供 GTK 控件的 AT-SPI 无障碍树。为方便屏幕阅读器用户以及比较两个版本，旧界面作为单独选项保留。它共享收藏夹和操作引擎。常规的编译与安装目标只需要轻量客户端的库。

```sh
make gtk
./build/faro-gtk .
```

旧版本需要 GTK 4.12 或更高版本以及 `glib-compile-resources`。在某些大型目录中，其网格可能从列表中部开始显示。按 Home 键可回到开头。在轻量客户端中，发送该键之前会先检查第一行。

## Faro 与 KDE 桌面的集成

这两个服务都是可选的。它们需要 Python 3、PyGObject，选择器还需要 GTK 3。桥接用 Faro 打开本地文件夹。文件选择器是一个独立的 GTK 窗口，采用 Faro 的配色，与桌面门户兼容。它不复用文件管理器的 SDL 界面。

### 按用户安装

1. 将 `integration/filemanager1/faro-filemanager.py` 和 `portal/faro_chooser.py` 复制到 `~/.local/lib/faro/`，并赋予执行权限。
2. 创建 `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service`，内容包括 `[D-BUS Service]`、`Name=org.freedesktop.FileManager1`，以及 `Exec=` 后接第一个脚本的绝对路径。
3. 创建另一个文件 `org.freedesktop.impl.portal.desktop.faro.service`，内容包括 `Name=org.freedesktop.impl.portal.desktop.faro` 和第二个脚本的绝对路径。将 `portal/faro.portal` 复制到 `~/.local/share/xdg-desktop-portal/portals/`。
4. 在 `~/.config/xdg-desktop-portal/kde-portals.conf` 中，保留系统文件中的偏好设置，并在 `[preferred]` 下添加 `org.freedesktop.impl.portal.FileChooser=faro;kde;`。
5. 用 `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig` 重新加载 D-Bus 配置，如果 `plasma-dolphin.service` 持有 FileManager1，则停止它，并重启 `xdg-desktop-portal.service`。

要恢复 KDE 的行为，请移除两个用户激活文件和 FileChooser 那一行，结束与这两个脚本关联的进程，重新加载 D-Bus 并重启门户。保留用户的其他设置。

ShowItems 桥接打开所在的文件夹，但不选中具体项目。ShowItemProperties 和远程路径尚未实现。选择器尚未锚定到 Wayland 的父窗口。

### 隔离测试

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```

## 测试

`make test` 会验证 ELF、确认其未链接 GTK 和 Qt、验证启动器，并运行轻量客户端的测试。需要 Python 3、Pillow、binutils、Xvfb、xauth、xdotool、setxkbmap、dbus-run-session、desktop-file-utils、gettext（`msgfmt`）和编译依赖。操作使用临时的配置文件和文件。`make test-gtk` 测试旧界面及其额外依赖，包括 PyGObject。

| 测试 | 观察内容 |
| --- | --- |
| `tests/fs.py` | 冲突、目录树、链接、稀疏文件、取消、`fsync` 错误、描述符上限和从回收站恢复。磁盘错误用 `strace` 模拟；没有它时这些用例会被跳过。 |
| `tests/light_preview.py` | 像素、比例、EXIF 旋转、UTF-8、失效处理、缓存、缩略图队列和无外部读取程序的格式。 |
| `tests/light_ui.py` | Xvfb 中的真实窗口、10,000 个中的第一个项目、选择、外部更改、历史、收藏夹、操作和筛选。 |
| `tests/workspaces.py` | 标签页、窗格、拖动、冲突、编辑焦点、并发搜索和打开同名项。 |
| `tests/visits.py` 和 `tests/activity.py` | 持久化、容量、暂停、清除、并发访问以及真实访问与重新载入的区分。 |
| `tests/typeahead.py` | 首字母、前缀、西班牙语键盘、编辑、滚动和窗格隔离。 |
| `tests/shortcuts.py` | 重启后的链接、双击和中键单击、冲突、特殊名称、文件夹变化和原件保留。 |
| `tests/marquee.py` | 拖动时的可见边框、被复制的集合、取消、滚轮和窗格隔离。 |
| `tests/undo.py` | 身份、回执、替换、下级项目变化、重试和历史上限。 |
| `tests/clipboard.py` 和 `tests/foreign_actions.py` | 桌面 MIME、9,000 条路径、外来内容和两个进程之间的传输。 |
| `tests/appearance.py` | 主题、密度、缩放、损坏的配置、重启和取消。 |
| `tests/i18n.py` | 模板与可执行文件中的文本一致；每种语言都翻译了全部文本，格式占位符和按键名称相同，并通过 `msgfmt --check`。十种语言的桌面条目。 |
| `tests/language.py` | 从菜单更改语言、保存配置和重启、精确恢复为西班牙语、拒绝链接和未知内容，以及按 `LANG` 和 `LANGUAGE` 选择语言。 |
| `tests/context.py` | 从项目菜单和背景菜单启动 Code 和 Konsole、字面路径、多选以及本地回收站，且不启动其他应用。 |
| `tests/volumes.py` | 使用模拟设备测试磁盘菜单、挂载权限、卸载、检查和修复确认。 |
| `tests/gallery.py` | 文件夹菜单、图片筛选、层数上限、子文件夹中的查看器和回收站、Esc、Ctrl+G、导航时结束，以及从图库、搜索和链接处使用**打开所在位置**。 |
| `tests/viewer.py` 和 `make test-visor` | EXIF 方向、朝指针缩放、浏览、动画 GIF、隔离格式、链接、回收站、重命名、全屏和预览。 |
| `tests/open.py` | 私有会话中的测试关联、精确路径和按 SHA-256 核对内容，包括字面空格和百分号。 |

### 测量资源占用和响应速度

[Faro 与 PCManFM、Thunar、Dolphin 和 rustyfiles 的对比](../rendimiento/comparativa.zh-CN.md) · [Faro 0.2.1 和 0.2.2 与 Dolphin 的比较](../rendimiento/historial.zh-CN.md#同一台机器上的-faro-与-dolphin) · [Faro 0.2.1 及迁移的测量结果](../rendimiento/historial.zh-CN.md#faro-性能--2026-年-12-月-12-日)。

需要带西班牙语数据的 Tesseract。`make bench` 测量轻量客户端。要与 GTK 及其不带 GL/Vulkan 的变体比较，请运行两个编译版本并交替安排六轮的顺序。

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

要与其他文件管理器比较，`tests/bench_dolphin.py` 测量打开文件夹，`tests/bench_imagenes.py` 测量 48 张照片的缩略图，对比对象为 Dolphin 或用 `--app Nombre=ruta` 指定的文件管理器。`make infografias` 根据 `tools/infografias/datos.json` 中的数字重新生成 `docs/infografias` 的 GIF；需要 `rsvg-convert` 和 `ffmpeg`。

`tests/bench_copia_ventana.py` 测量从每款文件管理器窗口进行的复制，`tests/bench_uso.py` 测量滚动、标签页、预览、搜索和一个不断变化的文件夹，`tests/bench_copia.py` 对照 `cp` 和 `gio` 测量复制和回收站。`tests/bench_rustyfiles.py` 仅与 rustyfiles 比较打开和复制。结果以及复现方法见[对比文档](../rendimiento/comparativa.zh-CN.md#如何复现)。

每个进程在 Xvfb 中使用全新配置文件、相同的 1170 × 744 窗口以及包含 100 和 10,000 个文件的临时文件夹。计时器区分第一个名称可见的时刻与按顺序排列的前两个名称及精确总数可见的时刻。OCR 校准在计时区间之外进行。RSS 内存和按比例分摊内存 PSS 取自窗口进程的 `/proc/PID/smaps_rollup`。与其他文件管理器比较时，还会加上各自启动的进程，而桌面本来就已在运行的服务会在计时前启动（[方法](../rendimiento/comparativa.zh-CN.md)）。测试不触碰系统缓存。结果取决于共享库、窗口大小和电脑负载。Wayland 桌面和冷存储另行评估。

## 代码

- [visits.asm](../../src/light/visits.asm) 存储事件并生成[访问记录](../../src/light/activity.inc)的统计。
- [typeahead.inc](../../src/light/typeahead.inc) 在已规范化的名称上跳到下一个匹配项。
- [shortcuts.asm](../../src/light/shortcuts.asm) 创建链接且不替换现有文件。
- [marquee.inc](../../src/light/marquee.inc) 计算并绘制矩形选择，到达边缘时滚动，并可用 **Esc** 取消。
- [workspaces.inc](../../src/light/workspaces.inc) 协调标签页和窗格与各位置的模型和视图。
- [search.inc](../../src/light/search.inc) 枚举子文件夹并核对每个父目录的身份。
- [drop.inc](../../src/light/drop.inc)、[drag_wl.asm](../../src/light/drag_wl.asm)、[drag_x.asm](../../src/light/drag_x.asm) 和 [clipboard.asm](../../src/light/clipboard.asm) 与桌面交换文件。
- [undo.asm](../../src/light/undo.asm) 管理历史记录，[transfer.asm](../../src/light/transfer.asm) 呈现进度和冲突。
- [appearance.asm](../../src/light/appearance.asm) 保存外观设置。
- [i18n.asm](../../src/light/i18n.asm) 选择语言，并用 [tools/i18n](../../tools/i18n/) 根据 [i18n/](../../i18n/) 生成的表翻译界面的每一条文本。
- [main.asm](../../src/light/main.asm)、[wayland.asm](../../src/light/wayland.asm) 和 [window.inc](../../src/light/window.inc) 管理窗口、缓冲区交换和事件分发。
- [gallery.inc](../../src/light/gallery.inc) 呈现带子文件夹层数上限的图库。
- [viewer.inc](../../src/light/viewer.inc) 将查看器集成到窗口中。[visor/](../../visor/src/) 用 Rust 读取、缩放和绘制图片，并解码 JPEG、RAW、Targa 和 PNM 的缩略图。
- [paint.asm](../../src/light/paint.asm)、[chrome.inc](../../src/light/chrome.inc)、[pointer.inc](../../src/light/pointer.inc) 和 [views.asm](../../src/light/views.asm) 绘制文件管理器界面并管理焦点。
- [model.asm](../../src/light/model.asm) 枚举和监视目录，处理 Unicode 筛选，并按身份保留选择。
- [nav_light.inc](../../src/light/nav_light.inc)、[commands.inc](../../src/light/commands.inc)、[editor.asm](../../src/light/editor.asm) 和 [menu.asm](../../src/light/menu.asm) 实现导航、操作、编辑和菜单。
- [inspector.asm](../../src/light/inspector.asm) 和 [preview.asm](../../src/light/preview.asm) 显示详细信息、文本和缩略图。
- [actions.asm](../../src/light/actions.asm) 准备由[通用引擎](../../src/fs.asm)执行的操作。
- [sidebar.asm](../../src/light/sidebar.asm) 和 [favorites.asm](../../src/light/favorites.asm) 管理快捷入口、磁盘和可用空间。
- [disks.c](../../src/light/disks.c) 协调[对话框](../../src/light/disk_dialog.c)和[磁盘操作](../../src/light/disk_ops.c)。`GTask` 会查询 UDisks2，并检查设备身份和挂载模式。Polkit 负责授权。
- [assets/icons](../../assets/icons) 和 [assets/ui](../../assets/ui) 包含原创图标。旧的 GTK 界面保留其[描述](../../assets/window.ui)和[样式](../../assets/faro.css)。
