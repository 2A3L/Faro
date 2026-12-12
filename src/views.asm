; Faro · Fábricas de celdas reciclables para GtkGridView y GtkListView.
; ELF64, System V AMD64. Cada vista comparte el modelo del controlador.
bits 64
default rel

global views_init, file_icon

extern item_menu, faro_preview_bind, faro_preview_clear
extern gtk_signal_list_item_factory_new, g_signal_connect_data, g_signal_connect_object
extern gtk_grid_view_set_factory, gtk_list_view_set_factory, g_object_unref
extern g_object_get_data, g_object_set_data_full, g_object_ref
extern gtk_list_item_get_child, gtk_list_item_set_child, gtk_list_item_get_item
extern gtk_list_item_get_position, gtk_list_item_set_accessible_label
extern gtk_box_new, gtk_box_append, gtk_image_new, gtk_image_set_pixel_size
extern gtk_image_set_from_resource, gtk_image_clear
extern gtk_image_set_from_paintable, gtk_image_get_paintable, gtk_image_get_storage_type
extern gtk_label_new, gtk_label_set_text, gtk_label_set_xalign, gtk_label_set_yalign
extern gtk_label_set_ellipsize, gtk_label_set_lines, gtk_label_set_justify
extern gtk_label_set_wrap, gtk_label_set_wrap_mode, gtk_label_set_max_width_chars
extern gtk_label_set_single_line_mode
extern gtk_widget_add_css_class, gtk_widget_set_size_request, gtk_widget_set_hexpand
extern gtk_widget_set_tooltip_text, gtk_widget_get_first_child, gtk_widget_get_next_sibling
extern gtk_widget_set_visible, gtk_widget_add_controller
extern gtk_gesture_click_new, gtk_gesture_single_set_button, gtk_gesture_set_state
extern g_file_info_get_display_name, g_file_info_get_file_type, g_file_info_get_size
extern g_file_info_has_attribute, g_file_info_get_attribute_uint64
extern g_file_info_get_attribute_boolean, g_file_info_get_attribute_string
extern g_file_info_get_attribute_byte_string
extern g_date_time_new_from_unix_local, g_date_time_format, g_date_time_unref
extern g_free, g_format_size, g_utf8_casefold, g_ascii_strcasecmp
extern g_str_has_prefix, g_strdup, g_strdelimit, strrchr, strlen

%define G_FILE_TYPE_DIRECTORY 2
%define GRID 1
%define DETAILS 0
%define TILE_PX 72
%define ROW_PX 30

section .rodata
sig_setup:   db "setup",0
sig_bind:    db "bind",0
sig_unbind:  db "unbind",0
sig_pressed: db "pressed",0
cls_tile:    db "tile",0
cls_row:     db "detailrow",0
cls_name:    db "filename",0
cls_meta:    db "meta",0
attr_link:   db "standard::is-symlink",0
attr_name:   db "standard::name",0
attr_size:   db "standard::size",0
attr_mtime:  db "time::modified",0
attr_mime:   db "standard::content-type",0
ctrl_chars:  db 9,10,13,0
date_fmt:    db "%d %b %Y, %H:%M",0
dash:        db "—",0

; Rutas estáticas prestadas al inspector y a las dos vistas.
%macro icon 2
ic_%1: db "/faro/icons/",%2,".svg",0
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
mimes:
    group image, "image/"
    group video, "video/"
    group audio, "audio/"
    group code, "text/x-","application/json","application/javascript","application/xml"
    group text, "text/"
    group pdf, "application/pdf"
    group archive, "application/zip","application/x-tar","application/gzip"
    group binary, "application/x-executable","application/x-sharedlib","application/x-pie-executable"
    dd 0

section .text
; RDI = cadena, RSI = grupo, EDX = comparar prefijos MIME en vez de igualdad.
; RAX = recurso estático o NULL.
lookup:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi
    mov rbx, rsi
    mov r14d, edx
