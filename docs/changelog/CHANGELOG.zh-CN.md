[English](CHANGELOG.en.md) · **中文** · [हिन्दी](CHANGELOG.hi.md) · [Español](CHANGELOG.md) · [العربية](CHANGELOG.ar.md) · [Français](CHANGELOG.fr.md) · [বাংলা](CHANGELOG.bn.md) · [Português](CHANGELOG.pt-BR.md) · [Русский](CHANGELOG.ru.md) · [Bahasa Indonesia](CHANGELOG.id.md)

# 更改记录

## 1.1.1 · 2027 年 1 月 2 日

### 复制

- 复制包含大量小文件的文件夹耗时大幅缩短：数据按每组 32 个确保写入磁盘，而不是逐个文件处理。
- 仍会在文件与文件之间响应取消，在确保每组写入磁盘时也是如此。

### 文档与测试

- [对比文档](../rendimiento/comparativa.zh-CN.md)新增了复制、包含 1,000 和 100,000 个文件的文件夹、日常使用以及 rustyfiles。
- 对比文档现在用相同的测试和相同的方法测量五款文件管理器（Faro、PCManFM、Thunar、Dolphin 和 rustyfiles），并指出 Faro 未胜出之处。
- 指南注明了子文件夹搜索的 100,000 个条目上限。
- 新的测量：`tests/bench_copia.py`、`tests/bench_uso.py` 和 `tests/bench_rustyfiles.py`。

## 1.1.0 · 2027 年 1 月 1 日

### 界面

- 在**计算机**中，每个本地磁盘的菜单都可选择只读或读写访问、卸载并检查驱动器。以可写方式挂载失败时会打开**修复**。修复需要确认。
- 有两个或更多标签页时，标签栏显示在路径栏上方。只剩一个标签页时，标签栏会隐藏。
- 在有多个标签页的窄窗口中，路径栏位于**位置**右侧，并让面板标题保持可见。

### 文档

- README 说明了 [Faro 的版本号规则](../../README.md#versionado)。
- README 链接到[使用指南](../guia/guia.zh-CN.md)和[开发指南](../desarrollo/desarrollo.zh-CN.md)。将 Faro 集成到 KDE 的说明现在已提供全部十种语言版本。
- Faro 0.2.x 的测量结果原先分散在 `dolphin.md` 和 `rendimiento.md` 中，现在汇总到单独的[历史记录](../rendimiento/historial.zh-CN.md)，与 [Faro 1.0 对比](../rendimiento/comparativa.zh-CN.md)分开。
- 翻译后的 README 位于 `docs/readme/`，更改记录位于 `docs/changelog/`。

## 1.0.1 · 2027 年 1 月 1 日

### 语言

- 界面提供使用人数最多的十种语言：英语、中文、印地语、西班牙语、阿拉伯语、法语、孟加拉语、葡萄牙语、俄语和印度尼西亚语。
- Faro 按 `LC_ALL`、`LC_MESSAGES`、`LANG` 和 `LANGUAGE` 以系统语言启动。如果没有该语言，则使用英语；若为 `C` 或 `POSIX`，则使用西班牙语。
- ☰ → **语言** 即时切换语言，并将选择保存到 `~/.config/faro/language.v1`。如果删除该文件，Faro 会重新跟随系统。
- 中文以简体中文字形绘制。阿拉伯语在每一行内从右向左阅读；窗口布局不做镜像翻转。
- 应用程序菜单项以十种语言提供通用名称、描述和关键词。
- 查看器使用系统的小数分隔符书写大小。

### 界面

- 快捷键帮助的标题、访问记录的标题、外观的标题以及列的排序箭头按文字宽度定位，因此较长的文字不会重叠。

### 文档

- README、对比文档、性能测量结果以及与 Dolphin 的比较均提供十种语言版本，每份文档开头都有一个切换语言的栏。

### 开发

- 可翻译的文本位于 `i18n/*.po`。`make pot` 重新生成模板，编译时将语言目录转换为可执行文件内的表。
- `tests/i18n.py` 检查语言目录，`tests/language.py` 检查语言切换以及从环境中检测语言。

## 1.0 · 2027 年 1 月 1 日

首个发布版本。[版本说明](https://github.com/2A3L/Faro/releases/tag/v1.0)概述了其内容。
