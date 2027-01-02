#!/usr/bin/env python3
"""Prueba volúmenes ficticios en Xvfb, sin tocar dispositivos del equipo."""
from pathlib import Path
from hashlib import sha256
import os
import subprocess
import sys
import time
from PIL import ImageGrab, ImageChops
from light_ui import check, isolated, launch, xdo
from shortcuts import click

binary = Path(sys.argv[1]).resolve()
if len(sys.argv) == 2:
    sys.exit(isolated(binary, __file__))
root = Path.cwd()
target = root / 'disco simulado'
target.mkdir()
log = root / 'registro'
log.touch()
lib = root / 'volumes.so'
flags = subprocess.check_output(['pkg-config', '--cflags', '--libs', 'gio-2.0'], text=True).split()
subprocess.run(['cc', '-shared', '-fPIC', str(Path(__file__).with_name('volume_mock.c')),
                '-o', str(lib), *flags, '-ldl'], check=True)
os.environ.update(LD_PRELOAD=str(lib), FARO_MOCK_ROOT=str(target), FARO_MOCK_LOG=str(log),
                  DBUS_SYSTEM_BUS_ADDRESS=os.environ['DBUS_SESSION_BUS_ADDRESS'])
digest = sha256(binary.read_bytes()).digest()


def reset(**state):
    check('UNEXPECTED-' not in log.read_text(), 'El caso anterior intentó una llamada inesperada')
    log.write_text('')
    for key in ('FARO_MOCK_FAIL', 'FARO_MOCK_PASSWORD', 'FARO_MOCK_MOUNTED', 'FARO_MOCK_RO',
                'FARO_MOCK_RW_FAIL', 'FARO_MOCK_FIXABLE', 'FARO_MOCK_DENY_REPAIR',
                'FARO_MOCK_CHANGED', 'FARO_MOCK_NTFS'):
        os.environ.pop(key, None)
    os.environ.update({key: str(value) for key, value in state.items()})


def start():
    return launch(binary, root, digest)


def ready(app):
    app.focus()
    xdo('windowsize', app.wid, 1000, 850)
    time.sleep(.35)


def context(app, item=0):
    click(app, 95, 410, 3)
    click(app, 110, 428 + item * 36)


def dialog(app):
    app.wait(app.dialog_visible, 'Mostrar diálogo de unidad')


def result_ready(app):
    time.sleep(.3)  # Check/Repair se ejecutan en GTask; esperar el reemplazo del estado "Procesando".
    dialog(app)


def sidebar_crop(app):
    x, y, _, _ = app.geometry()
    return ImageGrab.grab((x + 70, y + 385, x + 380, y + 520),
                          xdisplay=os.environ['DISPLAY']).convert('RGB')


def repairs():
    return [line for line in log.read_text().splitlines() if line == 'Repair']


def confirm_access(app, write=False):
    # El foco inicia en Lectura, ya marcada.
    if write:
        app.key('Tab', 'space', 'Tab')
    else:
        app.key('Tab', 'Tab')
    app.key('Return')


# Conservar la regresión existente del montaje GIO simulado y cancelación de contraseña.
for failure in (True, False):
    reset(**({'FARO_MOCK_FAIL': '1'} if failure else {}))
    with start() as app:
        ready(app)
        before = len(log.read_text().splitlines())
        click(app, 95, 410)
        app.wait(lambda: len(log.read_text().splitlines()) >= before + 1, 'Montaje simulado')
        check(log.read_text().splitlines()[before] == 'mount-auth', 'Falta autenticación GIO')
        if failure:
            app.wait(lambda: 'Check noninteractive=1' in log.read_text(), 'Comprobar tras fallo GIO')
            result_ready(app)
            app.at(root)
            click(app, 95, 410)
            check(log.read_text().count('mount-auth') == 1, 'Clic a través del diálogo')
            app.key('Escape')
            click(app, 95, 410)
            app.wait(lambda: log.read_text().count('Check noninteractive=1') == 2, 'Reintento tras fallo')
            result_ready(app)
            app.key('Escape')
        else:
            app.at(target)
reset(FARO_MOCK_PASSWORD='1')
with start() as app:
    ready(app)
    before = len(log.read_text().splitlines())
    click(app, 95, 410)
    app.wait(lambda: len(log.read_text().splitlines()) >= before + 2, 'Cancelar contraseña GIO')
    check(log.read_text().splitlines()[before:] == ['mount-auth', 'reply-1'], 'Contraseña debe cancelar')
    app.at(root)

