; Faro · cuadrícula y lista nativas, Linux x86-64 / System V.
; Tanto el pintado como el ratón trabajan con la misma geometría. No hay
; widgets por elemento. El lienzo recorre solo las filas visibles.
%include "light.inc"

global cursor_index, selection_count, item_icon
global views_draw, views_reset, views_click, views_select
global views_key, views_scroll, views_drag, views_release, views_target
extern items, item_count, loading, list_mode, view_x, view_y, view_w, view_h
extern mouse_x, mouse_y, menu_kind, sort_kind, descending, edit_mode, edit_text

%define STEP_GRID   141
%define STEP_LIST   48
%define COL_MIN     134
%define HEADER      36
%define PADDING     12
%define THUMB       76
%define KEY_HOME    0x4000004a
%define KEY_PGUP    0x4000004b
%define KEY_END     0x4000004d
%define KEY_PGDN    0x4000004e
%define KEY_RIGHT   0x4000004f
%define KEY_LEFT    0x40000050
%define KEY_DOWN    0x40000051
%define KEY_UP      0x40000052
%define KEY_SPACE   32
%ifndef MIDDLE_ELLIPSIS
%define MIDDLE_ELLIPSIS 4096
%endif

section .data
cursor_index:   dd -1
anchor:         dd -1
section .bss
selection_count: resd 1
scroll_y:       resd 1
scroll_max:     resd 1
body_x:         resd 1
body_y:         resd 1
body_w:         resd 1
body_h:         resd 1
step_y:         resd 1
ncols:          resd 1
thumb_y:        resd 1
thumb_h:        resd 1
dragging:       resd 1
grab_y:         resd 1
size_x:         resd 1
size_w:         resd 1
date_x:         resd 1
date_w:         resd 1
name_w:         resd 1
hover_index:    resd 1
alignb 8
; Copia de los ocho enteros contiguos desde body_x hasta thumb_h.
; El puntero consulta el último cuadro pintado, sin forzar otra maquetación.
last_rect:      resd 8
last_scroll:    resd 1
last_count:     resd 1
focus_mark:     resq 1
anchor_mark:    resq 1
tm_local:       resb 64
date_buf:       resb 64

section .rodata
header_name:    db "Nombre",0
header_size:    db "Tamaño",0
header_date:    db "Modificación",0
arr_up:         db "↑",0
arr_down:       db "↓",0
size_dir:       db "—",0
date_fmt:       db "%d %b %Y, %H:%M",0
word_break:     db " -",0
empty_title:    db "La carpeta está vacía",0
empty_hint:     db "Pulsa Ctrl+Mayús+N para crear una carpeta",0
empty_search:   db "Sin coincidencias",0
search_hint:    db "Prueba con otro nombre o pulsa Esc para salir del filtro",0
loading_title:  db "Leyendo la carpeta…",0

%macro icon 2
ic_%1: db %2,0
%endmacro
icon folder,    "folder"
icon home,      "folder-home"
icon desktop,   "folder-desktop"
icon documents, "folder-documents"
icon download,  "folder-download"
icon pictures,  "folder-pictures"
icon music,     "folder-music"
icon videos,    "folder-videos"
icon projects,  "folder-code"
icon file,      "file"
icon text,      "text"
icon code,      "code"
icon pdf,       "pdf"
icon image,     "image"
icon video,     "video"
icon audio,     "audio"
icon archive,   "archive"
icon sheet,     "sheet"
icon binary,    "binary"
icon link,      "link"
%unmacro icon 2

; Grupos compactos de cadenas terminadas en NUL. El desplazamiento es
; relativo a su propio campo para que .rodata no necesite relocaciones.
%macro group 2-*
    dd ic_%1 - $
    %rep %0-1
        %rotate 1
        db %1,0
    %endrep
    db 0
%endmacro

folders:
    group home, "home","inicio","personal"
    group desktop, "desktop","escritorio"
    group documents, "documents","documentos","docs"
    group download, "downloads","download","descargas"
    group pictures, "pictures","images","photos","imágenes","imagenes","fotos"
    group music, "music","música","musica","audio"
    group videos, "videos","vídeos","películas","peliculas","movies"
    group projects, "proyectos","projects","código","codigo","code","src","dev","repos","git"
    dd 0
