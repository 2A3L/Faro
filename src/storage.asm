; Faro · Volúmenes locales y espacio de la carpeta actual. Linux x86-64 SysV.
; GTK y las devoluciones de GIO se ejecutan en el contexto principal.
bits 64
default rel

global storage_init, storage_update
extern navigate
extern g_volume_monitor_get, g_volume_monitor_get_mounts
extern g_mount_is_shadowed, g_mount_get_root, g_mount_get_name, g_mount_get_symbolic_icon
extern g_object_get_data, g_object_set_data_full, g_object_unref, g_list_free_full
extern g_object_add_weak_pointer, g_object_remove_weak_pointer
extern g_signal_connect_object, g_signal_connect_data
extern g_file_is_native, g_file_get_path, g_file_new_for_path, g_filename_display_name
extern g_get_home_dir, strcmp, g_free, g_format_size, g_strdup, g_strdup_printf
extern g_cancellable_new, g_cancellable_cancel
extern g_file_query_filesystem_info_async, g_file_query_filesystem_info_finish
extern g_file_info_get_attribute_uint64, g_file_info_has_attribute
extern gtk_widget_get_first_child, gtk_box_remove, gtk_box_append, gtk_box_new
extern gtk_widget_get_next_sibling, gtk_widget_remove_css_class
extern gtk_button_new, gtk_button_set_child, gtk_widget_add_css_class
extern gtk_image_new_from_gicon, gtk_image_set_pixel_size
extern gtk_label_new, gtk_label_set_text, gtk_label_set_ellipsize, gtk_label_set_xalign
extern gtk_label_set_single_line_mode, gtk_label_set_max_width_chars
extern gtk_widget_set_hexpand, gtk_widget_set_tooltip_text, gtk_progress_bar_set_fraction

section .rodata
monitor_key: db 'faro-volume-monitor',0
path_key:    db 'faro-mount-path',0
added:       db 'mount-added',0
removed:     db 'mount-removed',0
changed:     db 'mount-changed',0
clicked:     db 'clicked',0
place:       db 'place',0
active:      db 'active',0
attrs:       db 'filesystem::size,filesystem::free',0
size_key:    db 'filesystem::size',0
free_key:    db 'filesystem::free',0
space_fmt:   db '%s libres de %s',0
checking:    db 'Consultando espacio…',0
unavailable: db 'Espacio no disponible',0

section .bss
align 8
bar:         resq 1                  ; referencias débiles a los widgets
status:      resq 1
mount_box:   resq 1
pending:     resq 1                  ; el callback conserva el GCancellable

section .text

; void storage_init(GtkBox *mounts, GtkProgressBar *usage, GtkLabel *freeSpace)
storage_init:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    call cancel_query
    lea rdi, [mount_box]
    mov rsi, rbx
    call weak_widget
    lea rdi, [bar]
    mov rsi, r12
    call weak_widget
    lea rdi, [status]
    mov rsi, r13
    call weak_widget

    mov rdi, rbx
    lea rsi, [monitor_key]
    call g_object_get_data wrt ..plt
    mov r12, rax
    test rax, rax
    jnz .refresh
    call g_volume_monitor_get wrt ..plt
    mov r12, rax
    ; La caja posee el monitor. Al desaparecer, se desconectan sus señales.
    mov rdi, rbx
    lea rsi, [monitor_key]
    mov rdx, r12
    mov rcx, [rel g_object_unref wrt ..got]
    call g_object_set_data_full wrt ..plt
    lea rsi, [added]
    call .connect
    lea rsi, [removed]
    call .connect
    lea rsi, [changed]
    call .connect
.refresh:
    mov rdi, r12
    mov rdx, rbx
    pop r13
    pop r12
    pop rbx
    jmp refresh_mounts
.connect:
    mov rdi, r12
    lea rdx, [refresh_mounts]
    mov rcx, rbx
    xor r8d, r8d
    jmp g_signal_connect_object wrt ..plt

weak_widget:
    cmp qword [rdi], 0
    jz .attach
    push rdi
    push rsi
    sub rsp, 8
    mov rsi, rdi
    mov rdi, [rdi]
    call g_object_remove_weak_pointer wrt ..plt
    add rsp, 8
    pop rsi
    pop rdi
.attach:
    mov [rdi], rsi
    xchg rdi, rsi
    jmp g_object_add_weak_pointer wrt ..plt

; (GVolumeMonitor *monitor, GMount *cambio, GtkBox *mounts)
refresh_mounts:
    push rbx
    push r12
    push r13
    mov r12, rdx
    call g_volume_monitor_get_mounts wrt ..plt
    mov r13, rax
.clear:
    mov rdi, r12
    call gtk_widget_get_first_child wrt ..plt
    test rax, rax
    jz .ready
    mov rsi, rax
    mov rdi, r12
    call gtk_box_remove wrt ..plt
    jmp .clear
.ready:
    mov rbx, r13
