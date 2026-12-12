; Faro · Marcadores privados de la aplicación. Una URI local canónica por
; línea conserva los bytes de una ruta incluso si incluye LF, % o bytes
; que no son UTF-8. Los nombres de pantalla nunca se convierten en rutas.
bits 64
default rel

global favorites_init, favorites_update, favorites_toggle
extern navigate, notify_user
extern g_get_user_config_dir, g_build_filename, g_mkdir_with_parents
extern g_malloc0, g_free, g_strfreev, g_strdup, g_strcmp0
extern g_filename_to_uri, g_filename_from_uri
extern g_filename_display_basename, g_filename_display_name
extern g_string_new, g_string_append, g_string_free, g_file_set_contents_full
extern open, close, fstat, read, getuid, flock, __errno_location
extern strlen, strchr, strcmp, strncmp
extern g_signal_connect_data
extern gtk_widget_add_css_class, gtk_widget_remove_css_class
extern gtk_widget_set_hexpand, gtk_widget_set_tooltip_text
extern gtk_widget_get_first_child, gtk_box_remove, gtk_box_append, gtk_box_new
extern gtk_image_new_from_icon_name, gtk_label_new, gtk_label_set_ellipsize
extern gtk_label_set_xalign, gtk_label_set_single_line_mode, gtk_label_set_max_width_chars
extern gtk_button_new, gtk_button_new_from_icon_name
extern gtk_button_set_icon_name, gtk_button_set_child

%define MAX_FAVORITES 64
%define MAX_BYTES     1048576
%define MAX_PATH      4095
%define O_DIRECTORY   0x10000
%define O_NOFOLLOW    0x20000
%define O_CLOEXEC     0x80000
%define O_NONBLOCK    0x800
%define ENOENT        2

section .rodata
folder:         db 'faro',0
filename:       db 'favorites.v1',0
signature:      db '# Faro favorites v1',10
signature_size  equ $-signature
                db 0
lf:             db 10,0
section_label:  db 'FAVORITOS',0
section_class:  db 'section',0
place_class:    db 'place',0
active_class:   db 'active',0
remove_class:   db 'remove-favorite',0
on_icon:        db 'starred-symbolic',0
off_icon:       db 'non-starred-symbolic',0
remove_icon:    db 'window-close-symbolic',0
folder_icon:    db 'folder-symbolic',0
add_text:       db 'Añadir a favoritos  ·  Ctrl D',0
remove_text:    db 'Quitar de favoritos  ·  Ctrl D',0
remove_tip:     db 'Quitar de favoritos',0
clicked:        db 'clicked',0
read_error:     db 'No se pudieron leer los favoritos de Faro. Se conserva el archivo original.',0
write_error:    db 'No se pudieron guardar los favoritos. Revisa los permisos e inténtalo de nuevo.',0
busy_error:     db 'Otra ventana está guardando los favoritos. Inténtalo de nuevo.',0
too_many:       db 'Ya tienes 64 favoritos. Quita uno antes de añadir otra carpeta.',0

section .bss
alignb 8
sidebar:        resq 1
star:           resq 1
current:        resq 1           ; copia independiente de la ruta actual
config_dir:     resq 1
config_file:    resq 1
paths:          resq 1           ; vector NULL-terminated de cadenas propias
buttons:        resq MAX_FAVORITES

section .text
; void favorites_init(GtkBox *list, GtkButton *star)
favorites_init:
    push rbx
    mov [sidebar], rdi
    mov [star], rsi
    call g_get_user_config_dir wrt ..plt
    mov rdi, rax
    lea rsi, [folder]
    xor edx, edx
    xor eax, eax
    call g_build_filename wrt ..plt
    mov [config_dir], rax
    mov rdi, rax
    lea rsi, [filename]
    xor edx, edx
    xor eax, eax
    call g_build_filename wrt ..plt
    mov [config_file], rax
    call load
    test rax, rax
    jnz .commit
    lea rdi, [read_error]
    mov esi, 1
    call notify_user wrt ..plt
    mov edi, (MAX_FAVORITES+1)*8
    call g_malloc0 wrt ..plt
.commit:
    mov [paths], rax
    call rebuild
    pop rbx
    ret

; Solo se dibuja el estado activo. No hay E/S en el cambio de carpeta.
favorites_update:
    push rbx
    call g_strdup wrt ..plt
    mov rdi, [current]
    mov [current], rax
    call g_free wrt ..plt
    pop rbx
    jmp highlight

