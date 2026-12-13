; Faro · Progreso de una operación y resolución de conflictos sin sobreescritura.
; Linux x86-64, SysV. Las rutas del GPtrArray son inmutables hasta transfer_end.
; Solo el trabajador modifica el índice y el contador de bytes. El hilo de
; interfaz toma muestras de palabras alineadas, sin bloquear al copiar datos.
; Un GMutex y un GCond protegen la pregunta, su texto y la respuesta.
%include "light.inc"
global transfer_begin, transfer_item, transfer_conflict, transfer_end
global transfer_tick, transfer_draw, transfer_click, transfer_key, conflict_active
global progress_shown
extern win_w, win_h, mouse_x, mouse_y, cr, fs_copy_bytes
extern queue_update, text, rect, icon

%define COPY_OP     4
%define MOVE_OP     5
%define TRASH_OP    6
%define DELAY_US    180000
%define STEP_US     150000
%define PROG_W      472
%define PROG_H      140
%define MODAL_W     504
%define MODAL_H     238
%define BUTTON_H    38
%define BTN_Y       175
%define STOP_X      350
%define STOP_Y      18
%define STOP_W      102
%define STOP_H      34
%ifndef MIDDLE_ELLIPSIS
%define MIDDLE_ELLIPSIS 4096
%endif

section .rodata
align 8
shade:           dq 0.52
dialog_title:    db "Ya existe un elemento con ese nombre",0
dialog_note:     db "Para conservar ambos, Faro dará otro nombre al nuevo elemento.",0
cancel_label:    db "Cancelar",0
omit_label:      db "Omitir",0
keep_label:      db "Conservar ambos",0
stopping:        db "Cancelando…",0
copy_label:      db "Copiando",0
move_label:      db "Moviendo",0
trash_label:     db "Moviendo a la papelera",0
other_label:     db "Procesando",0
copy_icon:       db "ui-copy",0
move_icon:       db "ui-cut",0
trash_icon:      db "ui-trash",0
name_wait:       db "Preparando los archivos…",0
title_fmt:       db "%s   ·   %u de %u",0
percent_fmt:     db "%u %%",0
data_fmt:        db "%s de %s",0
done_fmt:        db "Procesados %u de %u",0
speed_fmt:       db "%s/s",0
entries_fmt:     db "%lu elem./s",0
slow_rate:       db "< 1 elem./s",0
bytes_fmt:       db "%s copiados",0
eta_s:           db "≈ %lu s",0
eta_m:           db "≈ %lu min %02lu s",0
eta_h:           db "≈ %lu h %02lu min",0
estimating:      db "Calculando…",0
unknown_time:    db "Sin estimación",0
finalizing:      db "Finalizando…",0
controls:        db 9,10,13,0
; Posición respecto del diálogo, ancho y valor de retorno. El orden de Tab
; coincide con el de lectura: Cancelar, Omitir, Conservar ambos.
align 4
btn_x:           dd 24, 154, 282
btn_w:           dd 118, 116, 198
btn_result:      dd 0, 2, 1
section .data.rel.ro
btn_caption:     dq cancel_label, omit_label, keep_label

section .bss
alignb 8
; GMutex y GCond estáticos, inicializados a cero por el cargador.
lock_state:      resq 1
changed:         resq 2
target_name:     resq 1
target_dir:      resq 1
job_cancel:      resq 1
path_list:       resq 1
start_time:      resq 1
total_bytes:     resq 1
bytes_before:    resq 1
operation:       resd 1
count:           resd 1
current:         resd 1
active_job:      resd 1
conflict_active: resd 1
reply:           resd 1
question_id:     resd 1

; Los campos siguientes se usan exclusivamente en la interfaz.
alignb 8
next_tick:       resq 1
snapshot_bytes:  resq 1
elapsed:         resq 1
snapshot_total:  resq 1
snapshot_index:  resd 1
progress_shown:  resd 1
cancelled:       resd 1
shown_id:        resd 1
painted_id:      resd 1
focus:           resd 1
hover:           resd 1
base_x:          resd 1
base_y:          resd 1
percent:         resd 1
title_buf:       resb 128
amount_buf:      resb 128
rate_buf:        resb 96
time_buf:        resb 96
percent_buf:     resb 32

