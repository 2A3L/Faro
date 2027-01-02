"""Lo común a bench_dolphin.py y bench_imagenes.py: perfiles y arranque medido.

Cada prueba corre en su propio grupo de control (systemd-run --user --scope) con
un dbus-daemon privado DENTRO del grupo (dbus-run-session): los servicios que
D-Bus activa (tumblerd, xfconfd, kded…) se miden con la aplicación.

Antes de cronometrar, el bus arranca lo que cualquier escritorio ya tiene en
marcha: los portales y el bus de accesibilidad. Su arranque y su memoria no se
cuentan; la CPU que gasten después atendiendo a la aplicación, sí.
"""
from contextlib import contextmanager
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time
from types import SimpleNamespace
import uuid

from PIL import Image, ImageChops

from bench import memory, xdo
from bench_light import check, geometry

WIDTH, HEIGHT = 1170, 744
NO_LIMIT_KIB = 1 << 20                        # 1 GiB; libfm trae 2048 KiB y libfm-qt 4096 KiB
TUMBLER = Path("/etc/xdg/tumbler/tumbler.rc")
# systemd-run habla con el gestor real del usuario; la aplicación no lo ve.
WAIT = 'echo $$ >"$0"; read go <"$1"; shift; exec "$@"'
# Servicios de sesión que se arrancan antes del cronómetro: (nombre, ruta, método, argumentos).
SHARED = [
    ("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop",
     "org.freedesktop.portal.Settings.ReadAll", "['org.freedesktop.appearance']"),
    ("org.freedesktop.portal.Documents", "/org/freedesktop/portal/documents",
     "org.freedesktop.portal.Documents.GetMountPoint", ""),
    ("org.freedesktop.impl.portal.PermissionStore", "/org/freedesktop/impl/portal/PermissionStore",
     "org.freedesktop.DBus.Peer.Ping", ""),
    ("org.a11y.Bus", "/org/a11y/bus", "org.a11y.Bus.GetAddress", ""),
]
WARM = "; ".join(
    f"gdbus call --session --timeout 5 --dest {d} --object-path {p} --method {m} {a} >/dev/null 2>&1"
    for d, p, m, a in ((d, p, m, f'"{a}"' if a else "") for d, p, m, a in SHARED)) + "; sleep 1; "


