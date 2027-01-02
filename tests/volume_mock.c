/* Fixture de laboratorio: GVolume/GMount falsos, un bus de sesión para
 * UDisks y /proc/self/mounts sintético. Nunca abre un dispositivo real. */
#define _GNU_SOURCE
#include <gio/gio.h>
#include <mntent.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dlfcn.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <unistd.h>

#define DEVICE "/dev/faro-test"
#define UUID "f4a00000face0001"
#define OBJECT "/org/freedesktop/UDisks2/block_devices/faro_test"

typedef struct { GObject parent; } FakeVolume;
typedef struct { GObjectClass parent; } FakeVolumeClass;
typedef struct { GObject parent; } FakeMount;
typedef struct { GObjectClass parent; } FakeMountClass;

static GObject *volume, *mount;
static int mounted;
static int mounted_ro;
static void logline(const char *fmt, ...) {
    const char *path = getenv("FARO_MOCK_LOG");
    if (!path) return;
    FILE *f = fopen(path, "a"); if (!f) return;
    va_list ap; va_start(ap, fmt); vfprintf(f, fmt, ap); va_end(ap);
    fputc('\n', f); fclose(f);
}
static void fake_mount_iface(GMountIface *i);
static void fake_volume_iface(GVolumeIface *i);
G_DEFINE_TYPE_WITH_CODE(FakeVolume, fake_volume, G_TYPE_OBJECT,
    G_IMPLEMENT_INTERFACE(G_TYPE_VOLUME, fake_volume_iface))
G_DEFINE_TYPE_WITH_CODE(FakeMount, fake_mount, G_TYPE_OBJECT,
    G_IMPLEMENT_INTERFACE(G_TYPE_MOUNT, fake_mount_iface))
static void fake_volume_class_init(FakeVolumeClass *c) { (void)c; }
static void fake_volume_init(FakeVolume *v) { (void)v; }
static void fake_mount_class_init(FakeMountClass *c) { (void)c; }
static void fake_mount_init(FakeMount *m) { (void)m; }

static GMount *v_mount(GVolume *v) { (void)v; return mounted ? G_MOUNT(g_object_ref(mount)) : NULL; }
static char *v_name(GVolume *v) { (void)v; return g_strdup("Disco de prueba"); }
static char *v_uuid(GVolume *v) { (void)v; return g_strdup(UUID); }
static gboolean v_can_mount(GVolume *v) { (void)v; return TRUE; }
static char *v_identifier(GVolume *v, const char *kind) {
    (void)v;
    if (!g_strcmp0(kind, G_VOLUME_IDENTIFIER_KIND_UNIX_DEVICE)) return g_strdup(DEVICE);
    if (!g_strcmp0(kind, G_VOLUME_IDENTIFIER_KIND_UUID)) return g_strdup(UUID);
    return NULL;
}
static void v_mount_async(GVolume *v, GMountMountFlags f, GMountOperation *o,
        GCancellable *c, GAsyncReadyCallback cb, gpointer data) {
    (void)f; (void)c; logline("%s", o ? "mount-auth" : "mount-without-auth");
    GTask *t = g_task_new(v, NULL, cb, data);
    if (!o) g_task_return_new_error(t, G_IO_ERROR, G_IO_ERROR_PERMISSION_DENIED, "Sin autorización");
    else if (getenv("FARO_MOCK_PASSWORD")) {
        g_signal_emit_by_name(o, "ask-password", "Desbloquear", NULL, NULL, G_ASK_PASSWORD_NEED_PASSWORD);
        g_task_return_new_error(t, G_IO_ERROR, G_IO_ERROR_CANCELLED, "Cancelado");
    } else if (getenv("FARO_MOCK_FAIL")) g_task_return_new_error(t, G_IO_ERROR, G_IO_ERROR_FAILED, "Fallo de prueba");
    else { mounted = 1; g_task_return_boolean(t, TRUE); }
    g_object_unref(t);
}
static gboolean v_mount_finish(GVolume *v, GAsyncResult *r, GError **e) { (void)v; return g_task_propagate_boolean(G_TASK(r), e); }
static void fake_volume_iface(GVolumeIface *i) {
    i->get_name=v_name; i->get_uuid=v_uuid; i->get_mount=v_mount; i->can_mount=v_can_mount;
    i->get_identifier=v_identifier; i->mount_fn=v_mount_async; i->mount_finish=v_mount_finish;
}
static GFile *m_root(GMount *m) { (void)m; return g_file_new_for_path(getenv("FARO_MOCK_ROOT")); }
static GVolume *m_volume(GMount *m) { (void)m; return G_VOLUME(g_object_ref(volume)); }
static char *m_name(GMount *m) { (void)m; return g_strdup("Disco de prueba"); }
static gboolean m_can_unmount(GMount *m) { (void)m; return TRUE; }
static void fake_mount_iface(GMountIface *i) { i->get_root=m_root; i->get_volume=m_volume; i->get_name=m_name; i->can_unmount=m_can_unmount; }
static void init(void) {
    if (volume) return;
    volume = g_object_new(fake_volume_get_type(), NULL);
    mount = g_object_new(fake_mount_get_type(), NULL);
    mounted = getenv("FARO_MOCK_MOUNTED") != NULL;
    mounted_ro = getenv("FARO_MOCK_RO") != NULL;
}