section .text

; Hilo de trabajo. Los campos se publican juntos en x86-64 al escribir
; active_job. El conteo previo no enumera árboles ni sigue enlaces. Si hay
; directorios, un tamaño desconocido o un lote enorme se cuentan entradas.
func transfer_begin
    mov [operation], edi
    mov [path_list], rsi
    mov [job_cancel], rdx
    mov qword [fs_copy_bytes], 0
    mov qword [total_bytes], 0
    mov qword [bytes_before], 0
    mov dword [current], 0
    xor ebx, ebx
    test rsi, rsi
    jz .ready
    mov ebx, [rsi+8]
.ready:
    mov [count], ebx
    ccall g_get_monotonic_time
    mov [start_time], rax
    mov dword [active_job], 1
    cmp dword [operation], COPY_OP
    jne .done
    test ebx, ebx
    jz .done
    cmp ebx, 4096
    ja .done
    mov r12, [path_list]
    mov r12, [r12]
    xor r13d, r13d
    xor r14d, r14d
    sub rsp, 144                    ; struct stat, Linux x86-64
.next:
    mov rdi, [job_cancel]
    test rdi, rdi
    jz .stat
    ccall g_cancellable_is_cancelled
    test eax, eax
    jnz .release
.stat:
    mov rdi, [r12+r13*8]
    mov rsi, rsp
    ccall lstat
    test eax, eax
    jnz .release
    mov eax, [rsp+24]
    and eax, 0xf000
    cmp eax, 0x8000
    jne .release
    mov rax, [rsp+48]
    test rax, rax
    js .release
    add r14, rax
    jo .release
    inc r13d
    cmp r13d, ebx
    jb .next
    mov [total_bytes], r14
.release:
    add rsp, 144
.done:
    finish

transfer_item:
    mov rax, [fs_copy_bytes]
    mov [bytes_before], rax
    mov [current], edi
    ret

; La ruta de destino se convierte a UTF-8 solo para presentarla. Nunca se
; reconstruyen nombres ni se hacen operaciones de archivos desde el diálogo.
func clean_label
    mov rdi, rax
    lea rsi, [controls]
    mov edx, ' '
    ccall g_strdelimit
    finish

; Trabajador: 1 conserva ambos, 2 omite, 0 cancela. El único hilo en espera
; es este. El plazo permite que un GCancellable externo también lo despierte
; aunque nadie haya pulsado un botón. La condición se prueba bajo el cerrojo.
func transfer_conflict
    mov rbx, rdi
    ccall g_filename_display_basename
    call clean_label
    mov r12, rax
    mov rdi, rbx
    ccall g_path_get_dirname
    mov r13, rax
    mov rdi, rax
    ccall g_filename_display_name
    call clean_label
    mov r14, rax
    mov rdi, r13
    ccall g_free
    ccall g_get_monotonic_time
    mov r15, rax
    lea rdi, [lock_state]
    ccall g_mutex_lock
    mov [target_name], r12
    mov [target_dir], r14
    mov dword [reply], -1
    inc dword [question_id]
    mov dword [conflict_active], 1
.wait:
    xor ebx, ebx
    cmp dword [active_job], 0
    je .resolved
    mov rdi, [job_cancel]
    test rdi, rdi
    jz .choice
    ccall g_cancellable_is_cancelled
    test eax, eax
    jnz .resolved
.choice:
    mov ebx, [reply]
    cmp ebx, -1
    jne .resolved
    ccall g_get_monotonic_time
    lea rdx, [rax+100000]
    lea rdi, [changed]
    lea rsi, [lock_state]
    ccall g_cond_wait_until
    jmp .wait
.resolved:
    ; Conservar ambos antes de iniciar la copia mantiene el total de bytes.
    ; Si se omite una entrada o ya se transfirieron datos antes del conflicto,
    ; solo el recuento de entradas sigue siendo una base de cálculo fiable.
    cmp ebx, 1
    jne .counts
    mov rax, [fs_copy_bytes]
    cmp rax, [bytes_before]
    je .settled
