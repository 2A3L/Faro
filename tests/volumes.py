#!/usr/bin/env python3
"""Ejercita el montaje sin modificar dispositivos del equipo."""
from pathlib import Path
from hashlib import sha256
import os
import subprocess
import sys
import time
from light_ui import isolated, launch, xdo
from shortcuts import click

binary = Path(sys.argv[1]).resolve()
if len(sys.argv) == 2:
    sys.exit(isolated(binary, __file__))
root = Path.cwd()
target = root / 'disco_simulado'
target.mkdir()
log = root / 'registro'
log.touch()
lib = root / 'volumes.so'
flags = subprocess.check_output(['pkg-config', '--cflags', '--libs', 'gio-2.0'], text=True).split()
subprocess.run(['cc', '-shared', '-fPIC', str(Path(__file__).with_name('volume_mock.c')), '-o', str(lib), *flags, '-ldl'], check=True)
os.environ.update(LD_PRELOAD=str(lib), FARO_MOCK_ROOT=str(target), FARO_MOCK_LOG=str(log))
digest = sha256(binary.read_bytes()).digest()
for failure in (True, False):
    if failure:
        os.environ['FARO_MOCK_FAIL'] = '1'
    else:
        os.environ.pop('FARO_MOCK_FAIL')
    with launch(binary, root, digest) as app:
        app.focus()
        xdo('windowsize', app.wid, 1000, 850)
        time.sleep(.4)
        before = len(log.read_text().splitlines())
        click(app, 95, 410)
        app.wait(lambda: len(log.read_text().splitlines()) == before + 1, 'Montaje solicitado')
        assert log.read_text().splitlines()[-1] == 'mount-auth', 'Falta operación de autenticación'
        if failure:
            time.sleep(.4)
            app.at(root)
            click(app, 95, 410)
            app.wait(lambda: len(log.read_text().splitlines()) == before + 2, 'Reintento tras fallo')
        else:
            app.at(target)
os.environ['FARO_MOCK_PASSWORD'] = '1'
with launch(binary, root, digest) as app:
    app.focus()
    xdo('windowsize', app.wid, 1000, 850)
    time.sleep(.4)
    before = len(log.read_text().splitlines())
    click(app, 95, 410)
    app.wait(lambda: len(log.read_text().splitlines()) >= before + 2, 'Rechazo de contraseña')
    assert log.read_text().splitlines()[before:] == ['mount-auth', 'reply-1'], 'Contraseña debe cancelar'
    app.at(root)
os.environ.pop('FARO_MOCK_PASSWORD')
os.environ['FARO_MOCK_MOUNTED'] = '1'
with launch(binary, root, digest) as app:
    app.focus()
    xdo('windowsize', app.wid, 1000, 850)
    time.sleep(.4)
    before = log.read_text()
    click(app, 95, 410)
    app.at(target)
    assert log.read_text() == before, 'Un volumen montado no debe montarse otra vez'
print('PASS montaje, fallo, reintento y volumen ya montado simulados')
