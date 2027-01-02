; Faro · inspector de metadatos para el lienzo SDL.
; El modelo es dueño de Item y del nombre. El panel sólo lee sus valores:
; no abre el elemento, ni enumera carpetas, ni resuelve enlaces.
%include "light.inc"

global inspector_draw, inspector_scroll, inspector_reset
extern queue_update, cr, y_shift
extern win_w, win_h, inspector_w, mouse_x, mouse_y, fm_path
extern item_count, items, selection_count, list_mode, hidden, loading, gallery_mode
extern rect, text, text_width, icon, push_clip, pop_clip, bind_hit
extern item_icon, preview_draw, preview_text
extern g_filename_display_name, g_path_get_basename, g_path_get_dirname
extern g_strdelimit, g_strdup_printf, g_free, g_object_unref
extern pango_cairo_create_layout, pango_cairo_show_layout
extern pango_font_description_from_string, pango_font_description_free
extern pango_layout_set_font_description, pango_layout_set_width
extern pango_layout_set_wrap, pango_layout_set_text, pango_layout_set_spacing
extern pango_layout_get_pixel_size
extern cairo_save, cairo_restore, cairo_move_to, paint_color
extern g_date_time_new_from_unix_local, g_date_time_format, g_date_time_unref
extern g_format_size, strcmp, strrchr

%define TOP_Y       62
%define BODY_Y      111
%define BOTTOM_PAD  40
%define MARGIN      18
%define ITEM_REG    0o100000
%define ITEM_DIR    0o040000
%define ITEM_LINK   0o120000
%define ITEM_MASK   0o170000
%ifndef MIDDLE_ELLIPSIS
%define MIDDLE_ELLIPSIS 4096
%endif

section .rodata
msg details, "Detalles"
shortcut:    db "F4",0
close_key:   db "ui-close",0
folder_key:  db "folder",0
sheet_key:   db "file",0
msg current, "Carpeta actual"
msg folder, "Carpeta"
msg special, "Archivo especial"
msg symlink, "Enlace simbólico"
msg generic, "Archivo"
msg multiple, "Selección múltiple"
msg count_fmt, "%u elementos"
msg single, "1 elemento"
msg pending, "Cargando…"
number_fmt:  db "%u",0
time_fmt:    db "%d/%m/%Y  %H:%M",0
mode_fmt:    db "%s  ·  %04o",0
bits_rw:     db "rwxrwxrwx"
msg k_type, "Contenido"
msg k_size, "Tamaño"
msg k_date, "Modificado"
msg k_mode, "Permisos"
msg k_place, "Ubicación"
msg k_route, "Ruta actual"
msg k_view, "Vista"
msg k_hidden, "Ocultos"
msg k_files, "Archivos"
msg k_dirs, "Carpetas"
msg k_other, "Otros"
msg k_total, "En archivos"
msg grid_name, "Iconos"
msg list_name, "Lista"
msg pictures_name, "Imágenes"
msg visible_str, "Visibles"
msg hidden_str, "No visibles"
msg copy_one, "Copiar ruta"
msg copy_many, "Copiar rutas"
msg go_path, "Editar ruta"
msg key_copy, "Ctrl Mayús C"
msg key_go, "Ctrl L"
sample_font: db "Monospace 12px",0
align 8
ctrl_chars:  db 9,10,13,0

; Claves devueltas por item_icon. No se adivina el tipo leyendo el archivo.
; Pares (clave, texto) terminados en NULL. El texto queda en tr_strings.
%macro description 2
section .rodata
%%key: db %1,0
msg %%label, %2
section .data.rel.ro
    dq %%key, %%label
%endmacro
section .data.rel.ro
align 8
descriptions:
    description "text",    "Texto"
    description "code",    "Código fuente"
    description "pdf",     "Documento PDF"
    description "image",   "Imagen"
    description "video",   "Vídeo"
    description "audio",   "Audio"
    description "archive", "Archivo comprimido"
    description "sheet",   "Hoja de cálculo"
    description "binary",  "Binario"
    dq 0
%unmacro description 2

section .bss
alignb 8
last_selection: resq 1
last_count:     resd 1
scroll_pos:     resd 1
scroll_max:     resd 1

section .text

