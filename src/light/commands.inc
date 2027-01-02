; Una misma tabla de acciones para ratón, teclas y menús.
%macro route 2
    cmp ebx, %1
    je %2
%endmacro
%macro key 2
    cmp ebx,%1
    jne %%skip
    mov edi,%2
    jmp .perform
%%skip:
%endmacro

section .text
func process_event
    mov ebx, [event]
    route 0x8000, .dirty            ; el visor terminó de leer una imagen
    cmp dword [disk_active], 0
    jne .disk_modal
    route 0x100, .close
    route 0x210, .close
    cmp dword [act_active], 0
    je .ordinary
    cmp dword [conflict_active], 0
    jne .ordinary
    cmp ebx, 0x300
    jb .ordinary
    call activity_event
    jmp .done
.ordinary:
    route 0x20d, .leave
    route 0x206, .cancel_box        ; redimensionar
    route 0x20f, .cancel_box        ; perder foco de teclado
    route 0x300, .key
    route 0x303, .text
    route 0x400, .motion
    route 0x401, .press
    route 0x402, .release
    route 0x403, .wheel
    route 0x1000, .drop
    route 0x1002, .drop
    route 0x1003, .drop
    route 0x1004, .drop
    cmp ebx, 0x202
    jb .done
    cmp ebx, 0x21a
    jbe .dirty
    jmp .done
.cancel_box:
    call typeahead_reset
    call marquee_cancel
    jmp .dirty
.close:
    mov edi, QUIT
    call dispatch
    jmp .done
.disk_modal:
    route 0x100, .disk_close
    route 0x210, .disk_close
    route 0x300, .disk_key
    route 0x400, .disk_motion
    route 0x401, .disk_mouse
    cmp ebx, 0x202
    jb .done
    cmp ebx, 0x21a
    jbe .dirty
    jmp .done
.disk_motion:
    call mouse_position
    jmp .dirty
.disk_close:
    call disk_cancel wrt ..plt
    jmp .done
.disk_key:
    cmp byte [event+37], 0          ; mantener Intro no confirma el paso siguiente
    jne .done
    mov edi, [event+28]
    movzx esi, word [event+32]
    call disk_key wrt ..plt
    jmp .done
.disk_mouse:
    cmp byte [event+24], 1
    jne .done
    call mouse_position
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call disk_click wrt ..plt
    jmp .done
.drop:
    call receive_drop
    jmp .done
.leave:
    cmp dword [marquee_state], 0
    jne .done
    call drag_leave
    mov dword [mouse_x], -1
    mov dword [mouse_y], -1
    call pointer_motion
    jmp .dirty
.motion:
    test byte [event+24], 1
    jnz .pointer_in
    ccall SDL_GetMouseFocus
    cmp rax, [fm_window]
    jne .done
.pointer_in:
    call mouse_position
    cmp dword [conflict_active], 0
    jne .dirty
    cmp dword [appearance_active], 0
    jne .dirty
    cmp dword [viewer_mode], 0
    je .folder_motion
    cmp dword [menu_kind], 0
    je .viewer_motion
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call menu_motion
    jmp .done
.viewer_motion:
    call viewer_motion
    jmp .done
.folder_motion:
    cmp dword [marquee_state], 0
    je .drag_file
    test byte [event+24], 1
    jz .cancel_box
    call marquee_update
    jmp .done
.drag_file:
    call file_motion
    test eax, eax
    jnz .dirty
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    cmp dword [menu_kind], 0
    je .drag
    call menu_motion
    jmp .done
.drag:
    test byte [event+24], 1
    jz .view_drag
    call edit_drag
    mov edi, [mouse_x]
    mov esi, [mouse_y]
.view_drag:
    cmp dword [dragging], 0
    je .hover
    call views_drag
    jmp .dirty
.hover:
    call pointer_motion
    jmp .done
.press:
    call typeahead_reset
    call marquee_cancel
    call cancel_tip
    mov dword [focus_hit], 0
    call mouse_position
    movzx ebx, byte [event+24]
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    cmp ebx, 1
    jne .no_left
    call transfer_click
    test eax, eax
    jnz .dirty
    cmp dword [appearance_active], 0
    je .mouse
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call appearance_click
    jmp .dirty