GList *g_volume_monitor_get_volumes(GVolumeMonitor *m) { (void)m; init(); return g_list_append(NULL, g_object_ref(volume)); }
GList *g_volume_monitor_get_mounts(GVolumeMonitor *m) { (void)m; init(); return mounted ? g_list_append(NULL, g_object_ref(mount)) : NULL; }
gboolean g_mount_is_shadowed(GMount *m) { (void)m; return FALSE; }

/* La identidad es sintética únicamente en las dos rutas del dispositivo. */
int access(const char *path, int mode) {
    static int (*real_access)(const char *, int);
    if (!real_access) real_access = dlsym(RTLD_NEXT, "access");
    if (!strcmp(path, "/dev/disk/by-uuid/" UUID)) { errno = EACCES; return -1; }
    if (mode == X_OK && (!strcmp(path, "/usr/bin/ntfsinfo") ||
                        !strcmp(path, "/usr/bin/ntfs-3g.probe"))) return 0;
    return real_access(path, mode);
}

int stat(const char *p, struct stat *st) {
    static int (*real_stat)(const char *, struct stat *);
    if (!real_stat) real_stat = dlsym(RTLD_NEXT, "stat");
    if (!strcmp(p, DEVICE) || !strcmp(p, "/dev/disk/by-uuid/" UUID)) {
        memset(st, 0, sizeof(*st)); st->st_mode = S_IFBLK | 0600; st->st_rdev = makedev(240, 31); return 0;
    }
    return real_stat(p, st);
}
int __xstat(int v, const char *p, struct stat *st) {
    static int (*real_xstat)(int, const char *, struct stat *);
    if (!real_xstat) real_xstat = dlsym(RTLD_NEXT, "__xstat");
    if (!strcmp(p, DEVICE) || !strcmp(p, "/dev/disk/by-uuid/" UUID)) return stat(p, st);
    return real_xstat(v, p, st);
}
FILE *setmntent(const char *p, const char *mode) {
    static FILE *(*real_setmntent)(const char *, const char *);
    if (!real_setmntent) real_setmntent = dlsym(RTLD_NEXT, "setmntent");
    if (strcmp(p, "/proc/self/mounts")) return real_setmntent(p, mode);
    FILE *table = tmpfile();
    if (mounted) {
        struct mntent entry = { .mnt_fsname = DEVICE, .mnt_dir = getenv("FARO_MOCK_ROOT"),
            .mnt_type = getenv("FARO_MOCK_NTFS") ? "ntfs3" : "ext4",
            .mnt_opts = mounted_ro ? "ro" : "rw" };
        addmntent(table, &entry);
        rewind(table);
    }
    return table;
}