; El controlador también llama a reset al navegar a otro directorio.
inspector_reset:
    mov qword [last_selection], 0
    mov dword [last_count], 0
    mov dword [scroll_max], 0
    xor eax, eax
    xchg eax, [scroll_pos]
    test eax, eax
    jz .done
    jmp queue_update wrt ..plt
.done:
    ret

; int píxeles: positivo hacia el final del panel. Suma con signo de 64 bits.
inspector_scroll:
    movsxd rax, edi
    mov edx, [scroll_pos]
    add rax, rdx
    xor ecx, ecx
    test rax, rax
    cmovs rax, rcx
    mov ecx, [scroll_max]
    cmp rax, rcx
    cmova rax, rcx
    cmp eax, edx
    je .done
    mov [scroll_pos], eax
    jmp queue_update wrt ..plt
.done:
    ret

; La firma sólo identifica filas en el modelo actual. Nunca se desreferencia
; un puntero guardado de un fotograma anterior. En directorios muy grandes se
; limita el recorrido igual que para el desglose de la selección.
track_selection:
    mov rax, rbx
    mov r8d, [selection_count]
    cmp r8d, 1
    jbe .compare
    mov rdi, [items]
    test rdi, rdi
    jz .compare
    mov ecx, [item_count]
    mov edx, 65536
    cmp ecx, edx
    cmova ecx, edx
    mov r9d, r8d
.scan:
    test ecx, ecx
    jz .compare
    mov rdx, [rdi]
    add rdi, 8
    dec ecx
    test rdx, rdx
    jz .scan
    cmp dword [rdx+Item.selected], 0
    je .scan
    rol rax, 13
    xor rax, rdx
    dec r9d
    jnz .scan
.compare:
    cmp rax, [last_selection]
    jne .changed
    cmp r8d, [last_count]
    je .done
.changed:
    mov [last_selection], rax
    mov [last_count], r8d
    mov dword [scroll_pos], 0
    mov dword [scroll_max], 0
.done:
    ret

; Disposición compartida por las rutinas de dibujo:
; r12d = x interior, r13d = ancho, r14d = límite inferior, r15d = y.
; rbx es el único Item seleccionado, o NULL si no hay una selección única.
; Los auxiliares preservan los registros no volátiles del llamador.
func inspector_draw
    mov r13d, [inspector_w]
    cmp r13d, 128
    jl .end
    mov r12d, [win_w]
    sub r12d, r13d
    js .end
    mov r14d, [win_h]
    sub r14d, BOTTOM_PAD
    sub r14d, [y_shift]               ; dibujado bajo la tira de pestañas
    cmp r14d, TOP_Y+48
    jl .end
    mov edi, r12d
    mov esi, TOP_Y
    mov edx, r13d
    lea ecx, [r14-TOP_Y]
    call push_clip wrt ..plt
    mov edi, r12d
    mov esi, TOP_Y
    mov edx, r13d
    lea ecx, [r14-TOP_Y]
    mov r8d, SIDE
    xor r9d, r9d
    call rect wrt ..plt
    mov edi, r12d
    mov esi, TOP_Y
    mov edx, 1
    lea ecx, [r14-TOP_Y]
    mov r8d, LINE
    xor r9d, r9d
    call rect wrt ..plt
    add r12d, MARGIN
    sub r13d, 2*MARGIN
    call panel_header
    cmp qword [fm_path], 0
    je .unclip

    ; Buscar la selección real. El índice de foco puede seguir en otro lugar.
    xor ebx, ebx
    mov qword [rsp+24], 0             ; único título asignado, si lo hay
    mov eax, [selection_count]
    cmp eax, 1
    jb .current
    ja .multiple
    mov rdx, [items]
    test rdx, rdx
    jz .current
    mov ecx, [item_count]
    test ecx, ecx
    jle .current
.find:
    mov rax, [rdx]
    test rax, rax
    jz .advance
    cmp dword [rax+Item.selected], 0
    jne .found
.advance:
    add rdx, 8
    dec ecx
    jnz .find
    jmp .current
.found:
    mov rbx, rax
    mov rax, [rbx+Item.label]
    mov [rsp+8], rax
    mov rdi, rbx
    call item_icon wrt ..plt
    mov [rsp], rax
    mov rdi, rax
    call describe_item
    mov [rsp+16], rax
    jmp .layout
.multiple:
    mov esi, eax
    ltr rdi, count_fmt
    xor eax, eax
    call g_strdup_printf wrt ..plt
    lea rcx, [multiple]
    jmp .folder_title
