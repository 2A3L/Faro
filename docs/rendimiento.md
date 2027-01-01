[English](rendimiento.en.md) · [中文](rendimiento.zh-CN.md) · [हिन्दी](rendimiento.hi.md) · **Español** · [العربية](rendimiento.ar.md) · [Français](rendimiento.fr.md) · [বাংলা](rendimiento.bn.md) · [Português](rendimiento.pt-BR.md) · [Русский](rendimiento.ru.md) · [Bahasa Indonesia](rendimiento.id.md)

# Rendimiento de Faro · 12 de diciembre de 2026

Mediciones de Faro 0.2.1 frente a sus propias variantes. Las cifras de Faro 1.0 y la comparación con otros exploradores están en [comparativa.md](comparativa.md).

## Faro 0.2.1 con pestañas y doble panel

Con 10.000 archivos, Faro 0.2.1 usó **18,91 MiB de memoria proporcional (PSS)**. Las funciones nuevas añadieron 0,28 MiB frente a la versión ligera anterior en esa prueba. La variación entre rondas de ambos clientes SDL3 se solapa. Los tiempos no permiten asegurar que uno sea más rápido que el otro. Ambas variantes de GTK tardaron más y ocuparon más memoria en las ocho rondas con 10.000 archivos.

Medianas de 64 ejecuciones en Xvfb, ocho por fila. Alternamos el orden de los cuatro clientes en cada tamaño de carpeta. Inicio y entrada incluyen el contador exacto de archivos en pantalla. Los tiempos están en milisegundos y la memoria en MiB.

| Archivos | Variante | Inicio | Entrar | Filtrar | RSS | PSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.1 | 58,03 | 8,18 | 4,31 | 34,41 | 15,96 |
| 100 | SDL3 `b6679d8` | 56,45 | 10,58 | 4,30 | 34,25 | 15,86 |
| 100 | GTK 4 con Cairo | 207,51 | 34,61 | 14,57 | 177,70 | 130,44 |
| 100 | GTK 4 sin GL ni Vulkan | 138,46 | 35,17 | 21,33 | 59,78 | 35,14 |
| 10.000 | Faro 0.2.1 | 54,27 | 24,30 | 4,40 | 37,35 | 18,91 |
| 10.000 | SDL3 `b6679d8` | 58,98 | 26,40 | 4,36 | 37,03 | 18,63 |
| 10.000 | GTK 4 con Cairo | 287,25 | 105,76 | 40,61 | 197,27 | 149,95 |
| 10.000 | GTK 4 sin GL ni Vulkan | 226,19 | 111,69 | 40,20 | 78,79 | 54,34 |

Se midió el proceso principal en una ventana de 1170 × 744 con archivos vacíos en tmpfs y cachés del sistema calientes. Compara filas de la misma tanda. La carga del equipo y el reparto de las páginas compartidas cambian entre pruebas. El SHA-256 de Faro 0.2.1 fue `df5e72db6f6e49999698ff71ec7b4e7067b830d6d927aa87275d8d3277313f8b`.

### Dos carpetas de 10.000 archivos

En cinco ciclos dentro del mismo proceso, los dos paneles visibles usaron una mediana de **26,46 MiB PSS** y 44,59 MiB RSS. En cinco intervalos de reposo de dos segundos no se registraron ticks de CPU. Al cerrar las vistas, los monitores de carpetas volvieron de seis a cuatro y los descriptores se mantuvieron en trece. La memoria proporcional se estabilizó alrededor de 26,5 MiB en los últimos tres ciclos y quedó por encima de los 16,15 MiB de la pestaña de control al inicio. Al salir se liberó el proceso.

### Intercambio de archivos

Se comprobó la copia por portapapeles en ambas direcciones con Dolphin 26.08.3 en KWin virtual. El arrastre en ambas direcciones se probó en Sway sobre Wayland y en X11. Estas pruebas comprueban interoperabilidad. No miden el rendimiento de Dolphin ni el de la sesión personal de KDE.

---

## Primera migración a SDL3, revisión `b6679d8`

