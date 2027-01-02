#include "disk_dialog.h"

#include <SDL3/SDL.h>
#include <cairo/cairo.h>
#include <stdint.h>

extern cairo_t *cr;
extern int win_w, win_h, mouse_x, mouse_y;
extern void rect(int x, int y, int w, int h, uint32_t color, int radius);
extern void text(int x, int y, int w, const char *s, uint32_t color, int style);
extern int text_width(const char *s, int style);
extern void icon(int x, int y, int size, const char *key);

/* Identificadores de light.inc. paint.asm adapta los colores al tema. */
enum { BOLD = 256, CENTER = 512, RIGHT_ALIGN = 1024, TWO_LINES = 2048, START_ELLIPSIS = 8192 };
enum { INK = 0xf1f6fa, MUTED = 0xa4b6c9, LINE = 0x2a3849, PANEL = 0x1c2633, BG = 0x141a22,
       ACCENT = 0x66e2c4, DARKINK = 0x082e29, ALERT = 0xff968e, HOVER = 0x223041 };

DISK_MSG(cancel_label, "Cancelar");
DISK_MSG(close_label, "Cerrar");
DISK_MSG(read_label, "Lectura");
DISK_MSG(read_help, "Abrir y copiar archivos.");
DISK_MSG(write_label, "Escritura");
DISK_MSG(write_help, "Crear, modificar y eliminar archivos.");
DISK_MSG(consent_label, "Entiendo que la reparación puede causar pérdida de datos.");
DISK_MSG(busy_label, "Procesando…");

int disk_active;
bool disk_writable;
static DiskDialog current;
static bool reading, consent;
static int focus;

enum { READ, WRITE, CONSENT, PRIMARY, SECONDARY, CANCEL, COUNT };
typedef struct { int x, y, w, h; } Box;
typedef struct {
    Box panel, controls[COUNT];
    int heading_y, detail_y, note_y;
} Layout;

static const char *cancel_text(void)
{
    return current.primary || current.secondary ? cancel_label : close_label;
}

static bool enabled(void)
{
    return (current.controls != DISK_ACCESS || reading)
        && (current.controls != DISK_CONSENT || consent);
}

static int lines(const char *s, int width, int style)
{
    return s ? (text_width(s, style) > width ? 42 : 24) : 0;
}

/* Las cajas visibles definen también el recorrido de teclado y los clics. */
static Layout layout(void)
{
    Layout l = {0};
    int width = SDL_min(win_w - 24, 552), w = width - 44;
    int x = (win_w - width) / 2 + 22, y = 92;
    l.heading_y = y;
    y += lines(current.heading, w, 15 | BOLD);
    l.detail_y = y;
    y += lines(current.detail, w, 14);
    l.note_y = y;
    y += lines(current.note, w, 14);

    if (!disk_busy && current.controls == DISK_ACCESS) {
        l.controls[READ] = (Box){ x, y + 10, w, 54 };
        l.controls[WRITE] = (Box){ x, y + 72, w, 54 };
        y += 126;
    } else if (!disk_busy && current.controls == DISK_CONSENT) {
        l.controls[CONSENT] = (Box){ x, y + 10, w, 56 };
        y += 66;
    }
    int height = y + 78;
    l.panel = (Box){ x - 22, (win_h - height) / 2, width, height };
    int right = x + w;
    const char *labels[] = { current.primary, current.secondary, cancel_text() };
    for (int i = PRIMARY; !disk_busy && i <= CANCEL; i++) {
        const char *label = labels[i - PRIMARY];
        if (!label) continue;
        int available = right - x - (CANCEL - i) * 116;
        if (i == PRIMARY && !current.secondary) available += 116;
        int bw = SDL_min(available, SDL_max(100, text_width(label, 14 | BOLD) + 30));
        right -= bw;
        l.controls[i] = (Box){ right, height - 58, bw, 38 };
        right -= 10;
    }
    for (int i = 0; i < COUNT; ++i) l.controls[i].y += l.panel.y;
    return l;
}

static int hit(const Layout *l, int x, int y)
{
    for (int i = 0; i < COUNT; i++) {
        Box b = l->controls[i];
        if (x >= b.x && x < b.x + b.w && y >= b.y && y < b.y + b.h) return i;
    }
    return -1;
}

void disk_show(DiskDialog dialog)
{
    current = dialog;
    disk_active = 1;
    reading = current.controls == DISK_ACCESS;
    disk_writable = consent = false;
    focus = reading ? READ : current.controls == DISK_CONSENT ? CONSENT :
            current.primary ? PRIMARY : current.secondary ? SECONDARY : CANCEL;
    queue_update();
}

