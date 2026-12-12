; Faro — panel de detalles. Los metadatos proceden del GFileInfo del modelo:
; ni stat ni enumeraciones recursivas en el hilo de GTK.
bits 64
default rel

global inspector_init, inspector_update
extern fm_path, fm_selection, model_count, model_first
extern file_icon, faro_preview_bind, faro_preview_clear
extern gtk_box_new, gtk_box_append, gtk_separator_new
extern gtk_image_new, gtk_image_set_pixel_size, gtk_image_set_from_resource
extern gtk_label_new, gtk_label_set_text, gtk_label_set_xalign
extern gtk_label_set_justify, gtk_label_set_wrap, gtk_label_set_wrap_mode
extern gtk_label_set_lines, gtk_label_set_max_width_chars, gtk_label_set_ellipsize
extern gtk_widget_add_css_class, gtk_widget_set_visible, gtk_widget_get_parent
extern gtk_widget_set_margin_top, gtk_widget_set_margin_bottom
extern gtk_widget_set_tooltip_text, gtk_widget_set_halign
extern gtk_selection_model_get_selection, gtk_bitset_unref
extern gtk_bitset_iter_init_first, gtk_bitset_iter_next
extern g_list_model_get_n_items, g_list_model_get_item
extern g_file_info_get_display_name, g_file_info_get_file_type
extern g_file_info_get_content_type, g_file_info_get_size
extern g_file_info_get_is_symlink, g_file_info_get_modification_date_time
extern g_file_info_get_symlink_target
extern g_file_info_has_attribute, g_file_info_get_attribute_uint32
extern g_date_time_format, g_date_time_unref, g_date_time_to_local
extern g_filename_display_name, g_filename_display_basename
extern g_get_home_dir, g_strcmp0, g_str_has_prefix
extern g_free, g_object_unref, g_strdup_printf, g_format_size

section .rodata
css_image:      db "inspect-image",0
css_preview:    db "inspect-text",0
css_title:      db "inspect-title",0
css_kind:       db "inspect-kind",0
css_key:        db "inspect-key",0
css_value:      db "inspect-value",0
k_content:      db "Contenido",0
k_size:         db "Tamaño",0
k_time:         db "Modificado",0
k_mode:         db "Permisos",0
k_path:         db "Ubicación",0
k_target:       db "Destino del enlace",0
k_files:        db "Archivos regulares",0
k_dirs:         db "Carpetas",0
k_other:        db "Enlaces y otros",0
k_total:        db "Tamaño de los archivos",0
folder_svg:     db "/faro/icons/folder.svg",0
home_svg:       db "/faro/icons/folder-home.svg",0
current_text:   db "Carpeta actual",0
folder_text:    db "Carpeta",0
file_text:      db "Archivo",0
link_text:      db "Enlace simbólico",0
many_text:      db "Selección múltiple",0
one_visible:    db "1 elemento visible",0
n_visible:      db "%u elementos visibles",0
n_items:        db "%u elementos",0
n_decimal:      db "%u",0
date_format:    db "%d/%m/%Y · %H:%M",0
image_prefix:   db "image/",0
mode_attr:      db "unix::mode",0
target_attr:    db "standard::symlink-target",0
time_attr:      db "time::modified",0
mode_format:    db "%s  ·  %04o",0
mode_letters:   db "rwxrwxrwx"
empty:          db 0

section .bss
align 8
photo:      resq 1
extract:    resq 1
title:      resq 1
kind:       resq 1
; Grupo de campos opcionales. Cada etiqueta es hija de una caja clave/valor.
fields:
content:    resq 1
files:      resq 1
dirs:       resq 1
others:     resq 1
total:      resq 1
size:       resq 1
modified:   resq 1
mode:       resq 1
target:     resq 1
location:   resq 1
fields_end:

section .text

