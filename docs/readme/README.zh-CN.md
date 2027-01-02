[English](README.en.md) · **中文** · [हिन्दी](README.hi.md) · [Español](../../README.md) · [العربية](README.ar.md) · [Français](README.fr.md) · [বাংলা](README.bn.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Bahasa Indonesia](README.id.md)

# Faro 1.1.1

面向 Linux x86-64 的文件管理器，用 NASM 汇编编写，含 C 语言磁盘管理和 Rust 图片查看器，均集成在同一个可执行文件中。打开包含 10,000 个文件的文件夹约需 60 ms，占用约 20 MiB 内存。它具有标签页、双窗格、包含子文件夹的图片图库、内置查看器、子文件夹搜索和撤销功能。

其界面（即“轻量客户端”）使用 SDL3 处理窗口和输入，使用 Cairo 绘图，使用 Pango 排版文字。它通过共享内存在原生 Wayland 上运行，在 X11 上则使用 CPU 表面运行。文件关联、卷和回收站由 GIO 负责。

![Faro 数据一览：可执行文件 4.3 MB，打开 10,000 个文件用时 59 ms，读取 20 多种图片格式，加载 55 个库，相比之下 rustyfiles 为 64 个、PCManFM 为 84 个、Thunar 为 91 个、Dolphin 为 273 个](../infografias/resumen.gif)