.no_left:
    cmp dword [conflict_active], 0
    jne .done
    cmp dword [appearance_active], 0
    jne .done
.mouse:
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    cmp dword [menu_kind], 0
    je .viewer_press
    cmp ebx, 1
    jne .hide
    call menu_click
    jmp .dirty
.hide:
    call menu_close
    jmp .dirty
.viewer_press:
    cmp dword [viewer_mode], 0
    je .editor
    mov eax, [edit_mode]
    test eax, eax
    jz .viewer_click
    cmp eax, ADDRESS
    jb .editor                      ; un diálogo sobre el visor recibe el clic
.viewer_click:
    mov edi, ebx
    movzx esi, byte [event+26]
    call viewer_press
    jmp .dirty
.editor:
    mov eax, [edit_mode]
    test eax, eax
    jz .switch
    cmp eax, ADDRESS
    jb .editing
.switch:
    cmp ebx, 3
    ja .editing
    call mouse_pane_focus
.editing:
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    cmp ebx, 1
    jne .not_left
    call edit_click
    test eax, eax
    jnz .dirty
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call hit_test
    test eax, eax
    jz .view
    cmp eax, FAV_REMOVE
    jb .activate
    cmp byte [event+26], 1
    ja .done
.activate:
    mov edi, eax
    call dispatch
    jmp .dirty
.not_left:
    mov eax, [edit_mode]
    test eax, eax
    jz .aux
    cmp eax, ADDRESS
    jb .done
.aux:
    cmp ebx, 2
    je .middle
    cmp ebx, 4
    je .back
    cmp ebx, 5
    je .forward
    cmp ebx, 3
    jne .done
    call hit_test
    cmp eax, SIDE_BASE+VOLUMES_START
    jb .view
    cmp eax, SIDE_BASE+ROW_LIMIT
    jae .view
    mov edi, eax
    call sidebar_context
    jmp .dirty
.view:
    cmp ebx, 1
    jne .selection
    ; Un clic en el fondo puede iniciar la selección rectangular.
    cmp byte [event+26], 1
    je .try_box
    cmp dword [after_drag], 0
    je .try_file
    mov byte [event+26], 1
.try_box:
    ccall SDL_GetModState
    movzx edi, ax
    call marquee_press
    test eax, eax
    jz .try_file
    call file_cancel
    mov dword [after_drag], 0
    jmp .done
.try_file:
    call file_press
    test eax, eax
    jnz .dirty
.selection:
    ccall SDL_GetModState
    movzx r8d, ax
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    mov edx, ebx
    movzx ecx, byte [event+26]
    cmp ebx, 1
    jne .click
    mov dword [dragging], 1
.click:
    call views_click
    jmp .dirty
.middle:
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call hit_test
    cmp eax, TAB_BASE
    jb .middle_folder
    cmp eax, CLOSE_BASE
    jae .done
    lea edi, [rax-TAB_BASE]
    call tab_close
    jmp .dirty
.middle_folder:
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call views_index_at
    cmp eax, [item_count]
    jae .done
    mov edi, eax
    call tab_from_index
    jmp .dirty
.back:
    mov edi, BACK
    call dispatch
    jmp .dirty
.forward:
    mov edi, FORWARD
    call dispatch
    jmp .dirty
.release:
    cmp byte [event+24], 1
    jne .done
    call mouse_position
    mov dword [viewer_drag], 0
    cmp dword [marquee_state], 0
    je .release_file
    call marquee_release
    mov [after_drag], eax
    jmp .release_view
.release_file:
    call file_release
.release_view:
    mov dword [dragging], 0
    call edit_release
    call views_release
    jmp .done
.wheel:
    call cancel_tip
    cmp dword [conflict_active], 0
    jne .done
    mov dword [focus_hit], 0
    cmp dword [menu_kind], 0
    jne .done
    mov eax, [edit_mode]
    test eax, eax
    jz .scroll
    cmp eax, ADDRESS
    jb .done