# Control adversarial: Esc cierra el menú contextual y no inicia ninguna operación.
reset()
with start() as app:
    ready(app)
    xdo('mousemove', app.origin()[0] + 700, app.origin()[1] + 700)
    before = sidebar_crop(app)
    click(app, 95, 410, 3)
    xdo('mousemove', app.origin()[0] + 700, app.origin()[1] + 700)
    time.sleep(.1)
    check(ImageChops.difference(before, sidebar_crop(app)).getbbox() is not None,
          'El clic derecho debe mostrar el menú contextual')
    app.key('Escape')
    check(not app.dialog_visible() and not log.read_text(), 'Esc debe cerrar sin elevar ni operar')

# Mayús llega antes que F10. Debe conservar el foco de la unidad hasta abrir su menú.
reset()
with start() as app:
    ready(app)
    app.key(*(['Tab'] * 9), 'shift+F10', 'Return')
    dialog(app)
    app.key('Escape')
    check(not log.read_text(), 'Mayús+F10 debe abrir el diálogo sin montar ni comprobar')

# Lectura quitada: Confirmar no debe iniciar Mount mientras ambas opciones están desmarcadas.
reset()
with start() as app:
    ready(app); context(app); dialog(app)
    app.key('Return', 'Tab', 'Tab', 'Return')
    time.sleep(.25)
    check('Mount ' not in log.read_text(), 'Confirmar permitió acceso sin lectura ni escritura')
    app.key('Escape')

# La lectura viene elegida por defecto; escritura requiere marcarse explícitamente.
for write, expected in ((False, 'ro'), (True, 'rw')):
    reset()
    with start() as app:
        ready(app); context(app); dialog(app)
        if write:
            click(app, 270, 491)  # Escritura
            check(not log.read_text(), 'Actuó al marcar Escritura sin confirmar')
            click(app, 704, 558)  # Confirmar
        else:
            confirm_access(app)
        app.wait(lambda: 'Mount options=' in log.read_text(),
                 f'Enviar Mount con opciones {expected}: {log.read_text()}')
        app.at(target)
        check(f'Mount options={expected}' in log.read_text(), f'Se esperaba montaje {expected}')

# El fallo de RW conduce a inspección sin navegar al punto de montaje.
reset(FARO_MOCK_RW_FAIL='1')
with start() as app:
    ready(app); context(app); dialog(app); confirm_access(app, True)
    app.wait(lambda: 'Mount options=rw' in log.read_text(), 'Intentar escritura')
    app.wait(lambda: 'Check noninteractive=1' in log.read_text(), 'Inspección tras fallo RW')
    result_ready(app); app.at(root)
    check('Mount options=ro' not in log.read_text(), 'El fallo RW no debe montar antes de confirmar')
    app.key('Return')
    dialog(app)
    confirm_access(app)
    app.wait(lambda: 'Mount options=ro' in log.read_text(),
             f'Elegir solo lectura tras fallo RW: {log.read_text()}')
    app.at(target)

# Control limpio: presenta el aviso de estado limpio y nunca llama Repair.
reset()
with start() as app:
    ready(app); context(app, 1)
    app.wait(lambda: 'Check noninteractive=1' in log.read_text(), 'Comprobar disco limpio')
    result_ready(app)
    app.key('Return')
    app.wait(lambda: not app.dialog_visible(), 'Solo cerrar en una unidad limpia')
    check(not repairs(), 'El disco limpio no debe repararse')

# Un disco marcado solo llega a Repair tras marcar consentimiento y confirmarlo.
reset(FARO_MOCK_FIXABLE='1')
with start() as app:
    ready(app); context(app, 1)
    app.wait(lambda: 'Check noninteractive=1' in log.read_text(), 'Detectar error reparable')
    result_ready(app); app.key('Return', 'Tab', 'Return')
    app.wait(lambda: repairs(), 'Reparación consentida')
    result_ready(app)
    app.key('Escape')

# Sin la casilla de consentimiento, Reparar permanece desactivado.
reset(FARO_MOCK_FIXABLE='1')
with start() as app:
    ready(app); context(app, 1)
    app.wait(lambda: 'Check noninteractive=1' in log.read_text(), 'Detectar error sin consentir')
    result_ready(app); app.key('Tab', 'Return')
    time.sleep(.2)
    check(not repairs(), 'Reparar se ejecutó sin consentimiento')
    app.key('Escape')

