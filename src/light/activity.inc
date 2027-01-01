; Visitas. Las filas pertenecen al motor hasta cerrar o cambiar de vista.
; Coordenadas relativas al cuadro. La lista sólo pinta la página visible.
extern visits_rows, visits_count, visits_total, visits_stored, visits_cap, visits_paused
extern visits_refresh, visits_clear, visits_discard, visits_set_cap, visits_set_paused
%define A_CLOSE 501
%define A_WEEK 502
%define A_ALL 503
%define A_LOG 504
%define A_RECENT (A_WEEK + VISIT_RECENT)
%define A_CAP 511
%define A_PAUSE 506
%define A_CLEAR 507
%define A_OK 508
%define A_CANCEL 509
%define A_SCROLL 510
%define A_ROWS 520
%define A_STEP 56

section .rodata
msg act_recent, "Recientes"
msg act_title, "Visitas"
msg act_close, "Cerrar"
msg act_week, "Últimos 7 días"
msg act_all, "Por carpeta"
msg act_log, "Historial"
msg act_total_fmt, "%u visitas"
msg act_one, "1 visita"
msg act_none, "Sin visitas en este período"
msg act_resume, "Reanudar"
msg act_pause, "Pausar"
msg act_clear, "Borrar historial"
msg act_cap_fmt, "Límite · %u"
msg act_stored_fmt, "%u guardadas"
msg act_stored_one, "1 guardada"
act_counter: db "%u / %u",0
act_date: db "%d/%m/%Y  %H:%M:%S",0
msg act_cancel, "Cancelar"
msg act_save, "Guardar"
msg act_confirm, "Confirmar"
msg act_limit_title, "Límite de visitas"
msg act_limit_hint, "Escribe un número entre 1 y 1.000.000. El valor inicial es 50.000."
msg act_invalid, "Elige un límite entre 1 y 1.000.000."
act_limit_field: db "%u",0
msg act_reset, "¿Borrar el historial de visitas?"
msg act_reset_hint, "Se eliminarán todos los registros. Tus carpetas y archivos se conservan."
msg act_cut, "¿Reducir el historial?"
msg act_cut_hint, "Se conservarán las %u visitas más recientes. Se perderán %u registros."
msg act_failed, "No se pudo acceder al historial de visitas."
msg act_paused, "En pausa"
act_ic: db "ui-visits",0
act_folder: db "folder",0
act_dim: dq 0.58

section .bss
alignb 8
act_active: resd 1
act_mode: resd 1
act_dialog: resd 1       ; 1 editar, 2 confirmar reducción, 3 confirmar borrado
act_value: resd 1
act_replace: resd 1
act_index: resd 1
act_top: resd 1
act_page: resd 1
act_x: resd 1
act_y: resd 1
act_w: resd 1
act_h: resd 1
act_drag: resd 1
act_time: resb 64
act_buf: resb 192

section .text
func activity_close
    mov dword [act_active], 0
    mov dword [num_hits], 0
    call visits_discard wrt ..plt
    call queue_update
    finish

func activity_open
    call cancel_tip
    call dismiss_notice
    call typeahead_reset
    cmp dword [edit_mode], ADDRESS
    jne .ready
    call edit_end
.ready:
    mov dword [act_active], 1
    call act_reload
    finish

func act_reload
    mov dword [act_drag], 0
    mov dword [act_dialog], 0
    mov dword [act_index], 0
    mov dword [act_top], 0
    mov edi, [act_mode]
    call visits_refresh wrt ..plt
    test eax, eax
    jz .error
    call queue_update
    finish
.error:
    call act_fail
    finish

func act_fail
    call activity_close
    lea rdi, [act_failed]
    mov esi, 1
    call notify_user
    finish

; Limitar la selección después de desplazar, cambiar el tamaño o refrescar.
act_focus:
    mov ecx, [visits_count]
    test ecx, ecx
    jz .end
    dec ecx
    mov eax, [act_index]
    xor edx, edx
    test eax, eax
    cmovs eax, edx
    cmp eax, ecx
    cmovg eax, ecx
    mov [act_index], eax
    mov edx, [act_top]
    cmp edx, eax
    cmovg edx, eax
    inc eax
    sub eax, [act_page]
    cmp edx, eax
    cmovl edx, eax
    mov [act_top], edx