.scroll:
    cmp dword [viewer_mode], 0
    je .folder_scroll
    call viewer_wheel
    jmp .done
.folder_scroll:
    ccall SDL_GetModState
    cmp dword [marquee_state], 0
    jne .wheel_position
    test eax, MOD_CTRL
    jz .wheel_position
    xorps xmm1, xmm1
    ucomiss xmm1, [event+28]
    je .done
    mov edi, 1
    jb .zoom_dir
    neg edi
.zoom_dir:
    cmp dword [event+32], 0
    je .zoom
    neg edi
.zoom:
    call appearance_zoom
    jmp .dirty
.wheel_position:
    cmp dword [appearance_active], 0
    jne .done
    movss xmm0, [event+28]
    mulss xmm0, [wheel_scale]
    cvtss2si edi, xmm0
    cmp dword [event+32], 0
    je .where
    neg edi
.where:
    cmp dword [marquee_state], 0
    je .ordinary_wheel
    call views_scroll
    call marquee_update
    jmp .dirty
.ordinary_wheel:
    cvttss2si eax, [event+36]
    cmp eax, [side_w]
    jb .side
    mov esi, eax
    call workspace_scroll
    jmp .dirty
.side:
    call sidebar_scroll
    jmp .dirty
.key:
    cmp dword [marquee_state], 0
    je .key_ready
    cmp dword [event+28], 27
    je .cancel_box
    jmp .done
.key_ready:
    ; Interrumpir el prefijo al cambiar de foco o navegar. Las teclas
    ; muertas y Mayús pueden formar parte de la composición de texto.
    ; Mayús por sí sola no debe borrar el foco antes de Tab o F10.
    mov eax, [event+28]
    cmp eax, 0x400000e1
    je .done
    cmp eax, 0x400000e5
    je .done
    test word [event+32], MOD_CTRL | MOD_ALT
    jnz .break_prefix
    cmp eax, 0
    je .send_key
    cmp eax, ' '
    jbe .break_prefix
    cmp eax, 0x40000000
    jb .send_key
.break_prefix:
    call typeahead_reset
.send_key:
    call cancel_tip
    mov edi, [event+28]
    movzx esi, word [event+32]
    call key_input
    jmp .done
.text:
    cmp dword [appearance_active], 0
    jne .done
    ; Con el visor abierto solo escribe un diálogo (cambiar nombre).
    cmp dword [viewer_mode], 0
    je .text_ready
    mov eax, [edit_mode]
    test eax, eax
    jz .done
    cmp eax, ADDRESS
    jae .done
.text_ready:
    cmp dword [conflict_active], 0
    jne .done
    cmp dword [menu_kind], 0
    jne .done
    call edit_in_view
    test eax, eax
    jz .field
    cmp dword [marquee_state], 0
    jne .done
    cmp dword [external_drag], 0
    jne .done
    cmp dword [dragging], 0
    jne .done
    ccall SDL_GetModState
    test ax, MOD_CTRL | MOD_ALT | 0xc00
    jnz .done
    mov rdi, [event+24]
    call views_typeahead
    jmp .done
.field:
    mov rdi, [event+24]
    call edit_insert
    jmp .done
.dirty:
    call queue_update
.done:
    finish

mouse_position:
    cvttss2si eax, [event+28]
    mov [mouse_x], eax
    cvttss2si eax, [event+32]
    mov [mouse_y], eax
    ret

func key_input
    mov ebx, edi
    mov r12d, esi
    cmp dword [conflict_active], 0
    jne .transfer
    cmp dword [appearance_active], 0
    jne .appearance
    cmp dword [menu_kind], 0
    jne .menus
.transfer:
    call transfer_key
    test eax, eax
    jnz .done
    mov edi, ebx
    mov esi, r12d
    cmp dword [appearance_active], 0
    je .menus
.appearance:
    call appearance_key
    jmp .done
.menus:
    cmp dword [external_drag], 0
    je .internal
    cmp ebx, 27
    jne .internal
    call drag_x_close
    mov dword [external_drag], 0
    jmp .done
