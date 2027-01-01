; Actualizaciones de presentación. Muchas señales pueden llegar durante una
; enumeración. Un único idle toma la última selección y el recuento real.
section .rodata
n_items:        db "%u elementos",0
one_item:       db "1 elemento",0
n_selected:     db "%u seleccionados",0
one_selected:   db "1 seleccionado",0
n_results:      db "%u coincidencias",0
one_result:     db "1 coincidencia",0
empty_folder:   db "Esta carpeta está vacía",0
empty_hint:     db "Crea una carpeta o un archivo con el botón Nuevo.",0
filtered_empty: db "Sin coincidencias",0
filtered_hint:  db "Prueba con otro nombre o pulsa Esc para quitar el filtro.",0
loading:        db "Leyendo carpeta…",0
load_error:     db "No se pudo leer la carpeta",0
find_icon:      db "edit-find-symbolic",0
error_icon:     db "dialog-warning-symbolic",0
info_icon:      db "dialog-information-symbolic",0
order_name:     db "Nombre",0
order_date:     db "Fecha",0
order_size:     db "Tamaño",0
order_reverse:  db "Z – A",0
section .data.rel.ro
sort_labels:    dq order_name,order_date,order_size,order_reverse
sort_buttons:   dq w_sortName,w_sortDate,w_sortSize,w_sortReverse
section .text

func queue_update
    cmp dword [update_timer], 0
    jne .done
    lea rdi, [update_screen]
    xor esi, esi
    ccall g_idle_add
    mov [update_timer], eax
.done:
    finish

func update_screen
    mov dword [update_timer], 0
    cmp dword [quitting], 0
    jne .done
    mov rdi, [fm_selection]
    ccall g_list_model_get_n_items
    mov ebx, eax
    mov rdi, [fm_directory]
    ccall gtk_directory_list_is_loading
    mov r12d, eax
    mov rdi, [w_busy]
    mov esi, eax
    or esi, [action_busy]
    ccall gtk_spinner_set_spinning
    lea rdi, [n_items]
    cmp ebx, 1
    jne .status
    lea rdi, [one_item]
.status:
    cmp dword [searching], 0
    je .format
    lea rdi, [n_results]
    cmp ebx, 1
    jne .format
    lea rdi, [one_result]
.format:
    mov esi, ebx
    xor eax, eax
    ccall g_strdup_printf
    mov r13, rax
    mov rdi, [w_status]
    mov rsi, rax
    ccall gtk_label_set_text
    mov rdi, r13
    ccall g_free
    test ebx, ebx
    jnz .view
    mov rdi, [fm_directory]
    ccall gtk_directory_list_get_error
    test rax, rax
    jnz .error
    test r12d, r12d
    jnz .loading
    mov rdi, [w_filter]
    ccall gtk_editable_get_text
    cmp byte [rax], 0
    jne .filtered
    caption emptyTitle, empty_folder
    caption emptyText, empty_hint
    lea rsi, [icon_folder]
    jmp .empty
.error:
    mov rbx, rax
    caption emptyTitle, load_error
    mov rdi, [w_emptyText]
    mov rsi, [rbx+8]
    ccall gtk_label_set_text
    lea rsi, [error_icon]
    jmp .empty
.loading:
    caption emptyTitle, loading
    caption emptyText, blank
    lea rsi, [icon_folder]
    jmp .empty
.filtered:
    caption emptyTitle, filtered_empty
    caption emptyText, filtered_hint
    lea rsi, [find_icon]
.empty:
    mov rdi, [w_emptyIcon]
    ccall gtk_image_set_from_icon_name
    mov rsi, [w_empty]
    jmp .show
.view:
    mov rsi, [w_gridScroll]
    cmp dword [list_mode], 0
    cmovne rsi, [w_listPane]
