; Un solo gesto por ventana. La ranura dueña sigue siendo la misma cuando
; draw_workspace proyecta provisionalmente el modelo del panel vecino.
global marquee_state, marquee_press, marquee_update, marquee_tick
global marquee_release, marquee_cancel
extern cr, queue_update
section .bss
alignb 8
box_before: resq 1             ; un byte por elemento, solo durante el gesto
box_focus:  resq 1             ; cursor y ancla originales para Esc
box_tick:   resq 1
marquee_state: resd 1          ; 0 libre, 1 clic pendiente, 2 marco
box_slot:   resd 1
box_mod:    resd 1
box_x:      resd 1
box_y:      resd 1
box_scroll: resd 1
box_count:  resd 1
box_left:   resd 1
box_right:  resd 1
box_top:    resd 1             ; y con desplazamiento en coordenadas de ventana
box_bottom: resd 1
box_first:  resd 1             ; índices de la primera columna de cada fila
box_last:   resd 1
box_col:    resd 1
box_end:    resd 1

section .rodata
align 8
box_opacity: dq 0.17
box_line: dq 1.5
section .text

; El icono y la etiqueta conservan el arrastre de archivos. El margen y
; los huecos de la propia celda admiten un marco incluso en vistas llenas.
; Con Ctrl se permite empezar también encima de un elemento.
func marquee_press
    mov r15d, edi
    cmp dword [loading], 0
    jne .pass
    mov ebx, [mouse_x]
    mov r12d, [mouse_y]
    sub ebx, [view_x]
    cmp ebx, [view_w]
    jae .pass
    sub r12d, [view_y]
    cmp r12d, [view_h]
    jae .pass
    call layout
    mov ebx, [mouse_x]
    mov r12d, [mouse_y]
    cmp r12d, [body_y]
    jl .pass
    cmp dword [thumb_h], 0
    je .content
    mov eax, ebx
    sub eax, [body_x]
    cmp eax, [body_w]
    jge .pass
.content:
    test r15d, MOD_CTRL | MOD_SHIFT
    jnz .arm
    mov edi, ebx
    mov esi, r12d
    call hit
    cmp eax, [item_count]
    jae .arm
    mov r13, [items]
    mov r13, [r13 + rax*8]
    sub ebx, [body_x]
    cmp dword [list_mode], 0
    jne .list
    ; La posición horizontal coincide con draw_cell aun si el ancho no
    ; es múltiplo exacto del número de columnas.
    xor edx, edx
    div dword [ncols]
    mov eax, edx
    imul eax, [body_w]
    mov r14d, eax
    xor edx, edx
    div dword [ncols]
    sub ebx, eax
    mov ecx, eax
    mov eax, r14d
    add eax, [body_w]
    xor edx, edx
    div dword [ncols]
    sub eax, ecx
    mov r14d, eax
    shr eax, 1
    sub ebx, eax
    jns .vertical
    neg ebx
.vertical:
    mov eax, r12d
    sub eax, [body_y]
    add eax, [scroll_y]
    xor edx, edx
    div dword [step_y]
    cmp edx, [label_top]
    jae .label
    cmp edx, [icon_top]
    jl .arm
    mov eax, [icon_px]
    shr eax, 1
    cmp ebx, eax
    ja .arm
    jmp .pass
.label:
    mov rdi, [r13 + Item.label]
    mov esi, [label_px]
    ccall text_width
    cmp eax, r14d
    jae .pass
    shr eax, 1
    add eax, 5
    cmp ebx, eax
    jle .pass
    jmp .arm
.list:
    cmp ebx, [icon_left]
    jl .arm
    sub ebx, [label_left]
    jl .pass
    cmp ebx, [name_w]
    jge .arm
    mov rdi, [r13 + Item.label]
    mov esi, [label_px]
    ccall text_width
    add eax, 6
    cmp ebx, eax
    jl .pass
.arm:
    mov eax, [current_slot]
    mov [box_slot], eax
    mov [box_mod], r15d
    mov eax, [mouse_x]
    mov [box_x], eax
    mov [box_y], r12d
    mov eax, [scroll_y]
    mov [box_scroll], eax
    mov dword [marquee_state], 1
    mov eax, 1
    jmp .done
.pass:
    xor eax, eax
.done:
    finish

; Un cambio de modelo invalida los índices, incluso si conserva el total.
; En ese caso el modelo nuevo decide qué marcas de selección sobreviven.
func marquee_forget
    mov eax, [current_slot]
    cmp eax, [box_slot]
    jne .end
    mov dword [marquee_state], 0
    xor edi, edi
    xchg rdi, [box_before]
    test rdi, rdi
    jz .end
    ccall g_free
    ccall queue_update
.end:
    finish

