[English](CHANGELOG.en.md) · [中文](CHANGELOG.zh-CN.md) · [हिन्दी](CHANGELOG.hi.md) · **Español** · [العربية](CHANGELOG.ar.md) · [Français](CHANGELOG.fr.md) · [বাংলা](CHANGELOG.bn.md) · [Português](CHANGELOG.pt-BR.md) · [Русский](CHANGELOG.ru.md) · [Bahasa Indonesia](CHANGELOG.id.md)

# Cambios

## 1.1.1 · 2 de enero de 2027

### Copia

- Copiar una carpeta con muchos archivos pequeños tarda mucho menos: los datos se aseguran en disco en grupos de 32 en vez de archivo por archivo.
- La cancelación se sigue atendiendo entre archivo y archivo, también al asegurar cada grupo.

### Documentación y pruebas

- La [comparativa](../rendimiento/comparativa.md) añade copia, carpetas de 1.000 y 100.000 archivos, uso diario y rustyfiles.
- La comparativa mide ahora los cinco exploradores (Faro, PCManFM, Thunar, Dolphin y rustyfiles) en las mismas pruebas y con el mismo método, y dice dónde Faro no gana.
- La guía indica el límite de 100.000 entradas de la búsqueda en subcarpetas.
- Nuevas mediciones: `tests/bench_copia.py`, `tests/bench_uso.py` y `tests/bench_rustyfiles.py`.

## 1.1.0 · 1 de enero de 2027

### Interfaz

- En **Equipo**, el menú de cada disco local permite elegir el acceso de lectura o escritura, desmontar y comprobar la unidad. Si falla el montaje con escritura, se abre **Reparar**. Reparar exige confirmación.
- Con dos o más pestañas, la barra de pestañas aparece encima de la barra de ruta. Cuando solo queda una, la barra de pestañas se oculta.
- En ventanas estrechas con varias pestañas, la barra de ruta queda a la derecha de **Lugares** y deja visible el encabezado del panel.

### Documentación

- El README explica el [versionado de Faro](../../README.md#versionado).
- El README enlaza la [guía de uso](../guia/guia.md) y la [guía de desarrollo](../desarrollo/desarrollo.md). Las instrucciones para integrar Faro con KDE están ahora en los diez idiomas.
- Las mediciones de Faro 0.2.x, antes repartidas entre `dolphin.md` y `rendimiento.md`, se reúnen en un [historial](../rendimiento/historial.md) separado de la [comparativa de Faro 1.0](../rendimiento/comparativa.md).
- Los README traducidos están en `docs/readme/` y los registros de cambios en `docs/changelog/`.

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