.loop:
    test rbx, rbx
    jz .done
    mov rdi, [rbx]
    mov rsi, r12
    call add_mount
    mov rbx, [rbx + 8]               ; GList.next
    jmp .loop
.done:
    mov rdi, r12
    call highlight_mount
    mov rdi, r13
    mov rsi, [rel g_object_unref wrt ..got]
    pop r13
    pop r12
    pop rbx
    jmp g_list_free_full wrt ..plt

add_mount:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov rbx, rdi                     ; GMount
    mov r12, rsi                     ; caja lateral
    call g_mount_is_shadowed wrt ..plt
    test eax, eax
    jnz .done
    mov rdi, rbx
    call g_mount_get_root wrt ..plt
    mov r14, rax
    xor r13d, r13d
    mov rdi, r14
    call g_file_is_native wrt ..plt
    test eax, eax
    jz .release_root
    mov rdi, r14
    call g_file_get_path wrt ..plt
    mov r13, rax
.release_root:
    mov rdi, r14
    call g_object_unref wrt ..plt
    test r13, r13
    jz .done
    cmp word [r13], '/'              ; '/' y terminador
    je .skip
    call g_get_home_dir wrt ..plt
    mov rsi, rax
    mov rdi, r13
    call strcmp wrt ..plt
    test eax, eax
    jz .skip

    xor edi, edi                     ; GTK_ORIENTATION_HORIZONTAL
    mov esi, 11
    call gtk_box_new wrt ..plt
    mov r14, rax
    mov rdi, rbx
    call g_mount_get_symbolic_icon wrt ..plt
    mov r15, rax
    mov rdi, rax
    call gtk_image_new_from_gicon wrt ..plt
    mov rdi, r14
    mov rsi, rax
    call gtk_box_append wrt ..plt
    mov rdi, r15
    call g_object_unref wrt ..plt
    mov rdi, r14
    call gtk_widget_get_first_child wrt ..plt
    mov rdi, rax
    mov esi, 16
    call gtk_image_set_pixel_size wrt ..plt

    mov rdi, rbx
    call g_mount_get_name wrt ..plt
    mov r15, rax
    mov rdi, rax
    call gtk_label_new wrt ..plt
    mov rbx, rax
    mov rdi, r15
    call g_free wrt ..plt
    mov rdi, rbx
    mov esi, 1
    call gtk_label_set_single_line_mode wrt ..plt
    mov rdi, rbx
    mov esi, 3                       ; PANGO_ELLIPSIZE_END
    call gtk_label_set_ellipsize wrt ..plt
    mov rdi, rbx
    mov esi, 13
    call gtk_label_set_max_width_chars wrt ..plt
    mov rdi, rbx
    pxor xmm0, xmm0
    call gtk_label_set_xalign wrt ..plt
    mov rdi, rbx
    mov esi, 1
    call gtk_widget_set_hexpand wrt ..plt
    mov rdi, r14
    mov rsi, rbx
    call gtk_box_append wrt ..plt
    call gtk_button_new wrt ..plt
    mov rbx, rax
    mov rdi, rbx
    mov rsi, r14
    call gtk_button_set_child wrt ..plt
    mov rdi, rbx
    lea rsi, [place]
    call gtk_widget_add_css_class wrt ..plt
    ; Solo el tooltip convierte los bytes de la ruta a UTF-8.
    mov rdi, r13
    call g_filename_display_name wrt ..plt
    mov r15, rax
    mov rdi, rbx
    mov rsi, rax
    call gtk_widget_set_tooltip_text wrt ..plt
    mov rdi, r15
    call g_free wrt ..plt
    mov rdi, rbx
    lea rsi, [path_key]
    mov rdx, r13                     ; el botón conserva la ruta original
    mov rcx, [rel g_free wrt ..got]
    call g_object_set_data_full wrt ..plt
    mov rdi, rbx
    lea rsi, [clicked]
    lea rdx, [on_click]
    mov rcx, r13
    xor r8d, r8d
    xor r9d, r9d
    call g_signal_connect_data wrt ..plt
    mov rdi, r12
    mov rsi, rbx
    call gtk_box_append wrt ..plt
    jmp .done
.skip:
    mov rdi, r13
    call g_free wrt ..plt
.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

on_click:
    mov rdi, rsi
    jmp navigate wrt ..plt

; Compara las rutas originales. Funciona también si se reconstruye la lista
; por un cambio de montajes mientras permanece abierta la misma carpeta.
highlight_mount:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    lea rsi, [path_key]
    call g_object_get_data wrt ..plt
    mov r12, rax
    mov rdi, rbx
    call gtk_widget_get_first_child wrt ..plt
.loop:
    test rax, rax
    jz .done
    mov rbx, rax
    test r12, r12
    jz .off
    mov rdi, rbx
    lea rsi, [path_key]
    call g_object_get_data wrt ..plt
    mov rdi, rax
    mov rsi, r12
    call strcmp wrt ..plt
    test eax, eax
    jnz .off
    mov rdi, rbx
    lea rsi, [active]
    call gtk_widget_add_css_class wrt ..plt
    jmp .next
