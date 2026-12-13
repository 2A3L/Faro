; El arrastre es una copia. Un movimiento exige la intención explícita de
; cortar. Cada oferta entrante se reúne completa antes de iniciar un lote.
extern action_import_into
section .rodata
drop_label: db "Copiar aquí",0
drag_label: db "Arrastra para copiar",0
drop_bad: db "No se pudo aceptar la selección. Usa archivos locales.",0
drop_stale: db "La selección cambió durante el arrastre.",0
drag_icon: db "ui-transfer",0
section .bss
alignb 8
received_paths: resq 1
outgoing_paths: resq 1
file_armed: resd 1
file_deferred: resd 1
after_drag: resd 1
file_origin: resd 1
file_x: resd 1
file_y: resd 1
external_drag: resd 1
drop_invalid: resd 1
drop_x: resd 1
drop_y: resd 1
drop_over: resd 1

section .text
func mouse_pane_focus
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call pane_at_xy
    cmp eax, -1
    je .done
    cmp eax, [current_slot]
    je .done
    mov edi, eax
    call pane_focus
.done:
    finish

func file_cancel
    mov dword [file_armed], 0
    mov dword [file_deferred], 0
    xor edi, edi
    xchg rdi, [outgoing_paths]
    test rdi, rdi
    jz .done
    ccall g_ptr_array_unref
    call queue_update
.done:
    finish

func file_press
    call file_cancel
    xor eax, eax
    xchg eax, [after_drag]
    test eax, eax
    jz .normal
    ; SDL cuenta también las pulsaciones que originan un arrastre.
    ; El siguiente gesto no abre ni ejecuta el elemento arrastrado.
    mov byte [event+26], 1
.normal:
    cmp byte [event+26], 1
    jne .pass
    cmp dword [action_busy], 0
    jne .pass
    ccall SDL_GetModState
    test eax, MOD_CTRL|MOD_SHIFT
    jnz .pass
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    mov [file_x], edi
    mov [file_y], esi
    call views_index_at
    cmp eax, [item_count]
    jae .pass
    mov edx, [current_slot]
    mov [file_origin], edx
    mov dword [file_armed], 1
    cmp dword [selection_count], 1
    jbe .pass
    mov rcx, [items]
    mov rdx, [rcx+rax*8]
    cmp dword [rdx+Item.selected], 0
    je .pass
    ; Un clic sin movimiento seleccionará sólo uno al soltar. Al iniciar
    ; un arrastre sobre la selección se conserva el lote completo.
    mov dword [file_deferred], 1
    mov eax, 1
    jmp .done
.pass:
    xor eax, eax
.done:
    finish

func capture_drag
    cmp qword [outgoing_paths], 0
    jne .ready
    mov eax, [file_origin]
    cmp eax, [current_slot]
    jne .cancel
    call model_paths
    mov [outgoing_paths], rax
    cmp dword [rax+8], 0
    je .cancel
    call cancel_tip
    mov dword [after_drag], 1
    mov dword [file_deferred], 0
.ready:
    mov eax, 1
    jmp .done
.cancel:
    call file_cancel
    xor eax, eax
.done:
    finish

func file_motion
    xor eax, eax
    cmp dword [file_armed], 0
    je .done
    test byte [event+24], 1
    jz .cancel
    mov edx, [mouse_x]
    cmp edx, [win_w]
    jae .external
    mov ecx, [mouse_y]
    cmp ecx, [win_h]
    jae .external
    sub edx, [file_x]
    sub ecx, [file_y]
    imul edx, edx
    imul ecx, ecx
    add ecx, edx
    cmp ecx, 49
    jb .done
    call capture_drag
    jmp .done
.external:
    call drag_leave
    mov eax, 1
    jmp .done
.cancel:
    call file_cancel
    xor eax, eax
.done:
    finish

func drag_leave
    cmp dword [file_armed], 0
    je .done
    cmp dword [external_drag], 0
    jne .cleanup
    call capture_drag
    test eax, eax
    jz .done
    call drag_verify
    test eax, eax
    jz .cleanup
    mov rdi, [outgoing_paths]
    cmp dword [wl_native], 0
    jne .wl
    call drag_x_start
    mov [external_drag], eax
    jmp .started