def put(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def prepare(exe, profile):
    """Perfil nuevo: vista de iconos, miniaturas de archivos locales sin tope de tamaño."""
    dirs = {}
    for key in ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME"):
        dirs[key] = profile / key.lower()
        dirs[key].mkdir(mode=0o700, parents=True, exist_ok=True)
    config, data = dirs["XDG_CONFIG_HOME"], dirs["XDG_DATA_HOME"]
    app = Path(exe).name.lower()
    if app == "dolphin":
        # Vista de iconos con vistas previas, como las trae Dolphin; se fija por si acaso.
        # Sin [PreviewSettings] MaximumSize, KIO no limita los archivos locales.
        put(config / "dolphinrc", "[General]\nGlobalViewProps=true\n")
        put(data / "dolphin/view_properties/global/.directory",
            "[Dolphin]\nPreviewsShown=true\nViewMode=0\nVersion=4\n")
        # En un perfil nuevo, la bienvenida de Plasma puede abrirse encima de la ventana.
        put(config / "kded6rc", "[Module-kded_plasma_welcome]\nautoload=false\n")
        put(config / "plasma-welcomerc", "[General]\nLastSeenVersion=99.0.0\nShowUpdatePage=false\n")
    elif app == "pcmanfm-qt":
        put(config / "pcmanfm-qt/default/settings.conf",
            "[FolderView]\nMode=icon\n"
            "[Thumbnail]\nShowThumbnails=true\nThumbnailLocalFilesOnly=true\n"
            f"MaxThumbnailFileSize={NO_LIMIT_KIB}\nMaxExternalThumbnailFileSize=-1\n"
            "[Window]\nRememberWindowSize=true\nLastWindowMaximized=false\n"
            f"LastWindowWidth={WIDTH}\nLastWindowHeight={HEIGHT}\n")
    elif app == "pcmanfm":
        put(config / "pcmanfm/default/pcmanfm.conf",
            f"[ui]\nwin_width={WIDTH}\nwin_height={HEIGHT}\nview_mode=icon\n")
        put(config / "libfm/libfm.conf",
            f"[config]\nthumbnail_local=1\nthumbnail_max={NO_LIMIT_KIB}\n[ui]\nshow_thumbnail=1\n")
    elif app == "thunar":
        values = [("last-view", "string", "ThunarIconView"),
                  ("last-window-width", "int", WIDTH), ("last-window-height", "int", HEIGHT),
                  ("last-window-maximized", "bool", "false"),
                  ("misc-thumbnail-mode", "string", "THUNAR_THUMBNAIL_MODE_ONLY_LOCAL"),
                  ("misc-thumbnail-max-file-size", "uint64", 0)]
        put(config / "xfce4/xfconf/xfce-perchannel-xml/thunar.xml",
            '<?xml version="1.0" encoding="UTF-8"?>\n<channel name="thunar" version="1.0">\n'
            + "".join(f'<property name="{n}" type="{t}" value="{v}"/>\n' for n, t, v in values)
            + "</channel>\n")
        # El tumbler.rc del usuario sustituye entero al del sistema: copiarlo sin topes.
        if TUMBLER.exists():
            put(config / "tumbler/tumbler.rc",
                re.sub(r"(?m)^MaxFileSize=.*$", "MaxFileSize=0", TUMBLER.read_text()))
    elif app == "rustyfiles":
        # Vista de iconos, como los demás, y su ventana ya con el tamaño de la prueba.
        put(config / "rustyfiles/settings.toml",
            'default_view = "grid"\nadaptive_offered = true\n'
            f"window = [0.0, 0.0, {WIDTH}.0, {HEIGHT}.0, 0.0]\n")
    return {k: str(v) for k, v in dirs.items()}


def sandbox(exe):
    """rustyfiles es un binario descargado: solo corre en bubblewrap, sin red.

    Ve /usr y /etc en solo lectura, su AppImage extraído y la carpeta de la prueba.

    exe es squashfs-root/usr/bin/rustyfiles (cómo extraerlo, en docs/rendimiento/comparativa.md).
    """
    root = Path.cwd()
    # Solo el zócalo de este Xvfb, no los de otras pantallas.
    socket = "/tmp/.X11-unix/X" + os.environ["DISPLAY"].rpartition(":")[2].split(".")[0]
    check(root.name.startswith("faro-"), "rustyfiles necesita una carpeta temporal de la prueba")
    links = [a for name, target in (("/lib", "usr/lib"), ("/lib64", "usr/lib"), ("/bin", "usr/bin"))
             for a in ("--symlink", target, name)]
    return ["bwrap", "--ro-bind", "/usr", "/usr", *links, "--ro-bind", "/etc", "/etc",
            "--ro-bind", str(Path(exe).parents[2]), "/app", "--proc", "/proc", "--dev", "/dev",
            "--tmpfs", "/tmp", "--bind", str(root), str(root),
            "--ro-bind", socket, socket,
            "--ro-bind", os.environ["XAUTHORITY"], "/tmp/xauth",
            "--setenv", "XAUTHORITY", "/tmp/xauth", "--unshare-all", "--die-with-parent",
            "/app/usr/bin/rustyfiles"]


# Solo estos se lanzan: así un binario descargado no corre nunca fuera de bubblewrap.
KNOWN = ("faro", "dolphin", "pcmanfm", "pcmanfm-qt", "thunar", "nautilus", "nemo", "caja", "rustyfiles")


def command(exe):
    app = Path(exe).name.lower()
    check(app in KNOWN, f"Ejecutable desconocido, no se lanza: {exe}")
    if app == "rustyfiles":
        return sandbox(exe)
    if app == "dolphin":
        return [exe, "-qwindowgeometry", f"{WIDTH}x{HEIGHT}+0+0", "--new-window"]
    if app == "nautilus":
        return [exe, "--new-window"]
    if app in ("nemo", "caja"):
        return [exe, f"--geometry={WIDTH}x{HEIGHT}+0+0"]
    return [exe]


def cpu_ms(cgroup):
    usage = next(l for l in (cgroup / "cpu.stat").read_text().splitlines() if l.startswith("usage_usec"))
    return int(usage.split()[1]) / 1000


def scope(pid):
    line = Path(f"/proc/{pid}/cgroup").read_text().strip()
    check(line.startswith("0::") and "/faro-bench-" in line, f"Sin grupo propio: {line}")
    return Path("/sys/fs/cgroup" + line[3:])


def pids(cgroup):
    return [int(p) for p in (cgroup / "cgroup.procs").read_text().split()]


def pss(cgroup, pid, skip=()):
    """PSS de la aplicación y de su grupo, sin los servicios de sesión ya arrancados."""
    total, own, names = 0.0, None, []
    for p in pids(cgroup):
        if p in skip:
            continue
        try:
            value = memory(p)["pss_MiB"]
            name = Path(f"/proc/{p}/comm").read_text().strip()
        except (OSError, KeyError):
            continue
        own = value if p == pid else own
        total += value
        names.append(name)
    return own, round(total, 2), sorted(names)


def main_pid(app, exe):
    """El proceso de la ventana: en rustyfiles, app.pid es bubblewrap."""
    if Path(exe).name.lower() == "rustyfiles":
        for p in pids(app.cgroup):
            if Path(f"/proc/{p}/comm").read_text().strip() == "rustyfiles":
                return p
    return app.pid


def find_window(app):
    """Dentro de bubblewrap el _NET_WM_PID es el de su espacio de procesos: se busca por nombre."""
    query = ["--name", "."] if app.sandboxed else ["--pid", str(app.pid)]
    return xdo("search", "--onlyvisible", *query).splitlines()


def sandboxed_geometry(app):
    windows = find_window(app)
    check(len(windows) == 1, f"Ventanas inesperadas {windows}")
    xdo("windowfocus", "--sync", windows[0])
    values = dict(f.split("=", 1) for f in xdo("getwindowgeometry", "--shell", windows[0]).splitlines())
    return tuple(int(values[k]) for k in ("X", "Y", "WIDTH", "HEIGHT"))


@contextmanager
def session(exe, folder, profile):
    """Arranca el bus privado, y solo entonces cronometra y suelta la aplicación."""
    env = os.environ.copy()
    env.update(prepare(exe, profile))
    runtime = tempfile.mkdtemp(prefix="r", dir=profile)
    pidfile, gate = Path(runtime, "pid"), Path(runtime, "go")
    os.mkfifo(gate)
    env["XDG_RUNTIME_DIR"] = os.environ["FARO_BENCH_RUNTIME"]
    env["DBUS_SESSION_BUS_ADDRESS"] = os.environ["FARO_BENCH_BUS"]
    proc = subprocess.Popen(
        ["systemd-run", "--user", "--scope", "--quiet", "--expand-environment=no",
         "--unit", f"faro-bench-{uuid.uuid4().hex[:12]}", "--", "env", "-u", "DBUS_SESSION_BUS_ADDRESS", f"XDG_RUNTIME_DIR={runtime}",
         "dbus-run-session", "--", "sh", "-c", WARM + WAIT, str(pidfile), str(gate), *command(exe), str(folder)],
        env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    cgroup = None
    try:
        end = time.monotonic() + 30
        while not (pidfile.exists() and pidfile.read_text().endswith("\n")):
            check(time.monotonic() < end and proc.poll() is None, "No arrancó el bus privado")
            time.sleep(0.01)
        pid = int(pidfile.read_text())
        cgroup = scope(pid)
        shared = set(pids(cgroup)) - {pid}
        app = SimpleNamespace(pid=pid, cgroup=cgroup, base=cpu_ms(cgroup), shared=shared,
                              services=sorted(Path(f"/proc/{p}/comm").read_text().strip()
                                              for p in shared if Path(f"/proc/{p}/comm").exists()))
        app.cpu = lambda: round(cpu_ms(cgroup) - app.base)
        app.alive = lambda: Path(f"/proc/{pid}/exe").exists()
        app.main = lambda: main_pid(app, exe)
        app.sandboxed = Path(exe).name.lower() == "rustyfiles"
        app.start = time.monotonic()
        gate.write_text("go\n")
        yield app
        xdo("key", "ctrl+q")
        try:
            proc.wait(timeout=6)
        except subprocess.TimeoutExpired:
            pass
    finally:
        # Cierra también los servicios activados y los ayudantes sueltos, aunque
        # el arranque fallara antes de conocer el grupo.
        try:
            ((cgroup or scope(proc.pid)) / "cgroup.kill").write_text("1")
        except (OSError, RuntimeError):
            pass
        if proc.poll() is None:
            proc.kill()
        proc.wait()
        time.sleep(0.5)
        # El portal de documentos monta FUSE en el directorio de la sesión; si
        # muere sin desmontar, no se puede borrar el perfil temporal.
        subprocess.run(["fusermount3", "-u", "-z", f"{runtime}/doc"], stderr=subprocess.DEVNULL)


def window(app, name):
    """Geometría de la ventana; si no respetó el tamaño pedido, se le impone."""
    end = time.monotonic() + 15
    measure = sandboxed_geometry if app.sandboxed else geometry
    while True:
        try:
            rect = measure(app)
            break
        except (subprocess.SubprocessError, RuntimeError):
            check(time.monotonic() < end and app.alive(), f"{name} no mostró su ventana")
    resized = rect[2:] != (WIDTH, HEIGHT)
    if resized:
        win = find_window(app)[-1]
        xdo("windowmove", "--sync", win, "0", "0")
        xdo("windowsize", "--sync", win, str(WIDTH), str(HEIGHT))
        rect = measure(app)
        check(rect[2:] == (WIDTH, HEIGHT), f"{name}: geometría inesperada {rect}")
    return rect, resized


def moved(before, after, size):
    """Cambio visible: más de 600 píxeles. Un cursor que parpadea o un indicador no llegan."""
    a, b = (Image.frombytes("RGB", size, f, "raw", "BGRX") for f in (before, after))
    return sum(ImageChops.difference(a, b).convert("L").histogram()[9:]) > 600
