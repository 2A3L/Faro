[English](historial.en.md) · [中文](historial.zh-CN.md) · [हिन्दी](historial.hi.md) · **Español** · [العربية](historial.ar.md) · [Français](historial.fr.md) · [বাংলা](historial.bn.md) · [Português](historial.pt-BR.md) · [Русский](historial.ru.md) · [Bahasa Indonesia](historial.id.md)

# Mediciones anteriores · Faro 0.2.x

Mediciones del 12 de diciembre de 2026, anteriores a la [comparativa actual](comparativa.md). Se conservan como registro; las cifras actuales están en esa comparativa. Usan un método distinto al actual, descrito en [Cómo se mide](comparativa.md#cómo-se-mide), así que sus cifras no son comparables con las de esa comparativa.

## Faro y Dolphin en el mismo equipo

### Faro 0.2.2 y Dolphin 26.08.3

Medianas del 12 de diciembre de 2026. Con 10.000 archivos, Faro 0.2.2 usó **59,22 MiB menos de memoria proporcional** que Dolphin, una reducción del 78,6 %. La PSS de Faro osciló entre 16,08 y 16,19 MiB y la de Dolphin entre 75,29 y 75,42 MiB.

| Archivos | Aplicación | PSS (MiB) | RSS (MiB) | CPU inicial (ms) | CPU en reposo | Visible (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.2 | 13,20 | 34,36 | 30 | 0 % | 46,02 |
| 100 | Dolphin | 65,47 | 116,88 | 170 | 0 % | 224,48 |
| 10.000 | Faro 0.2.2 | 16,14 | 37,36 | 40 | 0 % | 44,84 |
| 10.000 | Dolphin | 75,36 | 126,62 | 525 | 0 % | 294,17 |

El SHA-256 de Faro 0.2.2 fue `b720806d681dc800d9ac067109d27b0379764256486fb068a5485c7712dfa624`. Se utilizó el mismo ejecutable de Dolphin en ambas tandas.

### Antes de los cambios · Faro 0.2.1 y Dolphin 26.08.3

Medianas del 12 de diciembre de 2026. Con 10.000 archivos, la diferencia entre medianas fue de **58,19 MiB de PSS** a favor de Faro, un 78,5 % menos. Los cuatro procesos de Faro ocuparon entre 15,28 y 16,03 MiB de memoria proporcional y los cuatro de Dolphin entre 73,88 y 75,44 MiB.

| Archivos | Aplicación | PSS (MiB) | RSS (MiB) | CPU inicial (ms) | CPU en reposo | Visible (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.1 | 13,05 | 34,36 | 30 | 0 % | 52,12 |
| 100 | Dolphin | 64,11 | 116,27 | 180 | 0 % | 241,75 |
| 10.000 | Faro 0.2.1 | 15,97 | 37,20 | 45 | 0 % | 49,69 |
| 10.000 | Dolphin | 74,16 | 126,37 | 525 | 0 % | 304,08 |

Huellas SHA-256 de los ejecutables medidos

- Faro 0.2.1, revisión `d427749` · `df5e72db6f6e49999698ff71ec7b4e7067b830d6d927aa87275d8d3277313f8b`
- Dolphin 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`

### Método

Usamos CachyOS x86-64 y Dolphin 26.08.3. Cada tanda contiene 16 procesos nuevos, cuatro por aplicación y tamaño de carpeta. Las rondas invierten tanto el orden de los tamaños como el de las aplicaciones en cada tamaño. Hay además cuatro procesos de calibración por tanda. Los perfiles son temporales y la sesión D-Bus está aislada. Las ventanas de 1170 × 744 píxeles arrancan en vista de iconos sobre Xvfb de 1440 × 960, sin compositor. Ambas aplicaciones leen las mismas carpetas con 100 o 10.000 archivos de texto vacíos en tmpfs, creados en orden inverso. Las cachés del sistema se mantienen calientes.

- **Visible** mide desde antes de iniciar el proceso hasta que aparecen juntos los nombres ALFA.txt y BETA.txt y el contador total. La calibración localiza o comprueba los recortes con OCR fuera del cronómetro. Durante las rondas se comparan píxeles cada 2 ms aproximadamente. Se comprueban posición y tamaño, PID dueño de la ventana, SHA-256 de `/proc/PID/exe`, biblioteca gráfica y permanencia del contenido.
- **CPU inicial** suma tiempo de usuario y núcleo de todos los hilos del proceso hasta ese mismo fotograma. Puede superar el tiempo de reloj por el trabajo en paralelo. Se mide en `/proc/PID/stat` con resolución de 10 ms por contador.
- **CPU en reposo** usa la diferencia entre contadores después de esperar 0,8 s y durante unos 1,5 s. El 100 % equivale a un núcleo. Un cero indica que no se observó incremento con esa resolución.
- **PSS** reparte la memoria compartida entre procesos. **RSS** la cuenta entera para cada proceso. Las dos proceden de tres lecturas de `/proc/PID/smaps_rollup` separadas por 0,5 s. Se toma la mediana de cada proceso y luego la mediana entre rondas.

Las cifras cubren el proceso de la ventana. Quedan fuera los servicios auxiliares, la GPU, KWin, la configuración personal, la lectura de discos en frío, las miniaturas reales y las operaciones de red. Las páginas compartidas y la carga de otros programas pueden cambiar los resultados. Compara las dos aplicaciones dentro de cada tanda.

## Rendimiento de Faro · 12 de diciembre de 2026

Mediciones de Faro 0.2.1 frente a sus propias variantes.

### Faro 0.2.1 con pestañas y doble panel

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

Se midió el proceso principal en una ventana de 1170 × 744 con archivos vacíos en tmpfs y cachés del sistema calientes. Compara filas de la misma tanda. La carga del equipo y el reparto de las páginas compartidas cambian entre pruebas.

#### Dos carpetas de 10.000 archivos

En cinco ciclos dentro del mismo proceso, los dos paneles visibles usaron una mediana de **26,46 MiB PSS** y 44,59 MiB RSS. En cinco intervalos de reposo de dos segundos no se registraron ticks de CPU. Al cerrar las vistas, los monitores de carpetas volvieron de seis a cuatro y los descriptores se mantuvieron en trece. La memoria proporcional se estabilizó alrededor de 26,5 MiB en los últimos tres ciclos y quedó por encima de los 16,15 MiB de la pestaña de control al inicio. Al salir se liberó el proceso.

#### Intercambio de archivos

Se comprobó la copia por portapapeles en ambas direcciones con Dolphin 26.08.3 en KWin virtual. El arrastre en ambas direcciones se probó en Sway sobre Wayland y en X11. Estas pruebas comprueban interoperabilidad. No miden el rendimiento de Dolphin ni el de la sesión personal de KDE.

---

### Primera migración a SDL3, revisión `b6679d8`

En la prueba con 10.000 archivos, el cliente de SDL3 utilizó **15,18 MiB de memoria proporcional** frente a 143,05 MiB del cliente GTK 4 con Cairo. El control adicional de GTK con GL y Vulkan desactivados usó 52,91 MiB. La diferencia se mantuvo en las seis rondas frente a ambas variantes.

### Resultados en X11 aislado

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

### Método

- CachyOS x86-64, SDL 3.4.20, GTK 4.24.1. Xvfb de 1440 × 960 a 24 bits y ventana de 1170 × 744. Cada proceso abrió un perfil temporal limpio. Los archivos de prueba estaban vacíos en un tmpfs y se conservaron las cachés del sistema.
- Inicio y entrada terminan al ver en pantalla los dos primeros nombres ordenados y el total exacto. La referencia se calibra por OCR fuera del cronómetro. El filtro termina al ver un único resultado y su contador. El script también informa cuándo aparece el primer nombre.
- Cada dato de memoria usa tres muestras del proceso principal tomadas en reposo. Los servicios auxiliares, el escritorio completo, las bibliotecas de imágenes reales y el almacenamiento en frío quedan fuera de esta comparación.
- La prueba funcional de 10.000 archivos comprueba además la primera etiqueta visible antes de mover el foco, al pulsar Inicio y al regresar desde otra carpeta. Una carpeta de control con un único archivo proporciona la referencia.

### Wayland

En un compositor wlroots aislado sobre Xvfb con Pixman, el cliente Wayland nativo abrió una carpeta, cambió de tamaño, navegó por teclado y cerró con el botón de ventana al 100 % y al 150 %. Después de navegar en una carpeta con un archivo se observaron 14,25 y 21,39 MiB de PSS respectivamente. Los mapas del proceso no contenían GTK, Qt, libdecor, GL, LLVM ni Vulkan. Esta comprobación no mide los tiempos en KWin ni el consumo de una galería de imágenes.

### Ejecutables comprobados

| Cliente | SHA-256 del ejecutable |
| --- | --- |
| SDL3 de la migración, revisión `b6679d8` | `102a9e68683f95de823699b6d6f9c0dc5ba516ff5ec34654fd58afd89e4cda67` |
| GTK anterior, revisión `dd30b9a` | `e2adbc5c5b6ca51d69c10a88d00babe744384544a2685694bad2c0836b2d7a85` |

Los hashes identifican los binarios medidos. Una compilación en otra ruta o con otras herramientas puede incluir símbolos de depuración distintos.
