/* Menú de la barra lateral y diálogo. Solo el GTask habla con UDisks. */
#include "disk_dialog.h"
#include "disk_ops.h"

#include <sys/stat.h>

extern void navigate(const char *path);
extern void sidebar_refresh(void);
extern char *fm_path;

DISK_MSG(mount_title, "Montar unidad");
DISK_MSG(unmount_title, "Desmontar unidad");
DISK_MSG(repair_title, "Reparar unidad");
DISK_MSG(access_title, "Elige el acceso");
DISK_MSG(access_note, "Si hacen falta permisos, el sistema te los pedirá al confirmar.");
DISK_MSG(confirm, "Confirmar");
DISK_MSG(unmount_note, "Cierra los archivos que tengas abiertos en esta unidad.");
DISK_MSG(inspecting, "Comprobando la unidad…");
DISK_MSG(check_title, "Se necesitan permisos para comprobar la unidad.");
DISK_MSG(check_note, "La comprobación no modifica tus archivos.");
DISK_MSG(check_button, "Comprobar");
DISK_MSG(clean_title, "No se necesita reparación.");
DISK_MSG(clean_note, "La comprobación básica no detectó errores.");
DISK_MSG(ntfs_clean, "NTFS no indica ninguna revisión pendiente. Esta comprobación básica no descarta otros errores.");
DISK_MSG(fix_title, "Se detectaron errores en el sistema de archivos.");
DISK_MSG(ntfs_title, "NTFS tiene una revisión pendiente.");
DISK_MSG(ntfs_note, "La reparación básica reinicia el diario de NTFS. Guarda una copia de tus archivos antes de continuar.");
DISK_MSG(fix_note, "La reparación puede modificar archivos. Guarda una copia antes de continuar.");
DISK_MSG(fix_button, "Reparar");
DISK_MSG(windows_button, "En Windows");
DISK_MSG(windows_title, "Revisión completa de NTFS en Windows");
DISK_MSG(windows_note, "Abre una terminal como administrador en Windows. Sustituye X por la letra de esta unidad.");
DISK_MSG(windows_command, "chkdsk X: /f");
DISK_MSG(mounted_title, "La unidad está montada.");
DISK_MSG(mounted_note, "Cierra los archivos abiertos. Para comprobar la unidad, primero hay que desmontarla.");
DISK_MSG(unmount_check, "Desmontar y comprobar");
DISK_MSG(write_failed, "No se pudo montar la unidad con escritura.");
DISK_MSG(only_read, "Solo lectura");
DISK_MSG(mount_button, "Montar");
DISK_MSG(repaired, "Reparación terminada.");
DISK_MSG(unsafe_title, "No es seguro reparar esta unidad desde Faro.");
DISK_MSG(unsafe_note, "Prueba a abrirla en modo de solo lectura para copiar tus archivos.");
DISK_MSG(unsupported, "El sistema no dispone de una herramienta compatible para esta operación.");
DISK_MSG(changed, "La unidad cambió o se desconectó. Vuelve a seleccionarla.");
DISK_MSG(denied, "No se autorizó la operación.");
DISK_MSG(failed, "No se pudo completar la operación.");
DISK_MSG(protected_disk, "La unidad está protegida contra escritura.");
DISK_MSG(unexpected_write, "El sistema montó la unidad con escritura. Desmóntala antes de continuar.");

int disk_busy;
static DiskRequest selected;
static char *name, *diagnostic;
static gboolean write_failed_before, check_after_unmount;

static void start(DiskOperation operation);
static void mount_dialog(void);
static void inspect(void);

static void reset(void)
{
    g_clear_pointer(&selected.device, g_free);
    g_clear_pointer(&selected.uuid, g_free);
    g_clear_pointer(&selected.path, g_free);
    g_clear_pointer(&selected.repair_type, g_free);
    g_clear_pointer(&name, g_free);
    g_clear_pointer(&diagnostic, g_free);
    selected.ntfs = write_failed_before = check_after_unmount = FALSE;
}