.counts:
    mov qword [total_bytes], 0
.settled:
    mov dword [conflict_active], 0
    mov qword [target_name], 0
    mov qword [target_dir], 0
    ccall g_get_monotonic_time
    sub rax, r15
    add [start_time], rax           ; excluir tiempo de decisión del promedio
    lea rdi, [lock_state]
    ccall g_mutex_unlock
    mov rdi, r12
    ccall g_free
    mov rdi, r14
    ccall g_free
    mov eax, ebx
    finish

; Interfaz: job_finished llama a esta función antes de liberar rutas y token.
func transfer_end
    lea rdi, [lock_state]
    ccall g_mutex_lock
    mov dword [active_job], 0
    mov dword [conflict_active], 0
    mov dword [reply], 0
    mov qword [job_cancel], 0
    mov qword [path_list], 0
    lea rdi, [changed]
    ccall g_cond_signal
    lea rdi, [lock_state]
    ccall g_mutex_unlock
    mov qword [next_tick], 0
    mov dword [progress_shown], 0
    mov dword [shown_id], 0
    mov dword [painted_id], 0
    mov dword [cancelled], 0
    mov dword [hover], -1
    call queue_update
    finish

; Respuesta en la interfaz. No mantener lock_state mientras se invocan las
; devoluciones arbitrarias asociadas a GCancellable.
func resolve
    mov ebx, edi
    lea rdi, [lock_state]
    ccall g_mutex_lock
    cmp dword [conflict_active], 0
    je .unlock
    mov dword [conflict_active], 0
    mov [reply], ebx
    lea rdi, [changed]
    ccall g_cond_signal
.unlock:
    lea rdi, [lock_state]
    ccall g_mutex_unlock
    test ebx, ebx
    jnz .redraw
    mov rdi, [job_cancel]
    test rdi, rdi
    jz .redraw
    ccall g_cancellable_cancel
    mov dword [cancelled], 1
.redraw:
    mov dword [shown_id], 0
    mov dword [painted_id], 0
    mov dword [progress_shown], 0
    mov qword [next_tick], 0
    call queue_update
    finish

; Estado de teclado en el hilo de interfaz. Un conflicto nuevo siempre parte
; con Cancelar, incluso cuando se presentan varios en el mismo lote.
check_prompt:
    mov eax, [question_id]
    cmp eax, [shown_id]
    je .done
    mov [shown_id], eax
    mov dword [focus], 0
    mov dword [hover], -1
.done:
    ret

func transfer_key
    cmp dword [active_job], 0
    je .pass
    mov ebx, edi
    cmp ebx, 27
    je .cancel
    cmp dword [conflict_active], 0
    je .pass
    call check_prompt
    cmp ebx, 9
    jne .arrows
    test esi, MOD_SHIFT
    jnz .prev
    jmp .next
.arrows:
    cmp ebx, 0x40000050            ; ←
    je .prev
    cmp ebx, 0x4000004f            ; →
    je .next
    cmp ebx, 13
    je .enter
    cmp ebx, 0x40000058            ; Intro numérico
    je .enter
    cmp ebx, ' '
    je .enter
    jmp .handled
.prev:
    mov eax, [focus]
    dec eax
    jns .set
    mov eax, 2
    jmp .set
.next:
    mov eax, [focus]
    inc eax
    cmp eax, 3
    jb .set
    xor eax, eax
.set:
    mov [focus], eax
    call queue_update
    jmp .handled
.enter:
    lea rdx, [btn_result]
    mov eax, [focus]
    mov edi, [rdx+rax*4]
    call resolve
    jmp .handled
.cancel:
    xor edi, edi
    call resolve
.handled:
    mov eax, 1
    jmp .done
.pass:
    xor eax, eax
.done:
    finish

