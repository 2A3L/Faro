[English](comparativa.en.md) · **中文** · [हिन्दी](comparativa.hi.md) · [Español](comparativa.md) · [العربية](comparativa.ar.md) · [Français](comparativa.fr.md) · [বাংলা](comparativa.bn.md) · [Português](comparativa.pt-BR.md) · [Русский](comparativa.ru.md) · [Bahasa Indonesia](comparativa.id.md)

# Faro 1.0 与其他文件管理器对比 · 2026 年 12 月 31 日

在同一台机器上进行的两项测试，使用全新的配置文件，运行于 1440 × 960 的虚拟 X 服务器（Xvfb）上，无合成器。窗口尺寸为 1170 × 744。数值为中位数；方括号内是各轮的最小值和最大值。

![打开一个包含 10,000 个文件的文件夹](../infografias/apertura.gif)

- 机器：CachyOS x86-64、6.18 LTS 内核、SDL 3.4.20、Cairo 1.18.6、GdkPixbuf 2.44.8 搭配 glycin 2.2.6、FFmpeg 9.0.2 和 bubblewrap 0.13.1。
- 开发中的 Faro 1.0，基于 `8ee60c5` · SHA-256 `53e6e4b560ac96df74f49757b0259a9ee64a002c5d1a4a03967396e2116c45f2` · 4,891,392 字节。
- PCManFM 1.4.0（GTK 3，LXDE）· `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`。
- Thunar 4.20.10（GTK 3，Xfce），搭配 tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`。
- Dolphin 26.08.3，搭配 kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`。

## 测量方法

- **独立分组。** 每个文件管理器都运行在自己的控制组（`systemd-run --user --scope`）中，组内带有一条私有 D-Bus 总线。CPU 和内存包含脱离其进程树的进程，例如 Dolphin 的 `kioworker`（它们挂在 init 之下），以及文件管理器激活的服务：Thunar 的 `tumblerd` 和 `xfconfd`，以及 PCManFM 和 Thunar 中 GdkPixbuf 的 `glycin` 读取器（用 `bwrap` 隔离）。
- **会话服务。** 计时开始前，总线先启动桌面环境中本就在运行的内容：门户（portal）和无障碍总线。它们的启动和内存不计入；此后它们为文件管理器服务所消耗的 CPU 则计入。
- **内存。** PSS：程序自身的内存，加上与其他程序共享的内存中应分摊给它的部分。它是组内所有存活进程之和。
- **配置文件。** 图标视图，本地文件缩略图不设大小上限。PCManFM 自带 2 MiB 的上限，刚好略高于这些照片的大小；Thunar 则把工作交给 `tumbler`，后者的上限同样被取消。图标大小采用各自的出厂默认值。配置见 `tests/bench_apps.py`。

## 打开文件夹

使用 `tests/bench_dolphin.py`，每行六轮，顺序交替。文件夹位于 tmpfs 中，内容是空文本文件。**可见** 是指直到看到前两个名称和文件总数所用的时间；**CPU** 是到那一帧为止消耗的 CPU 时间。RSS 是窗口进程的值，共享内存全额计入。

| 文件数 | 文件管理器 | 可见（ms） | 打开时的 CPU（ms） | 组的 PSS（MiB） | 窗口的 RSS（MiB） |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro 1.0 | 54 [47–69] | 43 [41–53] | 16.0 | 37.1 |
| 100 | PCManFM | 139 [102–207] | 158 [143–162] | 38.5 | 51.7 |
| 100 | Thunar | 206 [194–211] | 239 [234–266] | 70.5 | 52.8 |
| 100 | Dolphin | 392 [236–644] | 238 [208–263] | 88.6 | 115.2 |
| 10,000 | Faro 1.0 | 73 [57–104] | 66 [61–70] | 19.0 | 40.0 |
| 10,000 | PCManFM | 322 [300–366] | 372 [362–393] | 46.5 | 59.7 |
| 10,000 | Thunar | 510 [493–675] | 652 [627–679] | 102.2 | 84.4 |
| 10,000 | Dolphin | 420 [310–883] | 597 [592–672] | 98.5 | 125.0 |