static GVariant *dict_block(void) {
    GVariantBuilder b; g_variant_builder_init(&b, G_VARIANT_TYPE_VARDICT);
    g_variant_builder_add(&b, "{sv}", "DeviceNumber", g_variant_new_uint64(
        getenv("FARO_MOCK_CHANGED") ? makedev(240,32) : makedev(240,31)));
    g_variant_builder_add(&b, "{sv}", "IdUUID", g_variant_new_string(UUID));
    g_variant_builder_add(&b, "{sv}", "IdUsage", g_variant_new_string("filesystem"));
    g_variant_builder_add(&b, "{sv}", "HintIgnore", g_variant_new_boolean(FALSE));
    const char *ntfs = getenv("FARO_MOCK_NTFS");
    g_variant_builder_add(&b, "{sv}", "IdType", g_variant_new_string(ntfs ? "ntfs" : "ext4"));
    g_variant_builder_add(&b, "{sv}", "ReadOnly", g_variant_new_boolean(FALSE));
    GVariantBuilder configs;
    g_variant_builder_init(&configs, G_VARIANT_TYPE("a(sa{sv})"));
    if (ntfs) {
        GVariantBuilder fstab;
        g_variant_builder_init(&fstab, G_VARIANT_TYPE_VARDICT);
        g_variant_builder_add(&fstab, "{sv}", "fsname", g_variant_new_bytestring("UUID=" UUID));
        g_variant_builder_add(&fstab, "{sv}", "dir", g_variant_new_bytestring(getenv("FARO_MOCK_ROOT")));
        g_variant_builder_add(&configs, "(sa{sv})", "fstab", &fstab);
    }
    g_variant_builder_add(&b, "{sv}", "Configuration", g_variant_builder_end(&configs));
    return g_variant_builder_end(&b);
}
static GVariant *dict_fs(void) {
    GVariantBuilder b, a; g_variant_builder_init(&b, G_VARIANT_TYPE_VARDICT);
    g_variant_builder_init(&a, G_VARIANT_TYPE("aay"));
    if (mounted) g_variant_builder_add_value(&a, g_variant_new_bytestring(getenv("FARO_MOCK_ROOT")));
    g_variant_builder_add(&b, "{sv}", "MountPoints", g_variant_builder_end(&a));
    return g_variant_builder_end(&b);
}
static GVariant *unsupported(GError **error, const char *method) {
    logline("UNEXPECTED-DBUS %s", method);
    g_set_error(error, G_IO_ERROR, G_IO_ERROR_FAILED, "Método D-Bus inesperado: %s", method);
    return NULL;
}
GVariant *g_dbus_connection_call_sync(GDBusConnection *c, const gchar *dest,
        const gchar *path, const gchar *iface, const gchar *method, GVariant *args,
        const GVariantType *reply_type, GDBusCallFlags flags, gint timeout,
        GCancellable *cancel, GError **error) {
    (void)c;(void)dest;(void)reply_type;(void)flags;(void)timeout;(void)cancel;
    if (!strcmp(method, "ResolveDevice")) {
        logline("ResolveDevice"); GVariantBuilder a; g_variant_builder_init(&a, G_VARIANT_TYPE("ao"));
        g_variant_builder_add(&a, "o", OBJECT); return g_variant_new("(@ao)", g_variant_builder_end(&a));
    }
    if (!strcmp(method, "GetAll")) {
        const char *which; g_variant_get(args, "(&s)", &which); logline("GetAll %s", which);
        GVariant *d = strstr(which, ".Filesystem") ? dict_fs() : dict_block();
        return g_variant_new("(@a{sv})", d);
    }
    if (!strcmp(method, "CanCheck") || !strcmp(method, "CanRepair")) {
        logline("%s", method); return g_variant_new("((bs))", TRUE, "ext4");
    }
    if (!strcmp(method, "Mount")) {
        g_autoptr(GVariant) opts = g_variant_get_child_value(args, 0); const char *mode = "?";
        g_variant_lookup(opts, "options", "&s", &mode); logline("Mount options=%s", mode);
        if (getenv("FARO_MOCK_RW_FAIL") && !strcmp(mode,"rw")) {
            g_set_error_literal(error, G_IO_ERROR, G_IO_ERROR_FAILED, "fallo simulado de montaje rw"); return NULL;
        }
        mounted = 1; mounted_ro = !strcmp(mode, "ro") || getenv("FARO_MOCK_RO");
        return g_variant_new("(s)", getenv("FARO_MOCK_ROOT"));
    }
    if (!strcmp(method, "Unmount")) {
        g_autoptr(GVariant) opts = g_variant_get_child_value(args, 0); gboolean force = FALSE;
        g_variant_lookup(opts, "force", "b", &force);
        logline("Unmount force=%d", force); if (force) return unsupported(error, "Unmount(force)");
        mounted = 0; mounted_ro = 0; return g_variant_new("()");
    }
    if (!strcmp(method, "Check")) {
        g_autoptr(GVariant) opts = g_variant_get_child_value(args, 0); gboolean noninteractive = FALSE;
        g_variant_lookup(opts, "auth.no_user_interaction", "b", &noninteractive);
        logline("Check noninteractive=%d", noninteractive);
        return g_variant_new("(b)", getenv("FARO_MOCK_FIXABLE") == NULL);
    }
    if (!strcmp(method, "Repair")) {
        logline("Repair");
        if (getenv("FARO_MOCK_DENY_REPAIR")) {
            g_dbus_error_set_dbus_error(error, "org.freedesktop.UDisks2.Error.NotAuthorizedDismissed",
                                        "denegación simulada", NULL);
            return NULL;
        }
        return g_variant_new("(b)", TRUE);
    }
    (void)path;(void)iface; return unsupported(error, method);
}