; eax = índice de botón, -1 fuera de ellos. En progreso solo existe Cancelar.
button_at:
    mov eax, -1
    cmp dword [conflict_active], 0
    je .progress
    mov ecx, [win_w]
    sub ecx, MODAL_W
    sar ecx, 1
    sub edi, ecx
    mov ecx, [win_h]
    sub ecx, MODAL_H
    sar ecx, 1
    sub esi, ecx
    sub esi, BTN_Y
    cmp esi, BUTTON_H
    jae .done
    lea r8, [btn_x]
    lea r9, [btn_w]
    mov eax, 2
.next:
    mov ecx, edi
    sub ecx, [r8+rax*4]
    cmp ecx, [r9+rax*4]
    jb .done
    dec eax
    jns .next
.done:
    ret
.progress:
    cmp dword [progress_shown], 0
    je .done
    sub edi, [win_w]
    add edi, PROG_W+18-STOP_X
    cmp edi, STOP_W
    jae .done
    sub esi, [win_h]
    add esi, PROG_H+54-STOP_Y
    cmp esi, STOP_H
    jae .done
    xor eax, eax
    ret

func transfer_click
    cmp dword [active_job], 0
    je .pass
    cmp dword [conflict_active], 0
    je .progress
    ; No interpretar el clic que originó la colisión como confirmación.
    mov eax, [question_id]
    cmp eax, [painted_id]
    jne .handled
    call button_at
    test eax, eax
    js .handled
    lea rdx, [btn_result]
    mov edi, [rdx+rax*4]
    call resolve
    jmp .handled
.progress:
    cmp dword [progress_shown], 0
    je .pass
    mov ebx, edi
    mov r12d, esi
    call button_at
    test eax, eax
    jnz .panel
    xor edi, edi
    call resolve
    jmp .handled
.panel:
    ; Un clic sobre la barra no puede seleccionar el archivo que hay debajo.
    mov eax, ebx
    sub eax, [win_w]
    add eax, PROG_W+18
    cmp eax, PROG_W
    jae .pass
    mov eax, r12d
    sub eax, [win_h]
    add eax, PROG_H+54
    cmp eax, PROG_H
    jae .pass
.handled:
    mov eax, 1
    jmp .done
.pass:
    xor eax, eax
.done:
    finish

; Cadencia máxima para actualizar estadísticas. Sin operación no hay reloj,
; asignaciones ni dibujo. Un conflicto quieto tampoco necesita animación.
func transfer_tick
    cmp dword [active_job], 0
    je .done
    cmp dword [conflict_active], 0
    je .progress
    call check_prompt
    mov eax, [shown_id]
    cmp eax, [painted_id]
    je .pointer
    mov dword [progress_shown], 0
    call queue_update
    jmp .pointer
.progress:
    cmp dword [shown_id], 0
    je .watch
    mov dword [shown_id], 0
    mov dword [painted_id], 0
    mov qword [next_tick], 0
    call queue_update
.watch:
    cmp dword [cancelled], 0
    je .sample
    cmp dword [progress_shown], 0
    jne .done                     ; esperar a la limpieza, sin más repintados
.sample:
    ccall g_get_monotonic_time
    cmp rax, [next_tick]
    jb .pointer
    mov rbx, rax
    sub rax, [start_time]
    cmp rax, DELAY_US
    jl .done
    mov [elapsed], rax
    lea rax, [rbx+STEP_US]
    mov [next_tick], rax
    mov rdi, [job_cancel]
    test rdi, rdi
    jz .read
    ccall g_cancellable_is_cancelled
    mov [cancelled], eax
.read:
    mov eax, [current]
    mov [snapshot_index], eax
    mov rax, [total_bytes]
    mov [snapshot_total], rax
    mov rax, [fs_copy_bytes]
    mov [snapshot_bytes], rax
    call stats
    mov dword [progress_shown], 1
    call queue_update
.pointer:
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call button_at
    cmp eax, [hover]
    je .done
    mov [hover], eax
    call queue_update
.done:
    finish

; Todas las cantidades relativas a una misma muestra usan la misma base.
; R12 = bytes o elementos ya procesados, R13 = total de esa magnitud.
; La división de 128 bits evita desbordar el numerador en copias grandes.
func stats
    lea rcx, [other_label]
    cmp dword [operation], COPY_OP
    jne .move
    lea rcx, [copy_label]