各轮之间 PSS 几乎没有变化：每一行都小于 0.5 MiB。在 10,000 个文件时，Faro 显示文件夹的速度是排在第二的 PCManFM 的 4.4 倍，CPU 用量为其 18%，内存为其 41%。即使文件夹中只有文本文件，PCManFM 和 Thunar 也会启动 `glycin` 读取器：它们就是这样加载自己的 SVG 图标的。

**空闲时**，打开后的 1.5 秒内，Faro 在 12 轮中有 10 轮消耗了 1 ms CPU。PCManFM 和 Thunar 在所有轮次中都是 0 ms，Dolphin 有两轮是 1 ms。即使没有工作，Faro 也会定期唤醒。

## 照片缩略图

使用 `tests/bench_imagenes.py`，每个文件管理器五轮，顺序交替，另有一轮预热不计入。文件夹中有 48 张 4000 × 3000 的 JPEG（共 92 MiB），加入了噪点使其体积与真实照片相当，且不含 EXIF 缩略图。**完成** 是指在连续两秒无变化之前窗口的最后一次变化，此时缩略图已显示在视野中。600 像素或更少的变化（例如闪烁的光标）不计。

![48 张照片的缩略图](../infografias/miniaturas.gif)

| 文件管理器 | 视野内 | 完成（ms） | CPU（ms） | 每张缩略图的 CPU | 组的 PSS（MiB） | 进程数 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro 1.0 | 24 | 507 [506–548] | 675 [639–690] | 28 ms | 26.5 [25.5–28.9] | 1 |
| PCManFM | 48 | 5946 [5786–6120] | 5986 [5875–6241] | 125 ms | 39.8 [39.1–40.3] | 7 |
| Thunar | 48 | 1195 [1141–1761] | 1232 [1176–1742] | 26 ms | 74.3 [71.9–75.0] | 12 |
| Dolphin | 48 | 1131 [1111–1402] | 1403 [1267–1488] | 29 ms | 118.7 [113.2–122.8] | 8 |

按各自出厂默认的图标大小，其他几款显示的缩略图数量是 Faro 的两倍；在 Thunar 中，最后一行被窗口边缘截断。因此这里比较的是每张缩略图的 CPU 用量。Thunar 比 Faro 少用 2 ms，Dolphin 多用 1 ms。PCManFM 用 `glycin` 完整解码每张照片，用量是 4.4 倍。Faro 占用的组内存最少，且只有一个进程，但视野内的缩略图只有一半：该项比较并非在相同数量下进行。只有 Thunar 的主进程（25.2 MiB）单独占用的内存略低于 Faro（26.5 MiB）。各自的进程：

- PCManFM：`pcmanfm` 以及 `bwrap` 内的 `glycin` 读取器。
- Thunar：`thunar`、`tumblerd`、`xfconfd` 以及 `bwrap` 内的 `glycin` 读取器。
- Dolphin：`dolphin` 和七个 `kioworker`。

用上述方法测量，这些改动之前的 Faro 版本（`8ee60c5`）每张缩略图消耗 90 ms，因为它把整张照片交给 glycin 处理。

**第二次访问。** 用同一配置文件重新打开时，Dolphin 和 Thunar 从磁盘缓存中读取缩略图：CPU 为 351 ms 和 373 ms。PCManFM 又消耗了 6045 ms。Faro 不在磁盘上保存缩略图，消耗了 708 ms。

![Faro 数据一览](../infografias/resumen.gif)

## 复制、日常使用与 rustyfiles · 2027 年 1 月 2 日

使用 Faro 1.1.0 加上由 1.1.1 发布的按组 `fsync` 复制（SHA-256 `8dbfe752637f81632e7705e5a3da70a3eb0195b69164ba35a8bfb39bc9eca0ba`）测量，在同一台 CachyOS 机器上。复制、回收站、日常使用以及与 rustyfiles 的对比使用 NVMe SSD 上的 ext4；1,000 和 100,000 个文件的文件夹位于 tmpfs 上，与第一次测试相同。机器负载较高且不稳定，因此复制时间很分散：请看范围。除另有说明外，数值为三轮的中位数；方括号内为最小值和最大值。每个表格是不同的一批测试，负载各不相同：不要将一个表格的时间与另一个表格的时间相比较。