.end:
    ret

; edi=id, esi=x, edx=y, ecx=ancho, r8=texto, r9d=color destacado.
func act_button
    mov ebx, edi
    mov r12d, esi
    mov r13d, edx
    mov r14d, ecx
    mov r15, r8
    mov [rsp], r9d
    bind ebx,r12d,r13d,r14d,34
    mov eax, PANEL
    mov ecx, [mouse_x]
    sub ecx, r12d
    cmp ecx, r14d
    jae .base
    mov ecx, [mouse_y]
    sub ecx, r13d
    cmp ecx, 34
    jae .base
    mov eax, HOVER
.base:
    cmp dword [rsp], ACCENT
    jne .paint
    mov eax, SELECTED
.paint:
    fill r12d,r13d,r14d,34,eax,8
    mov edi, r12d
    lea esi, [r13+8]
    mov edx, r14d
    mov rcx, r15
    mov r8d, [rsp]
    mov r9d, CENTER|BOLD|13
    call text
    finish

%macro act_btn 6
    mov edi, %1
    lea esi, [%2]
    lea edx, [%3]
    mov ecx, %4
    lea r8, [%5]
    mov r9d, %6
    call act_button
%endmacro

func activity_draw
    cmp dword [act_active], 0
    je .done
    mov dword [num_hits], 0
    mov rdi, [cr]
    ccall cairo_save
    mov rdi, [cr]
    pxor xmm0, xmm0
    pxor xmm1, xmm1
    pxor xmm2, xmm2
    movsd xmm3, [act_dim]
    ccall cairo_set_source_rgba
    mov rdi, [cr]
    ccall cairo_paint
    mov rdi, [cr]
    ccall cairo_restore
    mov r12d, [win_w]
    lea r14d, [r12-28]
    mov eax, 736
    cmp r14d, eax
    cmovg r14d, eax
    sub r12d, r14d
    sar r12d, 1
    mov r13d, [win_h]
    lea eax, [r13-218]
    xor edx, edx
    mov ecx, A_STEP
    cmp eax, ecx
    cmovl eax, ecx
    div ecx
    mov ecx, 8
    cmp eax, ecx
    cmovg eax, ecx
    mov [act_page], eax
    imul r15d, eax, A_STEP
    add r15d, 190
    cmp dword [act_dialog], 0
    je .place
    mov r15d, 226
.place:
    sub r13d, r15d
    sar r13d, 1
    mov [act_x], r12d
    mov [act_y], r13d
    mov [act_w], r14d
    mov [act_h], r15d
    fill r12d,r13d,r14d,r15d,BG,16
    cmp dword [act_dialog], 0
    je .list
    call act_settings
    jmp .done
.list:
    call act_focus
    lea ebx, [r12+22]
    lea eax, [r13+22]
    symbol ebx,eax,24,act_ic
    ; El título se mide: en otros idiomas no cabe en 100 px. Deja sitio al
    ; recuento de la derecha y al aviso de pausa.
    lea rdi, [act_title]
    mov esi, 23|BOLD
    ccall text_width
    lea ecx, [r14-474]
    cmp eax, ecx
    cmovg eax, ecx
    mov ebx, 100
    cmp eax, ebx
    cmovg ebx, eax
    lea edi, [r12+56]
    lea esi, [r13+16]
    mov edx, ebx
    lea rcx, [act_title]
    mov r8d, INK
    mov r9d, 23|BOLD
    call text
    cmp dword [visits_paused], 0
    je .number
    lea eax, [r12+rbx+58]
    lea ecx, [r13+24]
    label eax,ecx,90,act_paused,ALERT,13|BOLD
.number:
    mov edx, [visits_total]
    call act_format_count
    lea edi, [r12+r14-302]
    lea esi, [r13+24]
    mov edx, 184
    lea rcx, [act_buf]
    mov r8d, MUTED
    mov r9d, RIGHT_ALIGN|14
    call text
    act_btn A_CLOSE,r12+r14-96,r13+16,76,act_close,INK
    mov ebx, MUTED
    cmp dword [act_mode], 0
    jne .week
    mov ebx, ACCENT
.week:
    act_btn A_WEEK,r12+20,r13+62,126,act_week,ebx
    mov ebx, MUTED
    cmp dword [act_mode], 1
    jne .all
    mov ebx, ACCENT