extensions:
    group image, "png","jpg","jpeg","webp","gif","svg","avif","bmp","tiff","tif","heic","heif","jxl","ico","psd","dng","raw"
    group pdf, "pdf"
    group text, "txt","md","rst","rtf","log","doc","docx","odt","epub","tex","pages"
    group audio, "mp3","ogg","opus","flac","wav","m4a","aac","wma","mid","aiff"
    group video, "mp4","webm","mkv","mov","avi","m4v","mpg","mpeg","3gp","wmv"
    group archive, "zip","7z","gz","tar","xz","zst","rar","bz2","tgz","lz","lz4","cab","jar"
    group sheet, "csv","tsv","ods","xls","xlsx","numbers","parquet"
    group code, "asm","s","inc","nasm","rs","c","h","cpp","hpp","cc","cs","go","py","js","ts","jsx","tsx","json","html","css","java","kt","swift","sh","bash","fish","zsh","lua","php","rb","sql","toml","xml","yaml","yml","ini","conf","cfg","ui","vue","dart","zig","scala","pl"
    group binary, "so","exe","dll","bin","o","a","elf","appimage","deb","rpm","msi","iso","img","apk","wasm","class"
    dd 0
section .text
; const char *item_icon(Item *). La extensión usa el nombre en bytes sin
; transformación. Una carpeta especial se reconoce por su nombre visible.
func item_icon
    mov rbx, rdi
    mov eax, [rbx + Item.mode]
    and eax, 0xf000
    cmp eax, 0xa000
    je .link
    cmp dword [rbx + Item.dir], 0
    je .file
    mov rdi, [rbx + Item.label]
    mov rsi, -1
    ccall g_utf8_casefold
    mov r13, rax
    mov rdi, rax
    lea rsi, [folders]
    lea rdx, [ic_folder]
    call lookup
    mov r12, rax
    mov rdi, r13
    ccall g_free
    mov rax, r12
    jmp .end
.file:
    lea r13, [ic_file]
    test dword [rbx + Item.mode], 0o111
    jz .ext
    lea r13, [ic_binary]
.ext:
    mov rdi, [rbx + Item.name]
    mov esi, '.'
    ccall strrchr
    test rax, rax
    jnz .find
    mov rax, r13
    jmp .end
.find:
    lea rdi, [rax + 1]
    lea rsi, [extensions]
    mov rdx, r13
    call lookup
    jmp .end
.link:
    lea rax, [ic_link]
.end:
    finish

func lookup
    mov r12, rdi
    mov rbx, rsi
    mov r14, rdx
.group:
    movsxd r13, dword [rbx]
    test r13, r13
    jz .default
    add r13, rbx
    add rbx, 4
.word:
    mov rdi, r12
    mov rsi, rbx
    ccall g_ascii_strcasecmp
    test eax, eax
    jz .found
    mov rdi, rbx
    ccall strlen
    lea rbx, [rbx + rax + 1]
    cmp byte [rbx], 0
    jne .word
    inc rbx
    jmp .group
.found:
    mov rax, r13
    jmp .end
.default:
    mov rax, r14
.end:
    finish

; Geometría. Las divisiones tienen divisor >= 1 incluso con la ventana
; minimizada. Se ocultan columnas antes de sacrificar el nombre.
func layout
    mov eax, [view_x]
    add eax, PADDING
    mov [body_x], eax
    mov eax, [view_w]
    sub eax, PADDING * 2
    mov ecx, 1
    cmp eax, ecx
    cmovl eax, ecx
    mov [body_w], eax
    mov dword [ncols], 1
    mov dword [date_w], 0
    mov dword [size_w], 0
    cmp dword [list_mode], 0
    jne .list
    mov dword [step_y], STEP_GRID
    xor edx, edx
    mov ecx, COL_MIN
    div ecx
    test eax, eax
    jz .grid
    mov [ncols], eax
.grid:
    mov ecx, 4
    jmp .vertical
.list:
    mov dword [step_y], STEP_LIST
    mov edx, [body_x]
    add edx, eax
    sub edx, 16
    cmp eax, 510
    jl .size
    sub edx, 160
    mov [date_x], edx
    mov dword [date_w], 160
    sub edx, 14
.size:
    cmp eax, 320
    jl .name
    sub edx, 95
    mov [size_x], edx
    mov dword [size_w], 95
    sub edx, 14
.name:
    sub edx, [body_x]
    sub edx, 56
    mov [name_w], edx
    mov ecx, HEADER
.vertical:
    mov eax, [view_y]
    add eax, ecx
    mov [body_y], eax
    mov eax, [view_h]
    sub eax, ecx
    mov ecx, 1
    cmp eax, ecx
    cmovl eax, ecx
    mov [body_h], eax
    mov eax, [item_count]
    add eax, [ncols]
    dec eax
    xor edx, edx
    div dword [ncols]
    imul eax, [step_y]
    mov ecx, eax
    sub eax, [body_h]
    xor edx, edx
    test eax, eax
    cmovs eax, edx
    mov [scroll_max], eax
    cmp eax, [scroll_y]
    jge .clamped
    mov [scroll_y], eax