.wl:
    call drag_wl_start
.started:
    test eax, eax
    jz .failed
    jmp .cleanup
.failed:
    lea rdi, [drop_bad]
    mov esi, 1
    call notify_user
.cleanup:
    call file_cancel
    call views_release
    mov dword [dragging], 0
.done:
    finish

func drag_tick
    cmp dword [wl_native], 0
    jne .wl
    cmp dword [external_drag], 0
    je .done
    call drag_x_tick
    mov [external_drag], eax
    jmp .done
.wl:
    call drag_wl_tick
.done:
    finish

; Mismo control en la entrega a XDND/Wayland y al soltar entre paneles.
; El modelo comprueba identidad. La comparación evita cambiar la selección
; después del inicio del gesto por una actualización del directorio.
func drag_verify
    mov rbx, [outgoing_paths]
    call model_paths
    mov r12, rax
    mov eax, [file_origin]
    cmp eax, [current_slot]
    jne .stale
    mov r13d, [rbx+8]
    cmp r13d, [r12+8]
    jne .stale
.loop:
    dec r13d
    mov rax, [rbx]
    mov rdi, [rax+r13*8]
    mov rax, [r12]
    mov rsi, [rax+r13*8]
    ccall strcmp
    test eax, eax
    jnz .stale
    test r13d, r13d
    jnz .loop
    mov rdi, r12
    ccall g_ptr_array_unref
    mov eax, 1
    jmp .done
.stale:
    mov rdi, r12
    ccall g_ptr_array_unref
    lea rdi, [drop_stale]
    mov esi, 1
    call notify_user
    xor eax, eax
.done:
    finish

func file_release
    cmp dword [file_armed], 0
    je .done
    mov dword [file_armed], 0
    cmp dword [file_deferred], 0
    je .drop
    mov edi, [file_x]
    mov esi, [file_y]
    mov edx, 1
    mov ecx, 1
    xor r8d, r8d
    call views_click
    jmp .clear
.drop:
    cmp qword [outgoing_paths], 0
    je .clear
    call drag_verify
    test eax, eax
    jz .clear
    xor edi, edi
    xchg rdi, [outgoing_paths]
    mov esi, [mouse_x]
    mov edx, [mouse_y]
    mov ecx, 1
    call put_paths
    call queue_update
.clear:
    call file_cancel
.done:
    finish

; Se hace cargo del GPtrArray en todos los casos, también si se suelta
; sobre una barra, una ruta no válida o la propia selección.
func put_paths
    mov rbx, rdi
    mov r12d, esi
    mov r13d, edx
    mov r14d, ecx
    cmp dword [action_busy], 0
    jne .discard
    cmp dword [appearance_active], 0
    jne .discard
    mov eax, [edit_mode]
    test eax, eax
    jz .position
    cmp eax, ADDRESS
    jb .discard
.position:
    mov edi, r12d
    mov esi, r13d
    call pane_at_xy
    cmp eax, -1
    je .discard
    cmp eax, [current_slot]
    je .item
    mov edi, eax
    call pane_focus
    xor r14d, r14d
.item:
    xor r15d, r15d
    mov edi, r12d
    mov esi, r13d
    call views_index_at
    cmp eax, [item_count]
    jae .panel
    mov rcx, [items]
    mov rdi, [rcx+rax*8]
    cmp dword [rdi+Item.dir], 0
    je .panel
    mov eax, [rdi+Item.mode]
    and eax, 0xf000
    cmp eax, 0x4000
    jne .discard
    test r14d, r14d
    jz .folder
    cmp dword [rdi+Item.selected], 0
    jne .discard
.folder:
    call model_item_path
    test rax, rax
    jz .discard
    mov r15, rax
    jmp .apply
.panel:
    test r14d, r14d
    jnz .discard
.apply:
    mov rdi, rbx
    mov esi, 4
    mov rdx, r15
    call action_import_into
    mov rdi, r15
    ccall g_free
    jmp .done
.discard:
    mov rdi, rbx
    ccall g_ptr_array_unref