**目录：** [为什么选择 Faro](#为什么选择-faro) · [你可以做什么](#你可以做什么) · [格式](#格式) · [实测资源占用](#实测资源占用) · [编译与安装](#编译与安装) · [文档](#文档)

## 为什么选择 Faro

- **打开文件夹快，占用内存少。** 对于 10,000 个文件，它在 59 ms 内显示出内容，速度是参测的五款文件管理器中排名第二的 PCManFM 的 4.9 倍，占用 21 MiB，不到 PCManFM 的一半。具体数字见[下文](#实测资源占用)。
- **生成缩略图占用内存少。** 每张 1200 万像素照片的缩略图耗费 27 ms CPU 时间，略高于 Thunar（23 ms）和 Dolphin（25 ms）；PCManFM 耗费 125 ms，rustyfiles 在无 GPU 时耗费 89 ms。当 24 个缩略图可见时，Faro 在单个进程中占用 29 MiB；其他文件管理器在显示 16 或 48 个时占用 43 到 184 MiB。JPEG 直接按缩小后的尺寸解码，无需经过整张照片。
- **图片直接在文件管理器内查看。** 它带有一个查看器和一个[图库](../guia/guia.zh-CN.md#图库)，图库还会汇总子文件夹中的照片。你无需退出即可删除、复制或重命名。它可读取 20 多种图片格式，包括相机 RAW。请参见[格式表](#格式)。
- **隔离风险较高格式的读取程序。** PDF、视频、SVG、AVIF、HEIC、JPEG XL、PSD 和 JPEG 2000 由 `ffmpeg` 或 `pdftoppm` 在 `bubblewrap` 中打开，这是一个与系统其余部分隔离的环境。在其中它们没有网络，只接收该文件，并在内存、CPU 和时间限制下工作。其余格式由带大小上限的 Rust 代码读取。
- **不会覆盖你的文件。** 复制操作绝不会替换已存在的文件。撤销操作在改动项目之前会确认它仍是同一个项目。移到回收站需要确认。请参阅[数据保护](../guia/guia.zh-CN.md#数据保护与限制)。
- **它只是一个 4.3 MB 的单一可执行文件**，不需要 GTK、Qt，也不需要 KDE 的库。打开后它加载了 55 个共享库，相比之下 rustyfiles 为 64 个、PCManFM 为 84 个、Thunar 为 91 个、Dolphin 为 273 个。
- **数据不离开你的电脑。** 它不含任何网络代码、遥测或账户。[访问](../guia/guia.zh-CN.md#访问记录)历史记录保存在你的个人文件夹中，你可以暂停或清除它。

**局限。** 仅适用于 Linux x86-64。它不向屏幕阅读器（AT-SPI）公开其控件；为此另外保留了一个 [GTK 界面](../desarrollo/desarrollo.zh-CN.md#兼容性)。它不能浏览网络资源（SMB、SFTP），也不能进入压缩文件内部。它不在磁盘上保存缩略图。**在此处打开终端**使用 Konsole。

## 你可以做什么

- 用标签页（最多八个）浏览，并将每个标签页分为两个窗格，以便在文件夹之间复制。请参阅[同时处理两个文件夹](../guia/guia.zh-CN.md#同时处理两个文件夹)。
- 在[查看器](../guia/guia.zh-CN.md#查看图片)中查看照片，支持缩放、旋转和全屏，或在[图库](../guia/guia.zh-CN.md#图库)中一起查看，并可限定子文件夹层数。
- 筛选文件夹或[在子文件夹中搜索](../guia/guia.zh-CN.md#搜索与个性化)，不区分大小写和重音符号，还可通过输入首字母跳转到某个文件。
- 复制、移动、重命名和移到回收站，支持进度显示、取消和[撤销](../guia/guia.zh-CN.md#传输与撤销)。通过拖放和剪贴板与其他应用交换文件。
- 在[访问记录](../guia/guia.zh-CN.md#访问记录)和[最近](../guia/guia.zh-CN.md#访问记录)中查看你把时间花在哪里，保存[快捷方式](../guia/guia.zh-CN.md#快捷方式)和收藏夹，并从**计算机**[挂载、卸载和修复磁盘](../guia/guia.zh-CN.md#磁盘)。
- 选择浅色或深色主题、四种强调色、三种密度和五种图标大小。所有操作也都可以用[键盘](../guia/guia.zh-CN.md#键盘与鼠标)完成。
- 以全球使用人数最多的十种[语言](../guia/guia.zh-CN.md#语言)中的任意一种使用 Faro。它以系统语言启动，并可从菜单中更改。

## 格式

| 格式 | 在 Faro 查看器中 | 文件夹中的缩略图 |
| --- | --- | --- |
| JPEG | Rust | Rust，直接按缩小尺寸解码（从 1/2 到 1/8） |
| PNG、WebP | Rust，也支持动画 WebP | GdkPixbuf，WebP 仅静态 |
| 动画 GIF、BMP、TIFF、ICO | Rust | 隔离的 FFmpeg |
| QOI、DDS（DXT1、DXT3 和 DXT5）、HDR、OpenEXR | Rust。HDR 和 OpenEXR 被裁剪到可见范围，采用 sRGB | 隔离的 FFmpeg |
| PNM：PBM、PGM、PPM 和 PAM | Rust | 隔离的 FFmpeg；`.pnm` 文件用 Rust |
| Targa | Rust | Rust |
| 相机 RAW：DNG、CR2、CR3、NEF、ARW、RAF、ORF、RW2、PEF 及另外 17 种扩展名 | 相机保存的 JPEG 预览图，由 Rust 读取。Faro 不对传感器数据做显影 | 能填满单元格的最小预览图，由 Rust 读取 |
| SVG、SVGZ | 隔离的 FFmpeg 中的 librsvg，2048 px，使用系统字体 | 同上，256 px |
| AVIF、HEIC、HEIF、JPEG XL、PSD、JPEG 2000 | 隔离的 FFmpeg | 隔离的 FFmpeg |
| PDF | 系统应用 | 第一页，由隔离的 `pdftoppm` 生成 |
| 视频：MP4、MOV、M4V、3GP、MKV、WebM、AVI、OGV、MPEG、MTS、M2TS、FLV 和 WMV | 系统应用 | 第一帧，由隔离的 FFmpeg 生成 |
| 文本 | 系统应用 | **详细信息**中的 12 行摘录 |

“隔离”指在 `bubblewrap` 内运行，没有网络并受资源限制。如果文件超过[查看器](../guia/guia.zh-CN.md#查看图片)或[缩略图](../guia/guia.zh-CN.md#数据保护与限制)的大小限制、没有可用的隔离或缺少读取程序，则显示该文件类型的图标。查看器不编辑图片。

## 实测资源占用

![打开包含 10,000 个文件的文件夹：Faro 用时 59 ms，PCManFM 291 ms，Dolphin 299 ms，rustyfiles 318 ms，Thunar 488 ms](../infografias/apertura.gif)

Faro 1.1.1、PCManFM 1.4.0、Thunar 4.20.10、Dolphin 26.08.3 和 rustyfiles 1.3.5 于 2027 年 1 月 2 日在同一台电脑上、在同一批次中、在无 GPU 的虚拟 X 服务器（Xvfb）中、使用全新配置文件和 1170 × 744 的窗口进行测量。没有 GPU 对 rustyfiles 不利。打开文件夹的数字是六轮的中位数，缩略图的数字是五轮的中位数。每款文件管理器在各自的进程组中运行，为它启动的一切都计算在内，例如 Dolphin 的 `kioworker` 或 Thunar 的 `tumblerd`。

Faro 并非处处胜出：**从窗口复制时，对于大文件，它的中位数是五款中最差的**，对于 10,000 个小文件只胜过 rustyfiles（Faro 确保每个文件写入磁盘；PCManFM、Thunar 和 Dolphin 不这样做）。它们是三轮的中位数，范围相互重叠，大文件时与 PCManFM 的也重叠。方法、范围和其余测试见 [docs/rendimiento/comparativa.zh-CN.md](../rendimiento/comparativa.zh-CN.md)。

![48 张照片的缩略图：每张缩略图的 CPU，Thunar 23 ms，Dolphin 25 ms，Faro 27 ms，rustyfiles 89 ms，PCManFM 125 ms；Faro 在一个进程中占用 29.1 MiB](../infografias/miniaturas.gif)

## 编译与安装

在 CachyOS 和 Arch 上需要 NASM、Make、GCC、带 Cargo 的 Rust ≥ 1.85、pkgconf、SDL3 ≥ 3.2、wayland-client ≥ 1.24、libX11、Cairo、Pango、GLib/GIO ≥ 2.72、SQLite ≥ 3.38 和 GdkPixbuf。librsvg 的 `rsvg-convert` 命令在编译时将图标转换为 PNG。资源内嵌在可执行文件中。首次编译会下载 `visor/Cargo.lock` 中锁定的 Rust 库。Python 用于生成语言目录和运行测试。拖放到子文件夹以及操作搜索结果中的下级项目时使用 `openat2`。如果内核不允许受限路径解析，则拒绝该操作。

```sh
make -j
./build/faro .
make install
```
磁盘菜单使用 UDisks2 和桌面环境的 Polkit 授权代理。检查和修复 NTFS 需要 `ntfs-3g` 工具。

隔离格式的缩略图和查看器需要 `bubblewrap` 和带 librsvg 的 `ffmpeg`；PDF 需要 Poppler 的 `pdftoppm`。缺少它们时，这些文件显示为图标，查看器会提示无法打开。

按用户安装会替换可执行文件 `~/.local/bin/faro`，并更新菜单项及其图标。它不修改默认应用，也不修改收藏夹文件。如果已有打开的窗口，请另开一个以使用新的可执行文件。`make uninstall` 删除三个已安装的文件并保留收藏夹。

要让其他 KDE 应用用 Faro 打开文件夹并使用它的文件选择器，请查阅[与 KDE 的集成](../desarrollo/desarrollo.zh-CN.md#faro-与-kde-桌面的集成)。

## 文档

- [使用指南](../guia/guia.zh-CN.md)：打开、查看图片、标签页和窗格、键盘快捷键、语言和数据保护。
- [开发](../desarrollo/desarrollo.zh-CN.md)：GTK 界面、与 KDE 的集成、测试、如何测量和代码地图。
- [Faro 与 PCManFM、Thunar、Dolphin 和 rustyfiles 的对比](../rendimiento/comparativa.zh-CN.md)：版本、方法、带取值范围的数字、比较的局限以及如何复现。
- [早期测量](../rendimiento/historial.zh-CN.md)：Faro 0.2.x 与 Dolphin 的对比、与 Faro 的 GTK 变体的对比，以及迁移到 SDL3 期间的测量。
- [更改记录](../changelog/CHANGELOG.zh-CN.md)：每个版本带来的内容。
- [信息图](../infografias/)：本文档中的 GIF。`make infografias` 使用 [tools/infografias](../../tools/infografias/) 根据 `datos.json` 重新生成。
- 在 Faro 内，按 **F1** 打开快捷键帮助，其中有一页专门介绍查看器和图库。