.all:
    act_btn A_ALL,r12+152,r13+62,110,act_all,ebx
    mov ebx, MUTED
    cmp dword [act_mode], 2
    jne .hist
    mov ebx, ACCENT
.hist:
    act_btn A_LOG,r12+268,r13+62,90,act_log,ebx
    mov ebx, MUTED
    cmp dword [act_mode], VISIT_RECENT
    jne .recent
    mov ebx, ACCENT
.recent:
    act_btn A_RECENT,r12+364,r13+62,98,act_recent,ebx
    mov ecx, [act_index]
    mov r8d, [visits_count]
    test r8d, r8d
    jz .empty
    inc ecx
    lea rdi, [act_buf]
    mov esi, 192
    lea rdx, [act_counter]
    xor eax, eax
    ccall g_snprintf
    lea edi, [r12+468]
    lea esi, [r13+70]
    lea edx, [r14-490]
    lea rcx, [act_buf]
    mov r8d, MUTED
    mov r9d, RIGHT_ALIGN|13
    call text
    xor ebx, ebx
.row:
    mov edi, ebx
    add edi, [act_top]
    cmp edi, [visits_count]
    jae .footer
    imul esi, ebx, A_STEP
    lea esi, [r13+rsi+110]
    call act_row
    inc ebx
    cmp ebx, [act_page]
    jb .row
    mov ecx, [visits_count]
    cmp ecx, [act_page]
    jbe .footer
    ; Carril proporcional. La zona de clic se extiende hasta el margen.
    lea ebx, [r15-194]
    lea eax, [r12+r14-19]
    lea ecx, [r13+110]
    mov edi, A_SCROLL
    mov esi, eax
    mov edx, ecx
    mov ecx, 18
    mov r8d, ebx
    call bind_hit
    lea eax, [r12+r14-12]
    lea ecx, [r13+110]
    fill eax,ecx,5,ebx,LINE,2
    mov eax, [act_page]
    imul eax, ebx
    xor edx, edx
    div dword [visits_count]
    mov edx, 24
    cmp eax, edx
    cmovb eax, edx
    mov ecx, eax
    sub ebx, ecx
    mov eax, [act_top]
    imul eax, ebx
    mov ebx, [visits_count]
    sub ebx, [act_page]
    xor edx, edx
    div ebx
    lea esi, [r13+rax+110]
    lea edi, [r12+r14-12]
    mov edx, 5
    mov r8d, MUTED
    mov r9d, 2
    call rect
    jmp .footer
.empty:
    mov eax, r15d
    shr eax, 1
    lea esi, [r13+rax+9]
    mov edi, r12d
    mov edx, r14d
    lea rcx, [act_none]
    mov r8d, MUTED
    mov r9d, CENTER|16
    call text
.footer:
    add r13d, r15d
    sub r13d, 56
    mov ecx, [visits_cap]
    lea rdx, [act_cap_fmt]
    call act_fmt
    act_btn A_CAP,r12+20,r13,150,act_buf,INK
    lea rdx, [act_stored_fmt]
    mov ecx, [visits_stored]
    cmp ecx, 1
    jne .stored
    lea rdx, [act_stored_one]
.stored:
    call act_fmt
    lea eax, [r12+184]
    lea ecx, [r13+8]
    label eax,ecx,149,act_buf,MUTED,13
    cmp dword [visits_paused], 0
    jne .resume
    act_btn A_PAUSE,r12+r14-266,r13,106,act_pause,INK
    jmp .clear
.resume:
    act_btn A_PAUSE,r12+r14-266,r13,106,act_resume,ACCENT
.clear:
    act_btn A_CLEAR,r12+r14-152,r13,132,act_clear,ALERT
.done:
    finish

act_format_count:
    mov ecx, edx
    lea rdx, [act_total_fmt]
    cmp ecx, 1
    jne act_fmt
    lea rdx, [act_one]
act_fmt:
    mov rdi, rdx
    call tr
    mov rdx, rax
    lea rdi, [act_buf]
    mov esi, 192
    xor eax, eax
    extern g_snprintf
    jmp g_snprintf wrt ..plt