.next_group:
    movsxd r13, dword [rbx]
    test r13, r13
    jz .miss
    add r13, rbx
    add rbx, 4
.next_word:
    mov rdi, r12
    mov rsi, rbx
    test r14d, r14d
    jnz .prefix
    call g_ascii_strcasecmp wrt ..plt
    test eax, eax
    jz .hit
    jmp .advance
.prefix:
    call g_str_has_prefix wrt ..plt
    test eax, eax
    jnz .hit
.advance:
    mov rdi, rbx
    call strlen wrt ..plt
    lea rbx, [rbx + rax + 1]
    cmp byte [rbx], 0
    jne .next_word
    inc rbx
    jmp .next_group
.hit:
    mov rax, r13
    jmp .done
.miss:
    xor eax, eax
.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; const char *file_icon(GFileInfo *info).
; El nombre visible solo clasifica el icono. Nunca reconstruye la ruta real.
file_icon:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    lea rsi, [attr_link]
    call g_file_info_get_attribute_boolean wrt ..plt
    test eax, eax
    jnz .link
    mov rdi, rbx
    call g_file_info_get_file_type wrt ..plt
    mov r13d, eax
    mov rdi, rbx
    call g_file_info_get_display_name wrt ..plt
    test rax, rax
    jz .fallback
    mov rdi, rax
    cmp r13d, G_FILE_TYPE_DIRECTORY
    jne .regular
    mov rsi, -1
    call g_utf8_casefold wrt ..plt
    mov r12, rax
    mov rdi, rax
    lea rsi, [folders]
    xor edx, edx
    call lookup
    mov r13, rax
    mov rdi, r12
    call g_free wrt ..plt
    lea rax, [ic_folder]
    test r13, r13
    cmovnz rax, r13
    jmp .done
.regular:
    ; El nombre mostrado puede terminar en «(codificación no válida)».
    ; Detectar la extensión antes de esa sustitución conserva el tipo.
    mov r12, rdi
    mov rdi, rbx
    lea rsi, [attr_name]
    call g_file_info_get_attribute_byte_string wrt ..plt
    test rax, rax
    cmovz rax, r12
    mov rdi, rax
    mov esi, '.'
    call strrchr wrt ..plt
    test rax, rax
    jz .mime
    lea rdi, [rax + 1]
    lea rsi, [extensions]
    xor edx, edx
    call lookup
    test rax, rax
    jnz .done
.mime:
    mov rdi, rbx
    lea rsi, [attr_mime]
    call g_file_info_get_attribute_string wrt ..plt
    test rax, rax
    jz .fallback
    mov rdi, rax
    lea rsi, [mimes]
    mov edx, 1
    call lookup
    test rax, rax
    jnz .done
.fallback:
    lea rax, [ic_file]
    jmp .done
.link:
    lea rax, [ic_link]
.done:
    pop r13
    pop r12
    pop rbx
    ret

; void views_init(GtkGridView *grid, GtkListView *list)
views_init:
    push rbx
    push r12
    push r13
    mov r12, rdi
    mov r13, rsi
    mov edi, GRID
    call new_factory
    mov rbx, rax
    mov rdi, r12
    mov rsi, rax
    call gtk_grid_view_set_factory wrt ..plt
    mov rdi, rbx
    call g_object_unref wrt ..plt
    mov edi, DETAILS
    call new_factory
    mov rbx, rax
    mov rdi, r13
    mov rsi, rax
    call gtk_list_view_set_factory wrt ..plt
    mov rdi, rbx
    call g_object_unref wrt ..plt
    pop r13
    pop r12
    pop rbx
    ret

%macro factory_signal 2
    mov rdi, rbx
    lea rsi, [%1]
    lea rdx, [%2]
    mov ecx, r12d
    xor r8d, r8d
    xor r9d, r9d
    call g_signal_connect_data wrt ..plt