; Las dos ventanas de Faro que modifiquen favoritos usan un bloqueo breve
; sobre el directorio. No espera si otra ventana ya está publicando cambios.
; La lectura inicial nunca crea archivos en el perfil del usuario.
favorites_toggle:
    mov rdi, [current]
    xor esi, esi
    jmp change
remove_clicked:
    mov rdi, rsi
    mov esi, 1                  ; quitar únicamente, jamás volver a añadir
change:
    push rbx
    push r12
    push r13
    push r14
    push r15
    test rdi, rdi
    jz .out
    mov r12, rdi                ; prestada hasta rebuild
    mov r13d, esi
    mov rdi, [config_dir]
    mov esi, 0o700
    call g_mkdir_with_parents wrt ..plt
    test eax, eax
    jnz .failure
    mov rdi, [config_dir]
    mov esi, O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC
    xor eax, eax
    call open wrt ..plt
    test eax, eax
    js .failure
    mov r14d, eax
    mov edi, eax
    mov esi, 6                  ; LOCK_EX | LOCK_NB
    call flock wrt ..plt
    test eax, eax
    jnz .locked
    call load
    test rax, rax
    jz .damaged
    mov r15, rax
    xor ebx, ebx
.find:
    mov rdi, [r15+rbx*8]
    test rdi, rdi
    jz .missing
    mov rsi, r12
    call strcmp wrt ..plt
    test eax, eax
    jz .remove
    inc ebx
    jmp .find
.remove:
    mov rdi, [r15+rbx*8]
    call g_free wrt ..plt
.shift:
    mov rax, [r15+rbx*8+8]
    mov [r15+rbx*8], rax
    inc ebx
    test rax, rax
    jnz .shift
    jmp .save
.missing:
    test r13d, r13d
    jnz .commit
    cmp ebx, MAX_FAVORITES
    jae .full
    mov rdi, r12
    call g_strdup wrt ..plt
    mov [r15+rbx*8], rax
.save:
    mov rdi, r15
    call save
    test eax, eax
    jz .discard
.commit:
    mov edi, r14d
    call close wrt ..plt
    mov rbx, [paths]
    mov [paths], r15
    call rebuild
    mov rdi, rbx
    call g_strfreev wrt ..plt
    jmp .out
.discard:
    mov rdi, r15
    call g_strfreev wrt ..plt
    lea rbx, [write_error]
    jmp .release
.full:
    mov rdi, r15
    call g_strfreev wrt ..plt
    lea rbx, [too_many]
    jmp .release
.locked:
    lea rbx, [busy_error]
    jmp .release
.damaged:
    lea rbx, [read_error]
.release:
    mov edi, r14d
    call close wrt ..plt
    mov rdi, rbx
    jmp .warn
.failure:
    lea rdi, [write_error]
.warn:
    mov esi, 1
    call notify_user wrt ..plt
.out:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; char **load(void). ENOENT da un vector vacío, un error devuelve NULL.
; Se comprueba el descriptor abierto para rechazar enlaces, FIFO, ficheros
; ajenos, entradas incompletas, ubicaciones remotas y tamaños excesivos.
load:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 160                ; struct stat Linux x86-64 + temporales
    mov edi, (MAX_FAVORITES+1)*8
    call g_malloc0 wrt ..plt
    mov r12, rax
    xor r13d, r13d
    mov rdi, [config_file]
    mov esi, O_NOFOLLOW|O_CLOEXEC|O_NONBLOCK
    xor eax, eax
    call open wrt ..plt
    test eax, eax
    jns .opened
    call __errno_location wrt ..plt
    cmp dword [rax], ENOENT
    je .success
    jmp .bad
.opened:
    mov ebx, eax
    mov edi, eax
    mov rsi, rsp
    call fstat wrt ..plt
    test eax, eax
    jnz .close_bad
    mov eax, [rsp+24]
    and eax, 0xf000
    cmp eax, 0x8000
    jne .close_bad
    cmp qword [rsp+16], 1
    jne .close_bad
    call getuid wrt ..plt
    cmp eax, [rsp+28]
    jne .close_bad
    mov r14, [rsp+48]
    cmp r14, MAX_BYTES
    ja .close_bad
    cmp r14, signature_size
    jb .close_bad
    lea rdi, [r14+1]
    call g_malloc0 wrt ..plt
    mov r13, rax
    mov edi, ebx
    mov rsi, rax
    lea rdx, [r14+1]
    call read wrt ..plt
    cmp rax, r14
    jne .close_bad
    mov edi, ebx
    call close wrt ..plt
    mov rdi, r13
    call strlen wrt ..plt
    cmp rax, r14
    jne .bad
    mov rdi, r13
    lea rsi, [signature]
    mov edx, signature_size
    call strncmp wrt ..plt
    test eax, eax
    jnz .bad
    lea r14, [r13+signature_size]
    xor ebx, ebx