func act_row
    mov ebx, edi
    mov r12d, [act_x]
    add r12d, 20
    mov r13d, esi
    mov r14d, [act_w]
    sub r14d, 40
    imul r15, rbx, 24
    add r15, [visits_rows]
    lea eax, [rbx+A_ROWS]
    bind eax,r12d,r13d,r14d,52
    mov eax, SELECTED
    cmp ebx, [act_index]
    je .fill
    mov ecx, [mouse_y]
    sub ecx, r13d
    cmp ecx, 52
    jae .base
    mov ecx, [mouse_x]
    sub ecx, r12d
    cmp ecx, r14d
    jae .base
    mov eax, HOVER
.fill:
    fill r12d,r13d,r14d,52,eax,9
.base:
    lea eax, [r12+12]
    lea ecx, [r13+10]
    symbol eax,ecx,32,act_folder
    mov rdi, [r15]
    ccall g_filename_display_basename
    mov rdi, rax
    mov [rsp], rax
    lea rsi, [path_controls]
    mov edx, ' '
    ccall g_strdelimit
    lea edi, [r12+56]
    lea esi, [r13+5]
    lea edx, [r14-244]
    mov rcx, [rsp]
    mov r8d, INK
    mov r9d, BOLD|15|4096
    call text
    mov rdi, [rsp]
    ccall g_free
    mov rdi, [r15]
    ccall g_filename_display_name
    mov rdi, rax
    mov [rsp], rax
    lea rsi, [path_controls]
    mov edx, ' '
    ccall g_strdelimit
    lea edi, [r12+56]
    lea esi, [r13+28]
    lea edx, [r14-244]
    mov rcx, [rsp]
    mov r8d, MUTED
    mov r9d, 12|4096
    call text
    mov rdi, [rsp]
    ccall g_free
    mov edx, [r15+8]
    call act_format_count
    lea esi, [r13+6]
    cmp dword [act_mode], 2
    je .date
    lea edi, [r12+r14-188]
    mov edx, 172
    lea rcx, [act_buf]
    mov r8d, ACCENT
    mov r9d, BOLD|14|RIGHT_ALIGN
    call text
.date:
    lea rdi, [r15+16]
    lea rsi, [act_time]
    ccall localtime_r
    test rax, rax
    jz .done
    lea rdi, [act_buf]
    mov esi, 192
    lea rdx, [act_date]
    lea rcx, [act_time]
    ccall strftime
    lea edi, [r12+r14-188]
    lea esi, [r13+28]
    mov edx, 172
    lea rcx, [act_buf]
    mov r8d, MUTED
    mov r9d, 12|RIGHT_ALIGN
    cmp dword [act_mode], 2
    jne .stamp
    sub esi, 11
    mov r8d, ACCENT
    mov r9d, 14|RIGHT_ALIGN
.stamp:
    call text
.done:
    finish

; Se reutiliza el centro de la ventana para editar y confirmar. No se
; modifican preferencias hasta que el usuario acepta explícitamente.
func act_settings
    mov ebx, [act_dialog]
    mov r12d, [act_x]
    mov r13d, [act_y]
    mov r14d, [act_w]
    lea r15, [act_reset]
    lea rax, [act_reset_hint]
    cmp ebx, 3
    je .header
    cmp ebx, 2
    je .reduce
    lea r15, [act_limit_title]
    lea rax, [act_limit_hint]
    mov edx, [act_value]
    dec edx
    cmp edx, 999999
    jb .header
    lea rax, [act_invalid]
    jmp .header
.reduce:
    lea r15, [act_cut]
    mov ecx, [act_value]
    mov r8d, [visits_stored]
    sub r8d, ecx
    lea rdx, [act_cut_hint]
    call act_fmt
    lea rax, [act_buf]
.header:
    mov [rsp], rax
    lea edi, [r12+26]
    lea esi, [r13+22]
    lea edx, [r14-52]
    mov rcx, r15
    mov r8d, INK
    mov r9d, BOLD|22
    call text
    lea edi, [r12+26]
    lea esi, [r13+66]
    lea edx, [r14-52]
    mov rcx, [rsp]
    mov r8d, MUTED
    mov r9d, TWO_LINES|15
    call text
    act_btn A_CANCEL,r12+r14-270,r13+166,112,act_cancel,INK
    cmp ebx, 1
    jne .confirm
    lea eax, [r12+26]
    lea ecx, [r13+105]
    fill eax,ecx,218,42,SELECTED,8
    mov ecx, [act_value]
    lea rdx, [act_limit_field]
    call act_fmt
    lea edi, [r12+40]
    lea esi, [r13+114]
    mov edx, 184
    lea rcx, [act_buf]
    mov r8d, INK
    cmp dword [act_replace], 0
    je .field
    mov r8d, ACCENT