.clamped:
    mov dword [thumb_h], 0
    test eax, eax
    jz .end
    mov eax, [body_h]
    mul eax
    div ecx
    mov ecx, 30
    cmp eax, ecx
    cmovb eax, ecx
    cmp eax, [body_h]
    cmova eax, [body_h]
    mov [thumb_h], eax
    mov ecx, [body_h]
    sub ecx, eax
    mov eax, [scroll_y]
    mul ecx
    div dword [scroll_max]
    add eax, [body_y]
    mov [thumb_y], eax
.end:
    finish

; Referencias opacas: solo se comparan, nunca se leen tras una recarga.
; Si la lista se ordena o cambia de vista, cada marca sigue al mismo Item.
remember:
    mov r8, [items]
    xor eax, eax
    mov ecx, [cursor_index]
    cmp ecx, [item_count]
    jae .focus
    mov rax, [r8 + rcx*8]
.focus:
    mov [focus_mark], rax
    xor eax, eax
    mov ecx, [anchor]
    cmp ecx, [item_count]
    jae .anchor
    mov rax, [r8 + rcx*8]
.anchor:
    mov [anchor_mark], rax
    ret

; Desplazamiento mínimo para mostrar completamente la fila con foco.
; No se ejecuta al desplazar la rueda ni al arrastrar la barra.
func follow_cursor
    mov eax, [cursor_index]
    cmp eax, [item_count]
    jae .done
    cmp dword [ncols], 0
    je .done
    xor edx, edx
    div dword [ncols]
    imul eax, [step_y]
    cmp eax, [scroll_y]
    jl .store
    mov ecx, [step_y]
    sub ecx, [body_h]
    jge .store
    add eax, ecx
    cmp eax, [scroll_y]
    jle .done
.store:
    mov [scroll_y], eax
    call layout
.done:
    finish

; views_target(x,y) para eventos de movimiento. El marco se copia al
; dibujar y no depende del modelo vivo para consultar píxeles anteriores.
%define GEOM(field) [r11 + field - body_x]
views_target:
    lea r11, [last_rect]
    mov r9d, [last_scroll]
    mov r10d, [last_count]
    test r10d, r10d
    jle outside
    mov eax, edi
    sub eax, GEOM(body_x)
    sub eax, GEOM(body_w)
    cmp eax, PADDING
    jae hit_rect
    mov eax, esi
    sub eax, GEOM(thumb_y)
    cmp eax, GEOM(thumb_h)
    jae outside
    mov eax, -2
    ret

; hit(x,y) -> índice visible o -1. Inversa exacta de floor(col*w/n).
hit:
    lea r11, [body_x]
    mov r9d, [scroll_y]
    mov r10d, [item_count]
hit_rect:
    sub edi, GEOM(body_x)
    sub esi, GEOM(body_y)
    cmp edi, GEOM(body_w)
    jae outside
    cmp esi, GEOM(body_h)
    jae outside
    cmp dword GEOM(step_y), 0
    jle outside
    cmp dword GEOM(ncols), 0
    jle outside
    lea eax, [rdi + 1]
    imul eax, GEOM(ncols)
    dec eax
    xor edx, edx
    div dword GEOM(body_w)
    mov ecx, eax
    mov eax, esi
    add eax, r9d
    xor edx, edx
    div dword GEOM(step_y)
    imul eax, GEOM(ncols)
    add eax, ecx
    cmp eax, r10d
    jae outside
    ret
outside:
    mov eax, -1
    ret
%undef GEOM

; Las marcas de selección viven en Item, nunca en una tabla de índices.
; Tras filtrar o refrescar se descartan índices antiguos y se vuelven a
; calcular el foco y la cantidad a partir del modelo que está en pantalla.
func views_reset
    test edi, edi
    jz .preserve
    mov dword [scroll_y], 0
.preserve:
    mov dword [dragging], 0
    mov dword [cursor_index], -1
    mov dword [anchor], -1
    xor eax, eax
    xor ecx, ecx
    mov rdx, [items]
.scan:
    cmp ecx, [item_count]
    jae .done
    mov r8, [rdx + rcx * 8]
    cmp dword [r8 + Item.selected], 0
    je .next
    cmp r8, [anchor_mark]
    jne .focus
    mov [anchor], ecx