.done:
    finish

func clear_offer
    xor edi, edi
    xchg rdi, [received_paths]
    test rdi, rdi
    jz .reset
    ccall g_ptr_array_unref
.reset:
    mov dword [drop_invalid], 0
    mov dword [drop_over], 0
    call queue_update
    finish

func receive_drop
    mov ebx, [event]
    cmp ebx, 0x1002
    jne .location
    call clear_offer
    call menu_close
    jmp .done
.location:
    cvttss2si eax, [event+20]
    cvttss2si edx, [event+24]
    mov ecx, eax
    or ecx, edx
    jz .type
    mov [drop_x], eax
    mov [drop_y], edx
.type:
    cmp ebx, 0x1004
    jne .file
    mov dword [drop_over], 1
    call queue_update
    jmp .done
.file:
    cmp ebx, 0x1003
    je .complete
    cmp dword [drop_invalid], 0
    jne .done
    mov r12, [event+40]
    test r12, r12
    jz .reject
    cmp byte [r12], '/'
    jne .reject
    cmp byte [r12+1], 0
    je .reject
    mov rdi, r12
    mov esi, 4096
    ccall strnlen
    cmp eax, 4096
    jae .reject
    cmp qword [received_paths], 0
    jne .append
    mov rdi, [g_free wrt ..got]
    ccall g_ptr_array_new_with_free_func
    mov [received_paths], rax
.append:
    mov rax, [received_paths]
    cmp dword [rax+8], 65536
    jae .reject
    mov rdi, r12
    ccall g_strdup
    mov rsi, rax
    mov rdi, [received_paths]
    ccall g_ptr_array_add
    jmp .done
.reject:
    mov dword [drop_invalid], 1
    jmp .done
.complete:
    cmp dword [drop_invalid], 0
    je .deliver
    lea rdi, [drop_bad]
    mov esi, 1
    call notify_user
    jmp .clear
.deliver:
    xor edi, edi
    xchg rdi, [received_paths]
    test rdi, rdi
    jz .clear
    mov esi, [drop_x]
    mov edx, [drop_y]
    xor ecx, ecx
    call put_paths
.clear:
    call clear_offer
.done:
    finish

func drop_shutdown
    call clear_offer
    call file_cancel
    cmp dword [wl_native], 0
    je .x
    call drag_wl_close
    jmp .done
.x:
    call drag_x_close
.done:
    finish

func draw_drag
    cmp qword [outgoing_paths], 0
    jne .local
    cmp dword [drop_over], 0
    je .done
    mov ebx, [drop_x]
    mov r12d, [drop_y]
    jmp .label
.local:
    mov ebx, [mouse_x]
    mov r12d, [mouse_y]
.label:
    lea r13, [drag_label]
    mov edi, ebx
    mov esi, r12d
    call pane_at_xy
    cmp eax, -1
    je .draw
    cmp qword [outgoing_paths], 0
    je .copy
    cmp eax, [current_slot]
    jne .copy
    mov edi, ebx
    mov esi, r12d
    call views_index_at
    cmp eax, [item_count]
    jae .draw
    mov rdx, [items]
    mov rax, [rdx+rax*8]
    cmp dword [rax+Item.dir], 0
    je .draw
    cmp dword [rax+Item.selected], 0
    jne .draw
.copy:
    lea r13, [drop_label]
.draw:
    add ebx, 13
    add r12d, 14
    mov eax, [win_w]
    sub eax, 194
    cmp ebx, eax
    cmovg ebx, eax
    mov eax, [win_h]
    sub eax, 46
    cmp r12d, eax
    cmovg r12d, eax
    fill ebx,r12d,186,38,ACCENT,9
    inc ebx
    inc r12d
    fill ebx,r12d,184,36,PANEL,8
    lea edi, [rbx+11]
    lea esi, [r12+8]
    mov edx, 20
    lea rcx, [drag_icon]
    call icon
    lea edi, [rbx+39]
    lea esi, [r12+8]
    mov edx, 142
    mov rcx, r13
    mov r8d, INK
    mov r9d, 13|BOLD
    call text
.done:
    finish
