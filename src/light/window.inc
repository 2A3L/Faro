; Cuando no se anuncian decoraciones del compositor, ofrecer acciones de
; ventana en el propio encabezado sin cargar un segundo toolkit.
section .rodata
ui_minimize: db "ui-minimize",0
ui_maximize: db "ui-maximize",0

section .text
func window_controls
    cmp dword [wl_needs_controls], 0
    je .done
    mov ebx, [win_w]
    sub ebx, 116
    fill ebx,17,1,28,LINE,0
    add ebx, 6
    button MINIMIZE,ebx,13,ui_minimize
    add ebx, 34
    button MAXIMIZE,ebx,13,ui_maximize
    add ebx, 34
    button QUIT,ebx,13,ui_close
.done:
    finish

; SDL_HitTestResult(window, SDL_Point *, data). Los extremos tienen prioridad
; para redimensionar. Las zonas con un botón no inician el arrastre.
func window_hit
    xor eax, eax
    cmp dword [disk_active], 0
    jne .done
    cmp dword [appearance_active], 0
    jne .done
    cmp dword [conflict_active], 0
    jne .done
    cmp dword [menu_kind], 0
    jne .done
    mov ebx, [edit_mode]
    test ebx, ebx
    jz .position
    cmp ebx, ADDRESS
    jb .done
.position:
    mov r12d, [rsi]
    mov r13d, [rsi+4]
    mov r14d, [win_w]
    mov r15d, [win_h]
    sub r14d, r12d
    sub r15d, r13d
    cmp r13d, 5
    jl .top
    cmp r15d, 5
    jle .bottom
    cmp r12d, 5
    jl .left
    cmp r14d, 5
    jle .right
    cmp dword [viewer_mode], 0
    je .browser
    cmp dword [viewer_mode], VIEW_PREVIEW
    je .done
    cmp dword [v_screen], 0
    jne .done
    cmp r13d, 56
    jl .drag
    jmp .done
.browser:
    cmp r13d, 62
    jl .drag
    cmp r12d, [view_x]
    jl .done
    ; La tira de pestañas desplaza la barra y el encabezado hacia abajo.
    mov ecx, [top_y]
    lea edx, [rcx+62]
    cmp r13d, edx
    jl .drag
    add ecx, 136
    cmp r13d, ecx
    jge .done
    cmp r14d, [inspector_w]
    jle .done
.drag:
    cmp dword [edit_mode], ADDRESS
    jae .done
    mov edi, r12d
    mov esi, r13d
    call hit_test
    test eax, eax
    sete al
    movzx eax, al
    jmp .done
.top:
    mov eax, 2
    cmp r12d, 14
    jl .done
    mov eax, 4
    cmp r14d, 14
    jle .done
    mov eax, 3
    jmp .done
.bottom:
    mov eax, 8
    cmp r12d, 14
    jl .done
    mov eax, 6
    cmp r14d, 14
    jle .done
    mov eax, 7
    jmp .done
.left:
    mov eax, 9
    jmp .done
.right:
    mov eax, 5
.done:
    finish
