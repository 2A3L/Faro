#pragma once

#include <gio/gio.h>
#include <sys/types.h>

typedef enum {
    MOUNT_RO, MOUNT_RW, UNMOUNT, INSPECT, CHECK, REPAIR
} DiskOperation;

typedef enum {
    DISK_ERROR, OPENED, REMOVED, NEED_AUTH, CLEAN, FIXABLE, UNSUPPORTED,
    DISK_MOUNTED, READ_ONLY, REPAIRED, UNSAFE, CHANGED, DENIED, WRONG_MODE
} DiskResult;

typedef struct {
    char *device, *uuid;
    dev_t number;
    DiskOperation operation;
    char *path, *repair_type;
    gboolean ntfs;
} DiskRequest;

DiskResult disk_run(DiskRequest *request, GError **error);
gboolean disk_system_path(const char *path);
gboolean disk_mounted_readonly(const DiskRequest *request);