.show:
    mov rdi, [w_stack]
    ccall gtk_stack_set_visible_child
    ccall model_count
    mov ebx, eax
    xor esi, esi
    test eax, eax
    setnz sil
    visible selectedBar, esi
    cmp ebx, 0
    je .inspect
    xor esi, esi
    cmp ebx, 1
    sete sil
    sensitive rename, esi
    lea rdi, [n_selected]
    cmp ebx, 1
    jne .selected
    lea rdi, [one_selected]
.selected:
    mov esi, ebx
    xor eax, eax
    ccall g_strdup_printf
    mov r13, rax
    mov rdi, [w_selectionText]
    mov rsi, rax
    ccall gtk_label_set_text
    mov rdi, r13
    ccall g_free
.inspect:
    cmp dword [inspecting], 0
    je .done
    ccall inspector_update
.done:
    xor eax, eax
    finish

; En anchuras reducidas se cede el espacio de lugares al inspector.
; No se modifica la elección explícita F9 cuando vuelve a haber espacio.
func fit_window
    mov rdi, [fm_window]
    mov rsi, rsp
    lea rdx, [rsp+4]
    ccall gtk_window_get_default_size
    mov ebx, [rsp]
    cmp ebx, 1
    jle .done
    mov rdi, [w_handle]
    lea rsi, [css_compact]
    cmp ebx, 935
    jb .compact
    ccall gtk_widget_remove_css_class
    visible brandLabel, 1
    jmp .side
.compact:
    ccall gtk_widget_add_css_class
    visible brandLabel, 0
.side:
    mov r12d, [side_hidden]
    cmp dword [inspecting], 0
    je .set
    cmp ebx, 1080
    jae .set
    mov r12d, 1
.set:
    xor r12d, 1
    active sideToggle, r12d
    visible sidebar, r12d
.done:
    finish

func focus_view
    mov rdi, [w_grid]
    cmp dword [list_mode], 0
    cmovne rdi, [w_list]
    ccall gtk_widget_grab_focus
    finish

; Una sola vista enlazada cada vez. La GtkMultiSelection vive aparte.
func switch_view
    cmp [list_mode], edi
    je .focus
    mov [list_mode], edi
    test edi, edi
    jnz .list
    mov rdi, [w_list]
    xor esi, esi
    ccall gtk_list_view_set_model
    mov rdi, [w_grid]
    mov rsi, [fm_selection]
    ccall gtk_grid_view_set_model
    mov rdi, [w_stack]
    mov rsi, [w_gridScroll]
    ccall gtk_stack_set_visible_child
    active gridBtn, 1
    active listBtn, 0
    jmp .focus
.list:
    mov rdi, [w_grid]
    xor esi, esi
    ccall gtk_grid_view_set_model
    mov rdi, [w_list]
    mov rsi, [fm_selection]
    ccall gtk_list_view_set_model
    mov rdi, [w_stack]
    mov rsi, [w_listPane]
    ccall gtk_stack_set_visible_child
    active gridBtn, 0
    active listBtn, 1
.focus:
    call queue_update
    call focus_view
    finish

func sort_view
    mov ebx, edi
    ccall model_sort
    lea rax, [sort_labels]
    mov rsi, [rax+rbx*8]
    mov rdi, [w_sortLabel]
    ccall gtk_label_set_text
    lea r12, [sort_buttons]
    xor r13d, r13d
.loop:
    mov rax, [r12+r13*8]
    mov rdi, [rax]
    xor esi, esi
    cmp ebx, r13d
    sete sil
    call set_active
    inc r13d
    cmp r13d, 4
    jb .loop
    call focus_view
    finish

func hide_address
    mov dword [editing], 0
    visible location, 0
    visible pathBar, 1
    finish

func close_editors
    call hide_address
    mov dword [searching], 0
    mov rdi, [w_filter]
    lea rsi, [blank]
    ccall gtk_editable_set_text
    visible searchRow, 0
    active searchToggle, 0
    call queue_update
    finish

