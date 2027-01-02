/* Se ejecuta en un GTask. No se conservan nombres de fila como identidad. */
#include "disk_ops.h"

#include <mntent.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

#define UDISKS "org.freedesktop.UDisks2"
#define MANAGER "/org/freedesktop/UDisks2/Manager"
#define FS UDISKS ".Filesystem"

static GVariant *call(GDBusConnection *bus, const char *path, const char *iface,
                      const char *method, GVariant *args, const char *signature, GError **error)
{
    /* Una comprobación de disco puede tardar más que el timeout de D-Bus. */
    int timeout = g_str_equal(iface, FS) ? G_MAXINT : -1;
    return g_dbus_connection_call_sync(bus, UDISKS, path, iface, method, args,
                                      G_VARIANT_TYPE(signature), G_DBUS_CALL_FLAGS_NONE,
                                      timeout, NULL, error);
}

static GVariant *properties(GDBusConnection *bus, const char *path, const char *iface,
                            GError **error)
{
    g_autoptr(GVariant) reply = call(bus, path, "org.freedesktop.DBus.Properties",
        "GetAll", g_variant_new("(s)", iface), "(a{sv})", error);
    return reply ? g_variant_get_child_value(reply, 0) : NULL;
}

static gboolean same_device(const DiskRequest *req, const char *name)
{
    struct stat st;
    return name && g_str_has_prefix(name, "/dev/") && !stat(name, &st)
        && S_ISBLK(st.st_mode) && st.st_rdev == req->number;
}

static char *resolve(GDBusConnection *bus, const DiskRequest *req, GError **error)
{
    GVariantBuilder spec;
    g_variant_builder_init(&spec, G_VARIANT_TYPE_VARDICT);
    g_variant_builder_add(&spec, "{sv}", "path", g_variant_new_string(req->device));
    g_autoptr(GVariant) reply = call(bus, MANAGER, UDISKS ".Manager", "ResolveDevice",
        g_variant_new("(a{sv}a{sv})", &spec, NULL), "(ao)", error);
    if (!reply) return NULL;
    g_autoptr(GVariant) paths = g_variant_get_child_value(reply, 0);
    if (g_variant_n_children(paths) != 1) return NULL;
    char *object;
    g_variant_get_child(paths, 0, "o", &object);
    return object;
}

static gboolean matches(const DiskRequest *req, GVariant *block)
{
    const char *uuid, *usage;
    guint64 number;
    gboolean ignored;
    return g_variant_lookup(block, "DeviceNumber", "t", &number) && number == req->number
        && g_variant_lookup(block, "IdUUID", "&s", &uuid) && !g_strcmp0(uuid, req->uuid)
        && g_variant_lookup(block, "IdUsage", "&s", &usage) && g_str_equal(usage, "filesystem")
        && g_variant_lookup(block, "HintIgnore", "b", &ignored) && !ignored
        && same_device(req, req->device);
}

gboolean disk_system_path(const char *path)
{
    static const char *const system[] = { "/", "/boot", "/boot/efi", "/efi", "/usr",
                                          "/var", "/home", "/etc", "/run", NULL };
    return g_strv_contains(system, path) || g_str_equal(path, g_get_home_dir());
}

/* Leer la tabla del kernel evita disparar otra vez una unidad .automount. */
static gboolean mounted(const DiskRequest *req, const char *path, gboolean *readonly)
{
    FILE *mounts = setmntent("/proc/self/mounts", "r");
    if (!mounts) return path == NULL;  /* si no se sabe, impedir la reparación */
    struct mntent entry;
    char line[16384];
    gboolean found = FALSE;
    while (getmntent_r(mounts, &entry, line, sizeof line)) {
        if (path && !g_str_equal(path, entry.mnt_dir)) continue;
        if (!same_device(req, entry.mnt_fsname)) continue;
        if (readonly) *readonly = hasmntopt(&entry, "ro") != NULL;
        found = TRUE;
        break;
    }
    endmntent(mounts);
    return found;
}

gboolean disk_mounted_readonly(const DiskRequest *req)
{
    gboolean readonly = FALSE;
    return mounted(req, NULL, &readonly) && readonly;
}

static GVariant *fstab_entry(GVariant *list)
{
    GVariantIter iter;
    const char *kind;
    GVariant *entry;
    g_variant_iter_init(&iter, list);
    while (g_variant_iter_next(&iter, "(&s@a{sv})", &kind, &entry)) {
        if (g_str_equal(kind, "fstab")) return entry;
        g_variant_unref(entry);
    }
    return NULL;
}

static gboolean supports(GDBusConnection *bus, const char *method, const char *type)
{
    g_autoptr(GVariant) answer = call(bus, MANAGER, UDISKS ".Manager", method,
        g_variant_new("(s)", type), "((bs))", NULL);
    gboolean available = FALSE;
    if (answer) g_variant_get(answer, "((b&s))", &available, NULL);
    return available;
}

