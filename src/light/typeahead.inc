; La vista completa sigue disponible. El prefijo no altera el filtro ni
; conserva direcciones de filas que puedan caducar al refrescar el modelo.
global typeahead_reset, views_typeahead
extern fold_utf8, model_folded_label

%define PREFIX_CAP 1024
section .bss
alignb 8
prefix_until: resq 1
prefix_size:  resd 1
prefix_text:  resb PREFIX_CAP

section .text
typeahead_reset:
    mov dword [prefix_size], 0
    ret

; views_typeahead(texto UTF-8 confirmado por SDL).
; Un mismo carácter repetido avanza. Un prefijo más largo conserva la
; fila actual si todavía coincide. Se visita a lo sumo una vuelta.
func views_typeahead
    cmp dword [item_count], 0
    je .done
    test rdi, rdi
    jz .done
    cmp byte [rdi], ' '
    jbe .done                       ; Espacio conmuta la selección
    mov rbx, rdi
    mov rsi, -1
    xor edx, edx
    ccall g_utf8_validate
    test eax, eax
    jz .done
    mov rdi, rbx
    call fold_utf8 wrt ..plt
    mov rbx, rax
    mov rdi, rax
    ccall strlen
    test rax, rax
    jz .free
    cmp rax, PREFIX_CAP
    jae .miss
    mov r12d, eax
    ccall SDL_GetTicks
    xor r13d, r13d
    cmp rax, [prefix_until]
    cmovb r13d, [prefix_size]
    add rax, 1000
    mov [prefix_until], rax
    lea r14, [prefix_text]
    cmp r12d, r13d
    jne .append
    mov rdi, r14
    mov rsi, rbx
    ccall strcmp
    test eax, eax
    jnz .append
    ; Sólo se repite una inicial, no un bloque de texto de un IME.
    mov rdi, rbx
    mov rsi, -1
    ccall g_utf8_strlen
    cmp rax, 1
    jne .append
    xor r13d, r13d
.append:
    add r12d, r13d
    cmp r12d, PREFIX_CAP
    jae .miss
    lea rdi, [r14+r13]
    mov rsi, rbx
    mov edx, r12d
    sub edx, r13d
    inc edx
    ccall memcpy
    mov [prefix_size], r12d
    mov r15d, [item_count]
    mov r12d, [cursor_index]
    cmp r12d, r15d
    jae .first
    test r13d, r13d
    jnz .compare
.next:
    inc r12d
    cmp r12d, [item_count]
    jb .compare
.first:
    xor r12d, r12d
.compare:
    mov rax, [items]
    mov rdi, [rax+r12*8]
    call model_folded_label wrt ..plt
    mov rdi, rax
    mov rsi, r14
    mov edx, [prefix_size]
    ccall strncmp
    test eax, eax
    jz .select
    dec r15d
    jnz .next
.miss:
    call typeahead_reset
    jmp .free
.select:
    call layout
    mov edi, r12d
    xor esi, esi
    call apply_selection
    call follow_cursor
    ccall queue_update
.free:
    mov rdi, rbx
    ccall g_free
.done:
    finish
