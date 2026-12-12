; Todas las órdenes, sean de teclado, de botones o del menú contextual,
; convergen en dispatch. Las entradas conservan sus atajos de edición.
section .text
func clicked
    mov ebx, esi
    call dismiss_menus
    mov edi, ebx
    call dispatch
    finish

func dismiss_menus
    mov rdi, [w_contextPop]
    ccall gtk_popover_popdown
    mov rdi, [w_newPop]
    ccall gtk_popover_popdown
    mov rdi, [w_sortPop]
    ccall gtk_popover_popdown
    mov rdi, [w_morePop]
    ccall gtk_popover_popdown
    finish

func dispatch
    cmp edi, 9
    jbe .file
    cmp edi, FAVORITE
    je .favorite
    cmp edi, HOME
    jae .place
    cmp edi, SORT_NAME
    jae .sort
    cmp edi, OPEN
    je .open
    cmp edi, BACK
    je .back
    cmp edi, FORWARD
    je .forward
    cmp edi, UP
    je .up
    cmp edi, ADDRESS
    je .address
    cmp edi, FILTER
    je .filter
    cmp edi, SHOW_HIDDEN
    je .hidden
    cmp edi, REFRESH
    je .refresh
    cmp edi, SIDEBAR
    je .sidebar
    cmp edi, INSPECT
    je .inspect
    cmp edi, GRID
    je .grid
    cmp edi, LIST
    je .list
    cmp edi, UNSELECT
    je .unselect
    cmp edi, DISMISS
    je .dismiss
    cmp edi, HELP
    je .help
    cmp edi, QUIT
    je .quit
    jmp .end
.file:
    ccall do_action
    jmp .end
.favorite:
    ccall favorites_toggle
    jmp .end
.place:
    sub edi, HOME
    lea rax, [places]
    mov rdi, [rax+rdi*8]
    call navigate
    jmp .end
.sort:
    sub edi, SORT_NAME
    call sort_view
    jmp .end
.open:
    call open_selection
    jmp .end
.back:
    xor edi, edi
    call travel
    jmp .end
.forward:
    mov edi, 1
    call travel
    jmp .end
.up:
    call up_folder
    jmp .end
.address:
    call show_address
    jmp .end
.filter:
    cmp dword [searching], 0
    je .search
    call close_editors
    call focus_view
    jmp .end
.search:
    call show_filter
    jmp .end
.hidden:
    xor dword [hidden], 1
    mov edi, [hidden]
    ccall model_hidden
    visible hiddenTag, [hidden]
    active menuHidden, [hidden]
    call queue_update
    jmp .end
.refresh:
    call refresh_view
    jmp .end
.sidebar:
    xor dword [side_hidden], 1
    call fit_window
    jmp .end
.inspect:
    xor dword [inspecting], 1
    call fit_window
    visible details, [inspecting]
    active detailsToggle, [inspecting]
    call queue_update
    jmp .end
.grid:
    xor edi, edi
    call switch_view
    jmp .end
.list:
    mov edi, 1
    call switch_view
    jmp .end
.unselect:
    mov rdi, [fm_selection]
    ccall gtk_selection_model_unselect_all
    call focus_view
    jmp .end
.dismiss:
    visible notice, 0
    jmp .end
.help:
    call help_dialog
    jmp .end
.quit:
    mov rdi, [fm_window]
    ccall gtk_window_close
.end:
    finish

; Distingue un GtkText interno de GtkEntry de la vista que tiene el foco.
func entry_has_focus
    mov rdi, [fm_window]
    ccall gtk_window_get_focus
    mov rbx, rax
    test rax, rax
    jz .done
    mov rdi, rbx
    mov rsi, [w_filter]
    ccall gtk_widget_is_ancestor
    test eax, eax
    jnz .done
    mov rdi, rbx
    mov rsi, [w_location]
    ccall gtk_widget_is_ancestor
.done:
    finish

%macro shortcut 2
    cmp ebx, %1
    jne %%next
    mov edi, %2
    jmp .perform
%%next:
%endmacro

func key_pressed
    mov r12d, ecx
    mov edi, esi
    ccall gdk_keyval_to_lower
    mov ebx, eax
    mov rdi, [w_contextPop]
    ccall gtk_widget_get_visible
    test eax, eax
    jnz .pass
    mov rdi, [w_morePop]
    ccall gtk_widget_get_visible
    test eax, eax
    jnz .pass
    mov rdi, [w_newPop]
    ccall gtk_widget_get_visible
    test eax, eax
    jnz .pass
    mov rdi, [w_sortPop]
    ccall gtk_widget_get_visible
    test eax, eax
    jnz .pass
    test r12d, 8                       ; GDK_ALT_MASK
    jnz .alt
    test r12d, 4                       ; GDK_CONTROL_MASK
    jnz .ctrl
    cmp ebx, 0xff1b
    je .escape
    shortcut 0xffbe, HELP
    shortcut 0xffc1, INSPECT
    shortcut 0xffc2, REFRESH
    shortcut 0xffc6, SIDEBAR
    call entry_has_focus
    test eax, eax
    jnz .pass
    shortcut 0xffbf, 3
    shortcut 0xffff, 6
    shortcut 0xff08, UP
    shortcut '/', ADDRESS
    cmp ebx, 0xff0d
    je .enter
    cmp ebx, 0xff8d
    je .enter
    jmp .pass
