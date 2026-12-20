# Integración de Faro con el escritorio KDE

Los dos servicios son opcionales. Requieren Python 3, PyGObject y, para el selector, GTK 3. El puente abre carpetas locales con Faro. El selector de archivos es una ventana GTK independiente con la paleta de Faro, compatible con el portal del escritorio. No reutiliza la interfaz SDL del explorador.

## Instalación por usuario

1. Copiar `integration/filemanager1/faro-filemanager.py` y `portal/faro_chooser.py` a `~/.local/lib/faro/`, con permiso de ejecución.
2. Crear `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service` con `[D-BUS Service]`, `Name=org.freedesktop.FileManager1` y `Exec=` seguido de la ruta absoluta al primer script.
3. Crear otro archivo `org.freedesktop.impl.portal.desktop.faro.service` con `Name=org.freedesktop.impl.portal.desktop.faro` y la ruta absoluta al segundo script. Copiar `portal/faro.portal` a `~/.local/share/xdg-desktop-portal/portals/`.
4. En `~/.config/xdg-desktop-portal/kde-portals.conf`, conservar las preferencias del archivo de sistema y añadir bajo `[preferred]` `org.freedesktop.impl.portal.FileChooser=faro;kde;`.
5. Recargar la configuración D-Bus con `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig`, detener `plasma-dolphin.service` si posee FileManager1 y reiniciar `xdg-desktop-portal.service`.

Para volver al comportamiento de KDE, retirar los dos archivos de activación de usuario y la línea FileChooser, terminar los procesos asociados a los dos scripts, recargar D-Bus y reiniciar el portal. Mantener los demás ajustes del usuario.

El puente ShowItems abre la carpeta contenedora sin seleccionar el elemento específico. ShowItemProperties y las rutas remotas no están implementadas. El selector no se ancla todavía a la ventana padre de Wayland.

## Prueba aislada

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```
