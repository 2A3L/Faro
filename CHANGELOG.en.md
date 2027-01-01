**English** · [中文](CHANGELOG.zh-CN.md) · [हिन्दी](CHANGELOG.hi.md) · [Español](CHANGELOG.md) · [العربية](CHANGELOG.ar.md) · [Français](CHANGELOG.fr.md) · [বাংলা](CHANGELOG.bn.md) · [Português](CHANGELOG.pt-BR.md) · [Русский](CHANGELOG.ru.md) · [Bahasa Indonesia](CHANGELOG.id.md)

# Changes

## 1.0.1 · January 1, 2027

### Languages

- The interface is available in the ten most spoken languages: English, Chinese, Hindi, Spanish, Arabic, French, Bengali, Portuguese, Russian, and Indonesian.
- Faro starts in the system language, according to `LC_ALL`, `LC_MESSAGES`, `LANG`, and `LANGUAGE`. If that language is not available, it uses English; with `C` or `POSIX`, Spanish.
- ☰ → **Language** changes the language immediately and saves the choice in `~/.config/faro/language.v1`. If you delete that file, Faro goes back to following the system.
- Chinese is drawn with Simplified Chinese letterforms. Arabic reads from right to left within each line; the window layout is not mirrored.
- The application menu entry has a generic name, description, and keywords in the ten languages.
- The viewer writes sizes with the system’s decimal separator.

### Interface

- The title of the Hotkeys guide, that of Visits, the Appearance heading, and the column sort arrow are positioned according to the width of the text, so longer texts do not overlap.

### Documentation

- The README, the comparison, the performance measurements, and the comparison with Dolphin are available in the ten languages, with a bar for switching languages at the top of each document.

### Development

- The translatable texts are in `i18n/*.po`. `make pot` regenerates the template, and the build turns the catalogs into tables inside the executable.
- `tests/i18n.py` checks the catalogs, and `tests/language.py` checks language switching and detection from the environment.

## 1.0 · January 1, 2027

First published version. The [release notes](https://github.com/2A3L/Faro/releases/tag/v1.0) summarize what it brings.
