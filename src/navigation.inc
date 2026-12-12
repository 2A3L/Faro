; Rutas nativas y nombres de presentación se conservan separados. Los
; botones de la ruta llevan su propio destino, incluso si hay bytes no UTF-8.
section .data.rel.ro
place_widgets: dq w_home, w_desktop, w_downloads, w_documents, w_pictures, w_music, w_videos, w_root
section .rodata
xdg_ids: db 0,2,1,4,3,7
sep_text:       db "›",0
css_divider:    db "divider",0
css_current:    db "current",0
icon_drive:     db "drive-harddisk-symbolic",0
icon_home:      db "user-home-symbolic",0
icon_folder:    db "folder-symbolic",0
format_path:    db "%s%s",0
select_one:     db "Selecciona un elemento para abrirlo.",0
not_local:      db "Esta ubicación no tiene una ruta local.",0
section .text

func setup_places
    ccall g_get_home_dir
    lea r12, [places]
    lea r13, [place_widgets]
    mov [r12], rax
    lea rax, [root_path]
    mov [r12+56], rax
    mov ebx, 1
.loop:
    lea rdx, [xdg_ids]
    movzx edi, byte [rdx+rbx-1]
    ccall g_get_user_special_dir
    mov [r12+rbx*8], rax
    test rax, rax
    jz .skip
    mov rdi, rax
    mov rsi, [r12]
    ccall g_strcmp0
    test eax, eax
    jz .skip
    mov rdi, [r12+rbx*8]
    mov esi, 4
    ccall g_file_test
    test eax, eax
    jnz .next
.skip:
    mov rdi, [r13+rbx*8]
    mov rdi, [rdi]
    xor esi, esi
    ccall gtk_widget_set_visible
.next:
    inc ebx
    cmp ebx, 7
    jl .loop
    finish

; Entrada pública. Los llamantes conservan su copia de path.
func navigate
    test rdi, rdi
    jz .bad
    cmp byte [rdi], 0
    je .bad
    mov rsi, [fm_path]
    ccall g_canonicalize_filename
    mov r12, rax
    mov rdi, rax
    mov esi, 4
    ccall g_file_test
    test eax, eax
    jz .invalid
    mov rdi, r12
    mov rsi, [fm_path]
    ccall g_strcmp0
    test eax, eax
    jz .same
    mov rdi, [fm_path]
    test rdi, rdi
    jz .new
    mov rsi, rdi
    mov rdi, [past]
    call add_history
    mov rdi, [future]
    xor esi, esi
    ccall g_ptr_array_set_size
.new:
    mov [fm_path], r12
    call enter_directory
    jmp .done
.same:
    mov rdi, r12
    ccall g_free
    call close_editors
    call refresh_view
    jmp .done
.invalid:
    mov rdi, r12
    ccall g_free
.bad:
    lea rdi, [missing]
    mov esi, 1
    call notify_user
.done:
    finish

; Historial acotado, con transferencia de propiedad de las rutas.
func add_history
    mov rbx, rdi
    mov r12, rsi
    cmp dword [rbx+8], 128
    jb .add
    xor esi, esi
    ccall g_ptr_array_remove_index
.add:
    mov rdi, rbx
    mov rsi, r12
    ccall g_ptr_array_add
    finish

func travel
    mov r12, [past]
    mov r13, [future]
    test edi, edi
    jz .pop
    xchg r12, r13
.pop:
    mov esi, [r12+8]
    test esi, esi
    jz .done
    dec esi
    mov rdi, r12
    ccall g_ptr_array_steal_index
    mov rbx, rax
    mov rdi, rax
    mov esi, 4
    ccall g_file_test
    test eax, eax
    jz .stale
    mov rdi, r13
    mov rsi, [fm_path]
    call add_history
    mov [fm_path], rbx
    call enter_directory
    jmp .done
.stale:
    mov rdi, rbx
    ccall g_free
    call nav_sensitivity
    lea rdi, [missing]
    mov esi, 1
    call notify_user
.done:
    finish

func up_folder
    mov rdi, [fm_path]
    ccall g_path_get_dirname
    mov rbx, rax
    mov rdi, rax
    call navigate
    mov rdi, rbx
    ccall g_free
    finish