.field:
    mov r9d, 18|BOLD
    call text
    act_btn A_OK,r12+r14-148,r13+166,122,act_save,ACCENT
    jmp .done
.confirm:
    act_btn A_OK,r12+r14-148,r13+166,122,act_confirm,ALERT
.done:
    finish

; Entrada modal. No enviar teclas de texto, clics o rueda a la carpeta detrás.
func activity_event
    mov ebx, [event]
    cmp ebx, 0x400
    je .motion
    cmp ebx, 0x401
    je .click
    cmp ebx, 0x402
    je .release
    cmp ebx, 0x403
    je .wheel
    cmp ebx, 0x300
    jne .done
    mov dword [act_drag], 0
    mov ebx, [event+28]
    test word [event+32], MOD_CTRL
    jz .normal
    cmp ebx, 'q'
    je .quit
    cmp ebx, 'j'
    je .close
    cmp dword [act_dialog], 1
    jne .ctrl
    cmp ebx, 'a'
    jne .done
    mov dword [act_replace], 1
    jmp .dirty
.ctrl:
    cmp ebx, 'l'
    je .limit
    jmp .done
.normal:
    cmp ebx, 27
    je .cancel
    cmp ebx, 13
    je .enter
    cmp ebx, 0x40000058
    je .enter
    cmp dword [act_dialog], 0
    je .browse
    cmp dword [act_dialog], 1
    jne .done
    cmp ebx, 8
    je .back
    cmp ebx, 127
    je .erase
    cmp ebx, 0x40000062
    jne .keypad
    mov ebx, '0'
.keypad:
    cmp ebx, 0x40000059
    jb .digit
    sub ebx, 0x40000059
    cmp ebx, 8
    ja .done
    add ebx, '1'
.digit:
    sub ebx, '0'
    cmp ebx, 9
    ja .done
    xor eax, eax
    cmp dword [act_replace], 0
    jne .add
    imul eax, [act_value], 10
.add:
    add eax, ebx
    cmp eax, 9999999
    ja .done
    jmp .set
.back:
    cmp dword [act_replace], 0
    jne .erase
    mov eax, [act_value]
    xor edx, edx
    mov ecx, 10
    div ecx
    jmp .set
.erase:
    xor eax, eax
.set:
    mov [act_value], eax
    mov dword [act_replace], 0
    jmp .dirty
.browse:
    cmp ebx, 'p'
    je .pause
    cmp ebx, 127
    je .clear
    cmp ebx, 0x4000003e
    je .reload
    cmp ebx, 9
    je .tab
    cmp ebx, 0x4000004f
    je .next
    cmp ebx, 0x40000050
    je .prev
    cmp ebx, 0x40000052
    je .up
    cmp ebx, 0x40000051
    je .down
    cmp ebx, 0x4000004a
    je .home
    cmp ebx, 0x4000004d
    je .end
    mov eax, [act_page]
    cmp ebx, 0x4000004e
    je .move
    cmp ebx, 0x4000004b
    jne .done
    neg eax
    jmp .move
.home:
    mov dword [act_index], 0
    call act_focus
    jmp .dirty
.end:
    mov eax, [visits_count]
    dec eax
    mov [act_index], eax
    call act_focus
    jmp .dirty
.up:
    mov eax, -1
    jmp .move
.down:
    mov eax, 1
    jmp .move
.wheel:
    cmp dword [act_dialog], 0
    jne .done
    xorps xmm0, xmm0
    ucomiss xmm0, [event+28]
    je .done
    mov eax, 3
    ja .dir
    neg eax
.dir:
    cmp dword [event+32], 0
    je .scroll
    neg eax
.scroll:
    add [act_top], eax
    mov ecx, [visits_count]
    sub ecx, [act_page]
    cmp [act_top], ecx
    jle .min
    mov [act_top], ecx
.min:
    cmp dword [act_top], 0
    jge .move
    mov dword [act_top], 0