static DiskResult offer_repair(GDBusConnection *bus, DiskRequest *req, const char *type)
{
    if (g_str_equal(type, "btrfs") || !supports(bus, "CanRepair", type)) return UNSUPPORTED;
    req->repair_type = g_strdup(type);
    return FIXABLE;
}

/* argv fijo, sin shell. Polkit es el único que recibe las credenciales. */
static int run_tool(char **argv, gboolean privileged, char **message, GError **error)
{
    g_auto(GStrv) env = g_get_environ();
    env = g_environ_setenv(env, "LC_ALL", "C", TRUE);
    int status;
    if (!g_spawn_sync(NULL, argv + (privileged ? 0 : 2), env, G_SPAWN_STDOUT_TO_DEV_NULL,
                      NULL, NULL, NULL, message, &status, error))
        return -1;
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

static DiskResult ntfs_check(const DiskRequest *req, const char *stable, GError **error)
{
    if (access("/usr/bin/ntfsinfo", X_OK)) return UNSUPPORTED;
    gboolean elevate = access(stable, R_OK) != 0;
    if (elevate && req->operation == INSPECT) return NEED_AUTH;
    char *args[] = { "/usr/bin/pkexec", "--disable-internal-agent",
                     "/usr/bin/ntfsinfo", "-m", (char *)stable, NULL };
    g_autofree char *message = NULL;
    int code = run_tool(args, elevate, &message, error);
    if (code == 0) return CLEAN;
    if (code == 126 || code == 127) return DENIED;
    /* ntfsfix -n puede devolver éxito con la marca de revisión todavía activa. */
    if (code == 1 && message && strstr(message, "Volume is scheduled for check."))
        return FIXABLE;
    return code == -1 ? DISK_ERROR : UNSAFE;
}

static DiskResult do_mount(GDBusConnection *bus, const char *object, GVariant *config,
                           DiskRequest *req, GError **error)
{
    gboolean ro = req->operation == MOUNT_RO;
    if (ro && config) {
        /* UDisks ignora las opciones si el volumen está en fstab. mount obtiene
           el destino de esa tabla y aplica ro por último, sin editarla. */
        const char *target, *source;
        g_autofree char *uuid = g_strconcat("UUID=", req->uuid, NULL);
        g_autofree char *stable = g_strconcat("/dev/disk/by-uuid/", req->uuid, NULL);
        if (!same_device(req, stable)) return CHANGED;
        if (!g_variant_lookup(config, "dir", "^&ay", &target) || !g_path_is_absolute(target)
            || disk_system_path(target) || !g_variant_lookup(config, "fsname", "^&ay", &source)
            || !(g_str_equal(source, uuid) || same_device(req, source)))
            return UNSUPPORTED;
        char *args[] = { "/usr/bin/pkexec", "--disable-internal-agent", "/usr/bin/mount",
                         "--onlyonce", "-o", "ro,nosuid,nodev,noexec", "--source", uuid, NULL };
        g_autofree char *message = NULL;
        int code = run_tool(args, TRUE, &message, error);
        if (code == 126 || code == 127) return DENIED;
        if (code) {
            if (message && *message)
                g_set_error_literal(error, G_IO_ERROR, G_IO_ERROR_FAILED, g_strstrip(message));
            return DISK_ERROR;
        }
        req->path = g_strdup(target);
    } else {
        GVariantBuilder options;
        g_variant_builder_init(&options, G_VARIANT_TYPE_VARDICT);
        g_variant_builder_add(&options, "{sv}", "options", g_variant_new_string(ro ? "ro" : "rw"));
        g_autoptr(GVariant) reply = call(bus, object, FS, "Mount",
            g_variant_new("(a{sv})", &options), "(s)", error);
        if (!reply) return DISK_ERROR;
        g_variant_get(reply, "(s)", &req->path);
    }
    gboolean actual_ro;
    if (!mounted(req, req->path, &actual_ro)) return CHANGED;
    if (ro != actual_ro) return actual_ro ? READ_ONLY : WRONG_MODE;
    return OPENED;
}

static DiskResult execute(GDBusConnection *bus, DiskRequest *req, GError **error)
{
    if (!req->uuid || !*req->uuid || strspn(req->uuid, "0123456789abcdefABCDEF-") != strlen(req->uuid))
        return UNSUPPORTED;
    g_autofree char *object = resolve(bus, req, error);
    if (!object) return *error ? DISK_ERROR : CHANGED;
    g_autoptr(GVariant) block = properties(bus, object, UDISKS ".Block", error);
    if (!block) return DISK_ERROR;
    if (!matches(req, block)) return CHANGED;
    const char *type;
    gboolean readonly;
    if (!g_variant_lookup(block, "IdType", "&s", &type)
        || !g_variant_lookup(block, "ReadOnly", "b", &readonly)) return UNSUPPORTED;
    req->ntfs = g_str_equal(type, "ntfs");
    g_autoptr(GVariant) fs = properties(bus, object, FS, error);
    if (!fs) return DISK_ERROR;
    g_auto(GStrv) points = NULL;
    if (!g_variant_lookup(fs, "MountPoints", "^aay", &points)) return UNSUPPORTED;
    if (req->operation == UNMOUNT) {
        if (!points[0] || points[1] || disk_system_path(points[0])
            || !mounted(req, points[0], NULL)) return CHANGED;
        g_autoptr(GVariant) reply = call(bus, object, FS, "Unmount",
            g_variant_new("(a{sv})", NULL), "()", error);
        if (!reply) return DISK_ERROR;
        if (mounted(req, NULL, NULL)) return DISK_MOUNTED;
        req->path = g_strdup(points[0]);
        return REMOVED;
    }
    if (points[0] || mounted(req, NULL, NULL)) return DISK_MOUNTED;
    if (req->operation == MOUNT_RO || req->operation == MOUNT_RW) {
        if (req->operation == MOUNT_RW && readonly) return READ_ONLY;
        g_autoptr(GVariant) list = g_variant_lookup_value(block, "Configuration",
                                                         G_VARIANT_TYPE("a(sa{sv})"));
        if (req->operation == MOUNT_RO && !list) return UNSUPPORTED;
        g_autoptr(GVariant) config = req->operation == MOUNT_RO ? fstab_entry(list) : NULL;
        return do_mount(bus, object, config, req, error);
    }
    if (readonly) return READ_ONLY;
    gboolean repairing = req->operation == REPAIR;
    if (repairing && g_strcmp0(req->repair_type, type)) return CHANGED;
    if (repairing && (!supports(bus, "CanRepair", type) || g_str_equal(type, "btrfs")))
        return UNSUPPORTED;
    if (!repairing) g_clear_pointer(&req->repair_type, g_free);
    if (req->ntfs) {
        g_autofree char *stable = g_strconcat("/dev/disk/by-uuid/", req->uuid, NULL);
        if (!same_device(req, stable)) return CHANGED;
        if (!repairing) {
            DiskResult state = ntfs_check(req, stable, error);
            return state == FIXABLE ? offer_repair(bus, req, type) : state;
        }
        /* Una sesión hibernada, una desconexión o un estado ambiguo no se reparan. */
        if (access("/usr/bin/ntfs-3g.probe", X_OK)) return UNSUPPORTED;
        char *probe[] = { "/usr/bin/pkexec", "--disable-internal-agent",
                          "/usr/bin/ntfs-3g.probe", "--readwrite", stable, NULL };
        g_autofree char *message = NULL;
        int code = run_tool(probe, access(stable, R_OK | W_OK) != 0, &message, error);
        if (code == 126 || code == 127) return DENIED;
        /* 15 = desmontaje sin completar. 14 (hibernación) nunca es reparable aquí. */
        if (code != 0 && code != 15) return code < 0 ? DISK_ERROR : UNSAFE;
        if (!same_device(req, stable)) return CHANGED;
    } else if (!repairing && !supports(bus, "CanCheck", type)) {
        return UNSUPPORTED;
    }
    if (repairing) {
        g_autoptr(GVariant) now = properties(bus, object, UDISKS ".Block", error);
        if (!now) return DISK_ERROR;
        const char *current;
        if (!matches(req, now) || !g_variant_lookup(now, "IdType", "&s", &current)
            || !g_str_equal(type, current) || !g_variant_lookup(now, "ReadOnly", "b", &readonly)
            || readonly || mounted(req, NULL, NULL)) return CHANGED;
    }
    GVariantBuilder options;
    g_variant_builder_init(&options, G_VARIANT_TYPE_VARDICT);
    if (req->operation == INSPECT)
        g_variant_builder_add(&options, "{sv}", "auth.no_user_interaction", g_variant_new_boolean(TRUE));
    g_autoptr(GVariant) reply = call(bus, object, FS, repairing ? "Repair" : "Check",
        g_variant_new("(a{sv})", &options), "(b)", error);
    if (!reply) return DISK_ERROR;
    gboolean ok;
    g_variant_get(reply, "(b)", &ok);
    if (repairing) return ok ? REPAIRED : DISK_ERROR;
    return ok ? CLEAN : offer_repair(bus, req, type);
}

DiskResult disk_run(DiskRequest *req, GError **error)
{
    g_autoptr(GDBusConnection) bus = g_bus_get_sync(G_BUS_TYPE_SYSTEM, NULL, error);
    if (!bus) return DISK_ERROR;
    DiskResult result = execute(bus, req, error);
    if (req->operation == REPAIR) g_clear_pointer(&req->repair_type, g_free);
    if (result != DISK_ERROR || !*error) return result;
    g_autofree char *remote = g_dbus_error_get_remote_error(*error);
    g_dbus_error_strip_remote_error(*error);
    if (remote && (strstr(remote, ".NotAuthorized") || strstr(remote, ".Cancelled")
                   || strstr(remote, ".AccessDenied")))
        return req->operation == INSPECT ? NEED_AUTH : DENIED;
    return DISK_ERROR;
}