### 复制和回收站

在发布副本之前，Faro 用 `fsync` 确保每个文件写入磁盘。1.1.0 及之前是逐个处理；现在会先启动写入，再按每组 32 个确保写入。`cp` 不确保任何内容，因此可比的是 `cp` 之后再执行 `sync`。

| 场景，使用无窗口的复制引擎 | Faro | `cp` | `cp` + `sync` |
| --- | ---: | ---: | ---: |
| 一个文件夹中的 10,000 个 4 KiB 文件 | 1.6 s [1.6–1.8] | 0.15 s [0.14–0.22] | 0.21 s [0.18–0.24] |
| 150 个 22 MiB 文件 | 70.9 s [69.3–72.6] | 25.8 s [19.7–26.5] | 64.2 s [60.9–64.9] |
| 一个 4 GiB 文件 | 68.3 s [67.6–76.5] | 70.2 s [52.2–88.0] | 85.1 s [71.6–101.3] |
| 将 20 个含 1,000 个文件的文件夹移到回收站 | 0.05 s [0.03–0.06] | — | `gio trash` 为 0.06 s [0.05–0.07] |

在 4 GiB 文件和回收站的场景中，范围相互重叠：没有得到证实的差异。这一改进适用于复制**文件夹**。如果选中许多单独的文件，每个文件会分别发布，并等待各自的 `fsync`。

### Faro 与 Linux 版 rustyfiles 1.3.5