.internal:
    cmp dword [file_armed], 0
    je .test_menu
    call file_cancel
    cmp ebx, 27
    je .done
    mov edi, ebx
    mov esi, r12d
.test_menu:
    cmp dword [menu_kind], 0
    je .viewer
    call menu_key
    jmp .done
.viewer:
    ; El visor atiende el teclado antes que el filtro. Un diálogo abierto
    ; encima (papelera, cambiar nombre) conserva la captura.
    cmp dword [viewer_mode], 0
    je .editor
    mov eax, [edit_mode]
    test eax, eax
    jz .viewer_key
    cmp eax, ADDRESS
    jb .editor
.viewer_key:
    mov edi, ebx
    mov esi, r12d
    call viewer_key
    test eax, eax
    jnz .done
    jmp .normal
.editor:
    cmp dword [edit_mode], 0
    je .normal
    cmp dword [edit_mode], ADDRESS
    jb .field_key
    cmp ebx, 9
    jne .field_key
    test r12d, MOD_CTRL
    jnz .ctrl
.field_key:
    call edit_key
    test eax, eax
    jnz .done
.normal:
    test r12d, MOD_ALT
    jnz .alt
    cmp ebx, 0x40000065
    je .disk_context_key
    cmp ebx, 0x40000043             ; Shift+F10
    jne .after_disk_context_key
    test r12d, MOD_SHIFT
    jz .after_disk_context_key
.disk_context_key:
    mov eax, [focus_hit]
    cmp eax, SIDE_BASE+VOLUMES_START
    jb .after_disk_context_key
    cmp eax, SIDE_BASE+ROW_LIMIT
    jae .after_disk_context_key
    mov edi, eax
    call sidebar_context
    jmp .done
.after_disk_context_key:
    test r12d, MOD_CTRL
    jnz .ctrl
    cmp ebx, 9
    je .tab
    cmp dword [focus_hit], 0
    je .short
    cmp ebx, 13
    je .activate
    cmp ebx, 32
    je .activate
    mov dword [focus_hit], 0
    call queue_update
    cmp ebx, 27
    je .done
.short:
    ; Espacio sobre una imagen abre la vista previa. En otros archivos, y
    ; con Ctrl en cualquier caso, sigue marcando o desmarcando.
    cmp ebx, ' '
    jne .shortcuts
    mov edi, [cursor_index]
    mov esi, VIEW_PREVIEW
    call viewer_open
    cmp dword [viewer_mode], 0
    jne .done
.shortcuts:
    key 27, DISMISS
    key 0x4000003a, HELP
    key 0x4000003b, 3
    key 0x4000003c, SPLIT
    key 0x4000003d, INSPECT
    key 0x4000003e, REFRESH
    key 0x4000003f, OTHER_PANE
    key 0x40000042, SIDEBAR
    key 0x40000065, MENU_ITEM
    key 127, 6
    key 8, UP
    key '/', ADDRESS
    key 13, OPEN
    key 0x40000058, OPEN
    mov edi, ebx
    mov esi, r12d
    call views_key
    jmp .done
.activate:
    mov edi, [focus_hit]
    jmp .perform
.tab:
    mov edi, r12d
    and edi, MOD_SHIFT
    call tab_focus
    jmp .done
.alt:
    ; AltGr escribe símbolos como «]» con la tecla «+»: no cambia la galería.
    test r12d, 0x0200
    jnz .alt_moves
    key '-', GALLERY_LESS
    key 0x40000056, GALLERY_LESS
    key '+', GALLERY_MORE
    key '=', GALLERY_MORE
    key 0x40000057, GALLERY_MORE
.alt_moves:
    key 0x40000050, BACK
    key 0x4000004f, FORWARD
    key 0x40000052, UP
    key 0x4000004a, HOME
    key 13, INSPECT
    jmp .done
.ctrl:
    test r12d, MOD_SHIFT
    jz .ordinary
    cmp ebx, 'z'
    je .done                         ; Rehacer no equivale a otro Deshacer
    key 'f', RECURSIVE
    key 9, PREV_TAB