.enter:
    ccall model_count
    test eax, eax
    jz .pass
    mov edi, OPEN
    jmp .perform
.alt:
    shortcut 0xff51, BACK
    shortcut 0xff53, FORWARD
    shortcut 0xff52, UP
    shortcut 0xff50, HOME
    shortcut 0xff0d, INSPECT
    jmp .pass
.ctrl:
    shortcut 'l', ADDRESS
    shortcut 'd', FAVORITE
    cmp ebx, 'f'
    je .search
    shortcut 'q', QUIT
    shortcut 'w', QUIT
    shortcut '1', GRID
    shortcut '2', LIST
    shortcut 'h', SHOW_HIDDEN
    shortcut 'r', REFRESH
    test r12d, 1                       ; GDK_SHIFT_MASK
    jz .plain
    shortcut 'n', 1
    shortcut 'c', 8
    shortcut 'a', UNSELECT
.plain:
    shortcut 'n', 2
    call entry_has_focus
    test eax, eax
    jnz .pass
    shortcut 'c', 4
    shortcut 'x', 5
    shortcut 'v', 7
    cmp ebx, 'a'
    jne .pass
    mov rdi, [fm_selection]
    ccall gtk_selection_model_select_all
    jmp .consumed
.search:
    call show_filter
    jmp .consumed
.escape:
    cmp dword [editing], 0
    jne .hide_address
    cmp dword [searching], 0
    jne .hide_filter
    cmp dword [action_busy], 0
    jne .cancel
    visible notice, 0
    mov edi, UNSELECT
    jmp .perform
.cancel:
    mov edi, 9
    jmp .perform
.hide_address:
    call hide_address
    call focus_view
    jmp .consumed
.hide_filter:
    call close_editors
    call focus_view
    jmp .consumed
.perform:
    call dispatch
.consumed:
    mov eax, 1
    jmp .done
.pass:
    xor eax, eax
.done:
    finish

; Botones de navegación de ratones de cinco botones (X11/Wayland 8 y 9).
func setup_pointer
    ccall gtk_gesture_click_new
    mov rbx, rax
    mov rdi, rax
    xor esi, esi
    ccall gtk_gesture_single_set_button
    mov rdi, rbx
    mov esi, 1
    ccall gtk_event_controller_set_propagation_phase
    connect rbx, pressed, mouse_button
    mov rdi, [fm_window]
    mov rsi, rbx
    ccall gtk_widget_add_controller
    finish

func mouse_button
    ccall gtk_gesture_single_get_current_button
    cmp eax, 8
    je .past
    cmp eax, 9
    jne .done
    mov edi, 1
    jmp .go
.past:
    xor edi, edi
.go:
    call travel
.done:
    finish

; Anclar el popover al panel estable, nunca a un GtkListItem reciclable.
; Entradas: índice, widget local, x e y en XMM0 y XMM1 (double).
func item_menu
    mov ebx, edi
    cvtsd2ss xmm0, xmm0
    cvtsd2ss xmm1, xmm1
    movss [rsp], xmm0
    movss [rsp+4], xmm1
    mov rdi, rsi
    mov rsi, [w_mainPane]
    mov rdx, rsp
    lea rcx, [rsp+8]
    ccall gtk_widget_compute_point
    test eax, eax
    jz .done
    cvttss2si eax, [rsp+8]
    cvttss2si edx, [rsp+12]
    mov [rsp+16], eax
    mov [rsp+20], edx
    mov dword [rsp+24], 1
    mov dword [rsp+28], 1
    mov rdi, [fm_selection]
    mov esi, ebx
    ccall gtk_selection_model_is_selected
    test eax, eax
    jnz .ready
    mov rdi, [fm_selection]
    mov esi, ebx
    mov edx, 1
    ccall gtk_selection_model_select_item
.ready:
    ccall model_count
    xor ebx, ebx
    cmp eax, 1
    sete bl
    sensitive ctxOpen, ebx
    sensitive ctxRename, ebx
    mov rdi, [w_contextPop]
    lea rsi, [rsp+16]
    ccall gtk_popover_set_pointing_to
    mov rdi, [w_contextPop]
    ccall gtk_popover_popup
.done:
    finish