.current:
    mov rdi, [fm_path]
    call g_path_get_basename wrt ..plt
    mov [rsp+32], rax
    mov rdi, rax
    call display_path
    mov [rsp+8], rax
    mov rdi, [rsp+32]
    call g_free wrt ..plt
    mov rax, [rsp+8]
    lea rcx, [current]
.folder_title:
    mov [rsp+24], rax
    mov [rsp+8], rax
    mov [rsp+16], rcx
    lea rax, [folder_key]
    mov [rsp], rax
.layout:
    call track_selection
    ; La cabecera permanece fija. El resto conserva su tamaño natural y se
    ; desplaza detrás de un recorte propio, también en ventanas de 640×420.
    mov edi, r12d
    mov esi, BODY_Y
    mov edx, r13d
    lea ecx, [r14-BODY_Y]
    call push_clip wrt ..plt
.body:
    mov r15d, BODY_Y+4
    sub r15d, [scroll_pos]
    mov esi, 192
    cmp esi, r13d
    cmovg esi, r13d
    mov rdi, [rsp]
    call draw_preview
    add r15d, eax
    add r15d, 12
.title:
    mov edi, r12d
    mov esi, r15d
    mov edx, r13d
    mov rcx, [rsp+8]
    mov r8d, INK
    mov r9d, CENTER | BOLD | MIDDLE_ELLIPSIS | 16
    call text wrt ..plt
    mov edi, r12d
    lea esi, [r15+25]
    mov edx, r13d
    mov rcx, [rsp+16]
    mov r8d, ACCENT
    mov r9d, CENTER | 13
    call text wrt ..plt
    mov edi, r12d
    lea esi, [r15+57]
    mov edx, r13d
    mov ecx, 1
    mov r8d, LINE
    xor r9d, r9d
    call rect wrt ..plt
    add r15d, 75
    test rbx, rbx
    jnz .single
    cmp dword [selection_count], 1
    ja .several
    call display_directory
    jmp .path
.single:
    call display_single
    jmp .path
.several:
    call display_multiple
.path:
    add r15d, eax
    call draw_path
    add r15d, eax
    lea eax, [r15+65]
    add eax, [scroll_pos]
    sub eax, r14d
    xor ecx, ecx
    test eax, eax
    cmovs eax, ecx
    mov [scroll_max], eax
    cmp [scroll_pos], eax
    jbe .button
    ; La ventana creció o llegó una vista de texto más corta que el icono.
    ; Ajustar y repintar el cuerpo una vez, antes de registrar los botones.
    mov [scroll_pos], eax
    mov edi, r12d
    mov esi, BODY_Y
    mov edx, r13d
    lea ecx, [r14-BODY_Y]
    mov r8d, SIDE
    xor r9d, r9d
    call rect wrt ..plt
    jmp .body
.button:
    add r15d, 11
    lea eax, [r14-54]
    cmp r15d, eax
    cmovl r15d, eax
    ; Una zona de altura cero sigue siendo alcanzable con Tab.
    call panel_button
    mov rdi, [rsp+24]
    call g_free wrt ..plt
    call pop_clip wrt ..plt
    cmp dword [scroll_max], 0
    je .unclip
    call draw_scrollbar
.unclip:
    call pop_clip wrt ..plt
.end:
    finish

; rdi = clave, rbx = Item. Las explicaciones son literales estáticos.
func describe_item
    mov eax, [rbx+Item.mode]
    and eax, ITEM_MASK
    cmp eax, ITEM_DIR
    je .folder
    cmp eax, ITEM_LINK
    je .link
    cmp eax, ITEM_REG
    jne .special
    mov r12, rdi
    lea r13, [descriptions]
.loop:
    mov rsi, [r13]
    test rsi, rsi
    jz .generic
    mov rdi, r12
    call strcmp wrt ..plt
    test eax, eax
    jz .match
    add r13, 16
    jmp .loop
.match:
    mov rax, [r13+8]
    jmp .end
.folder:
    lea rax, [folder]
    jmp .end
.link:
    lea rax, [symlink]
    jmp .end
.special:
    lea rax, [special]
    jmp .end
.generic:
    lea rax, [generic]
.end:
    finish