.focus:
    test eax, eax
    jz .adopt
    cmp r8, [focus_mark]
    jne .count
.adopt:
    mov [cursor_index], ecx
.count:
    inc eax
.next:
    inc ecx
    jmp .scan
.done:
    mov [selection_count], eax
    cmp dword [anchor], -1
    jne .remember
    mov eax, [cursor_index]
    mov [anchor], eax
.remember:
    call remember
    call layout
    call follow_cursor
    ccall queue_update
    finish

; fill_selection(0|1). Se omiten barridos si ya está en el estado buscado.
fill_selection:
    xor eax, eax
    test edi, edi
    cmovnz eax, [item_count]
    cmp eax, [selection_count]
    je .end
    test eax, eax
    jnz .all
    ; Recorrer una carpeta larga con las flechas solo debe tocar dos Item.
    ; Si Ctrl ha movido el foco sin selección, sí hace falta el barrido.
    cmp dword [selection_count], 1
    jne .all
    mov ecx, [cursor_index]
    cmp ecx, [item_count]
    jae .all
    mov r8, [items]
    mov r8, [r8 + rcx * 8]
    cmp dword [r8 + Item.selected], 0
    je .all
    mov dword [r8 + Item.selected], 0
    mov dword [selection_count], 0
    ret
.all:
    mov [selection_count], eax
    mov r8, [items]
    mov ecx, [item_count]
.loop:
    test ecx, ecx
    jz .end
    dec ecx
    mov rax, [r8 + rcx * 8]
    mov [rax + Item.selected], edi
    jmp .loop
.end:
    ret

func views_select
    call fill_selection
    mov eax, -1
    cmp dword [selection_count], 0
    je .done
    mov eax, [cursor_index]
    xor ecx, ecx
    test eax, eax
    cmovs eax, ecx
.done:
    mov [cursor_index], eax
    mov [anchor], eax
    call remember
    ccall queue_update
    finish

; apply_selection(index, SDL_Keymod). Mayús extiende desde el ancla,
; Ctrl conmuta un elemento y Ctrl+Mayús acumula el intervalo.
func apply_selection
    mov ebx, edi
    mov r12d, esi
    mov r13, [items]
    test r12d, MOD_SHIFT
    jz .single
    mov r14d, [anchor]
    cmp r14d, [item_count]
    jb .range
    mov r14d, [cursor_index]
    cmp r14d, [item_count]
    jb .start
    xor r14d, r14d
.start:
    mov [anchor], r14d
.range:
    test r12d, MOD_CTRL
    jnz .limits
    xor edi, edi
    call fill_selection
.limits:
    mov r15d, ebx
    cmp r14d, r15d
    jbe .mark
    xchg r14d, r15d
.mark:
    mov rax, [r13 + r14 * 8]
    cmp dword [rax + Item.selected], 0
    jne .next
    mov dword [rax + Item.selected], 1
    inc dword [selection_count]
.next:
    inc r14d
    cmp r14d, r15d
    jbe .mark
    jmp .focus
.single:
    mov [anchor], ebx
    test r12d, MOD_CTRL
    jnz .toggle
    xor edi, edi
    call fill_selection
.toggle:
    mov rax, [r13 + rbx * 8]
    cmp dword [rax + Item.selected], 0
    je .set
    mov dword [rax + Item.selected], 0
    dec dword [selection_count]
    jmp .focus
.set:
    mov dword [rax + Item.selected], 1
    inc dword [selection_count]
.focus:
    mov [cursor_index], ebx
    call remember
    finish

func views_scroll
    movsxd rbx, edi
    call layout
    mov eax, [scroll_y]
    add rax, rbx
    xor ecx, ecx
    test rax, rax
    cmovs rax, rcx
    mov ecx, [scroll_max]
    cmp rax, rcx
    cmova rax, rcx
    mov [scroll_y], eax
    ccall queue_update
    finish

views_release:
    xor eax, eax
    xchg [dragging], eax
    test eax, eax
    extern queue_update
    jnz queue_update wrt ..plt
    ret

func views_drag
    cmp dword [dragging], 0
    je .end
    mov ebx, esi
    call layout
    sub ebx, [body_y]
    sub ebx, [grab_y]
    mov ecx, [body_h]
    sub ecx, [thumb_h]
    jle .end
    xor eax, eax
    test ebx, ebx
    cmovs ebx, eax
    cmp ebx, ecx
    cmovg ebx, ecx
    mov eax, [scroll_max]
    mul ebx
    div ecx
    mov [scroll_y], eax
    ccall queue_update