.move:
    cmp dword [operation], MOVE_OP
    jne .trash
    lea rcx, [move_label]
.trash:
    cmp dword [operation], TRASH_OP
    jne .title
    lea rcx, [trash_label]
.title:
    mov r9d, [count]
    mov r8d, [snapshot_index]
    inc r8d
    cmp r8d, r9d
    cmova r8d, r9d
    lea rdi, [title_buf]
    mov esi, 128
    lea rdx, [title_fmt]
    test r9d, r9d
    jnz .write_title
    mov rdx, rcx                      ; texto literal sin marcas de formato
.write_title:
    xor eax, eax
    ccall g_snprintf
    mov byte [amount_buf], 0
    mov byte [rate_buf], 0
    mov byte [time_buf], 0
    mov byte [percent_buf], 0
    mov dword [percent], -1
    mov r13, [snapshot_total]
    test r13, r13
    jz .entries
    mov r12, [snapshot_bytes]
    cmp r12, r13
    cmova r12, r13
    mov rdi, r12
    ccall g_format_size
    mov r14, rax
    mov rdi, r13
    ccall g_format_size
    mov r15, rax
    lea rdi, [amount_buf]
    mov esi, 128
    lea rdx, [data_fmt]
    mov rcx, r14
    mov r8, r15
    xor eax, eax
    ccall g_snprintf
    mov rdi, r14
    ccall g_free
    mov rdi, r15
    ccall g_free
    jmp .fraction
.entries:
    mov r12d, [snapshot_index]
    mov r13d, [count]
    test r13d, r13d
    jz .done
    cmp r12d, r13d
    cmova r12d, r13d
    cmp qword [snapshot_bytes], 0
    jne .no_byte_total
    lea rdi, [amount_buf]
    mov esi, 128
    lea rdx, [done_fmt]
    mov ecx, r12d
    mov r8d, r13d
    xor eax, eax
    ccall g_snprintf
    jmp .fraction
.no_byte_total:
    mov rdi, [snapshot_bytes]
    ccall g_format_size
    mov r14, rax
    lea rdi, [amount_buf]
    mov esi, 128
    lea rdx, [bytes_fmt]
    mov rcx, r14
    xor eax, eax
    ccall g_snprintf
    mov rdi, r14
    ccall g_free
.fraction:
    ; Una sola carpeta sin total de bytes no proporciona un porcentaje.
    ; Se enseña una barra de actividad, caudal y cantidad real, sin inventarlo.
    cmp r13, 1
    ja .percent
    cmp qword [snapshot_total], 0
    je .speed
.percent:
    mov eax, 100
    mul r12
    div r13
    mov [percent], eax
    mov ecx, eax
    lea rdi, [percent_buf]
    mov esi, 32
    lea rdx, [percent_fmt]
    xor eax, eax
    ccall g_snprintf
.speed:
    mov rax, [snapshot_bytes]
    test rax, rax
    cmovz rax, r12
    mov ecx, 1000000
    mul rcx
    cmp rdx, [elapsed]
    jae .time
    div qword [elapsed]
    cmp qword [snapshot_bytes], 0
    je .items_rate
    mov rdi, rax
    ccall g_format_size
    mov r14, rax
    lea rdi, [rate_buf]
    mov esi, 96
    lea rdx, [speed_fmt]
    mov rcx, r14
    xor eax, eax
    ccall g_snprintf
    mov rdi, r14
    ccall g_free
    jmp .time
.items_rate:
    test r12, r12
    jz .time
    lea rdi, [rate_buf]
    mov esi, 96
    lea rdx, [entries_fmt]
    mov rcx, rax
    test rax, rax
    jnz .format
    lea rdx, [slow_rate]
.format:
    xor eax, eax
    ccall g_snprintf
.time:
    lea rbx, [unknown_time]
    cmp dword [percent], -1
    je .eta
    lea rbx, [estimating]
    test r12, r12
    jz .eta
    lea rbx, [finalizing]
    cmp r12, r13
    jae .eta
    mov rax, r13
    sub rax, r12
    mul qword [elapsed]
    cmp rdx, r12
    jae .done
    div r12
    xor edx, edx
    mov ecx, 1000000
    div rcx
    test rdx, rdx
    jz .unit
    inc rax                         ; redondear hacia arriba