[rustyfiles](https://github.com/gelenmedya/rustyfiles) 公布的是其在 Windows 11 上的数据，Windows 版使用另一套复制引擎。这里测量的是它的 Linux x86-64 AppImage（SHA-256 `fd18258de50565f97e1404b0da839b9158c31ed64d4e78282a43f6ff250cd618`），隔离运行且无网络。屏幕是虚拟的，没有 GPU：rustyfiles 用 llvmpipe 绘制，这会耗费它的时间和内存。**打开数据不适用于带 GPU 的桌面。**

| 测试 | Faro | rustyfiles |
| --- | ---: | ---: |
| 打开 1,000 个文件 | 83 ms · 13.7 MiB | 294 ms · 155.8 MiB |
| 打开 10,000 个文件 | 86 ms · 16.3 MiB | 305 ms · 158.1 MiB |
| 打开 100,000 个文件 | 315 ms · 42.4 MiB | 396 ms · 170.2 MiB |
| 复制 10,000 个 4 KiB 文件 | 1.9 s [1.5–22.5] | 35.7 s [25.6–56.9] |
| 复制 150 个 22 MiB 文件 | 40.1 s [38.9–57.0] | 91.6 s [74.8–94.6] |

打开时间从启动程序算起，到窗口的最后一次变化为止。复制时间从 **Ctrl + V** 算起，到所有文件都以最终名称出现为止。根据其代码（`crates/rf-linux/src/ops.rs`），在 Linux 上 rustyfiles 对每个文件逐个执行一次 `fsync`。

### 打开包含 1,000 和 100,000 个文件的文件夹

方法与[第一项测试](#打开文件夹)相同，共六轮。

| 文件管理器 | 1,000：可见（ms） | 1,000：PSS（MiB） | 100,000：可见（ms） | 100,000：PSS（MiB） |
| --- | ---: | ---: | ---: | ---: |
| Faro | 59 [57–312] | 16.8 | 156 [126–247] | 45.5 |
| PCManFM | 140 [125–154] | 39.9 | 2428 [2279–2494] | 120.5 |
| Thunar | 226 [198–253] | 73.5 | 4397 [3883–4897] | 380.9 |
| Dolphin | 304 [259–15936] | 79.5 | 1293 [988–4654] | 177.2 |

### Faro 的日常使用

仅测 Faro，因此不说明其他软件是否做得更好。五轮。时间从按键算起，到屏幕发生变化为止。

| 测试 | 结果 |
| --- | ---: |
| 在 10,000 个文件中按 **PgDn**，到第一次变化 | 17 ms [16–23] |
| 在 10,000 个文件上新建标签页 | 35 ms [29–41] |
| 1 个和 6 个各含 10,000 个文件的标签页的内存 | 18.4 和 33.0 MiB |
| 用 **Space** 预览一张 1200 万像素的 JPEG | 78 ms [76–105] |
| 在 100,000 个文件中搜索子文件夹，从按 **Ctrl + Shift + F** 起算，包含遍历 | 164 ms [150–172] |
| 5 秒内每秒 1,000 次重命名：Faro 的 CPU | 640 ms [580–690] |
| 一秒后看到一个新文件 | 150 ms [138–205] |

**子文件夹搜索在达到 100,000 个条目时停止**，并提示结果不完整。未测量每一帧的耗时。

### Windows

没有 Faro 在 Windows 上的数据，因为 Faro 不能在 Windows 上运行：它是为 Linux x86-64 编写的，直接调用其内核。在 WSL2 下测量的将是虚拟机内的 Linux，无法与 Windows 的文件管理器比较。

## 局限

- 照片为合成图像，不含 EXIF 缩略图。对于相机拍摄的照片，其他文件管理器可能使用内嵌缩略图。
- 系统缓存为热缓存；与其他文件管理器对比的打开测试以及缩略图测试使用 tmpfs 中的文件。未测量磁盘冷读取。
- Xvfb 没有 GPU，也没有合成器。在 Wayland 桌面上，KWin 或其他合成器会参与其中。
- 测试批次期间，这台 20 线程的机器上还有其他活动进程。各轮交替文件管理器的顺序；绝对时间在不同批次之间可能有差异，数值只能在同一批次内比较。
- 未测量 PCManFM-Qt：其库 `libfm-qt` 无法在不升级整个系统的情况下下载。
- Faro 1.0 在自身进程内解码扫描次数不超过四次的顺序式 JPEG（RGB 或灰度）。渐进式、CMYK 和不完整的 JPEG 仍交给隔离运行的 glycin 处理。

## 如何复现

需要 Python 3、Pillow、带西班牙语数据的 Tesseract、Xvfb、xauth、xdotool、dbus-run-session、`gdbus`、一个 systemd 用户服务管理器以及各文件管理器。

```sh
make
apps="--app Dolphin=/usr/bin/dolphin --app PCManFM=/usr/bin/pcmanfm --app Thunar=/usr/bin/thunar"
python3 -B tests/bench_dolphin.py build/faro $apps --rondas 6
python3 -B tests/bench_imagenes.py build/faro $apps --rondas 5
python3 -B tests/bench_dolphin.py build/faro $apps --tamanos 1000,100000 --rondas 6
python3 -B tests/bench_copia.py build/fs.o
python3 -B tests/bench_uso.py build/faro --rondas 5
# squashfs-root 是「rustyfiles-linux-x86_64.AppImage --appimage-extract」生成的目录
python3 -B tests/bench_rustyfiles.py build/faro squashfs-root
```

`bench_copia.py` 和 `bench_rustyfiles.py` 写入 `~/.cache`，需要约 10 GiB 可用空间。后者还需要 `bubblewrap`。

另有 PCManFM-Qt 的配置（`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`），尚未测试。截图保存在系统临时目录下的 `faro-bench-listado` 和 `faro-bench-imagenes` 中，或 `--capturas` 指定的位置。截图的侧边栏会显示本机的磁盘：分享前请先检查。

信息图由 `tools/infografias/datos.json` 通过 `make infografias` 生成，需要 `rsvg-convert` 和 `ffmpeg`。数值抄自该批次的中位数，结论据此撰写。`generar.py` 绘制 SVG，`animar.py` 为其制作动画：让柱条增长、数字递增，并使最后一帧与 SVG 完全一致。
