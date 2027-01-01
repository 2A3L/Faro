[English](CHANGELOG.en.md) · [中文](CHANGELOG.zh-CN.md) · [हिन्दी](CHANGELOG.hi.md) · **Español** · [العربية](CHANGELOG.ar.md) · [Français](CHANGELOG.fr.md) · [বাংলা](CHANGELOG.bn.md) · [Português](CHANGELOG.pt-BR.md) · [Русский](CHANGELOG.ru.md) · [Bahasa Indonesia](CHANGELOG.id.md)

# Cambios

## 1.0.1 · 1 de enero de 2027

### Idiomas

- La interfaz está en los diez idiomas más hablados: inglés, chino, hindi, español, árabe, francés, bengalí, portugués, ruso e indonesio.
- Faro arranca en el idioma del sistema, según `LC_ALL`, `LC_MESSAGES`, `LANG` y `LANGUAGE`. Si ese idioma no está, usa el inglés; con `C` o `POSIX`, el español.
- ☰ → **Idioma** cambia el idioma en el momento y guarda la elección en `~/.config/faro/language.v1`. Si borras ese archivo, Faro vuelve a seguir al sistema.
- El chino se dibuja con las formas del chino simplificado. El árabe se lee de derecha a izquierda dentro de cada línea; la disposición de la ventana no se invierte.
- La entrada del menú de aplicaciones tiene nombre genérico, descripción y palabras clave en los diez idiomas.
- El visor escribe los tamaños con el separador decimal del sistema.

### Interfaz

- El título de la guía de atajos, el de Visitas, el encabezado de Apariencia y la flecha de orden de las columnas se colocan según el ancho del texto, así que los textos más largos no se solapan.

### Documentación

- El README, la comparativa, las mediciones de rendimiento y la comparación con Dolphin están en los diez idiomas, con una barra para cambiar de idioma al principio de cada documento.

### Desarrollo

- Los textos traducibles están en `i18n/*.po`. `make pot` regenera la plantilla y la compilación convierte los catálogos en tablas dentro del ejecutable.
- `tests/i18n.py` comprueba los catálogos y `tests/language.py` el cambio de idioma y la detección desde el entorno.

## 1.0 · 1 de enero de 2027

Primera versión publicada. Las [notas de la versión](https://github.com/2A3L/Faro/releases/tag/v1.0) resumen lo que trae.