.off:
    mov rdi, rbx
    lea rsi, [active]
    call gtk_widget_remove_css_class wrt ..plt
.next:
    mov rdi, rbx
    call gtk_widget_get_next_sibling wrt ..plt
    jmp .loop
.done:
    pop r13
    pop r12
    pop rbx
    ret

cancel_query:
    mov rdi, [pending]
    test rdi, rdi
    jz .done
    mov qword [pending], 0
    jmp g_cancellable_cancel wrt ..plt
.done:
    ret

; void storage_update(const char *path). No se retiene el puntero de entrada.
storage_update:
    push rbx
    mov rbx, rdi
    call cancel_query
    cmp qword [bar], 0
    je .done
    cmp qword [status], 0
    je .done
    cmp qword [mount_box], 0
    je .query
    mov rdi, rbx
    call g_strdup wrt ..plt
    mov rdi, [mount_box]
    lea rsi, [path_key]
    mov rdx, rax
    mov rcx, [rel g_free wrt ..got]
    call g_object_set_data_full wrt ..plt
    mov rdi, [mount_box]
    call highlight_mount
.query:
    test rbx, rbx
    jz .invalid
    cmp byte [rbx], 0
    je .invalid
    mov rdi, rbx
    call g_file_new_for_path wrt ..plt
    mov rbx, rax
    lea rdi, [checking]
    pxor xmm0, xmm0
    call show_space
    call g_cancellable_new wrt ..plt
    mov [pending], rax
    mov rdi, rbx
    lea rsi, [attrs]
    xor edx, edx                     ; G_PRIORITY_DEFAULT
    mov rcx, rax
    lea r8, [space_ready]
    mov r9, rax
    call g_file_query_filesystem_info_async wrt ..plt
    mov rdi, rbx
    call g_object_unref wrt ..plt
    jmp .done
.invalid:
    lea rdi, [unavailable]
    pxor xmm0, xmm0
    call show_space
.done:
    pop rbx
    ret

; (GFile *file, GAsyncResult *result, GCancellable *ticket)
; Incluso en cancelación, cada petición consume su resultado y libera su ticket.
space_ready:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rdx
    xor edx, edx
    call g_file_query_filesystem_info_finish wrt ..plt
    mov rbx, rax
    cmp r12, [pending]
    jne .done
    mov qword [pending], 0
    cmp qword [bar], 0
    je .done
    cmp qword [status], 0
    je .done
    test rbx, rbx
    jz .invalid
    mov rdi, rbx
    lea rsi, [free_key]
    call g_file_info_has_attribute wrt ..plt
    test eax, eax
    jz .invalid
    mov rdi, rbx
    lea rsi, [size_key]
    call g_file_info_get_attribute_uint64 wrt ..plt
    test rax, rax
    jz .invalid
    mov r13, rax                     ; capacidad total
    mov rdi, rbx
    lea rsi, [free_key]
    call g_file_info_get_attribute_uint64 wrt ..plt
    cmp rax, r13
    ja .invalid
    mov r14, rax                     ; espacio disponible
    mov rdi, rax
    call g_format_size wrt ..plt
    mov r15, rax
    mov rdi, r13
    call g_format_size wrt ..plt
    sub rsp, 16
    mov [rsp], rax
    mov rdx, rax
    mov rsi, r15
    lea rdi, [space_fmt]
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov rdi, [rsp]
    mov [rsp], rax
    call g_free wrt ..plt
    mov rdi, r15
    call g_free wrt ..plt
    mov r15, [rsp]
    add rsp, 16
    ; La barra expresa la parte ocupada. Escalar ambos para uint64 > INT64_MAX.
    test r13, r13
    jns .ratio
    shr r13, 1
    shr r14, 1
.ratio:
    mov rax, r13
    sub rax, r14
    cvtsi2sd xmm0, rax
    cvtsi2sd xmm1, r13
    divsd xmm0, xmm1
    mov rdi, r15
    call show_space
    mov rdi, r15
    call g_free wrt ..plt
    jmp .done
.invalid:
    lea rdi, [unavailable]
    pxor xmm0, xmm0
    call show_space
.done:
    test rbx, rbx
    jz .ticket
    mov rdi, rbx
    call g_object_unref wrt ..plt
.ticket:
    mov rdi, r12
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    jmp g_object_unref wrt ..plt

show_space:
    push rbx
    mov rbx, rdi
    mov rdi, [bar]
    call gtk_progress_bar_set_fraction wrt ..plt
    mov rdi, [status]
    mov rsi, rbx
    call gtk_label_set_text wrt ..plt
    mov rdi, [status]
    mov rsi, rbx
    pop rbx
    jmp gtk_widget_set_tooltip_text wrt ..plt

section .note.GNU-stack noalloc noexec nowrite progbits