void disk_cancel(void)
{
    if (disk_busy) return;
    disk_active = 0;
    reset();
    queue_update();
}

/* La fila puede cambiar durante la confirmación. Guardar la identidad, no el índice. */
int disk_select(GVolume *volume, GMount *mount)
{
    if (disk_active || disk_busy) return 0;
    reset();
    g_autoptr(GVolume) owner = mount && G_IS_MOUNT(mount) ? g_mount_get_volume(mount) : NULL;
    if (mount) volume = owner;
    if (!G_IS_VOLUME(volume) || (!mount && !g_volume_can_mount(volume))) return 0;
    g_autofree char *device = g_volume_get_identifier(volume, G_VOLUME_IDENTIFIER_KIND_UNIX_DEVICE);
    struct stat st;
    if (!device || !g_str_has_prefix(device, "/dev/") || stat(device, &st)
        || !S_ISBLK(st.st_mode) || !st.st_rdev) return 0;
    if (mount) {
        g_autoptr(GFile) root = g_mount_get_root(mount);
        g_autofree char *path = root ? g_file_get_path(root) : NULL;
        if (!path || disk_system_path(path)) return 0;
    }
    selected.device = g_steal_pointer(&device);
    selected.uuid = g_volume_get_identifier(volume, G_VOLUME_IDENTIFIER_KIND_UUID);
    selected.number = st.st_rdev;
    name = g_volume_get_name(volume);
    if (name) g_strdelimit(name, "\r\n\t", ' ');
    return 1;
}

static void show(DiskDialog dialog)
{
    dialog.name = name;
    dialog.device = selected.device;
    disk_show(dialog);
}

static void accept_mount(void) { start(disk_writable ? MOUNT_RW : MOUNT_RO); }
static void accept_unmount(void) { start(UNMOUNT); }
static void accept_check(void) { start(CHECK); }
static void accept_repair(void) { start(REPAIR); }
static void unmount_first(void) { check_after_unmount = TRUE; start(UNMOUNT); }

static void mount_dialog(void)
{
    write_failed_before = FALSE;
    show((DiskDialog){ .title = mount_title, .heading = access_title, .detail = access_note,
        .controls = DISK_ACCESS, .primary = confirm, .accept = accept_mount });
}

static void inspect(void)
{
    show((DiskDialog){ .title = repair_title, .heading = inspecting });
    start(INSPECT);
}

static void windows(void)
{
    show((DiskDialog){ .title = repair_title, .heading = windows_title, .detail = windows_note,
        .note = windows_command });
}

void disk_action(int action)
{
    if (disk_active || disk_busy || !selected.device) return;
    if (action == 0) mount_dialog();
    if (action == 1)
        show((DiskDialog){ .title = unmount_title, .heading = unmount_note,
            .primary = confirm, .accept = accept_unmount });
    if (action == 2) inspect();
}

/* También cubre el montaje rápido de GIO, sin intervenir en red o desbloqueo. */
int disk_mount_result(GVolume *volume, GMount *mount, GError *error)
{
    if (error && !g_error_matches(error, G_IO_ERROR, G_IO_ERROR_FAILED)
              && !g_error_matches(error, G_IO_ERROR, G_IO_ERROR_READ_ONLY)) return 0;
    if (!disk_select(volume, mount)) return 0;
    if (!error && !disk_mounted_readonly(&selected)) {
        reset();
        return 0;
    }
    write_failed_before = TRUE;
    inspect();
    return 1;
}