func panel_header
    mov edi, r12d
    mov esi, TOP_Y+17
    lea edx, [r13-65]
    lea rcx, [details]
    mov r8d, INK
    mov r9d, BOLD | 16
    call text wrt ..plt
    lea edi, [r12+r13-55]
    mov esi, TOP_Y+20
    mov edx, 22
    lea rcx, [shortcut]
    mov r8d, MUTED
    mov r9d, 12 | CENTER
    call text wrt ..plt
    lea ebx, [r12+r13-27]
    mov edi, INSPECT
    mov esi, ebx
    mov edx, TOP_Y+11
    mov ecx, 32
    mov r8d, 32
    call bind_hit wrt ..plt
    mov eax, [mouse_x]
    sub eax, ebx
    cmp eax, 32
    jae .icon
    mov eax, [mouse_y]
    sub eax, [y_shift]
    sub eax, TOP_Y+11
    cmp eax, 32
    jae .icon
    mov edi, ebx
    mov esi, TOP_Y+11
    mov edx, 32
    mov ecx, 32
    mov r8d, HOVER
    mov r9d, 7
    call rect wrt ..plt
.icon:
    lea edi, [rbx+7]
    mov esi, TOP_Y+18
    mov edx, 18
    lea rcx, [close_key]
    call icon wrt ..plt
    finish

; La barra enseña la fracción visible del contenido y el avance de la rueda.
func draw_scrollbar
    lea r15d, [r14-BODY_Y-8]
    cmp r15d, 24
    jl .done
    mov eax, r15d
    imul eax, r15d
    mov ecx, [scroll_max]
    add ecx, r15d
    xor edx, edx
    div ecx
    mov ebx, 24
    cmp eax, ebx
    cmova ebx, eax
    mov eax, r15d
    sub eax, ebx
    imul eax, [scroll_pos]
    xor edx, edx
    div dword [scroll_max]
    mov edi, [win_w]
    sub edi, 8
    lea esi, [rax+BODY_Y+4]
    mov edx, 4
    mov ecx, ebx
    mov r8d, MUTED
    mov r9d, 2
    call rect wrt ..plt
.done:
    finish

; rdi = icono, esi = lado reservado. Devuelve el alto real del bloque.
func draw_preview
    mov [rsp], rdi
    mov [rsp+8], esi
    test rbx, rbx
    jz .fallback
    mov eax, [rbx+Item.mode]
    and eax, ITEM_MASK
    cmp eax, ITEM_REG
    jne .fallback
    mov edi, r13d
    sub edi, esi
    shr edi, 1
    mov ecx, esi
    lea esi, [r12+rdi]
    mov edx, r15d
    mov rdi, rbx
    call preview_draw wrt ..plt
    test eax, eax
    jnz .end
    mov rdi, rbx
    call preview_text wrt ..plt
    test rax, rax
    jz .fallback
    cmp byte [rax], 0
    je .fallback
    mov rdi, rax
    call draw_sample
    mov [rsp+8], eax
    jmp .end
.fallback:
    cmp dword [selection_count], 1
    jbe .one
    mov esi, [rsp+8]
    call draw_stack
    jmp .end
.one:
    mov edx, [rsp+8]
    mov eax, 134
    cmp edx, eax
    cmovg edx, eax
    sub r13d, edx
    shr r13d, 1
    lea edi, [r12+r13]
    mov esi, [rsp+8]
    sub esi, edx
    shr esi, 1
    add esi, r15d
    mov rcx, [rsp]
    call icon wrt ..plt
.end:
    mov eax, [rsp+8]
    finish