%endmacro
new_factory:
    push rbx
    push r12
    sub rsp, 8
    mov r12d, edi
    call gtk_signal_list_item_factory_new wrt ..plt
    mov rbx, rax
    factory_signal sig_setup, setup
    factory_signal sig_bind, bind_item
    factory_signal sig_unbind, unbind_item
    mov rax, rbx
    add rsp, 8
    pop r12
    pop rbx
    ret

; setup(factory, list_item, is_grid). Se construye una sola vez por celda.
setup:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rsi
    mov ebx, edx
    mov edi, ebx                    ; vertical GRID, horizontal DETAILS
    mov esi, 12
    test ebx, ebx
    jz .box
    mov esi, 8
.box:
    call gtk_box_new wrt ..plt
    mov r13, rax
    mov rdi, rax
    lea rsi, [cls_row]
    lea rcx, [cls_tile]
    test ebx, ebx
    cmovnz rsi, rcx
    call gtk_widget_add_css_class wrt ..plt
    test ebx, ebx
    jz .image
    mov rdi, r13
    mov esi, 116
    mov edx, -1
    call gtk_widget_set_size_request wrt ..plt
.image:
    call gtk_image_new wrt ..plt
    mov r14, rax
    mov rdi, rax
    mov esi, ROW_PX
    mov ecx, TILE_PX
    test ebx, ebx
    cmovnz esi, ecx
    call gtk_image_set_pixel_size wrt ..plt
    mov rdi, r13
    mov rsi, r14
    call gtk_box_append wrt ..plt

    xor edi, edi
    call gtk_label_new wrt ..plt
    mov r15, rax
    mov rdi, rax
    lea rsi, [cls_name]
    call gtk_widget_add_css_class wrt ..plt
    mov rdi, r15
    mov esi, 2                      ; PANGO_ELLIPSIZE_MIDDLE
    call gtk_label_set_ellipsize wrt ..plt
    mov rdi, r13
    mov rsi, r15
    call gtk_box_append wrt ..plt
    test ebx, ebx
    jz .details
    mov rdi, r15
    mov esi, 1
    call gtk_label_set_wrap wrt ..plt
    mov rdi, r15
    mov esi, 2                      ; PANGO_WRAP_WORD_CHAR
    call gtk_label_set_wrap_mode wrt ..plt
    mov rdi, r15
    mov esi, 2
    call gtk_label_set_lines wrt ..plt
    mov rdi, r15
    mov esi, 2                      ; GTK_JUSTIFY_CENTER
    call gtk_label_set_justify wrt ..plt
    mov rdi, r15
    mov esi, 14
    call gtk_label_set_max_width_chars wrt ..plt
    mov rdi, r15
    xorps xmm0, xmm0
    call gtk_label_set_yalign wrt ..plt
    mov rdi, r15
    mov esi, -1
    mov edx, 36
    call gtk_widget_set_size_request wrt ..plt
    jmp .gesture
.details:
    mov rdi, r15
    xorps xmm0, xmm0
    call gtk_label_set_xalign wrt ..plt
    mov rdi, r15
    mov esi, 1
    call gtk_label_set_single_line_mode wrt ..plt
    mov rdi, r15
    mov esi, 1
    call gtk_widget_set_hexpand wrt ..plt
    mov rdi, r13
    mov esi, 96
    call append_meta
    mov rdi, r13
    mov esi, 160
    call append_meta
.gesture:
    call gtk_gesture_click_new wrt ..plt
    mov r14, rax
    mov rdi, rax
    mov esi, 3                      ; botón secundario
    call gtk_gesture_single_set_button wrt ..plt
    mov rdi, r14
    lea rsi, [sig_pressed]
    lea rdx, [right_click]
    mov rcx, r12
    xor r8d, r8d
    call g_signal_connect_object wrt ..plt
    mov rdi, r13
    mov rsi, r14
    call gtk_widget_add_controller wrt ..plt
    mov rdi, r12
    mov rsi, r13
    call gtk_list_item_set_child wrt ..plt
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