; GtkLabel *new_label (GtkBox *padre, char *clase, bool centrada, int líneas)
; El ancho máximo acota el tamaño natural. El ajuste por caracteres permite
; rutas largas sin espacios y datos de texto con líneas muy extensas.
new_label:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi
    mov r13, rsi
    mov r14d, edx
    mov r15d, ecx
    xor edi, edi
    call gtk_label_new wrt ..plt
    mov rbx, rax
    mov rdi, rbx
    mov rsi, r13
    call gtk_widget_add_css_class wrt ..plt
    test r14d, r14d
    jz .left
    mov rdi, rbx
    mov esi, 2                      ; GTK_JUSTIFY_CENTER
    call gtk_label_set_justify wrt ..plt
    jmp .wrap
.left:
    mov rdi, rbx
    pxor xmm0, xmm0
    call gtk_label_set_xalign wrt ..plt
.wrap:
    mov rdi, rbx
    mov esi, 1
    call gtk_label_set_wrap wrt ..plt
    mov rdi, rbx
    mov esi, 2                      ; PANGO_WRAP_WORD_CHAR
    call gtk_label_set_wrap_mode wrt ..plt
    mov rdi, rbx
    mov esi, 3                      ; PANGO_ELLIPSIZE_END
    call gtk_label_set_ellipsize wrt ..plt
    mov rdi, rbx
    mov esi, 20
    call gtk_label_set_max_width_chars wrt ..plt
    mov rdi, rbx
    mov esi, r15d
    call gtk_label_set_lines wrt ..plt
    mov rdi, r12
    mov rsi, rbx
    call gtk_box_append wrt ..plt
    mov rax, rbx
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; GtkLabel *field_new (GtkBox *panel, const char *clave, int líneas)
field_new:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov r12, rsi
    mov r13d, edx
    mov edi, 1
    mov esi, 2
    call gtk_box_new wrt ..plt
    mov rdi, rbx
    mov rsi, rax
    mov rbx, rax
    call gtk_box_append wrt ..plt
    mov rdi, rbx
    mov esi, 12
    call gtk_widget_set_margin_top wrt ..plt
    mov rdi, rbx
    xor esi, esi
    call gtk_widget_set_visible wrt ..plt
    mov rdi, rbx
    lea rsi, [css_key]
    xor edx, edx
    mov ecx, 1
    call new_label
    mov rdi, rax
    mov rsi, r12
    call gtk_label_set_text wrt ..plt
    mov rdi, rbx
    lea rsi, [css_value]
    xor edx, edx
    mov ecx, r13d
    call new_label
    pop r13
    pop r12
    pop rbx
    ret

%macro field 3
    mov rdi, rbx
    lea rsi, [%2]
    mov edx, %3
    call field_new
    mov [%1], rax
%endmacro

; void inspector_init (GtkBox *container)
inspector_init:
    push rbx
    mov rbx, rdi
    call gtk_image_new wrt ..plt
    mov [photo], rax
    mov rdi, rax
    lea rsi, [css_image]
    call gtk_widget_add_css_class wrt ..plt
    mov rdi, [photo]
    mov esi, 3                      ; GTK_ALIGN_CENTER
    call gtk_widget_set_halign wrt ..plt
    mov rdi, rbx
    mov rsi, [photo]
    call gtk_box_append wrt ..plt

    mov rdi, rbx
    lea rsi, [css_preview]
    xor edx, edx
    mov ecx, 12
    call new_label
    mov [extract], rax
    mov rdi, rax
    xor esi, esi
    call gtk_widget_set_visible wrt ..plt
    mov rdi, rbx
    lea rsi, [css_title]
    mov edx, 1
    mov ecx, 2
    call new_label
    mov [title], rax
    mov rdi, rax
    mov esi, 9
    call gtk_widget_set_margin_top wrt ..plt
    mov rdi, rbx
    lea rsi, [css_kind]
    mov edx, 1
    mov ecx, 2
    call new_label
    mov [kind], rax
    mov rdi, rax
    mov esi, 4
    call gtk_widget_set_margin_top wrt ..plt
    mov rdi, [kind]
    mov esi, 17
    call gtk_widget_set_margin_bottom wrt ..plt
    xor edi, edi
    call gtk_separator_new wrt ..plt
    mov rdi, rbx
    mov rsi, rax
    call gtk_box_append wrt ..plt
    field content,  k_content, 2
    field files,    k_files,   1
    field dirs,     k_dirs,    1
    field others,   k_other,   1
    field total,    k_total,   2
    field size,     k_size,    2
    field modified, k_time,    2
    field mode,     k_mode,    1
    field target,   k_target,  4
    field location, k_path,    4
    mov rdi, [location]
    mov esi, 2                      ; conservar principio y final de la ruta
    call gtk_label_set_ellipsize wrt ..plt
    pop rbx
    ret