func marquee_cancel
    cmp dword [marquee_state], 0
    je .done
    cmp dword [marquee_state], 2
    jne .clear
    mov eax, [current_slot]
    cmp eax, [box_slot]
    jne .done
    mov r8, [items]
    mov r9, [box_before]
    mov ecx, [item_count]
.restore:
    test ecx, ecx
    jz .focus
    dec ecx
    mov rdx, [r8 + rcx*8]
    movzx eax, byte [r9 + rcx]
    mov [rdx + Item.selected], eax
    jmp .restore
.focus:
    mov rax, [box_focus]
    mov [cursor_index], rax
    mov eax, [box_count]
    mov [selection_count], eax
    mov eax, [box_scroll]
    mov [scroll_y], eax
    call remember
.clear:
    call marquee_forget
.done:
    finish

func marquee_release
    xor eax, eax
    cmp dword [marquee_state], 0
    je .done
    call marquee_update
    cmp dword [marquee_state], 2
    je .commit
    call marquee_forget
    mov edi, [box_x]
    mov esi, [box_y]
    mov edx, 1
    mov ecx, 1
    mov r8d, [box_mod]
    call views_click
    xor eax, eax
    jmp .done
.commit:
    call marquee_forget
    mov eax, 1
.done:
    finish

; Convertir un píxel de ventana en la columna correspondiente, con los
; mismos redondeos que hit_rect. Conservar los extremos exteriores vacíos.
box_column:
    sub eax, [body_x]
    js .before
    cmp eax, [body_w]
    jge .after
    inc eax
    imul eax, [ncols]
    dec eax
    xor edx, edx
    div dword [body_w]
    ret
.before:
    mov eax, -1
    ret
.after:
    mov eax, [ncols]
    ret

; Cambiar solo los elementos del marco anterior o actual. La selección
; externa al gesto aditivo conserva las marcas originales al encoger.
; edi=0 restaura el marco anterior, edi=1 aplica el nuevo.
box_mark:
    mov eax, [box_first]
    cmp eax, [box_last]
    jg .done
    mov ecx, [box_col]
    cmp ecx, [box_end]
    jg .done
    mov r8, [items]
    xor r9d, r9d
    test dword [box_mod], MOD_CTRL | MOD_SHIFT
    jz .row
    mov r9, [box_before]
.row:
    mov ecx, [box_col]
    add ecx, eax
    mov edx, [box_end]
    add edx, eax
.next:
    cmp ecx, [item_count]
    jae .done
    mov r10, [r8 + rcx*8]
    mov r11d, edi
    test edi, edi
    jnz .focus
    test r9, r9
    jz .apply
    movzx r11d, byte [r9 + rcx]
    jmp .apply
.focus:
    mov [cursor_index], ecx
.apply:
    mov esi, r11d
    sub esi, [r10 + Item.selected]
    mov [r10 + Item.selected], r11d
    add [selection_count], esi
    inc ecx
    cmp ecx, edx
    jle .next
    add eax, [ncols]
    cmp eax, [box_last]
    jle .row
.done:
    ret

func marquee_update
    mov eax, [current_slot]
    cmp eax, [box_slot]
    jne .done
    cmp dword [marquee_state], 2
    je .bounds
    ; No cambiar nada hasta rebasar el umbral de movimiento.
    mov eax, [mouse_x]
    sub eax, [box_x]
    add eax, 4
    cmp eax, 8
    ja .start
    mov eax, [mouse_y]
    sub eax, [box_y]
    add eax, [scroll_y]
    sub eax, [box_scroll]
    add eax, 4
    cmp eax, 8
    jbe .done
.start:
    mov dword [marquee_state], 2
    mov qword [box_tick], 0
    mov qword [box_first], -1
    mov qword [box_col], -1
    mov rax, [cursor_index]
    mov [box_focus], rax
    mov eax, [selection_count]
    mov [box_count], eax
    mov edi, [item_count]
    inc edi
    ccall g_malloc
    mov [box_before], rax
    mov r8, [items]
    mov ecx, [item_count]
.save:
    test ecx, ecx
    jz .clear
    dec ecx
    mov rdx, [r8 + rcx*8]
    mov esi, [rdx + Item.selected]
    mov [rax + rcx], sil
    jmp .save
.clear:
    test dword [box_mod], MOD_CTRL | MOD_SHIFT
    jnz .bounds
    xor edi, edi
    call fill_selection
.bounds:
    mov eax, [mouse_x]
    mov ecx, [view_x]
    cmp eax, ecx
    cmovl eax, ecx
    add ecx, [view_w]
    dec ecx
    cmp eax, ecx
    cmovg eax, ecx
    mov ecx, [box_x]
    cmp eax, ecx
    jle .horizontal
    xchg eax, ecx