En la prueba con 10.000 archivos, el cliente de SDL3 utilizó **15,18 MiB de memoria proporcional** frente a 143,05 MiB del cliente GTK 4 con Cairo. El control adicional de GTK con GL y Vulkan desactivados usó 52,91 MiB. La diferencia se mantuvo en las seis rondas frente a ambas variantes.

## Resultados en X11 aislado

Medianas de seis procesos nuevos por fila. Cada ronda cambió el orden de los tres clientes. Hubo 36 ejecuciones válidas, además de las calibraciones. Los tiempos están en milisegundos y las memorias en MiB.

| Archivos | Variante | Inicio | Entrar | Filtrar | RSS | PSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | SDL3 | 46,72 | 8,50 | 4,33 | 34,20 | 14,16 |
| 100 | GTK 4 con Cairo | 150,28 | 27,78 | 11,75 | 177,74 | 126,78 |
| 100 | GTK 4 sin GL ni Vulkan | 107,01 | 29,25 | 10,55 | 59,95 | 34,36 |
| 10.000 | SDL3 | 46,69 | 20,02 | 4,26 | 36,95 | 15,18 |
| 10.000 | GTK 4 con Cairo | 220,99 | 82,00 | 40,81 | 197,28 | 143,05 |
| 10.000 | GTK 4 sin GL ni Vulkan | 178,44 | 91,39 | 40,81 | 79,21 | 52,91 |

Con 10.000 entradas, las seis mediciones del cliente ligero dieron entre 43,02 y 51,50 ms de inicio, 18,14 y 25,67 ms al entrar, y 3,78 y 4,83 ms al filtrar. Su RSS osciló entre 36,84 y 37,11 MiB y la PSS entre 15,12 y 18,75 MiB. La memoria proporcional reparte las páginas compartidas entre procesos y puede variar con otras aplicaciones abiertas.

## Cómo repetir la comparación

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

- CachyOS x86-64, SDL 3.4.20, GTK 4.24.1. Xvfb de 1440 × 960 a 24 bits y ventana de 1170 × 744. Cada proceso abrió un perfil temporal limpio. Los archivos de prueba estaban vacíos en un tmpfs y se conservaron las cachés del sistema.
- Inicio y entrada terminan al ver en pantalla los dos primeros nombres ordenados y el total exacto. La referencia se calibra por OCR fuera del cronómetro. El filtro termina al ver un único resultado y su contador. El script también informa cuándo aparece el primer nombre.
- Cada dato de memoria usa tres muestras del proceso principal tomadas en reposo. Los servicios auxiliares, el escritorio completo, las bibliotecas de imágenes reales y el almacenamiento en frío quedan fuera de esta comparación.
- La prueba funcional de 10.000 archivos comprueba además la primera etiqueta visible antes de mover el foco, al pulsar Inicio y al regresar desde otra carpeta. Una carpeta de control con un único archivo proporciona la referencia.

## Wayland

En un compositor wlroots aislado sobre Xvfb con Pixman, el cliente Wayland nativo abrió una carpeta, cambió de tamaño, navegó por teclado y cerró con el botón de ventana al 100 % y al 150 %. Después de navegar en una carpeta con un archivo se observaron 14,25 y 21,39 MiB de PSS respectivamente. Los mapas del proceso no contenían GTK, Qt, libdecor, GL, LLVM ni Vulkan. Esta comprobación no mide los tiempos en KWin ni el consumo de una galería de imágenes.

## Ejecutables comprobados

| Cliente | SHA-256 del ejecutable |
| --- | --- |
| SDL3 de la migración, revisión `b6679d8` | `102a9e68683f95de823699b6d6f9c0dc5ba516ff5ec34654fd58afd89e4cda67` |
| GTK anterior, revisión `dd30b9a` | `e2adbc5c5b6ca51d69c10a88d00babe744384544a2685694bad2c0836b2d7a85` |

Los hashes identifican los binarios medidos. Una compilación en otra ruta o con otras herramientas puede incluir símbolos de depuración distintos.