append_meta:
    push rbx
    push r12
    push r13
    mov r12, rdi
    mov r13d, esi
    xor edi, edi
    call gtk_label_new wrt ..plt
    mov rbx, rax
    mov rdi, rax
    lea rsi, [cls_meta]
    call gtk_widget_add_css_class wrt ..plt
    mov rdi, rbx
    mov esi, r13d
    mov edx, -1
    call gtk_widget_set_size_request wrt ..plt
    mov rdi, rbx
    mov eax, __float32__(1.0)
    movd xmm0, eax
    call gtk_label_set_xalign wrt ..plt
    mov rdi, rbx
    mov esi, 3                      ; PANGO_ELLIPSIZE_END
    call gtk_label_set_ellipsize wrt ..plt
    mov rdi, rbx
    mov esi, 1
    call gtk_label_set_max_width_chars wrt ..plt
    mov rdi, r12
    mov rsi, rbx
    call gtk_box_append wrt ..plt
    pop r13
    pop r12
    pop rbx
    ret

; «pressed» recibe (gesture, n, x, y, list_item). Las coordenadas llegan
; por XMM0/XMM1. La posición se consulta al pulsar, nunca en setup/bind.
right_click:
    push rbx
    push r12
    push r13
    sub rsp, 16
    movsd [rsp], xmm0
    movsd [rsp + 8], xmm1
    mov rbx, rdx
    mov r13, rdi
    mov rdi, rbx
    call gtk_list_item_get_position wrt ..plt
    cmp eax, -1
    je .done
    mov r12d, eax
    mov rdi, r13
    mov esi, 1                      ; GTK_EVENT_SEQUENCE_CLAIMED
    call gtk_gesture_set_state wrt ..plt
    mov rdi, rbx
    call gtk_list_item_get_child wrt ..plt
    mov edi, r12d
    mov rsi, rax
    movsd xmm0, [rsp]
    movsd xmm1, [rsp + 8]
    call item_menu wrt ..plt
.done:
    add rsp, 16
    pop r13
    pop r12
    pop rbx
    ret

; Evitar analizar el mismo SVG en cada enlace de celda. La caché de la
; fábrica se limita a los recursos internos, nunca a miniaturas del disco.
; Se libera automáticamente al destruir la fábrica.
set_icon:
    push rbx
    push r12
    push r13
    mov rbx, rdi                    ; fábrica
    mov r12, rsi                    ; imagen
    mov r13, rdx                    ; ruta de recurso
    mov rsi, rdx
    call g_object_get_data wrt ..plt
    test rax, rax
    jz .load
    mov rdi, r12
    mov rsi, rax
    call gtk_image_set_from_paintable wrt ..plt
    jmp .done
.load:
    mov rdi, r12
    mov rsi, r13
    call gtk_image_set_from_resource wrt ..plt
    mov rdi, r12
    call gtk_image_get_storage_type wrt ..plt
    cmp eax, 3                      ; GTK_IMAGE_PAINTABLE
    jne .done
    mov rdi, r12
    call gtk_image_get_paintable wrt ..plt
    mov rdi, rax
    call g_object_ref wrt ..plt
    mov rdi, rbx
    mov rsi, r13
    mov rdx, rax
    mov rcx, [rel g_object_unref wrt ..got]
    call g_object_set_data_full wrt ..plt
.done:
    pop r13
    pop r12
    pop rbx
    ret