.move:
    add [act_index], eax
    call act_focus
    jmp .dirty
.tab:
    test word [event+32], MOD_SHIFT
    jnz .prev
.next:
    mov eax, [act_mode]
    inc eax
    cmp eax, VISIT_RECENT
    jbe .mode
    xor eax, eax
    jmp .mode
.prev:
    mov eax, [act_mode]
    dec eax
    jns .mode
    mov eax, VISIT_RECENT
.mode:
    mov [act_mode], eax
.reload:
    call act_reload
    jmp .done
.motion:
    call mouse_position
    cmp dword [act_drag], 0
    je .dirty
    test byte [event+24], 1
    jnz .seek
.release:
    mov dword [act_drag], 0
    jmp .done
.seek:
    mov dword [act_drag], 1
    mov eax, [mouse_y]
    sub eax, [act_y]
    sub eax, 122
    xor ecx, ecx
    test eax, eax
    cmovs eax, ecx
    mov ecx, [act_h]
    sub ecx, 218
    cmp eax, ecx
    cmovg eax, ecx
    mov edx, [visits_count]
    dec edx
    jle .done
    imul eax, edx
    xor edx, edx
    div ecx
    mov [act_index], eax
    mov edx, [act_page]
    shr edx, 1
    sub eax, edx
    xor edx, edx
    test eax, eax
    cmovs eax, edx
    mov ecx, [visits_count]
    sub ecx, [act_page]
    cmp eax, ecx
    cmovg eax, ecx
    mov [act_top], eax
    jmp .dirty
.click:
    cmp byte [event+24], 1
    jne .done
    call mouse_position
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call hit_test
    cmp eax, A_CLOSE
    je .close
    cmp dword [act_dialog], 0
    je .main
    cmp eax, A_CANCEL
    je .cancel
    ; Un doble clic en Guardar nunca acepta también el recorte.
    cmp byte [event+26], 1
    ja .done
    cmp eax, A_OK
    je .accept
    jmp .done
.main:
    cmp eax, A_SCROLL
    je .seek
    cmp eax, A_CAP
    je .limit
    cmp eax, A_PAUSE
    je .pause
    cmp eax, A_CLEAR
    je .clear
    cmp eax, A_ROWS
    jae .row
    sub eax, A_WEEK
    cmp eax, VISIT_RECENT
    jbe .mode
    jmp .done
.row:
    sub eax, A_ROWS
    mov [act_index], eax
    jmp .open
.enter:
    cmp byte [event+37], 0     ; no confirmar al mantener Intro
    jne .done
.accept:
    mov eax, [act_dialog]
    test eax, eax
    jz .open
    cmp eax, 3
    je .delete
    mov edi, [act_value]
    lea ecx, [rdi-1]
    cmp ecx, 999999
    ja .done
    cmp eax, 2
    je .apply
    cmp edi, [visits_stored]
    jae .apply
    mov dword [act_dialog], 2
    jmp .dirty
.apply:
    call visits_set_cap wrt ..plt
    jmp .check
.clear:
    cmp dword [visits_stored], 0
    je .done
    mov dword [act_dialog], 3
    jmp .dirty
.delete:
    call visits_clear wrt ..plt
    jmp .check
.limit:
    mov eax, [visits_cap]
    mov [act_value], eax
    mov dword [act_replace], 1
    mov dword [act_dialog], 1
    jmp .dirty
.pause:
    mov edi, [visits_paused]
    xor edi, 1
    call visits_set_paused wrt ..plt
.check:
    test eax, eax
    jnz .reload
    call act_fail
    jmp .done
.open:
    mov eax, [act_index]
    cmp eax, [visits_count]
    jae .done
    imul rax, rax, 24
    add rax, [visits_rows]
    mov rdi, [rax]
    ccall g_strdup
    mov rbx, rax
    call activity_close
    mov rdi, rbx
    call navigate
    mov rdi, rbx
    ccall g_free
    jmp .done
.cancel:
    cmp dword [act_dialog], 0
    je .close
    mov dword [act_dialog], 0
    jmp .dirty
.quit:
    call activity_close
    mov edi, QUIT
    call dispatch
    jmp .done
.close:
    call activity_close
    jmp .done
.dirty:
    call queue_update
.done:
    finish