; Se ajusta toda la muestra UTF-8 al ancho de la tarjeta. La altura se mide
; con Pango, incluidas líneas largas y palabras sin espacios, sin interpretar
; el texto como marcado y sin cortar por la altura de la ventana.
func draw_sample
    mov [rsp], rdi
    mov rdi, [cr]
    call pango_cairo_create_layout wrt ..plt
    mov rbx, rax
    lea rdi, [sample_font]
    call pango_font_description_from_string wrt ..plt
    mov [rsp+8], rax
    mov rdi, rbx
    mov rsi, rax
    call pango_layout_set_font_description wrt ..plt
    mov rdi, [rsp+8]
    call pango_font_description_free wrt ..plt
    mov rdi, rbx
    lea esi, [r13-22]
    shl esi, 10
    call pango_layout_set_width wrt ..plt
    mov rdi, rbx
    mov esi, 2
    call pango_layout_set_wrap wrt ..plt
    mov rdi, rbx
    mov esi, 2048
    call pango_layout_set_spacing wrt ..plt
    mov rdi, rbx
    mov rsi, [rsp]
    mov edx, -1
    call pango_layout_set_text wrt ..plt
    mov rdi, rbx
    xor esi, esi
    lea rdx, [rsp+16]
    call pango_layout_get_pixel_size wrt ..plt
    mov r14d, [rsp+16]
    add r14d, 20
    mov eax, 90
    cmp r14d, eax
    cmovl r14d, eax
    mov edi, r12d
    mov esi, r15d
    mov edx, r13d
    mov ecx, r14d
    mov r8d, PANEL
    mov r9d, 10
    call rect wrt ..plt
    mov rdi, [cr]
    call cairo_save wrt ..plt
    mov edi, INK
    call paint_color
    mov rdi, [cr]
    add r12d, 11
    add r15d, 10
    cvtsi2sd xmm0, r12d
    cvtsi2sd xmm1, r15d
    call cairo_move_to wrt ..plt
    mov rdi, [cr]
    mov rsi, rbx
    call pango_cairo_show_layout wrt ..plt
    mov rdi, [cr]
    call cairo_restore wrt ..plt
    mov rdi, rbx
    call g_object_unref wrt ..plt
    mov eax, r14d
    finish

; Los tres primeros iconos de la selección forman una pila compacta. No
; generamos miniaturas adicionales ni buscamos fuera del prefijo acotado.
func draw_stack
    mov [rsp+24], esi
    mov rbx, [items]
    mov r14d, [item_count]
    mov eax, 4096
    cmp r14d, eax
    cmova r14d, eax
    xor ecx, ecx
    test rbx, rbx
    jz .fallback
.scan:
    test r14d, r14d
    jz .found
    mov rdi, [rbx]
    add rbx, 8
    dec r14d
    test rdi, rdi
    jz .scan
    cmp dword [rdi+Item.selected], 0
    je .scan
    mov [rsp+32], ecx
    call item_icon wrt ..plt
    mov ecx, [rsp+32]
    mov [rsp+rcx*8], rax
    inc ecx
    cmp ecx, 3
    jb .scan
.found:
    cmp ecx, 2
    jae .layout
.fallback:
    lea rax, [sheet_key]
    mov [rsp], rax
    mov [rsp+8], rax
    mov ecx, 2
.layout:
    mov ebx, ecx
    mov eax, [rsp+24]
    mov r14d, 100
    cmp eax, 132
    jae .offset
    lea r14d, [rax+rax*2]
    shr r14d, 2
.offset:
    ; Desplazamiento horizontal de 3/8 por elemento, centrado en el panel.
    lea edx, [r14+r14*2]
    shr edx, 3
    mov [rsp+32], edx
    sub r13d, r14d
    dec ecx
    imul ecx, edx
    sub r13d, ecx
    sar r13d, 1
    add r12d, r13d
    sub eax, r14d
    shr eax, 1
    add r15d, eax
    xor r13d, r13d
.draw:
    mov edi, r12d
    mov esi, r15d
    mov edx, r14d
    mov rcx, [rsp+r13*8]
    call icon wrt ..plt
    add r12d, [rsp+32]
    inc r13d
    cmp r13d, ebx
    jb .draw
    finish

; Cada línea tiene columnas independientes. Los valores se limitan al espacio
; disponible aunque cambie la fuente o el formato local de tamaños.
func row
    mov [rsp], rsi
    mov rcx, rdi
    mov edi, r12d
    mov esi, r15d
    mov edx, 85
    mov r8d, MUTED
    mov r9d, 12
    call text wrt ..plt
    lea edi, [r12+88]
    mov esi, r15d
    lea edx, [r13-88]
    mov rcx, [rsp]
    mov r8d, INK
    mov r9d, 13 | RIGHT_ALIGN
    call text wrt ..plt
    finish

%macro data_row 2
    lea rdi, [%1]
    mov rsi, %2
    call row
    add r15d, 32
%endmacro

%macro owned_row 1
    mov [rsp+32], rax
    data_row %1, rax
    mov rdi, [rsp+32]
    call g_free wrt ..plt
%endmacro