.line:
    cmp byte [r14], 0
    je .success
    cmp ebx, MAX_FAVORITES
    jae .bad
    mov rdi, r14
    mov esi, 10
    call strchr wrt ..plt
    test rax, rax
    jz .bad
    mov byte [rax], 0
    lea r15, [rax+1]
    mov rdi, r14
    xor esi, esi
    xor edx, edx
    call g_filename_from_uri wrt ..plt
    test rax, rax
    jz .bad
    mov [r12+rbx*8], rax
    mov rdi, rax
    call encode
    test rax, rax
    jz .bad
    mov [rsp+144], rax
    mov rdi, rax
    mov rsi, r14
    call strcmp wrt ..plt
    mov [rsp+152], eax
    mov rdi, [rsp+144]
    call g_free wrt ..plt
    cmp dword [rsp+152], 0
    jne .bad
    xor r14d, r14d
.duplicate:
    cmp r14d, ebx
    je .advance
    mov rdi, [r12+r14*8]
    mov rsi, [r12+rbx*8]
    call strcmp wrt ..plt
    test eax, eax
    jz .bad
    inc r14d
    jmp .duplicate
.advance:
    mov r14, r15
    inc ebx
    jmp .line
.close_bad:
    mov edi, ebx
    call close wrt ..plt
.bad:
    mov rdi, r12
    call g_strfreev wrt ..plt
    xor r12d, r12d
.success:
    mov rdi, r13
    call g_free wrt ..plt
    mov rax, r12
    add rsp, 160
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

encode:
    push rdi
    call strlen wrt ..plt
    pop rdi
    cmp rax, MAX_PATH
    ja .bad
    cmp byte [rdi], '/'
    jne .bad
    xor esi, esi
    xor edx, edx
    jmp g_filename_to_uri wrt ..plt
.bad:
    xor eax, eax
    ret

save:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    lea rdi, [signature]
    call g_string_new wrt ..plt
    mov r12, rax
.next:
    mov rdi, [rbx]
    test rdi, rdi
    jz .publish
    call encode
    test rax, rax
    jz .failed
    mov r13, rax
    mov rdi, r12
    mov rsi, rax
    call g_string_append wrt ..plt
    mov rdi, r13
    call g_free wrt ..plt
    mov rdi, r12
    lea rsi, [lf]
    call g_string_append wrt ..plt
    add rbx, 8
    jmp .next
.publish:
    mov rdi, [config_file]
    mov rsi, [r12]
    mov rdx, [r12+8]
    mov ecx, 3                  ; CONSISTENT | DURABLE, renombrado atómico
    mov r8d, 0o600
    xor r9d, r9d
    call g_file_set_contents_full wrt ..plt
    mov ebx, eax
    jmp .free
.failed:
    xor ebx, ebx
.free:
    mov rdi, r12
    mov esi, 1
    call g_string_free wrt ..plt
    mov eax, ebx
    pop r13
    pop r12
    pop rbx
    ret

; Reconstruye solo al inicio o después de persistir la colección.
rebuild:
    push rbx
    push r12
    push r13
    push r14
    push r15
.clear:
    mov rdi, [sidebar]
    call gtk_widget_get_first_child wrt ..plt
    test rax, rax
    jz .title
    mov rsi, rax
    mov rdi, [sidebar]
    call gtk_box_remove wrt ..plt
    jmp .clear
.title:
    mov r12, [paths]
    cmp qword [r12], 0
    je .out
    lea rdi, [section_label]
    call gtk_label_new wrt ..plt
    mov rbx, rax
    mov rdi, rax
    lea rsi, [section_class]
    call gtk_widget_add_css_class wrt ..plt
    mov rdi, rbx
    pxor xmm0, xmm0
    call gtk_label_set_xalign wrt ..plt
    mov rdi, [sidebar]
    mov rsi, rbx
    call gtk_box_append wrt ..plt
    xor ebx, ebx