.unit:
    lea rbx, [eta_s]
    mov rcx, rax
    cmp rax, 60
    jb .eta
    xor edx, edx
    mov ecx, 60
    div rcx
    lea rbx, [eta_m]
    mov r8, rdx
    mov rcx, rax
    cmp rax, 60
    jb .eta
    xor edx, edx
    mov ecx, 60
    div rcx
    lea rbx, [eta_h]
    mov r8, rdx
    mov rcx, rax
.eta:
    lea rdi, [time_buf]
    mov esi, 96
    mov rdx, rbx
    xor eax, eax
    ccall g_snprintf
.done:
    finish

; Coordenadas lógicas, mismo origen para ratón y pintura.
%macro box 6
    mov edi, [base_x]
    add edi, %1
    mov esi, [base_y]
    add esi, %2
    mov edx, %3
    mov ecx, %4
    mov r8d, %5
    mov r9d, %6
    call rect
%endmacro
%macro line 6
    mov edi, [base_x]
    add edi, %1
    mov esi, [base_y]
    add esi, %2
    mov edx, %3
    lea rcx, [%4]
    mov r8d, %5
    mov r9d, %6
    call text
%endmacro

func draw_progress
    mov eax, [win_w]
    sub eax, PROG_W+18
    mov [base_x], eax
    mov eax, [win_h]
    sub eax, PROG_H+54
    mov [base_y], eax
    box -2, 2, PROG_W+4, PROG_H+2, 0x0b1017, 16
    box -1, -1, PROG_W+2, PROG_H+2, 0x37495c, 15
    box 0, 0, PROG_W, PROG_H, PANEL, 14
    lea rcx, [copy_icon]
    cmp dword [operation], MOVE_OP
    jne .trash
    lea rcx, [move_icon]
.trash:
    cmp dword [operation], TRASH_OP
    jne .icon
    lea rcx, [trash_icon]
.icon:
    mov edi, [base_x]
    add edi, 20
    mov esi, [base_y]
    add esi, 17
    mov edx, 20
    call icon
    line 50, 17, 290, title_buf, INK, 15|BOLD
    mov eax, [snapshot_index]
    cmp eax, [count]
    jae .wait
    mov rdx, [path_list]
    mov rdx, [rdx]
    mov rdi, [rdx+rax*8]
    ccall g_filename_display_basename
    call clean_label
    mov rbx, rax
    line 20, 44, 320, rbx, MUTED, 14|MIDDLE_ELLIPSIS
    mov rdi, rbx
    ccall g_free
    jmp .button
.wait:
    line 20, 44, 320, name_wait, MUTED, 14
.button:
    cmp dword [cancelled], 0
    jne .stopping
    mov ebx, LINE
    cmp dword [hover], 0
    jne .normal
    mov ebx, 0x354760
.normal:
    box STOP_X, STOP_Y, STOP_W, STOP_H, ebx, 9
    line STOP_X, STOP_Y+8, STOP_W, cancel_label, INK, 14|CENTER|BOLD
    jmp .bar
.stopping:
    line STOP_X, STOP_Y+8, STOP_W, stopping, MUTED, 13|CENTER
.bar:
    cmp dword [percent], -1
    je .unknown
    box 20, 79, 372, 7, LINE, 4
    imul eax, [percent], 372
    xor edx, edx
    mov ecx, 100
    div ecx
    mov ebx, eax
    box 20, 79, ebx, 7, ACCENT, 4
    line 396, 73, 56, percent_buf, ACCENT, 14|BOLD|RIGHT_ALIGN
    jmp .stats
.unknown:
    box 20, 79, 432, 7, LINE, 4
    ; Una franja corta va y vuelve. Su posición no representa una fracción.
    mov rax, [elapsed]
    xor edx, edx
    mov ecx, 3000000
    div rcx
    cmp edx, 1500000
    jbe .offset
    neg edx
    add edx, 3000000
