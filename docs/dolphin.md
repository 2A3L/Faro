[English](dolphin.en.md) · [中文](dolphin.zh-CN.md) · [हिन्दी](dolphin.hi.md) · **Español** · [العربية](dolphin.ar.md) · [Français](dolphin.fr.md) · [বাংলা](dolphin.bn.md) · [Português](dolphin.pt-BR.md) · [Русский](dolphin.ru.md) · [Bahasa Indonesia](dolphin.id.md)

# Faro y Dolphin en el mismo equipo

## Faro 0.2.2 y Dolphin 26.08.3

Medianas del 12 de diciembre de 2026. Con 10.000 archivos, Faro 0.2.2 usó **59,22 MiB menos de memoria proporcional** que Dolphin, una reducción del 78,6 %. La PSS de Faro osciló entre 16,08 y 16,19 MiB y la de Dolphin entre 75,29 y 75,42 MiB.

| Archivos | Aplicación | PSS (MiB) | RSS (MiB) | CPU inicial (ms) | CPU en reposo | Visible (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.2 | 13,20 | 34,36 | 30 | 0 % | 46,02 |
| 100 | Dolphin | 65,47 | 116,88 | 170 | 0 % | 224,48 |
| 10.000 | Faro 0.2.2 | 16,14 | 37,36 | 40 | 0 % | 44,84 |
| 10.000 | Dolphin | 75,36 | 126,62 | 525 | 0 % | 294,17 |

El SHA-256 de Faro 0.2.2 fue `b720806d681dc800d9ac067109d27b0379764256486fb068a5485c7712dfa624`. Se utilizó el mismo ejecutable de Dolphin en ambas tandas.

## Antes de los cambios · Faro 0.2.1 y Dolphin 26.08.3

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

## Método

Usamos CachyOS x86-64 y Dolphin 26.08.3. Cada tanda contiene 16 procesos nuevos, cuatro por aplicación y tamaño de carpeta. Las rondas invierten tanto el orden de los tamaños como el de las aplicaciones en cada tamaño. Hay además cuatro procesos de calibración por tanda. Los perfiles son temporales y la sesión D-Bus está aislada. Las ventanas de 1170 × 744 píxeles arrancan en vista de iconos sobre Xvfb de 1440 × 960, sin compositor. Ambas aplicaciones leen las mismas carpetas con 100 o 10.000 archivos de texto vacíos en tmpfs, creados en orden inverso. Las cachés del sistema se mantienen calientes.

- **Visible** mide desde antes de iniciar el proceso hasta que aparecen juntos los nombres ALFA.txt y BETA.txt y el contador total. La calibración localiza o comprueba los recortes con OCR fuera del cronómetro. Durante las rondas se comparan píxeles cada 2 ms aproximadamente. Se comprueban posición y tamaño, PID dueño de la ventana, SHA-256 de `/proc/PID/exe`, biblioteca gráfica y permanencia del contenido.
- **CPU inicial** suma tiempo de usuario y núcleo de todos los hilos del proceso hasta ese mismo fotograma. Puede superar el tiempo de reloj por el trabajo en paralelo. Se mide en `/proc/PID/stat` con resolución de 10 ms por contador.
- **CPU en reposo** usa la diferencia entre contadores después de esperar 0,8 s y durante unos 1,5 s. El 100 % equivale a un núcleo. Un cero indica que no se observó incremento con esa resolución.
- **PSS** reparte la memoria compartida entre procesos. **RSS** la cuenta entera para cada proceso. Las dos proceden de tres lecturas de `/proc/PID/smaps_rollup` separadas por 0,5 s. Se toma la mediana de cada proceso y luego la mediana entre rondas.

Las cifras cubren el proceso de la ventana. Quedan fuera los servicios auxiliares, la GPU, KWin, la configuración personal, la lectura de discos en frío, las miniaturas reales y las operaciones de red. Las páginas compartidas y la carga de otros programas pueden cambiar los resultados. Compara las dos aplicaciones dentro de cada tanda.

## Cómo repetirlo

Se necesitan Python 3, Pillow, Tesseract con español, Xvfb, xauth, xdotool, dbus-run-session, un gestor de servicios de usuario de systemd y las aplicaciones.

```sh
python3 -B tests/bench_dolphin.py build/faro --app Dolphin=/usr/bin/dolphin --rondas 4
```

Sin `--app` compara con Dolphin. Acepta varias `--app Nombre=ruta`; hay perfil propio para Dolphin, PCManFM-Qt, PCManFM y Thunar (`tests/bench_apps.py`). Las capturas de la calibración quedan en `faro-bench-listado`, dentro del directorio temporal del sistema.

El arnés actual no mide igual que las tandas de arriba, así que sus cifras no se pueden comparar con ellas:

- Cada proceso corre en su propio grupo de control, con un bus D-Bus privado dentro. La CPU es la de todo el grupo, con los servicios que la aplicación activa: los `kioworker` de Dolphin, `tumblerd` y `xfconfd` de Thunar, etc.
- Antes del cronómetro, ese bus arranca lo que un escritorio ya tiene en marcha: los portales (`xdg-desktop-portal`, el de documentos y el de permisos) y el bus de accesibilidad. Su arranque y su memoria no se cuentan; la CPU que gasten después atendiendo a la aplicación, sí.
- Además de la PSS y la RSS del proceso de la ventana, `pss_grupo_MiB` suma la PSS del resto del grupo. `comm` lista los procesos medidos y `servicios_sesion` los servicios descontados.
- Los dos nombres y el total se localizan por OCR en cualquier punto de la ventana, sin posiciones fijas por aplicación.