.ordinary:
    key 9, NEXT_TAB
    key 't', NEW_TAB
    key 'z', UNDO
    key ',', APPEARANCE
    cmp ebx, '+'
    je .larger
    cmp ebx, '='
    je .larger
    cmp ebx, 0x40000057
    je .larger
    cmp ebx, '-'
    je .smaller
    cmp ebx, 0x40000056
    je .smaller
    cmp ebx, '0'
    jne .more
    xor edi, edi
    jmp .size
.larger:
    mov edi, 1
    jmp .size
.smaller:
    mov edi, -1
.size:
    call appearance_zoom
    jmp .done
.more:
    key 'j', ACTIVITY
    key 'g', GALLERY_HERE
    key 'l', ADDRESS
    key 'd', FAVORITE
    key 'f', FILTER
    key 'q', QUIT
    key 'w', CLOSE_TAB
    key '1', GRID
    key '2', LIST
    key '3', GALLERY_VIEW
    key 'h', SHOW_HIDDEN
    key 'r', REFRESH
    test r12d, MOD_SHIFT
    jz .plain
    key 'n', 1
    key 'c', 8
    key 'a', UNSELECT
.plain:
    key 'n', 2
    key 'c', 4
    key 'x', 5
    key 'v', 7
    key 'a', SELECT_ALL
    mov edi, ebx
    mov esi, r12d
    call views_key
    jmp .done
.perform:
    call dispatch
.done:
    finish

section .rodata
code_bin: db "code",0
term_bin: db "konsole",0
workdir_arg: db "--workdir",0
msg code_error, "No se pudo iniciar Code. Comprueba que esté instalado."
msg term_error, "No se pudo iniciar Konsole. Comprueba que esté instalado."
msg folder_error, "Actualiza la carpeta antes de abrirla."
msg gallery_create, "La galería solo muestra imágenes. Sal con Esc para crear carpetas o archivos."

section .text
; El fondo siempre usa la carpeta del panel, incluso si queda una selección.
func external_open
    cmp ebx, CODE_HERE
    jb .selection
    ccall model_directory_valid
    test eax, eax
    jnz .here
    lea rdi, [folder_error]
    mov esi, 1
    call notify_user
    jmp .done
.here:
    mov rdi, [rel g_free wrt ..got]
    ccall g_ptr_array_new_with_free_func
    mov r12, rax
    mov rdi, [fm_path]
    ccall g_strdup
    mov rdi, r12
    mov rsi, rax
    ccall g_ptr_array_add
    jmp .choose
.selection:
    call model_paths
    mov r12, rax
    cmp dword [r12+8], 0
    je .release
.choose:
    cmp ebx, TERM_ITEM
    je .terminal
    cmp ebx, TERM_HERE
    je .terminal
    lea r13, [code_error]
    lea rdi, [code_bin]
    jmp .program
.terminal:
    cmp dword [r12+8], 1
    jne .release
    lea r13, [term_error]
    lea rdi, [workdir_arg]
    call prepend_arg
    lea rdi, [term_bin]
.program:
    call prepend_arg
    mov rdi, r12
    xor esi, esi
    ccall g_ptr_array_add
    mov rdi, [r12]
    xor esi, esi
    xor edx, edx
    ccall g_subprocess_newv
    test rax, rax
    jz .failed
    mov rdi, rax
    ccall g_object_unref
    jmp .release
.failed:
    mov rdi, r13
    mov esi, 1
    call notify_user
.release:
    mov rdi, r12
    ccall g_ptr_array_unref
.done:
    finish

func prepend_arg
    ccall g_strdup
    mov rdx, rax
    xor esi, esi
    mov rdi, r12
    ccall g_ptr_array_insert
    finish

func dispatch
    mov ebx, edi
    mov dword [focus_hit], 0
    call queue_update
    cmp ebx, REVEAL_ITEM
    je .reveal
    cmp ebx, LANG_MENU
    je .languages
    lea edi, [rbx-DISK_MOUNT]
    cmp edi, DISK_REPAIR-DISK_MOUNT
    ja .not_disk_action
    call disk_action wrt ..plt
    jmp .out