void disk_draw(void)
{
    if (!disk_active) return;
    Layout l = layout();
    Box p = l.panel;
    int x = p.x + 22, y = p.y, w = p.w - 44;
    cairo_save(cr);
    cairo_set_source_rgba(cr, 0.015, 0.025, 0.04, 0.62);
    cairo_paint(cr);
    cairo_restore(cr);
    rect(p.x - 1, y - 1, p.w + 2, p.h + 2, 0x354760, 17);
    rect(p.x, y, p.w, p.h, PANEL, 16);
    rect(x, y + 17, 44, 44, BG, 12);
    icon(x + 8, y + 25, 28, "ui-drive");
    text(x + 58, y + 15, w - 58, current.title, INK, 19 | BOLD);
    int path_width = SDL_min(w / 2, text_width(current.device, 13) + 2);
    text(x + 58, y + 43, w - 70 - path_width, current.name, MUTED, 14);
    text(x + w - path_width, y + 44, path_width, current.device, MUTED, 13 | RIGHT_ALIGN | START_ELLIPSIS);
    rect(x, y + 76, w, 1, LINE, 0);
    text(x, y + l.heading_y, w, current.heading, current.warning ? ALERT : INK, 15 | BOLD | TWO_LINES);
    text(x, y + l.detail_y, w, current.detail, MUTED, 14 | TWO_LINES);
    text(x, y + l.note_y, w, current.note, INK, 14 | TWO_LINES);
    if (disk_busy) {
        text(x, y + p.h - 47, w, busy_label, ACCENT, 14 | BOLD);
        return;
    }
    int hover = hit(&l, mouse_x, mouse_y);
    const char *labels[] = { read_label, write_label, consent_label, current.primary,
                             current.secondary, cancel_text() };
    for (int i = 0; i < COUNT; i++) {
        Box b = l.controls[i];
        if (!b.w) continue;
        bool primary = i == PRIMARY && enabled(), hot = hover == i;
        uint32_t edge = i == focus ? (primary ? INK : ACCENT) : LINE;
        uint32_t fill = primary ? ACCENT : hot ? HOVER : BG;
        int border = i == focus ? 2 : 1;
        rect(b.x - border, b.y - border, b.w + border*2, b.h + border*2, edge, 10 + border);
        rect(b.x, b.y, b.w, b.h, fill, 10);
        if (i >= PRIMARY) {
            uint32_t color = primary ? DARKINK : i == PRIMARY ? MUTED : INK;
            text(b.x + 6, b.y + 10, b.w - 12, labels[i], color, 14 | BOLD | CENTER);
            continue;
        }
        bool checked = i == READ ? reading : i == WRITE ? disk_writable : consent;
        int cy = b.y + b.h / 2 - 10;
        rect(x + 14, cy, 20, 20, checked ? ACCENT : MUTED, 5);
        if (checked) text(x + 14, cy, 20, "✓", DARKINK, 16 | BOLD | CENTER);
        else rect(x + 16, cy + 2, 16, 16, fill, 3);
        if (i == CONSENT) {
            int ty = text_width(consent_label, 14) > w - 60 ? 10 : 18;
            text(x + 46, b.y + ty, w - 60, consent_label, INK, 14 | TWO_LINES);
        } else {
            text(x + 46, b.y + 6, w - 60, labels[i], INK, 15 | BOLD);
            text(x + 46, b.y + 28, w - 60, i == READ ? read_help : write_help, MUTED, 13);
        }
    }
}

static void activate(void)
{
    switch (focus) {
    case READ:
        reading = !reading;
        if (!reading) disk_writable = false;
        break;
    case WRITE:
        disk_writable = !disk_writable;
        if (disk_writable) reading = true;
        break;
    case CONSENT: consent = !consent; break;
    case PRIMARY: if (enabled()) current.accept(); break;
    case SECONDARY: current.alternate(); break;
    case CANCEL: disk_cancel(); break;
    }
    queue_update();
}

void disk_key(int key, int modifiers)
{
    if (disk_busy) return;
    if (key == SDLK_ESCAPE) { disk_cancel(); return; }
    if (key == SDLK_SPACE || key == SDLK_RETURN || key == SDLK_KP_ENTER) { activate(); return; }
    if (key != SDLK_TAB && key != SDLK_UP && key != SDLK_DOWN && key != SDLK_LEFT && key != SDLK_RIGHT)
        return;
    int step = key == SDLK_UP || key == SDLK_LEFT ||
               (key == SDLK_TAB && (modifiers & SDL_KMOD_SHIFT)) ? -1 : 1;
    Layout l = layout();
    do focus = (focus + step + COUNT) % COUNT; while (!l.controls[focus].w);
    queue_update();
}

void disk_click(int x, int y)
{
    if (disk_busy) return;
    Layout l = layout();
    int control = hit(&l, x, y);
    if (control < 0) return;
    focus = control;
    activate();
}