; Todos los textos, incluidos los nombres con '<' y '&', usan texto plano.
set_title:
    push rbx
    mov rbx, rdi
    mov rsi, rdi
    mov rdi, [title]
    call gtk_label_set_text wrt ..plt
    mov rdi, [title]
    mov rsi, rbx
    pop rbx
    jmp gtk_widget_set_tooltip_text wrt ..plt

; field_set (GtkLabel *value, const char *borrowed)
field_set:
    push rbx
    mov rbx, rdi
    call gtk_label_set_text wrt ..plt
    mov rdi, rbx
    call gtk_widget_get_parent wrt ..plt
    mov rdi, rax
    mov esi, 1
    pop rbx
    jmp gtk_widget_set_visible wrt ..plt

; field_take (GtkLabel *value, char *owned)
field_take:
    push rbx
    mov rbx, rsi
    call field_set
    mov rdi, rbx
    pop rbx
    jmp g_free wrt ..plt

; void inspector_update (void)
inspector_update:
    cmp qword [photo], 0
    je .done
    push rbx
    mov rdi, [photo]
    call faro_preview_clear wrt ..plt
    mov rdi, [photo]
    mov esi, 1
    call gtk_widget_set_visible wrt ..plt
    mov rdi, [photo]
    mov esi, 126
    call gtk_image_set_pixel_size wrt ..plt
    mov rdi, [extract]
    xor esi, esi
    call gtk_widget_set_visible wrt ..plt
    mov rdi, [extract]
    lea rsi, [empty]
    call gtk_label_set_text wrt ..plt
    lea rbx, [fields]
.reset:
    mov rdi, [rbx]
    call gtk_widget_get_parent wrt ..plt
    mov rdi, rax
    xor esi, esi
    call gtk_widget_set_visible wrt ..plt
    add rbx, 8
    lea rax, [fields_end]
    cmp rbx, rax
    jb .reset
    cmp qword [fm_path], 0
    je .exit
    cmp qword [fm_selection], 0
    je .exit
    mov rdi, [fm_path]
    call g_filename_display_name wrt ..plt
    mov rbx, rax
    mov rdi, [location]
    mov rsi, rax
    call gtk_widget_set_tooltip_text wrt ..plt
    mov rdi, [location]
    mov rsi, rbx
    call field_take
    call model_count wrt ..plt
    cmp eax, 1
    jb .directory
    ja .many
    call model_first wrt ..plt
    test rax, rax
    jz .directory
    mov rdi, rax
    call show_item
    jmp .exit
.directory:
    call show_directory
    jmp .exit
.many:
    mov edi, eax
    call show_multiple
.exit:
    pop rbx
.done:
    ret