.not_disk_action:
    lea eax, [rbx-LANG_BASE]
    cmp eax, LANGUAGES
    jb .language
    cmp ebx, SIDE_BASE
    jae .side
    ; Nueva carpeta (1) y Nuevo archivo (2) no se verían en la galería.
    lea eax, [rbx-1]
    cmp eax, 1
    ja .create
    cmp dword [gallery_mode], 0
    je .create
    lea rdi, [gallery_create]
    xor esi, esi
    call notify_user
    jmp .out
.create:
    cmp ebx, 9
    jbe .action
    route OPEN, .open
    route UP, .up
    route HOME, .home
    route BACK, .back
    route FORWARD, .forward
    route ADDRESS, .address
    route FILTER, .filter
    route RECURSIVE, .filter
    route APPEARANCE, .appearance
    route UNDO, .undo
    route SHOW_HIDDEN, .hidden
    route REFRESH, .refresh
    route SIDEBAR, .sidebar
    route INSPECT, .inspector
    route GRID, .view
    route LIST, .view
    route GALLERY_VIEW, .gallery_view
    route SELECT_ALL, .select
    route UNSELECT, .clear
    route DISMISS, .dismiss
    route HELP, .menu
    route QUIT, .quit
    route MINIMIZE, .minimize
    route MAXIMIZE, .maximize
    route FAVORITE, .favorite
    route ADD_SHORTCUT, .shortcut
    route ACTIVITY, .activity
    route RECENT_FOLDERS, .activity
    route CODE_ITEM, .external
    route TERM_ITEM, .external
    route CODE_HERE, .external
    route TERM_HERE, .external
    cmp ebx, GALLERY_ITEM
    jb .not_gallery
    cmp ebx, GALLERY_MORE
    ja .not_gallery
    mov edi, ebx
    call gallery_command
    jmp .out
.not_gallery:
    cmp ebx, VIEW_CLOSE
    jb .not_viewer
    cmp ebx, OPEN_EXTERNAL
    ja .not_viewer
    mov edi, ebx
    call viewer_command
    jmp .out
.not_viewer:
    cmp ebx, NEW_TAB
    jb .old
    cmp ebx, PANE_RIGHT
    ja .out
    mov edi, ebx
    call workspace_dispatch
    jmp .out
.reveal:
    call reveal_item
    jmp .out
.languages:
    call language_menu
    jmp .out
.language:
    ; Los nombres de la ruta, los lugares y el título se vuelven a componer.
    mov edi, eax
    call i18n_select
    mov qword [count_items], 0     ; el visor vuelve a componer «n de m»
    call dismiss_notice            ; su copia seguiría en el idioma anterior
    call update_location
    jmp .out
.external:
    call external_open
    jmp .out
.activity:
    mov dword [act_mode], 0
    cmp ebx, RECENT_FOLDERS
    jne .show_activity
    mov dword [act_mode], VISIT_RECENT
.show_activity:
    call activity_open
    jmp .out
.shortcut:
    call shortcuts_add
    jmp .out
.appearance:
    cmp dword [edit_mode], ADDRESS
    jne .keep_filter
    call edit_end
.keep_filter:
    call dismiss_notice
    call appearance_open
    jmp .out
.undo:
    cmp dword [action_busy], 0
    jne .out
    call undo_request
    jmp .out
.old:
    cmp ebx, SORT_NAME
    jb .out
    cmp ebx, SORT_ZA
    jbe .sort
    cmp ebx, MENU_NEW
    jb .out
    cmp ebx, MENU_ITEM
    jbe .menu
    sub ebx, CRUMB_A
    cmp ebx, [crumb_count]
    jae .out
    lea rax, [crumb_paths]
    mov rdi, [rax+rbx*8]
    call navigate
    jmp .out
.side:
    mov edi, ebx
    call sidebar_click
    jmp .out
.action:
    cmp dword [edit_mode], ADDRESS
    jne .execute
    call edit_end
.execute:
    mov edi, ebx
    call do_action
    jmp .out
.open:
    call open_selection
    jmp .out