.end:
    finish

; views_click(x, y, button, clicks, mod). Nunca se conserva un Item al
; volver de open_index/dispatch: en ambos casos podría cambiar el modelo.
func views_click
    mov ebx, edi
    mov r12d, esi
    mov r13d, edx
    mov r14d, ecx
    mov r15d, r8d
    mov dword [dragging], 0
    call layout
    mov eax, ebx
    sub eax, [view_x]
    cmp eax, [view_w]
    jae .end
    mov eax, r12d
    sub eax, [view_y]
    cmp eax, [view_h]
    jae .end
    cmp r12d, [body_y]
    jge .scrollbar
    cmp dword [list_mode], 0
    je .blank
    cmp r13d, 1
    jne .end
    mov edi, SORT_NAME
    cmp dword [date_w], 0
    je .size
    cmp ebx, [date_x]
    jl .size
    mov edi, SORT_DATE
    jmp .sort
.size:
    cmp dword [size_w], 0
    je .sort
    cmp ebx, [size_x]
    jl .sort
    mov edi, SORT_SIZE
.sort:
    ccall dispatch
    jmp .end
.scrollbar:
    cmp dword [thumb_h], 0
    je .find
    mov eax, [body_x]
    add eax, [body_w]
    cmp ebx, eax
    jl .find
    cmp r13d, 1
    jne .end
    mov dword [dragging], 1
    mov eax, r12d
    sub eax, [thumb_y]
    cmp eax, [thumb_h]
    jae .jump
    mov [grab_y], eax
    ccall queue_update
    jmp .end
.jump:
    mov eax, [thumb_h]
    shr eax, 1
    mov [grab_y], eax
    mov esi, r12d
    call views_drag
    jmp .end
.find:
    mov edi, ebx
    mov esi, r12d
    call hit
    cmp eax, -1
    je .blank
    mov [rsp], eax
    cmp r13d, 3
    je .context
    cmp r13d, 1
    jne .end
    mov edi, eax
    mov esi, r15d
    call apply_selection
    ccall queue_update
    cmp r14d, 2
    jne .end
    test r15d, MOD_CTRL | MOD_SHIFT
    jnz .end
    mov edi, [rsp]
    ccall open_index
    jmp .end
.context:
    mov rdx, [items]
    mov rdx, [rdx + rax * 8]
    mov [cursor_index], eax
    cmp dword [rdx + Item.selected], 0
    jne .popup
    mov edi, eax
    xor esi, esi
    call apply_selection
.popup:
    call remember
    ccall queue_update
    mov edi, MENU_ITEM
    jmp .menu
.blank:
    test r15d, MOD_SHIFT | MOD_CTRL
    jnz .new
    xor edi, edi
    call views_select
.new:
    cmp r13d, 3
    jne .end
    mov edi, MENU_NEW
.menu:
    mov esi, ebx
    mov edx, r12d
    ccall popup_menu
.end:
    finish

; views_key(key,mod) -> 1 si se consumió la tecla. Ctrl+flechas mueve
; el foco sin modificar la selección y Espacio conmuta la marca actual.
func views_key
    mov ebx, edi
    mov r12d, esi
    cmp ebx, KEY_SPACE
    je .known
    cmp ebx, KEY_HOME
    jb .ignored
    cmp ebx, KEY_UP
    ja .ignored
    cmp ebx, 0x4000004c             ; Supr lo gestiona el controlador
    je .ignored
.known:
    cmp dword [item_count], 0
    je .handled
    call layout
    mov r13d, [cursor_index]
    cmp ebx, KEY_HOME
    je .first
    cmp ebx, KEY_END
    je .last
    cmp r13d, [item_count]
    jae .first
    cmp ebx, KEY_SPACE
    je .space
    cmp ebx, KEY_DOWN
    je .down
    cmp ebx, KEY_UP
    je .up
    cmp ebx, KEY_LEFT
    je .left
    cmp ebx, KEY_RIGHT
    je .right
    mov eax, [body_h]
    xor edx, edx
    div dword [step_y]
    test eax, eax
    jnz .page
    inc eax
.page:
    imul eax, [ncols]
    cmp ebx, KEY_PGDN
    je .forward
    neg eax
.forward:
    add r13d, eax
    jmp .clamp
.left:
    dec r13d
    jmp .clamp
.right:
    inc r13d
    jmp .clamp
.down:
    add r13d, [ncols]
    jmp .clamp
.up:
    sub r13d, [ncols]
.clamp:
    test r13d, r13d
    js .first
    cmp r13d, [item_count]
    jb .move
