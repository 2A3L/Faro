; Las rutas y el historial contienen bytes nativos. La interfaz recibe copias
; de presentación; abrir elementos no vuelve a analizar texto visible.
section .rodata
title_fmt: db "%s — Faro",0
home_label: db "Inicio",0
root_label: db "Sistema de archivos",0
not_directory: db "No se puede abrir esa carpeta. Comprueba la ruta y los permisos.",0
only_one: db "Selecciona un único elemento para abrirlo.",0
missing_item: db "Este elemento ha cambiado. Actualiza la carpeta.",0
path_controls: db 9,10,13,0
path_join: db "%s%s",0
section .bss
alignb 8
past: resq 1
future: resq 1
home_dir: resq 1
crumb_paths: resq 3
crumb_labels: resq 3
crumb_count: resd 1
section .text
func init_navigation
    mov rdi, [g_free wrt ..got]
    ccall g_ptr_array_new_with_free_func
    mov [past], rax
    mov rdi, [g_free wrt ..got]
    ccall g_ptr_array_new_with_free_func
    mov [future], rax
    ccall g_get_home_dir
    mov [home_dir], rax
    call favorites_init
    call sidebar_init
    mov rbx, [startup_path]
    test rbx, rbx
    jz .home
    mov rdi, rbx
    mov esi, 4
    ccall g_file_test
    test eax, eax
    jnz .use
    mov rdi, rbx
    mov esi, 16
    ccall g_file_test
    test eax, eax
    jz .missing
    mov rdi, rbx
    ccall g_path_get_dirname
    mov rdi, rax
    mov r12, rax
    call navigate
    mov rdi, r12
    ccall g_free
    jmp .check
.missing:
    mov rdi, [home_dir]
    call navigate
    lea rdi, [not_directory]
    mov esi, 1
    call notify_user
    jmp .check
.home:
    mov rbx, [home_dir]
.use:
    mov rdi, rbx
    call navigate
.check:
    cmp qword [fm_path], 0
    jne .done
    lea rdi, [root_dir]
    call navigate
.done:
    mov rdi, [startup_path]
    ccall g_free
    finish

func release_nav
    call clear_crumbs
    mov rdi, [fm_path]
    ccall g_free
    mov rdi, [past]
    ccall g_ptr_array_unref
    mov rdi, [future]
    ccall g_ptr_array_unref
    finish

func clear_crumbs
    lea r12, [crumb_paths]
    lea r13, [crumb_labels]
.loop:
    cmp dword [crumb_count], 0
    je .done
    dec dword [crumb_count]
    mov ebx, [crumb_count]
    mov rdi, [r12+rbx*8]
    ccall g_free
    mov rdi, [r13+rbx*8]
    ccall g_free
    jmp .loop
.done:
    finish

func build_crumbs
    call clear_crumbs
    lea r12, [crumb_paths]
    lea r13, [crumb_labels]
    xor ebx, ebx
    mov rdi, [fm_path]
    ccall g_strdup
.next:
    mov [r12+rbx*8], rax
    inc dword [crumb_count]
    mov rdi, rax
    mov rsi, [home_dir]
    ccall g_strcmp0
    test eax, eax
    jz .home
    mov rdi, [r12+rbx*8]
    cmp byte [rdi+1], 0
    je .root
    ccall g_filename_display_basename
    mov rdi, rax
    lea rsi, [path_controls]
    mov edx, ' '
    ccall g_strdelimit
    mov [r13+rbx*8], rax
    mov rdi, [r12+rbx*8]
    mov rsi, [shortcuts_path]
    ccall g_strcmp0
    test eax, eax
    jz .done
    cmp ebx, 2
    je .done
    mov rdi, [r12+rbx*8]
    ccall g_path_get_dirname
    inc ebx
    jmp .next
.home:
    lea rdi, [home_label]
    jmp .special
.root:
    lea rdi, [root_label]
.special:
    ccall g_strdup
    mov [r13+rbx*8], rax
.done:
    finish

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
    mov rsi, [fm_path]
    test rsi, rsi
    jz .enter
    mov rdi, [past]
    call add_history
    mov rdi, [future]
    xor esi, esi
    ccall g_ptr_array_set_size
.enter:
    mov [fm_path], r12
    call enter_directory
    jmp .done
.same:
    mov rdi, r12
    ccall g_free
    call edit_end
    mov dword [hard_reset], 1
    call refresh_view
    jmp .done
.invalid:
    mov rdi, r12
    ccall g_free
.bad:
    lea rdi, [not_directory]
    mov esi, 1
    call notify_user
.done:
    finish

; Historial compartido con la navegación de la versión original.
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
    lea rdi, [not_directory]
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

func enter_directory
    call gallery_reset
    call edit_end
    call dismiss_notice
    call inspector_reset
    call update_location
    call preview_reset
    mov dword [hard_reset], 1
    mov rdi, [fm_path]
    call model_load
    finish

