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
    route 0x100, .close
    route 0x210, .close
    route 0x20d, .leave
    route 0x300, .key
    route 0x303, .text
    route 0x400, .motion
    route 0x401, .press
    route 0x402, .release
    route 0x403, .wheel
    route 0x1000, .drop
    cmp ebx, 0x202
    jb .done
    cmp ebx, 0x21a
    jbe .dirty
    jmp .done
.close:
    mov edi, QUIT
    call dispatch
    jmp .done
.drop:
    ; Soltar una carpeta en la ventana navega a ella. Nunca copia ni mueve.
    cmp dword [edit_mode], 0
    jne .done
    mov rdi, [event+40]
    test rdi, rdi
    jz .done
    mov esi, 4
    ccall g_file_test
    test eax, eax
    jz .done
    call menu_close
    mov rdi, [event+40]
    call navigate
    jmp .done
.leave:
    mov dword [mouse_x], -1
    mov dword [mouse_y], -1
    call pointer_motion
    jmp .dirty
.motion:
    call mouse_position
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
    call cancel_tip
    mov dword [focus_hit], 0
    call mouse_position
    movzx ebx, byte [event+24]
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    cmp dword [menu_kind], 0
    je .editor
    cmp ebx, 1
    jne .hide
    call menu_click
    jmp .dirty
.hide:
    call menu_close
    jmp .dirty
.editor:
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
    cmp ebx, 4
    je .back
    cmp ebx, 5
    je .forward
    cmp ebx, 3
    jne .done
.view:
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
.back:
    mov edi, BACK
    call dispatch
    jmp .dirty
.forward:
    mov edi, FORWARD
    call dispatch
    jmp .dirty
.release:
    mov dword [dragging], 0
    call edit_release
    call views_release
    jmp .done
.wheel:
    call cancel_tip
    mov dword [focus_hit], 0
    cmp dword [menu_kind], 0
    jne .done
    mov eax, [edit_mode]
    test eax, eax
    jz .scroll
    cmp eax, ADDRESS
    jb .done
.scroll:
    movss xmm0, [event+28]
    mulss xmm0, [wheel_scale]
    cvtss2si edi, xmm0
    cmp dword [event+32], 0
    je .where
    neg edi
.where:
    cvttss2si eax, [event+36]
    cmp eax, [side_w]
    jb .side
    sub eax, [view_x]
    cmp eax, [view_w]
    jae .inspect_scroll
    call views_scroll
    jmp .dirty
.inspect_scroll:
    call inspector_scroll
    jmp .dirty
.side:
    call sidebar_scroll
    jmp .dirty
.key:
    call cancel_tip
    mov edi, [event+28]
    movzx esi, word [event+32]
    call key_input
    jmp .done
.text:
    cmp dword [edit_mode], 0
    je .done
    cmp dword [menu_kind], 0
    jne .done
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
    cmp dword [menu_kind], 0
    je .editor
    call menu_key
    jmp .done
.editor:
    cmp dword [edit_mode], 0
    je .normal
    call edit_key
    test eax, eax
    jnz .done
.normal:
    test r12d, MOD_ALT
    jnz .alt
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
    key 27, DISMISS
    key 0x4000003a, HELP
    key 0x4000003b, 3
    key 0x4000003d, INSPECT
    key 0x4000003e, REFRESH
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
    key 0x40000050, BACK
    key 0x4000004f, FORWARD
    key 0x40000052, UP
    key 0x4000004a, HOME
    key 13, INSPECT
    jmp .done
.ctrl:
    key 'l', ADDRESS
    key 'd', FAVORITE
    key 'f', FILTER
    key 'q', QUIT
    key 'w', QUIT
    key '1', GRID
    key '2', LIST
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

func dispatch
    mov ebx, edi
    mov dword [focus_hit], 0
    call queue_update
    cmp ebx, SIDE_BASE
    jae .side
    cmp ebx, 9
    jbe .action
    route OPEN, .open
    route UP, .up
    route HOME, .home
    route BACK, .back
    route FORWARD, .forward
    route ADDRESS, .address
    route FILTER, .filter
    route SHOW_HIDDEN, .hidden
    route REFRESH, .refresh
    route SIDEBAR, .sidebar
    route INSPECT, .inspector
    route GRID, .view
    route LIST, .view
    route SELECT_ALL, .select
    route UNSELECT, .clear
    route DISMISS, .dismiss
    route HELP, .menu
    route QUIT, .quit
    route MINIMIZE, .minimize
    route MAXIMIZE, .maximize
    route FAVORITE, .favorite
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
    cmp dword [win_w], 968
    jae .out
    mov dword [inspecting], 0
    jmp .out
.inspector:
    xor dword [inspecting], 1
    jmp .out
.view:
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
    call dismiss_notice
    cmp dword [action_busy], 0
    je .clear
    mov edi, 9
    call do_action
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