.horizontal:
    mov [box_left], eax
    mov [box_right], ecx
    mov eax, [mouse_y]
    mov ecx, [body_y]
    cmp eax, ecx
    cmovl eax, ecx
    add ecx, [body_h]
    dec ecx
    cmp eax, ecx
    cmovg eax, ecx
    add eax, [scroll_y]
    mov ecx, [box_y]
    add ecx, [box_scroll]
    cmp eax, ecx
    jle .vertical
    xchg eax, ecx
.vertical:
    mov [box_top], eax
    mov [box_bottom], ecx
    ccall queue_update

    ; Excluir el espacio de separación. Una franja delgada puede caer
    ; enteramente en el hueco entre dos columnas o dos filas.
    mov ebx, 12
    mov r15d, 8
    cmp dword [list_mode], 0
    je .limits
    mov ebx, 4
    mov r15d, 3
.limits:
    mov eax, [box_left]
    add eax, ebx
    call box_column
    xor ecx, ecx
    test eax, eax
    cmovs eax, ecx
    mov r12d, eax
    mov eax, [box_right]
    sub eax, ebx
    call box_column
    mov ecx, [ncols]
    dec ecx
    cmp eax, ecx
    cmovg eax, ecx
    mov r13d, eax
    mov eax, [box_top]
    sub eax, [body_y]
    add eax, r15d
    xor edx, edx
    div dword [step_y]
    imul eax, [ncols]
    mov r14d, eax
    mov eax, [box_bottom]
    sub eax, [body_y]
    sub eax, r15d
    js .empty
    xor edx, edx
    div dword [step_y]
    imul eax, [ncols]
.empty:
    mov r15d, eax
    cmp r14d, [box_first]
    jne .changed
    cmp r15d, [box_last]
    jne .changed
    cmp r12d, [box_col]
    jne .changed
    cmp r13d, [box_end]
    je .done
.changed:
    cmp dword [box_first], -1
    je .replace
    xor edi, edi
    call box_mark
.replace:
    mov [box_first], r14d
    mov [box_last], r15d
    mov [box_col], r12d
    mov [box_end], r13d
    mov dword [cursor_index], -1
    test dword [box_mod], MOD_CTRL | MOD_SHIFT
    jz .apply
    mov eax, [box_focus]
    mov [cursor_index], eax
.apply:
    mov edi, 1
    call box_mark
    mov eax, [cursor_index]
    mov [anchor], eax
    call remember
.done:
    finish

; Desplazamiento por los bordes, incluso con el puntero detenido. No
; cambiar el origen del marco ni desplazar el panel vecino.
func marquee_tick
    mov eax, [current_slot]
    cmp eax, [box_slot]
    jne .done
    mov eax, [mouse_y]
    sub eax, [body_y]
    cmp eax, 10
    jl .up
    add eax, 10
    cmp eax, [body_h]
    jl .done
    mov ebx, 14
    mov eax, [scroll_y]
    cmp eax, [scroll_max]
    jge .done
    jmp .time
.up:
    mov ebx, -14
    cmp dword [scroll_y], 0
    je .done
.time:
    ccall SDL_GetTicks
    cmp rax, [box_tick]
    jb .done
    add rax, 16
    mov [box_tick], rax
    mov edi, ebx
    call views_scroll
    call marquee_update
.done:
    finish

func marquee_draw
    cmp dword [marquee_state], 2
    jne .end
    mov eax, [current_slot]
    cmp eax, [box_slot]
    jne .end
    mov edi, [view_x]
    mov esi, [body_y]
    mov edx, [view_w]
    mov ecx, [body_h]
    ccall push_clip
    mov edi, ACCENT
    ccall paint_color
    mov rbx, [cr]
    mov eax, [box_left]
    cvtsi2sd xmm0, eax
    mov ecx, [box_top]
    sub ecx, [scroll_y]
    cvtsi2sd xmm1, ecx
    mov edx, [box_right]
    sub edx, eax
    inc edx
    cvtsi2sd xmm2, edx
    mov edx, [box_bottom]
    sub edx, [box_top]
    inc edx
    cvtsi2sd xmm3, edx
    mov rdi, rbx
    ccall cairo_rectangle
    mov rdi, rbx
    ccall cairo_save
    mov rdi, rbx
    ccall cairo_clip_preserve
    mov rdi, rbx
    movsd xmm0, [box_opacity]
    ccall cairo_paint_with_alpha
    mov rdi, rbx
    ccall cairo_restore
    mov rdi, rbx
    movsd xmm0, [box_line]
    ccall cairo_set_line_width
    mov rdi, rbx
    ccall cairo_stroke
    ccall pop_clip
.end:
    finish