.last:
    mov r13d, [item_count]
    dec r13d
    jmp .move
.first:
    xor r13d, r13d
    cmp ebx, KEY_SPACE
    jne .move
.space:
    or r12d, MOD_CTRL
    jmp .select
.move:
    test r12d, MOD_SHIFT
    jnz .select
    test r12d, MOD_CTRL
    jz .select
    mov [cursor_index], r13d
    jmp .reveal
.select:
    mov edi, r13d
    mov esi, r12d
    call apply_selection
.reveal:
    call remember
    call follow_cursor
    ccall queue_update
.handled:
    mov eax, 1
    jmp .end
.ignored:
    xor eax, eax
.end:
    finish

; Encabezado interactivo. Las columnas comparten los límites de las celdas.
; heading(x, ancho, título, clave de orden). La clave 0 va a la izquierda.
func heading
    mov ebx, edi
    mov r12d, esi
    mov r13, rdx
    mov r14d, ecx
    mov r15d, MUTED
    test r12d, r12d
    jle .end
    ; Compartir la región de cada columna con Tab, Enter y el cursor.
    lea edi, [r14 + SORT_NAME]
    mov esi, ebx
    mov edx, [view_y]
    add edx, 2
    mov ecx, r12d
    mov r8d, HEADER - 5
    ccall bind_hit
    cmp dword [menu_kind], 0
    jne .order
    mov eax, [edit_mode]
    test eax, eax
    jz .hover
    cmp eax, ADDRESS
    jb .order
.hover:
    mov eax, [mouse_x]
    sub eax, ebx
    cmp eax, r12d
    jae .order
    mov eax, [mouse_y]
    sub eax, [view_y]
    sub eax, 2
    cmp eax, HEADER - 5
    jae .order
    lea edi, [rbx - 5]
    mov esi, [view_y]
    add esi, 2
    lea edx, [r12 + 10]
    mov ecx, HEADER - 5
    mov r8d, HOVER
    mov r9d, 6
    ccall rect
    mov r15d, INK
.order:
    cmp r14d, [sort_kind]
    jne .label
    mov r15d, ACCENT
    mov edi, ebx
    test r14d, r14d
    jnz .right
    add edi, 58
    jmp .arrow
.right:
    add edi, r12d
    sub edi, 80
    cmp r14d, 2
    je .arrow
    sub edi, 39
.arrow:
    mov esi, [view_y]
    add esi, 8
    mov edx, 18
    lea rcx, [arr_up]
    lea rax, [arr_down]
    cmp dword [descending], 0
    cmovne rcx, rax
    mov r8d, ACCENT
    mov r9d, 14 | BOLD | CENTER
    ccall text
.label:
    mov edi, ebx
    mov esi, [view_y]
    add esi, 9
    mov edx, r12d
    mov rcx, r13
    mov r8d, r15d
    mov r9d, 13 | BOLD
    test r14d, r14d
    jz .paint
    or r9d, RIGHT_ALIGN
.paint:
    ccall text
.end:
    finish

func draw_header
    mov edi, [view_x]
    mov esi, [body_y]
    dec esi
    mov edx, [view_w]
    mov ecx, 1
    mov r8d, LINE
    xor r9d, r9d
    ccall rect
    mov edi, [body_x]
    add edi, 14
    mov esi, [name_w]
    add esi, 42
    lea rdx, [header_name]
    xor ecx, ecx
    call heading
    mov edi, [size_x]
    mov esi, [size_w]
    lea rdx, [header_size]
    mov ecx, 2
    call heading
    mov edi, [date_x]
    mov esi, [date_w]
    lea rdx, [header_date]
    mov ecx, 1
    call heading
    finish

func draw_empty
    lea rbx, [ic_folder]
    lea r12, [empty_title]
    lea r13, [empty_hint]
    cmp dword [loading], 0
    je .filter
    lea r12, [loading_title]
    xor r13d, r13d
    jmp .position
.filter:
    cmp dword [edit_mode], FILTER
    jne .position
    mov rax, [edit_text]
    test rax, rax
    jz .position
    cmp byte [rax], 0
    je .position
    lea r12, [empty_search]
    lea r13, [search_hint]