; bind: r12 = GFileInfo, r13 = caja, r14 = imagen, r15 = nombre.
bind_item:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 32
    mov [rsp + 16], rdi
    mov ebx, edx
    mov [rsp], rsi
    mov rdi, rsi
    call gtk_list_item_get_item wrt ..plt
    mov r12, rax
    mov rdi, [rsp]
    call gtk_list_item_get_child wrt ..plt
    mov r13, rax
    mov rdi, rax
    call gtk_widget_get_first_child wrt ..plt
    mov r14, rax
    mov rdi, rax
    call gtk_widget_get_next_sibling wrt ..plt
    mov r15, rax
    mov rdi, r12
    call g_file_info_get_display_name wrt ..plt
    mov [rsp + 8], rax
    mov rdi, [rsp]
    mov rsi, rax
    call gtk_list_item_set_accessible_label wrt ..plt
    mov rdi, r13
    mov rsi, [rsp + 8]
    call gtk_widget_set_tooltip_text wrt ..plt
    ; Los saltos en nombres de archivo no deben alterar la altura de la fila.
    mov rdi, [rsp + 8]
    call g_strdup wrt ..plt
    mov rdi, rax
    lea rsi, [ctrl_chars]
    mov edx, ' '
    call g_strdelimit wrt ..plt
    mov [rsp + 8], rax
    mov rdi, r15
    mov rsi, rax
    call gtk_label_set_text wrt ..plt
    mov rdi, [rsp + 8]
    call g_free wrt ..plt
    mov rdi, r14
    mov esi, 1
    call gtk_widget_set_visible wrt ..plt
    mov rdi, r12
    call file_icon
    mov rdi, [rsp + 16]
    mov rsi, r14
    mov rdx, rax
    call set_icon
    test ebx, ebx
    jz .details
    mov rdi, r14
    mov rsi, r12
    mov edx, TILE_PX
    xor ecx, ecx
    call faro_preview_bind wrt ..plt
    jmp .done
.details:
    mov rdi, r15
    call gtk_widget_get_next_sibling wrt ..plt
    mov r15, rax
    mov rdi, r12
    call g_file_info_get_file_type wrt ..plt
    cmp eax, G_FILE_TYPE_DIRECTORY
    je .size_unknown
    mov rdi, r12
    lea rsi, [attr_size]
    call g_file_info_has_attribute wrt ..plt
    test eax, eax
    jz .size_unknown
    mov rdi, r12
    call g_file_info_get_size wrt ..plt
    mov rdi, rax
    call g_format_size wrt ..plt
    mov rbx, rax
    mov rdi, r15
    mov rsi, rax
    call gtk_label_set_text wrt ..plt
    mov rdi, rbx
    call g_free wrt ..plt
    jmp .date
.size_unknown:
    mov rdi, r15
    lea rsi, [dash]
    call gtk_label_set_text wrt ..plt
.date:
    mov rdi, r15
    call gtk_widget_get_next_sibling wrt ..plt
    mov r15, rax
    mov rdi, r12
    lea rsi, [attr_mtime]
    call g_file_info_has_attribute wrt ..plt
    test eax, eax
    jz .date_unknown
    mov rdi, r12
    lea rsi, [attr_mtime]
    call g_file_info_get_attribute_uint64 wrt ..plt
    mov rdi, rax
    call g_date_time_new_from_unix_local wrt ..plt
    test rax, rax
    jz .date_unknown
    mov rbx, rax
    mov rdi, rax
    lea rsi, [date_fmt]
    call g_date_time_format wrt ..plt
    mov r14, rax
    mov rdi, rbx
    call g_date_time_unref wrt ..plt
    test r14, r14
    jz .date_unknown
    mov rdi, r15
    mov rsi, r14
    call gtk_label_set_text wrt ..plt
    mov rdi, r14
    call g_free wrt ..plt
    jmp .done
.date_unknown:
    mov rdi, r15
    lea rsi, [dash]
    call gtk_label_set_text wrt ..plt
.done:
    add rsp, 32
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; Soltar también la textura cuando GTK aparta una celda para reutilizarla.
unbind_item:
    push rbx
    push r12
    sub rsp, 8
    mov ebx, edx
    mov rdi, rsi
    call gtk_list_item_get_child wrt ..plt
    mov rdi, rax
    call gtk_widget_get_first_child wrt ..plt
    mov r12, rax
    test ebx, ebx
    jz .clear
    mov rdi, r12
    call faro_preview_clear wrt ..plt
.clear:
    mov rdi, r12
    call gtk_image_clear wrt ..plt
    add rsp, 8
    pop r12
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