.up:
    call up_folder
    jmp .out
.home:
    mov rdi, [home_dir]
    call navigate
    jmp .out
.back:
    xor edi, edi
    call travel
    jmp .out
.forward:
    mov edi, 1
    call travel
    jmp .out
.address:
    mov rdi, [fm_path]
    ccall g_filename_display_name
    mov r12, rax
    mov edi, ADDRESS
    mov rsi, r12
    call edit_start
    mov rdi, r12
    ccall g_free
    jmp .out
.filter:
    mov edi, FILTER
    lea rsi, [empty]
    call edit_start
    xor edi, edi
    ; La galería ya recorre las subcarpetas: allí ambos atajos filtran.
    cmp dword [gallery_mode], 0
    jne .filter_mode
    cmp ebx, RECURSIVE
    sete dil
.filter_mode:
    cmp edi, [recursive_mode]
    je .out
    mov dword [hard_reset], 1
    call model_recursive
    jmp .out
.hidden:
    xor dword [hidden], 1
    mov dword [hard_reset], 1
    mov edi, [hidden]
    call model_hidden
    jmp .out
.refresh:
    call refresh_view
    jmp .out
.sidebar:
    mov dword [side_hidden], 1
    cmp dword [side_w], 0
    jne .out
    ; Si ambos paneles no caben, mostrar el solicitado.
    mov dword [side_hidden], 2
    cmp dword [split_active], 0
    je .single_side
    cmp dword [win_w], 1062
    jb .hide_inspector
.single_side:
    cmp dword [win_w], 968
    jae .out
.hide_inspector:
    mov dword [inspecting], 0
    jmp .out
.inspector:
    xor dword [inspecting], 1
    jmp .out
.gallery_view:
    cmp dword [gallery_mode], 0
    jne .out
    call gallery_enter
    jmp .out
.view:
    ; Iconos y Lista también salen de la galería.
    cmp dword [gallery_mode], 0
    je .chosen
    call gallery_exit
.chosen:
    sub ebx, GRID
    cmp ebx, [list_mode]
    je .out
    mov [list_mode], ebx
    mov edi, 1
    call views_reset
    jmp .out
.select:
    mov edi, 1
    call views_select
    jmp .out
.dismiss:
    mov r12, [notice]
    call dismiss_notice
    cmp dword [action_busy], 0
    je .escape
    mov edi, 9
    call do_action
    jmp .out
.escape:
    ; En la galería, Esc quita primero el aviso y la selección, y luego sale.
    cmp dword [gallery_mode], 0
    je .clear
    test r12, r12
    jnz .clear
    cmp dword [selection_count], 0
    jne .clear
    call gallery_exit
    jmp .out
.clear:
    xor edi, edi
    call views_select
    jmp .out
.favorite:
    call favorites_toggle
    jmp .out
.sort:
    cmp ebx, SORT_ZA
    je .reverse
    sub ebx, SORT_NAME
    cmp ebx, [sort_kind]
    je .reverse
    mov [sort_kind], ebx
    xor eax, eax
    test ebx, ebx
    setnz al
    mov [descending], eax
    jmp .sort_now
.reverse:
    xor dword [descending], 1
.sort_now:
    mov dword [hard_reset], 1
    mov edi, [sort_kind]
    mov esi, [descending]
    call model_sort
    jmp .out
.menu:
    mov edi, ebx
    call hit_position
    mov edi, ebx
    call popup_menu
    jmp .out
.minimize:
    mov rdi, [fm_window]
    ccall SDL_MinimizeWindow
    jmp .out
.maximize:
    mov rdi, [fm_window]
    ccall SDL_GetWindowFlags
    mov rdi, [fm_window]
    test eax, 0x80
    jnz .restore
    ccall SDL_MaximizeWindow
    jmp .out
.restore:
    ccall SDL_RestoreWindow
    jmp .out
.quit:
    cmp dword [action_busy], 0
    je .exit
    lea rdi, [wait_op]
    mov esi, 1
    call notify_user
    jmp .out
.exit:
    mov dword [quitting], 1
.out:
    finish