.position:
    mov r14d, [body_h]
    shr r14d, 1
    add r14d, [body_y]
    sub r14d, 84
    mov edi, [body_w]
    shr edi, 1
    add edi, [body_x]
    sub edi, 40
    mov esi, r14d
    mov edx, 80
    mov rcx, rbx
    ccall icon
    mov edi, [body_x]
    lea esi, [r14 + 92]
    mov edx, [body_w]
    mov rcx, r12
    mov r8d, INK
    mov r9d, 19 | CENTER | BOLD
    ccall text
    test r13, r13
    jz .end
    mov edi, [body_x]
    lea esi, [r14 + 123]
    mov edx, [body_w]
    mov rcx, r13
    mov r8d, MUTED
    mov r9d, 14 | CENTER | TWO_LINES
    ccall text
.end:
    finish

; row_data(Item *, y). El nombre ocupa el ancho que dejan los metadatos.
func row_data
    mov rbx, rdi
    mov r12d, esi
    mov edi, [body_x]
    add edi, 56
    lea esi, [r12 + 15]
    mov edx, [name_w]
    mov rcx, [rbx + Item.label]
    mov r8d, INK
    mov r9d, 14 | MIDDLE_ELLIPSIS
    ccall text
    cmp dword [size_w], 0
    je .end
    lea rcx, [size_dir]
    xor r13d, r13d
    cmp dword [rbx + Item.dir], 0
    jne .size
    mov rdi, [rbx + Item.size]
    ccall g_format_size
    mov r13, rax
    mov rcx, rax
.size:
    mov edi, [size_x]
    lea esi, [r12 + 16]
    mov edx, [size_w]
    mov r8d, MUTED
    mov r9d, 13 | RIGHT_ALIGN
    ccall text
    mov rdi, r13
    ccall g_free
    cmp dword [date_w], 0
    je .end
    lea rdi, [rbx + Item.time]
    lea rsi, [tm_local]
    ccall localtime_r
    test rax, rax
    jz .unknown
    lea rdi, [date_buf]
    mov esi, 64
    lea rdx, [date_fmt]
    lea rcx, [tm_local]
    ccall strftime
    test rax, rax
    jz .unknown
    lea rcx, [date_buf]
    jmp .date
.unknown:
    lea rcx, [size_dir]
.date:
    mov edi, [date_x]
    lea esi, [r12 + 16]
    mov edx, [date_w]
    mov r8d, MUTED
    mov r9d, 13 | RIGHT_ALIGN
    ccall text
.end:
    finish

; draw_cell(index,x,y,w). El contorno distingue foco de selección múltiple.
func draw_cell
    mov ebx, edi
    mov r12d, esi
    mov r13d, edx
    mov r14d, ecx
    mov r15, [items]
    mov r15, [r15 + rbx * 8]
    mov r8d, BG
    cmp ebx, [hover_index]
    jne .selected
    mov r8d, HOVER
.selected:
    cmp dword [r15 + Item.selected], 0
    je .focus
    mov r8d, SELECTED
.focus:
    cmp ebx, [cursor_index]
    jne .ordinary
    mov [rsp], r8d
    lea edi, [r12 + 3]
    lea esi, [r13 + 2]
    lea edx, [r14 - 6]
    mov ecx, [step_y]
    sub ecx, 4
    mov r8d, ACCENT
    mov r9d, 11
    ccall rect
    mov r8d, [rsp]
    jmp .background
.ordinary:
    cmp r8d, BG
    je .content
.background:
    lea edi, [r12 + 4]
    lea esi, [r13 + 3]
    lea edx, [r14 - 8]
    mov ecx, [step_y]
    sub ecx, 6
    mov r9d, 10
    ccall rect
.content:
    cmp dword [list_mode], 0
    jne .row
    mov ebx, r14d
    sub ebx, THUMB
    sar ebx, 1
    add ebx, r12d
    mov rdi, r15
    mov esi, ebx
    lea edx, [r13 + 11]
    mov ecx, THUMB
    ccall preview_draw
    test eax, eax
    jnz .name
    mov rdi, r15
    call item_icon
    mov edi, ebx
    lea esi, [r13 + 11]
    mov edx, THUMB
    mov rcx, rax
    ccall icon
.name:
    ; Sin un espacio o guión, un nombre apenas demasiado ancho puede
    ; dejar una sola letra en el último renglón. Centrar una caja algo
    ; más estrecha equilibra ambas líneas sin cortar manualmente UTF-8.
    add r12d, 10
    sub r14d, 20
    mov rdi, [r15 + Item.label]
    ccall strlen
    cmp rax, 9
    jb .label
    mov rdi, [r15 + Item.label]
    lea rsi, [word_break]
    ccall strpbrk
    test rax, rax
    jnz .label
    mov rdi, [r15 + Item.label]
    mov esi, 14
    ccall text_width
    cmp eax, r14d
    jle .label
    lea ecx, [r14 + 40]
    cmp eax, ecx
    jg .label
    lea eax, [rax * 2 + 2]
    xor edx, edx
    mov ecx, 3
    div ecx
    cmp eax, r14d
    jae .label
    sub r14d, eax
    shr r14d, 1
    add r12d, r14d
    mov r14d, eax
