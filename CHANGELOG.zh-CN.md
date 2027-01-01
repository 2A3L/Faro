[English](CHANGELOG.en.md) · **中文** · [हिन्दी](CHANGELOG.hi.md) · [Español](CHANGELOG.md) · [العربية](CHANGELOG.ar.md) · [Français](CHANGELOG.fr.md) · [বাংলা](CHANGELOG.bn.md) · [Português](CHANGELOG.pt-BR.md) · [Русский](CHANGELOG.ru.md) · [Bahasa Indonesia](CHANGELOG.id.md)

# 更改记录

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