/* Ninguna de estas órdenes se ejecuta. El caso NTFS exige el argv exacto. */
gboolean g_spawn_sync(const gchar *wd, gchar **argv, gchar **env, GSpawnFlags flags,
        GSpawnChildSetupFunc setup, gpointer data, gchar **out, gchar **err,
        gint *status, GError **error) {
    (void)wd;(void)env;(void)flags;(void)setup;(void)data;(void)out;
    const char *ntfs = getenv("FARO_MOCK_NTFS");
    if (ntfs && argv && status) {
        g_autofree char *cmd = g_strjoinv(" ", argv);
        #define AUTH "/usr/bin/pkexec --disable-internal-agent /usr/bin/"
        if (!strcmp(cmd, AUTH "ntfsinfo -m /dev/disk/by-uuid/" UUID)) {
            logline("ntfsinfo");
            *status = !strcmp(ntfs, "clean") ? 0 : 1 << 8;
            if (err) *err = g_strdup(*status ? "Volume is scheduled for check.\n" : "");
            return TRUE;
        }
        if (!strcmp(cmd, AUTH "ntfs-3g.probe --readwrite /dev/disk/by-uuid/" UUID)) {
            logline("probe");
            *status = (!strcmp(ntfs, "hibernated") ? 14 : 15) << 8;
            return TRUE;
        }
        if (!strcmp(cmd, AUTH "mount --onlyonce -o ro,nosuid,nodev,noexec --source UUID=" UUID)) {
            logline("mount-fstab-ro");
            mounted = mounted_ro = 1;
            *status = 0;
            return TRUE;
        }
    }
    logline("UNEXPECTED-SPAWN %s", argv && argv[0] ? argv[0] : "(null)");
    if (status) *status = 126 << 8;
    g_set_error_literal(error, G_IO_ERROR, G_IO_ERROR_PERMISSION_DENIED, "pkexec bloqueado en fixture");
    return FALSE;
}

void g_mount_operation_reply(GMountOperation *o, GMountOperationResult result) {
    logline("reply-%d", result);
    static void (*real_reply)(GMountOperation *, GMountOperationResult);
    if (!real_reply) real_reply = dlsym(RTLD_NEXT, "g_mount_operation_reply");
    real_reply(o, result);
}
