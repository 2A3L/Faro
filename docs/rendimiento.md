# Faro ligero, medición del 12 de diciembre de 2026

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
| SDL3 instalado | `102a9e68683f95de823699b6d6f9c0dc5ba516ff5ec34654fd58afd89e4cda67` |
| GTK anterior, revisión `dd30b9a` | `e2adbc5c5b6ca51d69c10a88d00babe744384544a2685694bad2c0836b2d7a85` |

Los hashes identifican los binarios medidos. Una compilación en otra ruta o con otras herramientas puede incluir símbolos de depuración distintos.
