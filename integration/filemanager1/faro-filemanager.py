#!/usr/bin/python3
"""Bridge the desktop FileManager1 interface to Faro folders."""
import os
import subprocess
import sys
from gi.repository import Gio, GLib

XML = '''<node><interface name="org.freedesktop.FileManager1">
<method name="ShowItems"><arg type="as" direction="in"/><arg type="s" direction="in"/></method>
<method name="ShowFolders"><arg type="as" direction="in"/><arg type="s" direction="in"/></method>
<method name="ShowItemProperties"><arg type="as" direction="in"/><arg type="s" direction="in"/></method>
</interface></node>'''
INTERFACE = 'org.freedesktop.FileManager1'
PATH = '/org/freedesktop/FileManager1'
FARO = os.environ.get('FARO_FILEMANAGER_EXECUTABLE', os.path.expanduser('~/.local/bin/faro'))

def handle(connection, sender, path, interface, method, parameters, invocation):
    uris, _ = parameters.unpack()
    if method == 'ShowItemProperties':
        invocation.return_dbus_error('org.freedesktop.DBus.Error.NotSupported', 'Faro no admite propiedades mediante D-Bus')
        return
    folders = []
    for uri in uris:
        file = Gio.File.new_for_uri(uri)
        name = file.get_path()
        if name is None:
            invocation.return_dbus_error('org.freedesktop.DBus.Error.NotSupported', 'Solo se admiten rutas locales')
            return
        folder = os.path.dirname(name) if method == 'ShowItems' else name
        if not os.path.isdir(folder):
            invocation.return_dbus_error('org.freedesktop.DBus.Error.FileNotFound', 'La carpeta no existe')
            return
        if folder not in folders:
            folders.append(folder)
    try:
        for folder in folders:
            subprocess.Popen([FARO, folder], close_fds=True, start_new_session=True)
    except OSError as exc:
        invocation.return_dbus_error('org.freedesktop.DBus.Error.Failed', str(exc))
        return
    invocation.return_value(None)

def main():
    conn = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    info = Gio.DBusNodeInfo.new_for_xml(XML)
    conn.register_object(PATH, info.interfaces[0], handle, None, None)
    reply = conn.call_sync('org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus', 'RequestName', GLib.Variant('(su)', (INTERFACE, 4)), GLib.VariantType.new('(u)'), Gio.DBusCallFlags.NONE, -1, None)
    if reply.unpack()[0] != 1:
        print('FileManager1 ya está en uso', file=sys.stderr)
        return 1
    GLib.MainLoop().run()
    return 0

if __name__ == '__main__':
    raise SystemExit(main())
