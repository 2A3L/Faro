#!/usr/bin/python3
"""File chooser portal backend using a standalone GTK chooser."""
import os
import gi
gi.require_version('Gtk', '3.0')
from gi.repository import Gio, GLib, Gtk

XML = '''<node><interface name="org.freedesktop.impl.portal.FileChooser">
<method name="OpenFile"><arg type="o" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="a{sv}" direction="in"/><arg type="u" direction="out"/><arg type="a{sv}" direction="out"/></method>
<method name="SaveFile"><arg type="o" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="a{sv}" direction="in"/><arg type="u" direction="out"/><arg type="a{sv}" direction="out"/></method>
<method name="SaveFiles"><arg type="o" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="a{sv}" direction="in"/><arg type="u" direction="out"/><arg type="a{sv}" direction="out"/></method>
<property name="version" type="u" access="read"/></interface></node>'''
REQUEST = '''<node><interface name="org.freedesktop.impl.portal.Request"><method name="Close"/></interface></node>'''

def folder_path(raw):
    if isinstance(raw, bytes):
        return os.fsdecode(raw.rstrip(b'\0'))
    return os.fsdecode(bytes(raw).rstrip(b'\0'))

def run(connection, sender, path, interface, method, params, invocation):
    handle, app, parent, title, options = params.unpack()
    save = method == 'SaveFile'
    save_files = method == 'SaveFiles'
    names = [folder_path(raw) for raw in options.get('files', [])] if save_files else []
    if save_files and (not names or any(name in ('', '.', '..') or '/' in name or '\0' in name for name in names)):
        invocation.return_value(GLib.Variant('(ua{sv})', (2, {})))
        return
    action = Gtk.FileChooserAction.SAVE if save else Gtk.FileChooserAction.SELECT_FOLDER if save_files or options.get('directory') else Gtk.FileChooserAction.OPEN
    dialog = Gtk.FileChooserDialog(title=title or ('Guardar archivo' if save else 'Abrir archivos'), action=action)
    dialog.add_buttons('Cancelar', Gtk.ResponseType.CANCEL, options.get('accept_label') or ('Guardar' if save else 'Abrir'), Gtk.ResponseType.ACCEPT)
    dialog.set_modal(options.get('modal', True))
    dialog.set_default_size(960, 620)
    dialog.set_local_only(True)
    dialog.set_default_response(Gtk.ResponseType.ACCEPT)
    if not save:
        dialog.set_select_multiple(bool(options.get('multiple', False)) and not save_files)
    else:
        dialog.set_do_overwrite_confirmation(True)
        if options.get('current_name'):
            dialog.set_current_name(options['current_name'])
    if save and options.get('current_file'):
        dialog.set_filename(folder_path(options['current_file']))
    if options.get('current_folder'):
        try:
            dialog.set_current_folder(folder_path(options['current_folder']))
        except (ValueError, TypeError):
            pass
    filters = []
    for label, patterns in options.get('filters', []):
        flt = Gtk.FileFilter()
        flt.set_name(label)
        for kind, pattern in patterns:
            if kind == 0:
                flt.add_pattern(pattern)
            elif kind == 1:
                flt.add_mime_type(pattern)
        dialog.add_filter(flt)
        filters.append((label, patterns, flt))
    current = options.get('current_filter')
    for label, patterns, flt in filters:
        if current == (label, patterns):
            dialog.set_filter(flt)
    choices = {}
    if options.get('choices'):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        for key, label, values, selected in options['choices']:
            if values:
                widget = Gtk.ComboBoxText()
                for value, text in values:
                    widget.append(value, text)
                widget.set_active_id(selected)
                box.pack_start(Gtk.Label(label=label), False, False, 0)
            else:
                widget = Gtk.CheckButton(label=label)
                widget.set_active(selected == 'true')
            box.pack_start(widget, False, False, 0)
            choices[key] = widget
        dialog.set_extra_widget(box)
    closed = False
    def finish(response):
        nonlocal closed
        if closed:
            return
        closed = True
        result = {}
        code = 1
        if response == Gtk.ResponseType.ACCEPT:
            uris = dialog.get_uris()
            if save_files and uris:
                folder = Gio.File.new_for_uri(uris[0]).get_path()
                uris = []
                used = set()
                for name in names:
                    stem, ext = os.path.splitext(name)
                    candidate = os.path.join(folder, name)
                    index = 1
                    while candidate in used or os.path.lexists(candidate):
                        candidate = os.path.join(folder, f'{stem} ({index}){ext}')
                        index += 1
                    used.add(candidate)
                    uris.append(Gio.File.new_for_path(candidate).get_uri())
            if uris:
                code = 0
                result['uris'] = GLib.Variant('as', uris)
                if choices:
                    result['choices'] = GLib.Variant('a(ss)', [(key, widget.get_active_id() or '' if isinstance(widget, Gtk.ComboBoxText) else str(widget.get_active()).lower()) for key, widget in choices.items()])
                selected = dialog.get_filter()
                for label, patterns, flt in filters:
                    if selected == flt:
                        result['current_filter'] = GLib.Variant('(sa(us))', (label, patterns))
                        break
        dialog.destroy()
        connection.unregister_object(registration)
        invocation.return_value(GLib.Variant('(ua{sv})', (code, result)))
    def close(conn, sender, path, interface, method, params, close_invocation):
        close_invocation.return_value(None)
        finish(Gtk.ResponseType.CANCEL)
    registration = connection.register_object(handle, Gio.DBusNodeInfo.new_for_xml(REQUEST).interfaces[0], close, None, None)
    dialog.connect('response', lambda widget, response: finish(response))
    dialog.show_all()

def main():
    Gtk.Settings.get_default().set_property('gtk-application-prefer-dark-theme', True)
    css = Gtk.CssProvider()
    css.load_from_data(b'@define-color theme_bg_color #131a23; @define-color theme_fg_color #edf3f8; @define-color theme_base_color #171f2a; @define-color theme_selected_bg_color #296960; @define-color theme_selected_fg_color #edf3f8; dialog { background-color: #131a23; } button.suggested-action { background: #296960; color: white; }')
    from gi.repository import Gdk
    Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
    connection = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    info = Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0]
    connection.register_object('/org/freedesktop/portal/desktop', info, run, lambda *args: GLib.Variant('u', 3), None)
    Gio.bus_own_name_on_connection(connection, 'org.freedesktop.impl.portal.desktop.faro', Gio.BusNameOwnerFlags.NONE, None, None)
    Gtk.main()

if __name__ == '__main__':
    main()