show_directory:
    push rbx
    call g_get_home_dir wrt ..plt
    mov rsi, rax
    mov rdi, [fm_path]
    call g_strcmp0 wrt ..plt
    lea rsi, [folder_svg]
    lea rcx, [home_svg]
    test eax, eax
    cmovz rsi, rcx
    mov rdi, [photo]
    call gtk_image_set_from_resource wrt ..plt
    mov rdi, [fm_path]
    call g_filename_display_basename wrt ..plt
    mov rbx, rax
    mov rdi, rax
    call set_title
    mov rdi, rbx
    call g_free wrt ..plt
    mov rdi, [kind]
    lea rsi, [current_text]
    call gtk_label_set_text wrt ..plt
    mov rdi, [fm_selection]
    call g_list_model_get_n_items wrt ..plt
    cmp eax, 1
    jne .plural
    mov rdi, [content]
    lea rsi, [one_visible]
    pop rbx
    jmp field_set
.plural:
    mov esi, eax
    lea rdi, [n_visible]
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov rdi, [content]
    mov rsi, rax
    pop rbx
    jmp field_take

; show_item consume la referencia entregada por model_first.
show_item:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    call file_icon wrt ..plt
    mov rdi, [photo]
    mov rsi, rax
    call gtk_image_set_from_resource wrt ..plt
    mov rdi, rbx
    call g_file_info_get_display_name wrt ..plt
    mov rdi, rax
    call set_title
    mov rdi, rbx
    call g_file_info_get_is_symlink wrt ..plt
    test eax, eax
    jnz .link
    mov rdi, rbx
    call g_file_info_get_file_type wrt ..plt
    lea rsi, [folder_text]
    cmp eax, 2
    je .type
    lea rsi, [file_text]
    cmp eax, 1
    jne .type
    mov rdi, rbx
    call g_file_info_get_size wrt ..plt
    mov rdi, rax
    call g_format_size wrt ..plt
    mov rsi, rax
    mov rdi, [size]
    call field_take
    mov rdi, rbx
    call g_file_info_get_content_type wrt ..plt
    mov r12, rax
    test rax, rax
    jz .preview
    mov rdi, rax
    lea rsi, [image_prefix]
    call g_str_has_prefix wrt ..plt
    test eax, eax
    jz .preview
    mov rdi, [photo]
    mov esi, 210
    call gtk_image_set_pixel_size wrt ..plt
.preview:
    mov rdi, [photo]
    mov rsi, rbx
    mov edx, 210
    mov rcx, [extract]
    call faro_preview_bind wrt ..plt
    lea rsi, [file_text]
    test r12, r12
    cmovnz rsi, r12                 ; MIME exacto del archivo
.type:
    mov rdi, [kind]
    call gtk_label_set_text wrt ..plt
    mov rdi, rbx
    lea rsi, [time_attr]
    call g_file_info_has_attribute wrt ..plt
    test eax, eax
    jz .mode
    mov rdi, rbx
    call g_file_info_get_modification_date_time wrt ..plt
    test rax, rax
    jz .mode
    ; GIO entrega UTC. La lista y este panel muestran la hora del equipo.
    mov r12, rax
    mov rdi, rax
    call g_date_time_to_local wrt ..plt
    mov r13, rax
    mov rdi, r12
    call g_date_time_unref wrt ..plt
    test r13, r13
    jz .mode
    mov r12, r13
    mov rdi, r13
    lea rsi, [date_format]
    call g_date_time_format wrt ..plt
    mov r13, rax
    mov rdi, r12
    call g_date_time_unref wrt ..plt
    test r13, r13
    jz .mode
    mov rsi, r13
    mov rdi, [modified]
    call field_take
.mode:
    mov rdi, rbx
    lea rsi, [mode_attr]
    call g_file_info_has_attribute wrt ..plt
    test eax, eax
    jz .release
    mov rdi, rbx
    lea rsi, [mode_attr]
    call g_file_info_get_attribute_uint32 wrt ..plt
    mov edi, eax
    call show_mode
    jmp .release
