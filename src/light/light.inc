; Faro · ABI común del cliente nativo, NASM ELF64, System V.
; Duración de las cadenas prestadas hasta el retorno salvo mención explícita.
%ifndef FARO_LIGHT
%define FARO_LIGHT 1
bits 64
default rel
%include "abi.inc"
struc Item
    .name:     resq 1    ; basename en bytes
    .label:    resq 1    ; UTF-8 visible
    .size:     resq 1
    .time:     resq 1    ; mtime, segundos Unix
    .mode:     resd 1    ; st_mode sin resolver enlaces
    .selected: resd 1
    .dir:      resd 1    ; admite navegar a través de un enlace
    .padding:  resd 1
endstruc
; Paleta sRGB. text(x, y superior, ancho, texto, color, px|flags).
%define BOLD        256
%define CENTER      512
%define RIGHT_ALIGN 1024
%define TWO_LINES   2048
%define START_ELLIPSIS 8192       ; recortar el principio y conservar el final
%define BG          0x141a22
%define SIDE        0x10161e
%define BAR         0x171f2a
%define PANEL       0x1c2633
%define LINE        0x2a3849
%define INK         0xf1f6fa
%define MUTED       0xa4b6c9
%define ACCENT      0x66e2c4
%define DARKINK     0x082e29
%define HOVER       0x223041
%define SELECTED    0x164338
%define ALERT       0xff968e
; Códigos específicos de la vista ligera
%define MENU_NEW    40
%define MENU_SORT   41
%define MENU_MORE   42
%define MENU_ITEM   43
%define SELECT_ALL  44
%define CRUMB_A     45
%define CRUMB_B     46
%define CRUMB_C     47
%define CLEAR_INPUT 48
%define MINIMIZE    49
%define MAXIMIZE    50
%define NEW_TAB     51
%define CLOSE_TAB   52
%define NEXT_TAB    53
%define PREV_TAB    54
%define SPLIT       55
%define OTHER_PANE  56
%define RECURSIVE   57
%define APPEARANCE  58
%define UNDO        59
%define TAB_ITEM    60
%define TAB_BASE    61
%define CLOSE_BASE  69
%define PANE_LEFT   77
%define PANE_RIGHT  78
%define ADD_SHORTCUT 79
%define ACTIVITY 80
%define CODE_ITEM 81
%define TERM_ITEM 82
%define CODE_HERE 83
%define TERM_HERE 84
%define RECENT_FOLDERS 85
; Visor de imágenes (viewer.inc). Los identificadores no superan SIDE_BASE.
%define VIEW_CLOSE  86
%define VIEW_PREV   87
%define VIEW_NEXT   88
%define VIEW_FIT    89
%define VIEW_IN     90
%define VIEW_OUT    91
%define VIEW_ROTATE 92
%define VIEW_FULL   93
%define VIEW_EXPAND 94
%define OPEN_EXTERNAL 95
; Galería de imágenes con subcarpetas (gallery.inc).
%define GALLERY_ITEM 96
%define GALLERY_HERE 97
%define GALLERY_LESS 98
%define GALLERY_MORE 99
%define GALLERY_ALL  32          ; «Todas»: MAX_TREE_DEPTH de search.inc
%define GALLERY_VIEW 39          ; botón de vista Imágenes (38 es FAVORITE en abi.inc)
%define VIEW_PREVIEW 1
%define VIEW_WINDOW  2
%define VISIT_RECENT 3
%define SIDE_BASE   100
%define FAV_REMOVE  300
%define FAVORITES_START 12
%define VOLUMES_START   (FAVORITES_START + 64)
%define ROW_LIMIT       (FAV_REMOVE - SIDE_BASE)
; «Abrir ubicación» del menú de un elemento. Queda por encima de los
; identificadores de la barra lateral (SIDE_BASE .. FAV_REMOVE + 63).
%define REVEAL_ITEM 400
; Idiomas (i18n.asm). Los índices siguen el orden del menú Idioma.
%define LANG_MENU   401
%define MENU_LANG   402
%define MENU_DISK_MOUNT   403
%define MENU_DISK_MOUNTED 404
%define DISK_MOUNT   405
%define DISK_UNMOUNT 406
%define DISK_REPAIR  407
%define LANG_BASE   410          ; LANG_BASE + índice, hasta LANG_BASE + 9
%define LANGUAGES   10
%define ENGLISH     0
%define SPANISH     3
%ifndef I18N_MODULE
extern tr, i18n_index
%endif
; ltr registro, etiqueta: registro = traducción del texto. Cambia rax.
%macro ltr 2
%ifidni %1,rdi
    lea rdi, [%2]
    call tr
    mov rdi, rax
%else
    push rdi
    lea rdi, [%2]
    call tr
    pop rdi
    mov %1, rax
%endif
%endmacro
%define TABS_H      42          ; tira de pestañas sobre la barra de ruta
%define TAB_Y       4
%define MOD_SHIFT   0x0003
%define MOD_CTRL    0x00c0
%define MOD_ALT     0x0300
; Globals qword fm_path, fm_window (SDL_Window*), cr, items (Item**).
; Globals dword win_w, win_h, mouse_x, mouse_y, view_x, view_y, view_w, view_h,
; list_mode, inspecting, hidden, sort_kind, descending, item_count, loading,
; cursor_index (-1 si no hay foco), selection_count, menu_kind, edit_mode (0,
; ADDRESS=14, FILTER=15, 1/2/3/6 diálogo), side_w, inspector_w, action_busy.
; draw helpers rect(x,y,w,h,rgb,radius), icon(x,y,size,key sin .svg)
; push_clip(x,y,w,h), pop_clip(), text_width(s,style), text(x,y,w,s,rgb,style)
; bind_hit(id,x,y,w,h) durante dibujo; hit_test(x,y) -> id o 0.
; tr(s) -> traducción si s se declaró con msg; conserva todo salvo rax.
; queue_update(), notify_user(utf8,error), dispatch(int), navigate(raw),
; open_index(int), popup_menu(kind,x,y), refresh_view(), model_changed().
%endif