func show_address
    mov dword [editing], 1
    visible pathBar, 0
    visible location, 1
    mov rdi, [fm_path]
    ccall g_filename_display_name
    mov rbx, rax
    mov rdi, [w_location]
    mov rsi, rax
    ccall gtk_editable_set_text
    mov rdi, rbx
    ccall g_free
    mov rdi, [w_location]
    ccall gtk_widget_grab_focus
    mov rdi, [w_location]
    xor esi, esi
    mov edx, -1
    ccall gtk_editable_select_region
    finish

func show_filter
    call hide_address
    mov dword [searching], 1
    visible searchRow, 1
    active searchToggle, 1
    mov rdi, [w_filter]
    ccall gtk_widget_grab_focus
    mov rdi, [w_filter]
    xor esi, esi
    mov edx, -1
    ccall gtk_editable_select_region
    call queue_update
    finish

func notify_user
    mov rbx, rdi
    mov r12d, esi
    cmp dword [quitting], 0
    jne .done
    mov edi, [notice_timer]
    test edi, edi
    jz .show
    ccall g_source_remove
.show:
    mov rdi, [w_noticeText]
    mov rsi, rbx
    ccall gtk_label_set_text
    mov rdi, [w_noticeText]
    mov rsi, rbx
    ccall gtk_widget_set_tooltip_text
    mov rdi, [w_notice]
    lea rsi, [css_error]
    test r12d, r12d
    jz .success
    ccall gtk_widget_add_css_class
    lea rsi, [error_icon]
    jmp .icon
.success:
    ccall gtk_widget_remove_css_class
    lea rsi, [info_icon]
.icon:
    mov rdi, [w_noticeIcon]
    ccall gtk_image_set_from_icon_name
    visible notice, 1
    mov edi, 2900
    test r12d, r12d
    jz .timer
    mov edi, 6500
.timer:
    lea rsi, [notice_timeout]
    xor edx, edx
    ccall g_timeout_add
    mov [notice_timer], eax
    call queue_update
.done:
    finish

func notice_timeout
    mov dword [notice_timer], 0
    visible notice, 0
    xor eax, eax
    finish

func help_dialog
    ccall gtk_about_dialog_new
    mov rbx, rax
    mov rdi, rax
    mov rsi, [fm_window]
    ccall gtk_window_set_transient_for
    mov rdi, rbx
    mov esi, 1
    ccall gtk_window_set_modal
    mov rdi, rbx
    lea rsi, [app_name]
    ccall gtk_about_dialog_set_program_name
    mov rdi, rbx
    lea rsi, [app_version]
    ccall gtk_about_dialog_set_version
    mov rdi, rbx
    lea rsi, [help_text]
    ccall gtk_about_dialog_set_comments
    lea rdi, [logo_path]
    ccall gdk_texture_new_from_resource
    mov r12, rax
    mov rdi, rbx
    mov rsi, rax
    ccall gtk_about_dialog_set_logo
    mov rdi, r12
    ccall g_object_unref
    mov rdi, rbx
    ccall gtk_window_present
    finish

section .rodata
app_version: db "1.0.1  ·  NASM x86-64  /  GTK 4",0
help_text:
    db "Ctrl + L    Editar la ruta",10
    db "Ctrl + F    Filtrar esta carpeta",10
    db "Ctrl + D    Añadir o quitar de favoritos",10
    db "Alt + ←  /  →  /  ↑    Atrás, adelante, subir",10
    db "Ctrl + 1  /  2    Iconos o lista",10
    db "Ctrl + H    Mostrar archivos ocultos",10
    db "F4    Detalles y vista previa",10
    db "F5    Actualizar      F9    Lugares",10,10
    db "Ctrl + N    Nuevo archivo",10
    db "Ctrl + Mayús + N    Nueva carpeta",10
    db "F2    Cambiar nombre      Supr    Papelera",10
    db "Ctrl + X  /  C  /  V    Cortar, copiar, pegar",10
    db "Ctrl + Mayús + C    Copiar ruta",10
    db "Esc    Cerrar o cancelar la operación en curso",0