%macro numeric_row 2
    mov esi, %2
    lea rdi, [number_fmt]
    xor eax, eax
    call g_strdup_printf wrt ..plt
    owned_row %1
%endmacro

func display_single
    mov [rsp+24], r15d
    mov eax, [rbx+Item.mode]
    and eax, ITEM_MASK
    cmp eax, ITEM_REG
    jne .date
    mov rdi, [rbx+Item.size]
    call g_format_size wrt ..plt
    owned_row k_size
.date:
    mov rdi, [rbx+Item.time]
    call g_date_time_new_from_unix_local wrt ..plt
    test rax, rax
    jz .mode
    mov [rsp], rax
    mov rdi, rax
    lea rsi, [time_fmt]
    call g_date_time_format wrt ..plt
    mov [rsp+8], rax
    mov rdi, [rsp]
    call g_date_time_unref wrt ..plt
    mov rax, [rsp+8]
    test rax, rax
    jz .mode
    owned_row k_date
.mode:
    mov edi, [rbx+Item.mode]
    call format_mode
    owned_row k_mode
    mov eax, r15d
    sub eax, [rsp+24]
    finish

; Máscara POSIX en forma simbólica y octal. Incluye setuid, setgid y sticky.
func format_mode
    mov edx, edi
    and edx, 0o7777
    xor ecx, ecx
    mov esi, 0o400
    lea r8, [bits_rw]
.bit:
    mov al, '-'
    test edx, esi
    jz .put
    mov al, [r8+rcx]
.put:
    mov [rsp+rcx], al
    inc ecx
    shr esi, 1
    jnz .bit
    mov byte [rsp+9], 0
%macro special_mode 5
    test edx, %1
    jz %%skip
    mov al, %4
    test edx, %2
    jz %%save
    mov al, %5
%%save:
    mov [rsp+%3], al
%%skip:
%endmacro
    special_mode 0o4000, 0o100, 2, 'S', 's'
    special_mode 0o2000, 0o010, 5, 'S', 's'
    special_mode 0o1000, 0o001, 8, 'T', 't'
    lea rdi, [mode_fmt]
    mov rsi, rsp
    xor eax, eax
    call g_strdup_printf wrt ..plt
    finish

func display_directory
    cmp dword [loading], 0
    jne .loading
    mov esi, [item_count]
    cmp esi, 1
    je .one
    ltr rdi, count_fmt
    xor eax, eax
    call g_strdup_printf wrt ..plt
    owned_row k_type
    jmp .view
.one:
    lea rsi, [single]
    jmp .type
.loading:
    lea rsi, [pending]
.type:
    data_row k_type, rsi
.view:
    lea rsi, [list_name]
    lea rax, [grid_name]
    cmp dword [list_mode], 0
    cmovz rsi, rax
    lea rax, [pictures_name]
    cmp dword [gallery_mode], 0
    cmovnz rsi, rax
    data_row k_view, rsi
    lea rsi, [visible_str]
    lea rax, [hidden_str]
    cmp dword [hidden], 0
    cmovz rsi, rax
    data_row k_hidden, rsi
    mov eax, 96
    finish

func display_multiple
    mov [rsp+24], r15d
    mov rdx, [items]
    mov ecx, [item_count]
    test rdx, rdx
    jz .end
    ; No recorrer todo el directorio masivo en cada fotograma. El título
    ; conserva siempre el recuento exacto que mantiene el modelo.
    cmp ecx, 65536
    ja .end
    xor eax, eax
    mov [rsp], rax                    ; bytes de regulares
    mov [rsp+8], rax                  ; cantidad de regulares y directorios
    mov [rsp+16], eax                 ; enlaces y otros tipos
    mov esi, [selection_count]
.loop:
    test ecx, ecx
    jz .summarize
    mov rdi, [rdx]
    test rdi, rdi
    jz .next
    cmp dword [rdi+Item.selected], 0
    je .next
    mov eax, [rdi+Item.mode]
    and eax, ITEM_MASK
    cmp eax, ITEM_DIR
    je .dir
    cmp eax, ITEM_REG
    jne .other
    inc dword [rsp+8]
    mov rax, [rdi+Item.size]
    add [rsp], rax
    jnc .found
    mov qword [rsp], -1
    jmp .found
.dir:
    inc dword [rsp+12]
    jmp .found
.other:
    inc dword [rsp+16]