# Denegación de reparación conserva la carpeta actual y no simula navegación exitosa.
reset(FARO_MOCK_FIXABLE='1', FARO_MOCK_DENY_REPAIR='1')
with start() as app:
    ready(app); context(app, 1)
    app.wait(lambda: 'Check noninteractive=1' in log.read_text(), 'Detectar error denegable')
    result_ready(app); app.key('Return', 'Tab', 'Return')
    app.wait(lambda: repairs() and app.dialog_visible(), 'Mostrar denegación')
    result_ready(app)
    app.at(root)
    app.key('Escape')

# Unmount simulado confirma la opción no forzada.
reset(FARO_MOCK_MOUNTED='1')
with start() as app:
    ready(app); context(app); dialog(app); app.key('Return')
    app.wait(lambda: 'Unmount force=0' in log.read_text(), 'Desmontaje no forzado')
    app.wait(lambda: not app.dialog_visible(), 'Cerrar tras desmontar')
    check('Unmount force=1' not in log.read_text(), 'Se pidió desmontaje forzado')

# Reparar en un volumen montado ofrece Desmontar y comprobar; Check va después de Unmount.
reset(FARO_MOCK_MOUNTED='1')
with start() as app:
    ready(app); context(app, 1)
    app.wait(lambda: 'GetAll org.freedesktop.UDisks2.Filesystem' in log.read_text(),
             'Inspeccionar volumen montado')
    result_ready(app)
    check('Check noninteractive=' not in log.read_text(), 'Se comprobó antes de desmontar')
    app.key('Return')
    app.wait(lambda: 'Unmount force=0' in log.read_text() and 'Check noninteractive=1' in log.read_text(),
             'Desmontar y comprobar en orden')
    calls = log.read_text().splitlines()
    check(calls.index('Unmount force=0') < calls.index('Check noninteractive=1'),
          'Check debe ocurrir después de Unmount')
    result_ready(app); app.key('Escape')

# Sustitución entre selección y confirmación: las propiedades de UDisks ya no coinciden.
reset(FARO_MOCK_CHANGED='1')
with start() as app:
    ready(app); context(app); dialog(app); confirm_access(app)
    app.wait(lambda: 'GetAll org.freedesktop.UDisks2.Block' in log.read_text(), 'Revalidar dispositivo')
    result_ready(app)
    check('Mount options=' not in log.read_text(), 'Se montó tras sustitución del dispositivo')
    app.key('Escape')

# El sistema puede aceptar la solicitud de escritura y montar en solo lectura.
reset(FARO_MOCK_RO='1')
with start() as app:
    ready(app); context(app); dialog(app); confirm_access(app, True)
    app.wait(lambda: log.read_text().count('ResolveDevice') == 2, 'Revisar el modo real de montaje')
    result_ready(app); app.at(root)
    check('Unmount' not in log.read_text() and not repairs(), 'El montaje degradado requiere confirmación')
    app.key('Escape')

# NTFS en fstab. La orden de solo lectura se simula sin ejecutar Polkit ni mount.
reset(FARO_MOCK_NTFS='dirty')
with start() as app:
    ready(app); context(app); dialog(app)
    check(not log.read_text(), 'Solicitó permisos al abrir el diálogo')
    confirm_access(app)
    app.at(target)
    check('mount-fstab-ro' in log.read_text() and 'Mount options=' not in log.read_text(),
          'En fstab debe prevalecer solo lectura')

for state in ('clean', 'dirty', 'hibernated'):
    reset(FARO_MOCK_NTFS=state, FARO_MOCK_RW_FAIL='1')
    with start() as app:
        ready(app); context(app); dialog(app); confirm_access(app, True)
        app.wait(lambda: log.read_text().count('ResolveDevice') == 2, 'Abrir Reparar tras fallo NTFS')
        result_ready(app)
        check('ntfsinfo' not in log.read_text(), 'Pidió permisos antes de pulsar Comprobar')
        app.key('Return')
        app.wait(lambda: 'ntfsinfo' in log.read_text(), 'Comprobación NTFS autorizada')
        result_ready(app)
        check('probe' not in log.read_text() and not repairs(), 'La comprobación intentó reparar')
        if state != 'clean':
            app.key('space', 'Tab', 'Return')
            app.wait(lambda: 'probe' in log.read_text(), 'Descartar hibernación antes de reparar')
            result_ready(app)
            check(len(repairs()) == int(state == 'dirty'), 'Solo se permite reparar el NTFS pendiente')
        app.key('Escape')

check('UNEXPECTED-' not in log.read_text(), 'El producto intentó llamada inesperada o elevación')
print('PASS GIO y menú contextual; lectura/escritura; comprobación, reparación y desmontaje aislados')