func update_location
    call build_crumbs
    call pane_label
    mov rdi, [fm_path]
    call favorites_update
    call sidebar_update
    lea rdi, [title_fmt]
    mov rsi, [crumb_labels]
    xor eax, eax
    ccall g_strdup_printf
    mov rbx, rax
    mov rdi, [fm_window]
    mov rsi, rax
    ccall SDL_SetWindowTitle
    mov rdi, rbx
    ccall g_free
    finish

func refresh_view
    call preview_reset
    call sidebar_update
    call model_refresh
    call queue_update
    finish

func model_changed
    mov edi, [hard_reset]
    cmp dword [loading], 0
    jne .reset
    mov dword [hard_reset], 0
.reset:
    call views_reset
    call queue_update
    finish

func submit_address
    mov rbx, rdi
    cmp byte [rbx], '~'
    jne .direct
    cmp byte [rbx+1], 0
    je .expand
    cmp byte [rbx+1], '/'
    jne .direct
.expand:
    lea rdi, [path_join]
    mov rsi, [home_dir]
    lea rdx, [rbx+1]
    xor eax, eax
    ccall g_strdup_printf
    mov rbx, rax
    mov rdi, rax
    call navigate
    mov rdi, rbx
    ccall g_free
    jmp .done
.direct:
    call navigate
.done:
    finish

submit_filter:
    cmp dword [item_count], 1
    jne .done
    xor edi, edi
    jmp open_index
.done:
    ret

func open_selection
    cmp dword [selection_count], 1
    ja .warn
    je .selected
    mov edi, [cursor_index]
    cmp edi, [item_count]
    jae .warn
    call open_index
    jmp .out
.selected:
    mov rdx, [items]
    xor edi, edi
.find:
    cmp edi, [item_count]
    jae .warn
    mov rax, [rdx+rdi*8]
    cmp dword [rax+Item.selected], 0
    jne .open
    inc edi
    jmp .find
.open:
    call open_index
    jmp .out
.warn:
    lea rdi, [only_one]
    xor esi, esi
    call notify_user
.out:
    finish

; Activar un acceso abre el original, incluso en una pestaña nueva.
; Las acciones como F2 y Supr siguen trabajando con la ruta del enlace.
func activation_path
    call model_item_path
    test rax, rax
    jz .done
    mov rbx, rax
    mov rdi, [fm_path]
    mov rsi, [shortcuts_path]
    ccall g_strcmp0
    test eax, eax
    jne .return
    mov rdi, rbx
    xor esi, esi
    ccall realpath
    mov rdi, rbx
    mov rbx, rax
    ccall g_free
    test rbx, rbx
    jnz .return
    lea rdi, [missing_item]
    mov esi, 1
    call notify_user
.return:
    mov rax, rbx
.done:
    finish

; Las imágenes que admite el visor se abren dentro de Faro.
func open_index
    cmp edi, [item_count]
    jae .done
    mov ebx, edi
    call viewable_index
    test eax, eax
    jz .launch
    mov edi, ebx
    mov esi, VIEW_WINDOW
    call viewer_open
    jmp .done
.launch:
    mov edi, ebx
    call launch_index
.done:
    finish

; Abre la selección única con la aplicación del sistema, aunque sea una
; imagen que Faro puede mostrar.
func open_external
    cmp dword [selection_count], 1
    jne .warn
    mov rdx, [items]
    mov edi, [cursor_index]
    cmp edi, [item_count]
    jae .scan
    mov rax, [rdx+rdi*8]
    cmp dword [rax+Item.selected], 0
    jne .launch
.scan:
    xor edi, edi
.next:
    cmp edi, [item_count]
    jae .warn
    mov rax, [rdx+rdi*8]
    cmp dword [rax+Item.selected], 0
    jne .launch
    inc edi
    jmp .next
.launch:
    call launch_index
    jmp .done
.warn:
    lea rdi, [only_one]
    xor esi, esi
    call notify_user
.done:
    finish

; Pasar una URI a GIO evita toda interpretación del nombre por un intérprete.
func launch_index
    cmp edi, [item_count]
    jae .done
    mov ebx, edi
    mov rax, [items]
    mov r12, [rax+rbx*8]
    mov rdi, r12
    call activation_path
    test rax, rax
    jz .done
    mov rbx, rax
    cmp dword [r12+Item.dir], 0
    je .file
    mov rdi, rbx
    call navigate
    jmp .free
.file:
    mov rdi, rbx
    xor esi, esi
    xor edx, edx
    ccall g_filename_to_uri
    test rax, rax
    jz .error
    mov r13, rax
    mov rdi, rax
    xor esi, esi
    xor edx, edx
    lea rcx, [launch_finished]
    xor r8d, r8d
    ccall g_app_info_launch_default_for_uri_async
    mov rdi, r13
    ccall g_free
    jmp .free
.error:
    lea rdi, [missing_item]
    mov esi, 1
    call notify_user
.free:
    mov rdi, rbx
    ccall g_free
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