func nav_sensitivity
    mov rax, [past]
    mov esi, [rax+8]
    sensitive back, esi
    mov rax, [future]
    mov esi, [rax+8]
    sensitive forward, esi
    mov rdi, [fm_path]
    lea rsi, [root_path]
    ccall g_strcmp0
    mov esi, eax
    sensitive up, esi
    finish

func enter_directory
    call close_editors
    call nav_sensitivity
    mov rdi, [fm_path]
    ccall favorites_update
    call rebuild_crumbs
    mov rdi, [fm_path]
    ccall g_filename_display_basename
    mov rbx, rax
    lea r12, [places]
    lea r13, [place_widgets]
    xor r14d, r14d
    mov r15, rbx
.each:
    mov rdi, [r12+r14*8]
    mov rsi, [fm_path]
    ccall g_strcmp0
    xor esi, esi
    test eax, eax
    setz sil
    mov rax, [r13+r14*8]
    mov rdi, [rax]
    call set_active
    inc r14d
    cmp r14d, 8
    jb .each
    mov rdi, [fm_path]
    mov rsi, [places]
    ccall g_strcmp0
    test eax, eax
    jnz .not_home
    lea r15, [home_name]
.not_home:
    mov rax, [fm_path]
    cmp byte [rax+1], 0
    jne .print
    lea r15, [fs_name]
.print:
    mov rdi, [w_heading]
    mov rsi, r15
    ccall gtk_label_set_text
    mov rdi, [w_heading]
    mov rsi, rbx
    ccall gtk_widget_set_tooltip_text
    lea rdi, [title_fmt]
    mov rsi, rbx
    xor eax, eax
    ccall g_strdup_printf
    mov r12, rax
    mov rdi, [fm_window]
    mov rsi, rax
    ccall gtk_window_set_title
    mov rdi, r12
    ccall g_free
    mov rdi, rbx
    ccall g_free
    call load_directory
    finish

refresh_view:
func load_directory
    mov rdi, [fm_selection]
    ccall gtk_selection_model_unselect_all
    mov rdi, [fm_path]
    ccall g_file_new_for_path
    mov rbx, rax
    mov rdi, rax
    ccall model_load
    mov rdi, rbx
    ccall g_object_unref
    mov rdi, [fm_path]
    ccall storage_update
    call queue_update
    call focus_view
    finish

; Construye como máximo tres segmentos desde la cola, sin cortar bytes
; de un nombre de archivo. Cada señal libera la ruta con su GClosure.
func rebuild_crumbs
.clear:
    mov rdi, [w_crumbs]
    ccall gtk_widget_get_first_child
    test rax, rax
    jz .gather
    mov rdi, [w_crumbs]
    mov rsi, rax
    ccall gtk_box_remove
    jmp .clear
.gather:
    mov rdi, [fm_path]
    ccall g_strdup
    xor ebx, ebx
.collect:
    mov [rsp+rbx*8], rax
    inc ebx
    cmp ebx, 3
    je .show
    cmp byte [rax+1], 0
    je .show
    mov rdi, rax
    mov rsi, [places]
    ccall g_strcmp0
    test eax, eax
    jz .show
    mov rdi, [rsp+rbx*8-8]
    ccall g_path_get_dirname
    jmp .collect
.show:
    mov r15d, ebx
.next:
    dec ebx
    mov r12, [rsp+rbx*8]
    mov rdi, r12
    ccall g_filename_display_basename
    mov r14, rax
    mov rdi, r12
    mov rsi, [places]
    ccall g_strcmp0
    test eax, eax
    jnz .is_root
    lea rdi, [home_name]
    jmp .plain
.is_root:
    cmp byte [r12+1], 0
    jne .label
    lea rdi, [fs_name]
    jmp .plain
.label:
    mov rdi, r14
.plain:
    ccall gtk_button_new_with_label
    mov r13, rax
    mov rdi, rax
    ccall gtk_button_get_child
    mov [rsp+24], rax
    mov rdi, rax
    mov esi, 2
    ccall gtk_label_set_ellipsize
    mov rdi, [rsp+24]
    mov esi, 15
    ccall gtk_label_set_max_width_chars