.link:
    ; Fecha, tamaño y permisos pueden describir al destino en vez del enlace.
    mov rdi, [kind]
    lea rsi, [link_text]
    call gtk_label_set_text wrt ..plt
    mov rdi, rbx
    lea rsi, [target_attr]
    call g_file_info_has_attribute wrt ..plt
    test eax, eax
    jz .release
    mov rdi, rbx
    call g_file_info_get_symlink_target wrt ..plt
    test rax, rax
    jz .release
    mov rdi, rax
    call g_filename_display_name wrt ..plt
    mov r12, rax
    mov rdi, [target]
    mov rsi, rax
    call gtk_widget_set_tooltip_text wrt ..plt
    mov rdi, [target]
    mov rsi, r12
    call field_take
.release:
    mov rdi, rbx
    pop r13
    pop r12
    pop rbx
    jmp g_object_unref wrt ..plt

; Máscara POSIX, incluidos setuid, setgid y sticky.
show_mode:
    sub rsp, 24
    mov edx, edi
    and edx, 0o7777
    xor ecx, ecx
    mov esi, 0o400
    lea r8, [mode_letters]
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
    lea rdi, [mode_format]
    mov rsi, rsp
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov rdi, [mode]
    mov rsi, rax
    add rsp, 24
    jmp field_take

; Resumir sólo los elementos seleccionados. No se siguen enlaces ni se
; contabiliza el tamaño ficticio de un directorio como tamaño de su contenido.
show_multiple:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 112                    ; GtkBitsetIter (80), índice, contadores
    mov r12d, edi
    mov rdi, [photo]
    lea rsi, [folder_svg]
    call gtk_image_set_from_resource wrt ..plt
    lea rdi, [n_items]
    mov esi, r12d
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov rbx, rax
    mov rdi, rax
    call set_title
    mov rdi, rbx
    call g_free wrt ..plt
    mov rdi, [kind]
    lea rsi, [many_text]
    call gtk_label_set_text wrt ..plt
    cmp r12d, 4096                   ; Ctrl+A sobre directorios masivos
    ja .end
    mov rdi, [fm_selection]
    call gtk_selection_model_get_selection wrt ..plt
    mov r12, rax
    xor r13d, r13d                  ; archivos
    xor r14d, r14d                  ; carpetas
    xor r15d, r15d                  ; bytes
    mov dword [rsp+84], 0           ; enlaces + otros
    mov rdi, rsp
    mov rsi, r12
    lea rdx, [rsp+80]
    call gtk_bitset_iter_init_first wrt ..plt
    test eax, eax
    jz .finish
.item:
    mov rdi, [fm_selection]
    mov esi, [rsp+80]
    call g_list_model_get_item wrt ..plt
    mov rbx, rax
    test rax, rax
    jz .next
    mov rdi, rbx
    call g_file_info_get_is_symlink wrt ..plt
    test eax, eax
    jnz .other
    mov rdi, rbx
    call g_file_info_get_file_type wrt ..plt
    cmp eax, 2
    je .folder
    cmp eax, 1
    jne .other
    inc r13d
    mov rdi, rbx
    call g_file_info_get_size wrt ..plt
    add r15, rax
    jnc .release
    mov r15, -1                     ; no mostrar un total con desbordamiento
    jmp .release
.folder:
    inc r14d
    jmp .release
.other:
    inc dword [rsp+84]
.release:
    mov rdi, rbx
    call g_object_unref wrt ..plt
.next:
    mov rdi, rsp
    lea rsi, [rsp+80]
    call gtk_bitset_iter_next wrt ..plt
    test eax, eax
    jnz .item
.finish:
    mov rdi, r12
    call gtk_bitset_unref wrt ..plt
%macro count_field 2
    mov esi, %2
    test esi, esi
    jz %%skip
    lea rdi, [n_decimal]
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov rdi, [%1]
    mov rsi, rax
    call field_take
%%skip:
%endmacro
    count_field files, r13d
    count_field dirs, r14d
    count_field others, [rsp+84]
    test r13d, r13d
    jz .end
    cmp r15, -1
    je .end
    mov rdi, r15
    call g_format_size wrt ..plt
    mov rsi, rax
    mov rdi, [total]
    call field_take
.end:
    add rsp, 112
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