.label:
    mov edi, r12d
    lea esi, [r13 + 92]
    mov edx, r14d
    mov rcx, [r15 + Item.label]
    mov r8d, INK
    mov r9d, 14 | CENTER | TWO_LINES | MIDDLE_ELLIPSIS
    ccall text
    jmp .end
.row:
    mov rdi, r15
    call item_icon
    lea edi, [r12 + 14]
    lea esi, [r13 + 9]
    mov edx, 30
    mov rcx, rax
    ccall icon
    mov rdi, r15
    mov esi, r13d
    call row_data
.end:
    finish

func views_draw
    cmp dword [view_w], 0
    jle .invisible
    cmp dword [view_h], 0
    jg .frame
.invisible:
    mov dword [last_count], 0
    mov dword [last_rect + 8], 0
    jmp .end
.frame:
    call layout
    ; Reencuadrar al redimensionar, abrir el inspector o cambiar de modo.
    ; Los repintados ordinarios respetan el desplazamiento manual.
    mov rax, [body_w]
    cmp rax, [last_rect + 8]
    jne .adjust
    mov rax, [step_y]
    cmp rax, [last_rect + 16]
    je .snapshot
.adjust:
    call follow_cursor
.snapshot:
    movdqu xmm0, [body_x]
    movdqu xmm1, [step_y]
    movdqu [last_rect], xmm0
    movdqu [last_rect + 16], xmm1
    mov eax, [item_count]
    mov [last_count], eax
    mov eax, [scroll_y]
    mov [last_scroll], eax
    mov edi, [view_x]
    mov esi, [view_y]
    mov edx, [view_w]
    mov ecx, [view_h]
    ccall push_clip
    mov edi, [view_x]
    mov esi, [view_y]
    mov edx, [view_w]
    mov ecx, [view_h]
    mov r8d, BG
    xor r9d, r9d
    ccall rect
    cmp dword [list_mode], 0
    je .entries
    call draw_header
.entries:
    mov edi, [body_x]
    mov esi, [body_y]
    mov edx, [body_w]
    mov ecx, [body_h]
    ccall push_clip
    cmp dword [item_count], 0
    jne .hover
    call draw_empty
    jmp .scrollbar
.hover:
    mov eax, -1
    cmp dword [menu_kind], 0
    jne .save
    mov ecx, [edit_mode]
    test ecx, ecx
    jz .pointer
    cmp ecx, ADDRESS
    jb .save
.pointer:
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call hit
.save:
    mov [hover_index], eax
    mov eax, [scroll_y]
    xor edx, edx
    div dword [step_y]
    imul eax, [ncols]
    mov ebx, eax                    ; primer índice visible
    mov r12d, [body_y]
    sub r12d, edx                   ; y con desplazamiento parcial
    mov r13d, [body_y]
    add r13d, [body_h]              ; límite inferior
.row:
    cmp r12d, r13d
    jge .scrollbar
    xor r14d, r14d
    mov r15d, [body_x]
.cell:
    cmp ebx, [item_count]
    jae .scrollbar
    inc r14d
    mov eax, [body_w]
    imul eax, r14d
    xor edx, edx
    div dword [ncols]
    add eax, [body_x]
    mov ecx, eax
    sub ecx, r15d
    mov edi, ebx
    mov esi, r15d
    mov edx, r12d
    mov r15d, eax
    call draw_cell
    inc ebx
    cmp r14d, [ncols]
    jb .cell
    add r12d, [step_y]
    jmp .row
.scrollbar:
    ccall pop_clip
    mov ecx, [thumb_h]
    test ecx, ecx
    jz .restore
    mov edi, [view_x]
    add edi, [view_w]
    sub edi, 9
    mov esi, [thumb_y]
    mov edx, 6
    mov r8d, 0x46576d
    cmp dword [dragging], 0
    jne .active
    mov eax, [mouse_x]
    sub eax, edi
    add eax, 3
    cmp eax, 12
    jae .thumb
    mov eax, [mouse_y]
    sub eax, esi
    cmp eax, ecx
    jae .thumb
.active:
    mov r8d, MUTED
    inc edx
    dec edi
.thumb:
    mov r9d, 4
    ccall rect
.restore:
    ccall pop_clip
.end:
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