.offset:
    imul eax, edx, 336
    xor edx, edx
    mov ecx, 1500000
    div ecx
    lea ebx, [rax+20]
    box ebx, 79, 96, 7, ACCENT, 4
.stats:
    line 20, 103, 198, amount_buf, INK, 13
    cmp dword [cancelled], 0
    jne .done
    line 220, 103, 108, rate_buf, MUTED, 13|RIGHT_ALIGN
    line 330, 103, 122, time_buf, MUTED, 13|RIGHT_ALIGN
.done:
    finish

func draw_choice
    mov ebx, edi
    lea rdx, [btn_x]
    mov r12d, [rdx+rbx*4]
    lea rdx, [btn_w]
    mov r13d, [rdx+rbx*4]
    cmp ebx, [focus]
    jne .fill
    lea r14d, [r12-3]
    lea r15d, [r13+6]
    box r14d, BTN_Y-3, r15d, BUTTON_H+6, ACCENT, 12
    lea r14d, [r12-1]
    lea r15d, [r13+2]
    box r14d, BTN_Y-1, r15d, BUTTON_H+2, PANEL, 10
.fill:
    mov r14d, LINE
    mov r15d, INK
    cmp ebx, 2
    je .primary
    cmp ebx, [hover]
    jne .paint
    mov r14d, 0x354760
    jmp .paint
.primary:
    mov r14d, ACCENT
    mov r15d, DARKINK
    cmp ebx, [hover]
    jne .paint
    mov r14d, 0x8deed6
.paint:
    box r12d, BTN_Y, r13d, BUTTON_H, r14d, 9
    lea rax, [btn_caption]
    mov rax, [rax+rbx*8]
    line r12d, BTN_Y+10, r13d, rax, r15d, 14|CENTER|BOLD
    finish

func draw_conflict
    ; Duplicar dos cadenas cortas bajo mutex. Pango y Cairo se ejecutan después
    ; de soltarlo, de modo que una cancelación no espere a que acabe el dibujo.
    lea rdi, [lock_state]
    ccall g_mutex_lock
    cmp dword [conflict_active], 0
    je .gone
    call check_prompt
    mov eax, [shown_id]
    mov [painted_id], eax
    mov rdi, [target_name]
    ccall g_strdup
    mov r12, rax
    mov rdi, [target_dir]
    ccall g_strdup
    mov r13, rax
    lea rdi, [lock_state]
    ccall g_mutex_unlock
    mov rdi, [cr]
    ccall cairo_save
    mov rdi, [cr]
    pxor xmm0, xmm0
    pxor xmm1, xmm1
    pxor xmm2, xmm2
    movsd xmm3, [shade]
    ccall cairo_set_source_rgba
    mov rdi, [cr]
    ccall cairo_paint
    mov rdi, [cr]
    ccall cairo_restore
    mov eax, [win_w]
    sub eax, MODAL_W
    sar eax, 1
    mov [base_x], eax
    mov eax, [win_h]
    sub eax, MODAL_H
    sar eax, 1
    mov [base_y], eax
    box -1, -1, MODAL_W+2, MODAL_H+2, 0x37495c, 17
    box 0, 0, MODAL_W, MODAL_H, PANEL, 16
    line 24, 21, 456, dialog_title, INK, 21|BOLD
    line 24, 63, 456, r12, INK, 15|BOLD|TWO_LINES|MIDDLE_ELLIPSIS
    line 24, 107, 456, r13, MUTED, 13|MIDDLE_ELLIPSIS
    line 24, 133, 456, dialog_note, MUTED, 14
    xor edi, edi
    call draw_choice
    mov edi, 1
    call draw_choice
    mov edi, 2
    call draw_choice
    mov rdi, r12
    ccall g_free
    mov rdi, r13
    ccall g_free
    jmp .done
.gone:
    lea rdi, [lock_state]
    ccall g_mutex_unlock
.done:
    finish

transfer_draw:
    cmp dword [active_job], 0
    je .done
    cmp dword [conflict_active], 0
    jne draw_conflict
    cmp dword [progress_shown], 0
    jne draw_progress
.done:
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