.row:
    mov rdi, [r12+rbx*8]
    test rdi, rdi
    jz .out
    xor edi, edi
    xor esi, esi
    call gtk_box_new wrt ..plt
    mov r13, rax
    mov rdi, [sidebar]
    mov rsi, rax
    call gtk_box_append wrt ..plt
    call gtk_button_new wrt ..plt
    mov r14, rax
    lea rdx, [buttons]
    mov [rdx+rbx*8], rax
    mov rdi, rax
    lea rsi, [place_class]
    call gtk_widget_add_css_class wrt ..plt
    mov rdi, r14
    mov esi, 1
    call gtk_widget_set_hexpand wrt ..plt
    mov rdi, r13
    mov rsi, r14
    call gtk_box_append wrt ..plt
    xor edi, edi
    mov esi, 11
    call gtk_box_new wrt ..plt
    mov r15, rax
    mov rdi, r14
    mov rsi, rax
    call gtk_button_set_child wrt ..plt
    lea rdi, [folder_icon]
    call gtk_image_new_from_icon_name wrt ..plt
    mov rdi, r15
    mov rsi, rax
    call gtk_box_append wrt ..plt
    mov rdi, [r12+rbx*8]
    call g_filename_display_basename wrt ..plt
    push rax
    sub rsp, 8
    mov rdi, rax
    call gtk_label_new wrt ..plt
    mov rdi, r15
    mov rsi, rax
    mov r15, rax
    call gtk_box_append wrt ..plt
    add rsp, 8
    pop rdi
    call g_free wrt ..plt
    mov rdi, r15
    mov esi, 2
    call gtk_label_set_ellipsize wrt ..plt
    mov rdi, r15
    mov esi, 1
    call gtk_label_set_single_line_mode wrt ..plt
    mov rdi, r15
    mov esi, 12
    call gtk_label_set_max_width_chars wrt ..plt
    mov rdi, [r12+rbx*8]
    call g_filename_display_name wrt ..plt
    mov r15, rax
    mov rdi, r14
    mov rsi, rax
    call gtk_widget_set_tooltip_text wrt ..plt
    mov rdi, r15
    call g_free wrt ..plt
    mov rdi, r14
    lea rdx, [open_clicked]
    call .connect
    lea rdi, [remove_icon]
    call gtk_button_new_from_icon_name wrt ..plt
    mov r14, rax
    mov rdi, r13
    mov rsi, r14
    call gtk_box_append wrt ..plt
    mov rdi, r14
    lea rsi, [remove_class]
    call gtk_widget_add_css_class wrt ..plt
    mov rdi, r14
    lea rsi, [remove_tip]
    call gtk_widget_set_tooltip_text wrt ..plt
    mov rdi, r14
    lea rdx, [remove_clicked]
    call .connect
    inc ebx
    jmp .row
.out:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    jmp highlight
.connect:
    lea rsi, [clicked]
    mov rcx, [r12+rbx*8]
    xor r8d, r8d
    xor r9d, r9d
    jmp g_signal_connect_data wrt ..plt

open_clicked:
    mov rdi, rsi
    jmp navigate wrt ..plt

highlight:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, [paths]
    lea r13, [buttons]
    xor ebx, ebx
    xor r14d, r14d
.next:
    mov rdi, [r12+rbx*8]
    test rdi, rdi
    jz .icon
    mov rsi, [current]
    call g_strcmp0 wrt ..plt
    mov rdi, [r13+rbx*8]
    lea rsi, [active_class]
    test eax, eax
    jnz .normal
    mov r14d, 1
    call gtk_widget_add_css_class wrt ..plt
    jmp .advance
.normal:
    call gtk_widget_remove_css_class wrt ..plt
.advance:
    inc ebx
    jmp .next
.icon:
    mov rdi, [star]
    lea rsi, [active_class]
    test r14d, r14d
    jz .off
    call gtk_widget_add_css_class wrt ..plt
    lea rsi, [on_icon]
    lea r15, [remove_text]
    jmp .apply
.off:
    call gtk_widget_remove_css_class wrt ..plt
    lea rsi, [off_icon]
    lea r15, [add_text]
.apply:
    mov rdi, [star]
    call gtk_button_set_icon_name wrt ..plt
    mov rdi, [star]
    mov rsi, r15
    call gtk_widget_set_tooltip_text wrt ..plt
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
