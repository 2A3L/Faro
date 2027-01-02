#pragma once

#include <stdbool.h>

/* Los mismos textos y el mismo catálogo que la macro msg de NASM. */
#define DISK_MSG(key, value) \
    static const char key[] __attribute__((section("tr_strings"), aligned(1), used)) = value

typedef struct {
    const char *title, *name, *device;
    const char *heading, *detail, *note;
    const char *primary, *secondary;
    void (*accept)(void), (*alternate)(void);
    enum { DISK_INFO, DISK_ACCESS, DISK_CONSENT } controls;
    bool warning;
} DiskDialog;

extern int disk_active, disk_busy;
extern bool disk_writable;
void disk_show(DiskDialog dialog);
void disk_cancel(void);
void disk_draw(void);
void disk_key(int key, int modifiers);
void disk_click(int x, int y);
void queue_update(void);