.add:
    mov rdi, r14
    ccall g_free
    mov rdi, r12
    ccall g_filename_display_name
    mov r14, rax
    mov rdi, r13
    mov rsi, r14
    ccall gtk_widget_set_tooltip_text
    mov rdi, r14
    ccall g_free
    mov rdi, r13
    lea rsi, [sig_clicked]
    lea rdx, [on_crumb]
    mov rcx, r12
    mov r8, [g_free wrt ..got]
    xor r9d, r9d
    ccall g_signal_connect_data
    mov rdi, [w_crumbs]
    mov rsi, r13
    ccall gtk_box_append
    test ebx, ebx
    jz .last
    lea rdi, [sep_text]
    ccall gtk_label_new
    mov r14, rax
    mov rdi, rax
    lea rsi, [css_divider]
    ccall gtk_widget_add_css_class
    mov rdi, [w_crumbs]
    mov rsi, r14
    ccall gtk_box_append
    jmp .next
.last:
    mov rdi, r13
    lea rsi, [css_current]
    ccall gtk_widget_add_css_class
    finish

on_crumb:
    mov rdi, rsi
    jmp navigate

func on_address
    ccall gtk_editable_get_text
    mov r12, rax
    cmp byte [rax], '~'
    jne .direct
    cmp byte [rax+1], 0
    je .expand
    cmp byte [rax+1], '/'
    jne .direct
.expand:
    lea rdi, [format_path]
    mov rsi, [places]
    lea rdx, [r12+1]
    xor eax, eax
    ccall g_strdup_printf
    mov rbx, rax
    mov rdi, rax
    call navigate
    mov rdi, rbx
    ccall g_free
    jmp .end
.direct:
    mov rdi, r12
    call navigate
.end:
    finish

func on_filter
    ccall gtk_editable_get_text
    mov rdi, rax
    ccall model_filter
    call queue_update
    finish

func on_result
    mov rdi, [fm_selection]
    ccall g_list_model_get_n_items
    cmp eax, 1
    jne .view
    xor esi, esi
    call on_activate
    jmp .done
.view:
    call focus_view
.done:
    finish

func on_activate
    mov rdi, [fm_selection]
    ccall g_list_model_get_item
    mov rdi, rax
    call open_info
    finish

func open_selection
    ccall model_count
    cmp eax, 1
    jne .warn
    ccall model_first
    mov rdi, rax
    call open_info
    jmp .done
.warn:
    lea rdi, [select_one]
    xor esi, esi
    call notify_user
.done:
    finish

; Consume una referencia de GFileInfo. Abrir un archivo usa la asociación
; de escritorio de su URI, sin construir líneas de shell.
func open_info
    mov rbx, rdi
    test rdi, rdi
    jz .done
    lea rsi, [file_key]
    ccall g_file_info_get_attribute_object
    test rax, rax
    jz .error
    mov r12, rax
    mov rdi, rbx
    ccall g_file_info_get_file_type
    cmp eax, 2
    jne .file
    mov rdi, r12
    ccall g_file_get_path
    test rax, rax
    jz .error
    mov r13, rax
    mov rdi, rax
    call navigate
    mov rdi, r13
    ccall g_free
    jmp .release
.file:
    mov rdi, r12
    ccall g_file_get_uri
    mov r13, rax
    mov rdi, rax
    xor esi, esi
    xor edx, edx
    lea rcx, [launch_finished]
    xor r8d, r8d
    ccall g_app_info_launch_default_for_uri_async
    mov rdi, r13
    ccall g_free
    jmp .release
.error:
    lea rdi, [not_local]
    mov esi, 1
    call notify_user
.release:
    mov rdi, rbx
    ccall g_object_unref
.done:
    finish

func launch_finished
    mov qword [rsp], 0
    mov rdi, rsi
    mov rsi, rsp
    ccall g_app_info_launch_default_for_uri_finish
    mov rbx, [rsp]
    test rbx, rbx
    jz .done
    mov rdi, [rbx+8]
    mov esi, 1
    call notify_user
    mov rdi, rbx
    ccall g_error_free
.done:
    finish