.found:
    dec esi
    jz .summarize
.next:
    add rdx, 8
    dec ecx
    jmp .loop
.summarize:
    cmp dword [rsp+8], 0
    je .dirs
    numeric_row k_files, [rsp+8]
.dirs:
    cmp dword [rsp+12], 0
    je .others
    numeric_row k_dirs, [rsp+12]
.others:
    cmp dword [rsp+16], 0
    je .total
    numeric_row k_other, [rsp+16]
.total:
    cmp dword [rsp+8], 0
    je .end
    mov rdi, [rsp]
    cmp rdi, -1
    je .end
    call g_format_size wrt ..plt
    owned_row k_total
.end:
    mov eax, r15d
    sub eax, [rsp+24]
    finish

; Rutas locales pueden incluir bytes no UTF-8 y saltos de línea.
func display_path
    call g_filename_display_name wrt ..plt
    mov rdi, rax
    lea rsi, [ctrl_chars]
    mov edx, ' '
    call g_strdelimit wrt ..plt
    finish

func draw_path
    mov edi, r12d
    mov esi, r15d
    mov edx, r13d
    lea rcx, [k_place]
    lea rax, [k_route]
    cmp dword [selection_count], 0
    cmovz rcx, rax
    mov r8d, MUTED
    mov r9d, 12
    call text wrt ..plt
    mov rdi, [fm_path]
    call display_path
    mov rbx, rax
    mov rdi, rax
    mov esi, 13
    call text_width wrt ..plt
    mov r14d, 40
    cmp eax, r13d
    jle .one
    ; Mantener visible el último componente de una ruta profunda.
    mov rdi, rbx
    mov esi, '/'
    call strrchr wrt ..plt
    test rax, rax
    jz .one
    cmp rax, rbx
    je .one
    mov [rsp+8], rax
    mov rdi, rbx
    call g_path_get_dirname wrt ..plt
    mov [rsp], rax
    mov edi, r12d
    lea esi, [r15+20]
    mov edx, r13d
    mov rcx, rax
    mov r8d, INK
    mov r9d, MIDDLE_ELLIPSIS | 13
    call text wrt ..plt
    mov rdi, [rsp]
    call g_free wrt ..plt
    mov rcx, [rsp+8]
    add r15d, 19
    add r14d, 19
    jmp .last
.one:
    mov rcx, rbx
.last:
    mov edi, r12d
    lea esi, [r15+20]
    mov edx, r13d
    mov r8d, INK
    mov r9d, MIDDLE_ELLIPSIS | 13
    call text wrt ..plt
    mov rdi, rbx
    call g_free wrt ..plt
    mov eax, r14d
    finish

func panel_button
    mov ebx, 8                       ; copiar rutas
    lea rax, [copy_one]
    lea rcx, [key_copy]
    cmp dword [selection_count], 1
    je .labels
    lea rax, [copy_many]
    ja .labels
    mov ebx, ADDRESS
    lea rax, [go_path]
    lea rcx, [key_go]
.labels:
    mov [rsp], rax
    mov [rsp+8], rcx
    mov edi, ebx
    mov esi, r12d
    mov edx, r15d
    mov ecx, r13d
    mov r8d, r14d
    sub r8d, r15d
    xor eax, eax
    test r8d, r8d
    cmovs r8d, eax
    mov eax, 36
    cmp r8d, eax
    cmovg r8d, eax
    call bind_hit wrt ..plt
    mov r8d, PANEL
    mov eax, [mouse_x]
    sub eax, r12d
    cmp eax, r13d
    jae .background
    mov eax, [mouse_y]
    sub eax, [y_shift]
    sub eax, r15d
    cmp eax, 36
    jae .background
    mov r8d, HOVER
.background:
    mov edi, r12d
    mov esi, r15d
    mov edx, r13d
    mov ecx, 36
    mov r9d, 8
    call rect wrt ..plt
    lea edi, [r12+12]
    lea esi, [r15+9]
    lea edx, [r13-110]
    mov rcx, [rsp]
    mov r8d, INK
    mov r9d, BOLD | 13
    call text wrt ..plt
    lea edi, [r12+r13-99]
    lea esi, [r15+10]
    mov edx, 86
    mov rcx, [rsp+8]
    mov r8d, MUTED
    mov r9d, RIGHT_ALIGN | 12
    call text wrt ..plt
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