static void show_result(DiskResult result, const GError *error)
{
    DiskOperation op = selected.operation;
    DiskDialog d = { .title = repair_title, .note = write_failed_before ? write_failed : NULL };
    switch (result) {
    case OPENED:
        sidebar_refresh();
        navigate(selected.path);
        disk_cancel();
        return;
    case REMOVED: {
        sidebar_refresh();
        size_t n = strlen(selected.path);
        if (fm_path && g_str_has_prefix(fm_path, selected.path) && (!fm_path[n] || fm_path[n] == '/'))
            navigate(g_get_home_dir());
        if (check_after_unmount) {
            check_after_unmount = FALSE;
            inspect();
        } else disk_cancel();
        return;
    }
    case NEED_AUTH:
        d.heading = check_title;
        d.detail = check_note;
        d.primary = check_button;
        d.accept = accept_check;
        break;
    case CLEAN:
        d.heading = clean_title;
        d.detail = selected.ntfs ? ntfs_clean : clean_note;
        break;
    case DISK_MOUNTED:
        d.heading = mounted_title;
        d.detail = mounted_note;
        d.primary = unmount_check;
        d.accept = unmount_first;
        break;
    case FIXABLE:
        d.heading = selected.ntfs ? ntfs_title : fix_title;
        d.detail = selected.ntfs ? ntfs_note : fix_note;
        d.primary = fix_button;
        d.accept = accept_repair;
        d.controls = DISK_CONSENT;
        d.warning = true;
        break;
    case REPAIRED:
        d.heading = repaired;
        d.note = NULL;
        d.primary = mount_button;
        d.accept = mount_dialog;
        d.secondary = check_button;
        d.alternate = inspect;
        break;
    case READ_ONLY:
    case DISK_ERROR:
        if (op == MOUNT_RW) {
            write_failed_before = TRUE;
            inspect();
            return;
        }
        d.heading = result == READ_ONLY ? protected_disk : failed;
        if (error) {
            g_free(diagnostic);
            diagnostic = g_strdelimit(g_utf8_make_valid(error->message, -1), "\r\n\t", ' ');
            d.detail = diagnostic;
        }
        break;
    case UNSAFE:
        d.heading = unsafe_title;
        d.detail = unsafe_note;
        d.warning = true;
        d.primary = only_read;
        d.accept = mount_dialog;
        break;
    case WRONG_MODE:
        d.title = mount_title;
        d.heading = unexpected_write;
        d.primary = unmount_title;
        d.accept = accept_unmount;
        d.warning = true;
        break;
    case UNSUPPORTED: d.heading = unsupported; break;
    case CHANGED: d.heading = changed; break;
    case DENIED: d.heading = denied; break;
    }
    if (result == CHANGED || result == DENIED || result == DISK_ERROR || result == UNSUPPORTED) {
        if (op == MOUNT_RO || op == MOUNT_RW) d.title = mount_title;
        if (op == UNMOUNT) d.title = unmount_title;
        d.warning = true;
    }
    if (selected.ntfs && (result == FIXABLE || result == UNSAFE || result == UNSUPPORTED)) {
        d.secondary = windows_button;
        d.alternate = windows;
    } else if (result == READ_ONLY || (write_failed_before &&
              (result == CLEAN || result == NEED_AUTH || result == FIXABLE || result == UNSUPPORTED))) {
        d.secondary = only_read;
        d.alternate = mount_dialog;
    }
    show(d);
}

static void worker(GTask *task, gpointer source, gpointer data, GCancellable *cancel)
{
    (void)source; (void)cancel;
    g_autoptr(GError) error = NULL;
    DiskResult result = disk_run(data, &error);
    if (error && result == DISK_ERROR) g_task_return_error(task, g_steal_pointer(&error));
    else g_task_return_int(task, result);
}

static void done(GObject *source, GAsyncResult *task, gpointer data)
{
    (void)source; (void)data;
    g_autoptr(GError) error = NULL;
    int result = g_task_propagate_int(G_TASK(task), &error);
    disk_busy = 0;
    show_result(error ? DISK_ERROR : result, error);
}

static void start(DiskOperation operation)
{
    if (disk_busy) return;
    /* El diálogo no se cierra ni cambia de unidad hasta recibir el resultado. */
    disk_busy = 1;
    selected.operation = operation;
    g_clear_pointer(&selected.path, g_free);
    g_autoptr(GTask) task = g_task_new(NULL, NULL, done, NULL);
    g_task_set_task_data(task, &selected, NULL);
    g_task_run_in_thread(task, worker);
    queue_update();
}
