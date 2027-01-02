[English](guia.en.md) · [中文](guia.zh-CN.md) · [हिन्दी](guia.hi.md) · **Español** · [العربية](guia.ar.md) · [Français](guia.fr.md) · [বাংলা](guia.bn.md) · [Português](guia.pt-BR.md) · [Русский](guia.ru.md) · [Bahasa Indonesia](guia.id.md)

# Guía de uso

Cómo se usa Faro: abrir archivos, ver imágenes, trabajar con pestañas y paneles, atajos, idiomas y cómo protege tus datos. Para instalarlo, consulta el [README](../../README.md).

**Contenido:** [Abrir](#abrir) · [Ver imágenes](#ver-imágenes) · [Galería de imágenes](#galería-de-imágenes) · [Visitas](#visitas) · [Seleccionar al escribir](#seleccionar-al-escribir) · [Accesos directos](#accesos-directos) · [Discos](#discos) · [Selección con el ratón](#selección-con-el-ratón) · [Trabajar con dos carpetas](#trabajar-con-dos-carpetas) · [Teclado y ratón](#teclado-y-ratón) · [Buscar y personalizar](#buscar-y-personalizar) · [Idiomas](#idiomas) · [Transferencias y deshacer](#transferencias-y-deshacer) · [Protección de los datos y límites](#protección-de-los-datos-y-límites)

## Abrir

Busca **Faro** en el menú de aplicaciones. Abre una carpeta con doble clic o selecciona un elemento y pulsa **Intro**. Las imágenes se abren en el [visor de Faro](#ver-imágenes). Los demás archivos se entregan a la aplicación asociada a su tipo en el escritorio. El botón derecho sobre un elemento abre sus acciones. En la galería, en los resultados de una búsqueda en subcarpetas y sobre un enlace simbólico, **Abrir ubicación** va a la carpeta que contiene el archivo, o a la de su destino si es un enlace, y lo deja seleccionado. **Abrir con Code** envía los archivos y carpetas seleccionados a `code`. Para una sola carpeta, **Abrir terminal aquí** inicia Konsole en ella. Al pulsar el botón derecho sobre el fondo, ambas opciones usan la carpeta actual del panel. Ahí también puedes mostrar archivos ocultos y actualizar la vista.

También puedes iniciar Faro desde una terminal. Sin argumentos abre tu carpeta personal. Si recibe un archivo, muestra la carpeta que lo contiene.

```sh
faro
faro ~/Descargas
```

## Ver imágenes

Selecciona una imagen y pulsa **Espacio** para verla en una tarjeta sobre la carpeta. **Intro** o doble clic la abren en el visor, que ocupa la ventana de Faro. Las flechas, Re Pág y Av Pág recorren las imágenes en el orden y con el filtro de la carpeta. Inicio y Fin van a la primera y a la última. **Esc** vuelve a la carpeta con la imagen vista seleccionada. En la tarjeta, **Espacio** también la cierra. Abrir y cerrar la tarjeta sin recorrer conserva la selección que tenías. Para marcar un archivo sin abrir la tarjeta usa **Ctrl + Espacio**.

En el visor la rueda amplía hacia el puntero y al arrastrar se desplaza la imagen ampliada. **0** ajusta la imagen a la ventana, **1** la muestra a tamaño real y **+** y **−** cambian el zoom. **R** gira a la derecha y **Mayús + R** a la izquierda. El giro solo afecta a la pantalla. **F** o **F11** alternan la pantalla completa y **Esc** la quita antes de cerrar. Las zonas transparentes se ven sobre un damero.

Las acciones de archivo se aplican a la imagen visible, también si tenías varias seleccionadas. **Supr** pide confirmación y pasa a la siguiente. Si cambias el nombre, el visor sigue mostrando la misma foto. **Ctrl + C**, **Ctrl + X**, **F2** y **Ctrl + Z** funcionan igual que en la carpeta. El botón derecho abre el menú del archivo. **Abrir con otra aplicación** la entrega a la aplicación predeterminada del escritorio.

El visor abre los formatos de la [tabla](../../README.md#formatos). Dos hilos leen en segundo plano y preparan también la imagen anterior y la siguiente a la escala de la ventana. Solo la imagen actual conserva su resolución completa. Las ya vistas se guardan ajustadas a la ventana, con un tope de 128 MiB, y la memoria se libera al cerrar el visor. Las lecturas simultáneas comparten un presupuesto de 1 GiB. El límite es de 256 MiB por archivo, 100 megapíxeles y 32 767 píxeles por lado. Las animaciones admiten hasta 192 MiB y 4 096 fotogramas. El visor no sigue enlaces simbólicos. **Intro** sobre una imagen enlazada usa la aplicación del sistema.

## Galería de imágenes

Para ver juntas las imágenes de una carpeta y de sus subcarpetas, pulsa el botón derecho sobre la carpeta y elige **Ver imágenes**. Faro entra en ella y muestra solo las imágenes que puede abrir el visor, en iconos y con su ruta relativa. Las carpetas, los demás archivos y los enlaces simbólicos quedan fuera. Para la carpeta actual usa el botón **Imágenes**, el tercero de los botones de vista de arriba a la derecha, junto a **Iconos** y **Lista**, o bien **Ctrl + 3**, **Ctrl + G** o **Ver imágenes** en el menú del fondo. **Ctrl + G** también sirve para salir. **Iconos** y **Lista** (**Ctrl + 1** y **Ctrl + 2**) salen de la galería. El pie indica cuántas imágenes hay.

Cada galería empieza con **Todas** las subcarpetas. El control **Subcarpetas** de la barra fija cuántos niveles se recorren: **Ninguna** muestra solo la carpeta, **1 nivel** añade sus subcarpetas directas, y así sucesivamente. Usa **−** y **+** o **Alt + −** y **Alt + +**. Desde **Todas**, **−** pasa al nivel inmediatamente superior a la imagen más profunda. Cuando el tope ya no deja fuera ninguna carpeta, el control vuelve a **Todas**. Un tope menor también reduce la lectura. Si falta sitio, el control muestra solo la cifra, y en la barra más estrecha prescinde del rótulo y de la **×**.

Con el orden por **Nombre**, la galería va carpeta a carpeta: primero las imágenes de la carpeta y después las de cada subcarpeta, en orden alfabético. Cada imagen de una subcarpeta muestra su carpeta en una línea y el nombre del archivo debajo. Si no caben, la carpeta conserva su parte final y el nombre su principio y su extensión. **Espacio**, **Intro** y el visor recorren las imágenes de la galería en su orden, y las acciones de archivo funcionan igual que en una carpeta. **Ctrl + F** filtra por la ruta que se ve. **Ctrl + rueda** agranda las miniaturas. **Esc** quita primero el aviso o la selección y después sale de la galería. **Ctrl + G** y la **×** del control también salen. Al salir se recupera la vista anterior, en iconos o en lista, que también heredan las pestañas abiertas desde la galería. Cada pestaña tiene su galería, y cambiar de carpeta la termina. La página **Imágenes** de la guía (**F1**) resume los atajos del visor y de la galería.

Para crear carpetas o archivos, sal antes de la galería: dentro de ella solo se verían si fueran imágenes. **Pegar** sí funciona. La galería se actualiza cuando una imagen se crea, se mueve, se borra o termina de escribirse. Rige el mismo límite que la búsqueda en subcarpetas: no sigue enlaces, y cada lectura admite hasta 100.000 entradas y 8.192 subcarpetas.

## Visitas

Pulsa **Ctrl + J** o elige **Visitas** en la barra lateral. Con las flechas izquierda y derecha o **Tab** alternas entre cuatro vistas.

- **Últimos 7 días** agrupa las visitas de las últimas 168 horas por carpeta.
- **Por carpeta** cuenta todas las visitas guardadas, sin límite de antigüedad.
- **Historial** muestra cada entrada con su ruta y su hora local, de la más reciente a la más antigua.
- **Lugares → Papelera** abre dentro de Faro la carpeta local `$XDG_DATA_HOME/Trash/files` (normalmente `~/.local/share/Trash/files`). No reúne las papeleras de otros discos ni restaura automáticamente a la ubicación original.
- **Recientes** también se abre desde **Lugares → Recientes**, debajo de **Accesos directos**. Muestra cada carpeta una vez, en orden de última visita. Comparte el límite, la pausa y el borrado con Visitas.

Haz clic en una fila o selecciónala con las flechas y pulsa **Intro** para ir a esa carpeta. También puedes usar la rueda, la barra de desplazamiento, Inicio, Fin, Re Pág y Av Pág. **F5** vuelve a leer el historial. **Esc** cierra el cuadro.

Faro cuenta una visita al terminar de abrir una carpeta, incluida la de inicio. Volver atrás o adelante y abrir otra carpeta en una pestaña nueva cuenta. Recargar la vista, cambiar de pestaña, duplicar el panel, filtrar, ordenar y recibir cambios del disco conservan el recuento. Las rutas distintas se contabilizan por separado. El registro se limita a navegaciones de Faro y empieza cuando se usa esta versión.

El botón **Límite** o **Ctrl + L** dentro de Visitas permite escribir una cifra de 1 a 1.000.000. El valor inicial es **50.000 registros**. Al llegar al límite, cada visita nueva desplaza la más antigua. Si reducirlo elimina registros, se pide confirmación. Aumentarlo después no recupera los descartados. En historiales muy grandes la consulta y el recorte pueden tardar.

**Pausar** o **P** detiene el registro y conserva las entradas anteriores. **Reanudar** lo activa de nuevo. **Borrar historial** o **Supr** pide confirmación y conserva los ajustes. Las ventanas comparten la configuración. La base SQLite local contiene rutas y fechas, sin cifrado propio, en `$XDG_STATE_HOME/faro/visits.sqlite3` o `~/.local/state/faro/visits.sqlite3`. Cerrar o desinstalar Faro conserva estos datos.

## Seleccionar al escribir

En la vista de archivos pulsa una inicial para seleccionar la siguiente coincidencia, sin filtrar la lista. Por ejemplo, si ya seleccionaste **Álbum**, pulsa **A** para pasar a **Archivo**. Repite la letra para recorrer las coincidencias de forma circular. Escribe varias letras con menos de un segundo entre ellas para buscar un prefijo. La comparación ignora mayúsculas y tildes. Sin coincidencias, la selección se conserva. Pulsa **Intro** para abrir. En los campos de texto puedes seguir escribiendo normalmente.

## Accesos directos

En **Lugares → Accesos directos** se reúnen los enlaces creados en Faro. Selecciona una carpeta o varios elementos, pulsa el botón derecho y elige **Agregar a accesos directos**. Para abrir una carpeta en otra pestaña también puedes usar el clic central.

Los enlaces se guardan en `$XDG_DATA_HOME/faro/Accesos directos`, normalmente `~/.local/share/faro/Accesos directos`. No hace falta copiar los archivos. Si dos nombres coinciden, Faro añade un número al nuevo enlace. **F2** cambia el nombre del acceso y **Supr** permite enviarlo a la papelera. El original se conserva. Si mueves el original, quita el acceso antiguo y vuelve a agregarlo en su ubicación nueva. **Abrir ubicación** sobre un acceso muestra el original en su carpeta. La estrella de Favoritos sigue fijando carpetas individuales en el panel lateral.

## Discos

En **Equipo**, un clic monta y abre una unidad disponible. Para elegir cómo acceder, haz clic derecho sobre el disco local o enfócalo y pulsa **Mayús + F10**.

- **Montar** abre un diálogo con **Lectura** marcada. Marca también **Escritura** para crear, modificar o eliminar archivos. Pulsa **Confirmar** y autoriza la operación si el sistema lo solicita.
- **Desmontar** pide confirmación. Cierra primero los archivos que estés usando en la unidad.
- **Reparar** comprueba la unidad. Si está montada, puedes elegir **Desmontar y comprobar**. Cuando se necesitan permisos, pulsa **Comprobar**. Si no hay errores, Faro lo indica y no ofrece reparar.

Si falla el montaje con escritura, Faro abre **Reparar**. Puedes probar **Solo lectura** para copiar archivos cuando esté disponible. La reparación nunca empieza automáticamente. Haz una copia de seguridad, revisa la unidad seleccionada, marca la casilla de riesgo y pulsa **Reparar**.

Las opciones dependen del formato y de las herramientas instaladas. Para NTFS, la reparación básica en Linux puede reiniciar el diario. **En Windows** explica cómo hacer una revisión completa con `chkdsk X: /f`, donde `X` es la letra de esa unidad en Windows.

## Selección con el ratón

Arrastra desde el fondo o desde el espacio libre entre elementos para dibujar un rectángulo. En lista también puedes empezar a la derecha de los nombres. Mantén **Ctrl** para sumar a la selección o empezar sobre un icono. Acerca el puntero al borde superior o inferior para desplazar la vista. **Esc** recupera la selección anterior. Si quieres copiar arrastrando, empieza sobre el icono o el nombre del archivo.

## Trabajar con dos carpetas

Usa **Nueva pestaña** junto a **Nuevo** para duplicar la ubicación activa. En ventanas pequeñas el botón se abrevia a **Pestaña** o al icono de pestaña con un signo más.

1. Abre la carpeta de origen y pulsa **F3** para dividir la pestaña. En el segundo panel usa **Ctrl + L** para ir al destino.
2. Con **F6** regresa al origen. Selecciona los archivos y arrástralos al otro panel. También puedes usar **Ctrl + C**, **F6** y **Ctrl + V**.
3. Si un nombre está ocupado, elige **Cancelar**, **Omitir** o **Conservar ambos**. La tercera opción crea un nombre libre como `foto (copia 2).jpg`. El archivo que ya estaba en el destino se conserva.
4. **Ctrl + Z** deshace el último elemento completado. **F3** cierra la división y deja visible el panel con foco.

La línea de color identifica el panel activo. Cada pestaña conserva sus carpetas, filtros, selecciones, modo de vista, historial y desplazamiento. Puedes abrir hasta ocho pestañas, cada una con uno o dos paneles. El clic central sobre una carpeta la abre en otra pestaña. Sobre una pestaña, la cierra.

## Teclado y ratón

| Acción | Atajo |
| --- | --- |
| Duplicar la ubicación en una pestaña nueva | Ctrl + T |
| Cambiar de pestaña | Ctrl + Tab o Ctrl + Mayús + Tab |
| Cerrar pestaña, o la ventana si es la última | Ctrl + W |
| Dividir o unir la vista | F3 |
| Activar el otro panel | F6 o clic sobre el panel |
| Editar la ruta, incluidas rutas relativas y `~/` | Ctrl + L |
| Recorrer los controles visibles en ambos sentidos | Tab o Mayús + Tab |
| Mover la selección por la carpeta | Flechas, Inicio, Fin, Re Pág y Av Pág |
| Pasar del filtro a sus resultados | Tab o ↓ |
| Ver recuentos, historial y configuración de visitas | Ctrl + J |
| Saltar a la siguiente coincidencia | Inicial o prefijo |
| Filtrar por nombre en la carpeta actual | Ctrl + F |
| Buscar también en subcarpetas | Ctrl + Mayús + F |
| Abrir el único resultado del filtro | Intro |
| Atrás, adelante y subir un nivel | Alt + ←, Alt + →, Alt + ↑ |
| Ir a Inicio | Alt + Inicio |
| Iconos, lista con tamaño y fecha, o solo imágenes | Ctrl + 1, Ctrl + 2, Ctrl + 3 |
| Mostrar u ocultar archivos ocultos | Ctrl + H |
| Guardar o quitar la carpeta actual de Favoritos | Ctrl + D |
| Ver detalles y previsualización | F4 |
| Actualizar la carpeta | F5 |
| Mostrar u ocultar Lugares | F9 |
| Crear una carpeta o un archivo vacío | Ctrl + Mayús + N, Ctrl + N |
| Cambiar el nombre del elemento seleccionado | F2 |
| Seleccionar todo o quitar la selección | Ctrl + A, Ctrl + Mayús + A |
| Copiar, cortar y pegar entre ventanas y aplicaciones | Ctrl + C, Ctrl + X, Ctrl + V |
| Deshacer la última operación de archivo | Ctrl + Z |
| Abrir Apariencia | Ctrl + coma |
| Ampliar, reducir o restablecer los iconos | Ctrl + rueda, Ctrl + más, Ctrl + menos o Ctrl + 0 |
| Copiar rutas como texto al portapapeles del escritorio | Ctrl + Mayús + C |
| Pedir confirmación para mover a la papelera | Supr |
| Vista previa de una imagen o abrirla en el visor | Espacio, Intro |
| Abrir o cerrar la galería de imágenes de la carpeta | Ctrl + G |
| Cambiar los niveles de subcarpetas de la galería | Alt + −, Alt + + |
| Marcar o desmarcar el elemento con el foco | Ctrl + Espacio |
| Salir de la edición o filtro, cancelar la transferencia, quitar la selección o salir de la galería | Esc |
| Ver atajos de teclado | F1 |
| Cerrar la ventana completa | Ctrl + Q |

La rueda desplaza la zona bajo el puntero, incluidos Lugares y Detalles. En una ventana pequeña, F9 y F4 dan espacio al panel solicitado. Los botones muestran sus atajos al detener el puntero sobre ellos. El menú **Nombre** permite ordenar por nombre, fecha o tamaño. Las carpetas aparecen primero. Ctrl y Mayús permiten seleccionar varios elementos. La estrella guarda el favorito en `$XDG_CONFIG_HOME/faro/favorites.v1`, normalmente `~/.config/faro/favorites.v1`. La × de un favorito solo quita su acceso directo.

## Buscar y personalizar

**Ctrl + F** filtra la carpeta visible. **Ctrl + Mayús + F** recorre subcarpetas en segundo plano, hasta 100.000 entradas; si hay más, avisa de que los resultados son parciales. Ambos ignoran mayúsculas y tildes. Por ejemplo, `fotografia` encuentra `Fotografía`. Una consulta con `/` busca en la ruta relativa. Los resultados muestran esa ruta para distinguir nombres repetidos. Pulsa **Tab** o **↓** para pasar a los archivos y **Esc** para salir de la búsqueda.

La búsqueda recursiva evita seguir enlaces y limita cada recorrido a 100.000 entradas, 8.192 subcarpetas, 32 niveles y unos 48 MiB estimados de índice. Si la lectura queda incompleta se muestra un aviso. El coste depende del tamaño de cada árbol abierto. **F5** actualiza los resultados.

En **Más opciones → Apariencia** elige tema claro u oscuro, acento menta, azul, lila o coral, tres densidades y cinco tamaños de iconos. Usa las flechas para probarlos, **Intro** para guardar y **Esc** para cancelar. Las preferencias se guardan en `$XDG_CONFIG_HOME/faro/appearance.v1`, normalmente `~/.config/faro/appearance.v1`. Los ajustes rápidos de zoom se guardan al instante.

## Idiomas

Faro habla inglés, chino simplificado, hindi, español, árabe, francés, bengalí, portugués de Brasil, ruso e indonesio, los diez idiomas más hablados según Ethnologue (2025). El primer arranque usa el idioma del sistema: `LC_ALL`, `LC_MESSAGES` o `LANG`, y la lista de preferencias de `LANGUAGE`. Con el locale `C` o `POSIX` queda en español, el idioma original. Si el sistema pide un idioma que Faro no tiene, usa el inglés.

Para cambiarlo, abre **Más opciones → Idioma**. Cada idioma aparece con su propio nombre. El cambio se aplica al instante y se guarda en `~/.config/faro/language.v1`. Ese archivo manda sobre el entorno en los siguientes arranques; si lo borras, Faro vuelve a seguir al sistema.

- Las traducciones están en [i18n/](../../i18n/), en formato PO. `make pot` extrae del ejecutable los 517 textos de la interfaz a `i18n/faro.pot`. Al compilar, [catalogo.py](../../tools/i18n/catalogo.py) convierte los `.po` en tablas dentro del propio ejecutable: no hay archivos que instalar ni gettext en tiempo de ejecución. Si falta una traducción, se muestra el texto en español.
- Las fechas, los tamaños y los mensajes de error del sistema siguen el locale del sistema, no el idioma elegido en Faro.
- El árabe se lee de derecha a izquierda dentro de cada línea, pero la disposición de la ventana no se refleja en espejo.
- La interfaz GTK anterior y los nombres de los accesos directos guardados en disco siguen en español.

## Transferencias y deshacer

- El arrastre ofrece copia, tanto entre paneles como con otras aplicaciones. Suelta sobre el fondo del panel o directamente en una carpeta. Para mover usa **Ctrl + X** y **Ctrl + V**. El receptor externo decide qué opciones presenta.
- El portapapeles intercambia rutas locales mediante `text/uri-list`, el formato de GNOME y el marcador de corte de KDE. Si el gestor de portapapeles pierde ese marcador, se recibe una copia. El texto plano nunca se interpreta como una lista de archivos. **Ctrl + Mayús + C** copia las rutas como texto.
- En trabajos largos, Faro muestra el avance y permite cancelar. Cuando conoce el total de bytes calcula el porcentaje, la velocidad y el tiempo restante. En árboles sin tamaño total conocido indica los elementos y los bytes procesados.
- Cada ventana recuerda hasta **24 elementos** completados. En un lote se deshacen uno a uno en orden inverso. Deshacer una copia o creación envía el resultado a la papelera. Deshacer un movimiento o renombrado intenta recuperar el nombre original sin reemplazar nada. Si está ocupado, despeja la ubicación y vuelve a pulsar **Ctrl + Z**.
- Faro verifica identidad y metadatos antes de actuar. Si el elemento cambió o no hay datos suficientes, no lo retira. En árboles de más de 32.768 nodos o 128 niveles se desactiva esa reversión. El historial conserva descriptores que pueden mantener ocupada una unidad hasta cerrar la ventana. **Ctrl + Z** se ignora mientras escribes en un campo y **Ctrl + Mayús + Z** no ejecuta otro deshacer.
- Para recuperar desde la papelera local XDG, Faro comprueba el objeto retenido y la información de restauración. En papeleras de otros volúmenes y en casos ambiguos, usa la papelera del escritorio.

## Protección de los datos y límites

- La copia se prepara en el destino y se publica con `renameat2(RENAME_NOREPLACE)`. Si el nombre ya existe, se conserva el archivo existente. La copia de árboles respeta los enlaces simbólicos, incluidos los rotos. El límite es de 128 niveles de directorios.
- Una copia solo aparece en su destino cuando todos sus datos están en el disco. Al copiar una carpeta se aseguran en grupos de 32 archivos y se puede cancelar entre archivo y archivo; si un grupo falla, no se publica nada. Si copias muchos archivos sueltos, cada uno se asegura por separado y tarda más que copiar la carpeta que los contiene.
- Los movimientos y renombrados se limitan al mismo sistema de archivos. Entre volúmenes puedes copiar y verificar el resultado antes de decidir qué hacer con el original.
- Un lote se detiene en el primer error y conserva las operaciones que ya terminaron. Esc solicita la cancelación. No interrumpe una publicación ya completada.
- La papelera requiere confirmación y deja **Cancelar** como respuesta predeterminada. Si no hay papelera disponible, Faro conserva el original e indica el error.
- La copia conserva datos y permisos básicos de archivos ordinarios. No replica ACL, atributos extendidos ni relaciones de enlaces duros. Un árbol en edición concurrente no constituye una instantánea.
- Las miniaturas se calculan en segundo plano, con límites de 24 MiB por archivo, 36 megapíxeles y 16 384 píxeles por lado. De un RAW solo se leen los primeros 32 MiB. La caché de miniaturas y extractos tiene un presupuesto de 8 MiB. En cuadrículas muy grandes se ajusta la resolución de las miniaturas. La memoria de decodificación transitoria se contabiliza aparte. El extracto de texto se limita a 12 líneas y 1 024 bytes. El panel evita seguir enlaces y abrir archivos especiales.
- Al abrir o modificar una entrada, Faro contrasta su identidad en disco con la selección visible. Al crear, mover, copiar o renombrar también comprueba la carpeta de destino. Si una carpeta se reemplaza durante un diálogo, la operación se cancela. Una copia o corte fallidos descartan el portapapeles interno anterior.

### Miniaturas y vista previa

De los RAW de cámara se usa la vista previa incrustada, orientada como la foto. Los lectores aislados se lanzan solo cuando hacen falta, reciben un descriptor de archivo, trabajan sin red y tienen límites de recursos. Se omiten los vídeos de más de 64 GiB y los PDF de más de 64 MiB. Qué lector usa cada formato, y qué se muestra fuera de los límites, está en la [tabla de formatos](../../README.md#formatos).
