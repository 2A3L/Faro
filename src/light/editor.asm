; Faro · Entrada UTF-8, filtro y confirmaciones dentro de la ventana SDL.
; El cursor y el ancla son índices en bytes de una cadena válida. Los puntos de
; parada de Pango evitan partir grafemas (p. ej. una vocal y su acento).
%include "light.inc"
global edit_mode, edit_text, edit_start, edit_end, edit_insert, edit_key
global edit_draw, edit_click, edit_drag, edit_release, show_dialog
global edit_slot_set, edit_slot_focus

extern fm_window, win_w, win_h, cr, mouse_x, mouse_y
extern queue_update, notify_user, action_reply, model_filter
extern submit_address, submit_filter, item_count
extern rect, text, icon, push_clip, pop_clip, paint_color, paint_rgb
extern recursive_mode, model_recursive

%define TRASH_OP   6
%define RENAME_OP  3
%define FIELD      0
%define CANCEL_BTN 1
%define OK_BTN     2
%define VIEW       3
%define MAX_INPUT  16384
%define BTN_W      122
%define BTN_H      38

section .rodata
empty:          db 0
font:           db 'Adwaita Sans, Noto Sans, Sans 14px',0
msg placeholder, 'Filtrar por nombre…'
msg subfolders, 'Buscar en subcarpetas…'
close_icon:     db 'ui-close',0
search_icon:    db 'ui-search',0
msg cancel_label, 'Cancelar'
msg create_label, 'Crear'
msg rename_label, 'Renombrar'
msg trash_label, 'Mover'
msg trash_note, 'Puedes recuperar los archivos desde la papelera.'
msg invalid_input, 'Usa texto de una sola línea y una longitud válida.'
msg clipboard_fail, 'El portapapeles no está disponible.'
align 8
dim_alpha:      dq 0.55

section .bss
alignb 8
slot_start:
edit_text:      resq 1
layout:         resq 1
title:          resq 1
question:       resq 1
saved_filter:   resq 1
saved_pos:      resd 1
saved_anchor:   resd 1
saved_focus:    resd 1
edit_mode:      resd 1
focus:          resd 1
pos:            resd 1
anchor:         resd 1
scroll:         resd 1
; El rectángulo de entrada se entrega también a SDL para el método de entrada.
field_x:        resd 1
field_y:        resd 1
field_w:        resd 1
field_h:        resd 1
content_x:      resd 1
dragging:       resd 1
modal_x:        resd 1
modal_y:        resd 1
modal_w:        resd 1
ok_x:           resd 1
cancel_x:       resd 1
button_y:       resd 1
alignb 8
slot_size equ $-slot_start
saved_slots:    resb 16*slot_size
current_slot:   resd 1

section .text

; Los paneles comparten la ventana SDL, pero no texto, selección, foco del
; campo ni layout. Solo el panel activo posee referencias vivas en slot_start.
; Cambiar temporalmente al otro panel para pintarlo no toca el IME ni el modelo.
edit_slot_set:
    cmp edi, 16
    jae .done
    cmp edi, [current_slot]
    je .done
    mov eax, edi
    imul edx, [current_slot], slot_size
    lea r8, [saved_slots]
    lea rdi, [r8+rdx]
    lea rsi, [slot_start]
    mov ecx, slot_size
    rep movsb
    mov [current_slot], eax
    imul eax, slot_size
    lea rsi, [r8+rax]
    lea rdi, [slot_start]
    mov ecx, slot_size
    rep movsb
.done:
    ret

edit_slot_focus:
    mov dword [dragging], 0
    jmp sync_focus

; El layout solo existe mientras haya un campo activo. El mismo layout sirve
; para dibujar, mover el cursor por grafemas y convertir clics en índices.
func sync_layout
    cmp qword [layout], 0
    jne .update
    ccall pango_cairo_font_map_get_default
    mov rdi, rax
    ccall pango_font_map_create_context
    mov rbx, rax
    mov rdi, rax
    ccall pango_layout_new
    mov [layout], rax
    mov rdi, rbx
    ccall g_object_unref
    lea rdi, [font]
    ccall pango_font_description_from_string
    mov rbx, rax
    mov rdi, [layout]
    mov rsi, rax
    ccall pango_layout_set_font_description
    mov rdi, rbx
    ccall pango_font_description_free
    mov rdi, [layout]
    mov esi, 1
    ccall pango_layout_set_single_paragraph_mode
.update:
    mov rdi, [layout]
    xor esi, esi
    ccall pango_layout_set_attributes
    mov rdi, [layout]
    mov rsi, [edit_text]
    mov edx, -1
    ccall pango_layout_set_text
    finish

; La vista recibe texto compuesto incluso sin un editor abierto.
global edit_in_view
edit_in_view:
    mov eax, 1
    cmp dword [edit_mode], 0
    je .done
    xor eax, eax
    cmp dword [focus], VIEW
    sete al
.done:
    ret

func sync_focus
    call edit_in_view
    test eax, eax
    jnz .start
    cmp dword [focus], FIELD
    jne .stop
.start:
    mov rdi, [fm_window]
    ccall SDL_StartTextInput
    jmp .done
.stop:
    mov rdi, [fm_window]
    ccall SDL_StopTextInput
.done:
    call queue_update
    finish

; Inicializa un modo con una cadena que ya le pertenece.
func begin_edit
    mov [edit_mode], edi
    mov [edit_text], rsi
    mov dword [scroll], 0
    mov dword [dragging], 0
    mov dword [field_w], 0
    mov dword [focus], FIELD
    cmp edi, TRASH_OP
    jne .normal
    mov dword [focus], CANCEL_BTN
.normal:
    mov rdi, rsi
    ccall strlen
    mov [pos], eax
    mov dword [anchor], 0
    call sync_layout
    call sync_focus
    finish

func copy_initial
    lea rax, [empty]
    test rdi, rdi
    cmovz rdi, rax
    mov rsi, -1
    ccall g_utf8_make_valid
    finish

func edit_start
    mov ebx, edi
    mov eax, [edit_mode]
    test eax, eax
    jz .ready
    cmp eax, ADDRESS
    jb .return                      ; el diálogo mantiene la captura
    cmp ebx, FILTER
    jne .ready
    cmp eax, FILTER
    jne .ready
    mov dword [focus], FIELD
    mov rdi, [edit_text]
    ccall strlen
    mov [pos], eax
    mov dword [anchor], 0
    call sync_focus
    jmp .return
.ready:
    mov rdi, rsi                     ; la entrada puede ser edit_text
    call copy_initial
    mov r12, rax
    call edit_end
    mov edi, ebx
    mov rsi, r12
    call begin_edit
    cmp ebx, FILTER
    jne .return
    cmp byte [r12], 0
    je .return
    mov rdi, r12
    call model_filter
.return:
    finish

; Un diálogo abierto sobre resultados no debe quitar el filtro ni destruir la
; selección. El modelo sigue filtrado hasta que el usuario borre la consulta.
func show_dialog
    mov ebx, edi
    mov r12, rsi
    mov r13, rdx
    mov r14, rcx
    cmp dword [edit_mode], FILTER
    jne .end_old
    mov rax, [edit_text]
    mov [saved_filter], rax
    mov eax, [pos]
    mov [saved_pos], eax
    mov eax, [anchor]
    mov [saved_anchor], eax
    mov eax, [focus]
    mov [saved_focus], eax
    jmp .prepare
.end_old:
    call edit_end
.prepare:
    ; El diálogo guarda copias: título y pregunta se traducen antes de copiarlos.
    mov rdi, r12
    call tr
    mov rdi, rax
    call copy_initial
    mov [title], rax
    mov rdi, r13
    call tr
    mov rdi, rax
    call copy_initial
    mov [question], rax
    mov rdi, r14
    call copy_initial
    mov rsi, rax
    mov edi, ebx
    call begin_edit
    call position_modal
    finish

; Separar cierre de respuesta evita que un OK vuelva a llamar a action_reply
; con CANCEL al soltar los textos. Las devoluciones ven el modo desactivado.
func close_edit
    xor ebx, ebx
    xchg ebx, [edit_mode]
    mov dword [dragging], 0
    mov rdi, [edit_text]
    mov qword [edit_text], 0
    ccall g_free
    mov rdi, [title]
    mov qword [title], 0
    ccall g_free
    mov rdi, [question]
    mov qword [question], 0
    ccall g_free
    mov rax, [saved_filter]
    test rax, rax
    jz .release
    mov [edit_text], rax
    mov qword [saved_filter], 0
    mov dword [edit_mode], FILTER
    mov eax, [saved_pos]
    mov [pos], eax
    mov eax, [saved_anchor]
    mov [anchor], eax
    mov eax, [saved_focus]
    mov [focus], eax
    mov dword [field_w], 0
    mov dword [scroll], 0
    call sync_layout
    call sync_focus
    jmp .done
.release:
    mov rdi, [layout]
    mov qword [layout], 0
    ccall g_object_unref
    call sync_focus
    cmp ebx, FILTER
    jne .done
    lea rdi, [empty]
    call model_filter
    cmp dword [recursive_mode], 0
    je .done
    xor edi, edi
    call model_recursive
.done:
    finish

func edit_end
    mov eax, [edit_mode]
    test eax, eax
    jz .done
    cmp eax, ADDRESS
    jae .close
    xor edi, edi
    xor esi, esi
    call action_reply
    cmp dword [edit_mode], 0
    je .done
.close:
    call close_edit
.done:
    finish

func accept_dialog
    mov ebx, [edit_mode]
    mov edi, 1
    mov rsi, [edit_text]
    call action_reply
    cmp [edit_mode], ebx
    jne .done
    test eax, eax
    jz .retry
    call close_edit
    jmp .done
.retry:
    cmp ebx, TRASH_OP
    je .done
    mov dword [focus], FIELD
    call sync_focus
.done:
    finish

; Intervalo ordenado de selección [eax, edx). Ambas posiciones son bytes.
selection:
    mov eax, [anchor]
    mov edx, [pos]
    cmp eax, edx
    jbe .done
    xchg eax, edx
.done:
    ret

; Sustituye solo el rango seleccionado. La cadena entrante se valida antes de
; modificar nada, para no borrar una selección al pegar datos no admitidos.
func replace_range
    mov rbx, rdi
    mov esi, MAX_INPUT+1
    ccall strnlen
    cmp eax, MAX_INPUT
    ja .bad
    mov r14d, eax
    mov rdi, rbx
    mov esi, eax
    xor edx, edx
    ccall g_utf8_validate
    test eax, eax
    jz .bad
    xor eax, eax
.check:
    cmp eax, r14d
    jae .valid
    cmp byte [rbx+rax], 32
    jb .bad
    inc eax
    jmp .check
.valid:
    call selection
    mov r12d, eax
    mov r13d, edx
    mov r15, [edit_text]
    lea rdi, [r15+r13]
    ccall strlen
    add eax, r12d
    add eax, r14d
    cmp eax, MAX_INPUT
    ja .bad
    mov rdi, r15
    mov esi, r12d
    ccall g_strndup
    mov [rsp], rax
    mov rdi, rax
    mov rsi, rbx
    lea rdx, [r15+r13]
    xor ecx, ecx
    xor eax, eax
    ccall g_strconcat
    mov [edit_text], rax
    add r12d, r14d
    mov [pos], r12d
    mov [anchor], r12d
    mov rdi, r15
    ccall g_free
    mov rdi, [rsp]
    ccall g_free
    call sync_layout
    cmp dword [edit_mode], FILTER
    jne .update
    mov rdi, [edit_text]
    call model_filter
.update:
    call queue_update
    jmp .done
.bad:
    lea rdi, [invalid_input]
    mov esi, 1
    call notify_user
.done:
    finish

edit_insert:
    cmp dword [edit_mode], 0
    je .done
    cmp dword [focus], FIELD
    jne .done
    test rdi, rdi
    jz .done
    cmp byte [rdi], 0
    jne replace_range
.done:
    ret

; edi = -1/+1. Con Ctrl, saltos de palabra por los atributos de Pango.
; El índice lógico está en caracteres; la interfaz devuelve bytes.
func next_boundary
    mov ebx, edi
    mov r12d, 16                      ; is_cursor_position
    test esi, MOD_CTRL
    jz .get
    mov r12d, 32                      ; is_word_start
    test ebx, ebx
    js .get
    mov r12d, 64                      ; is_word_end
.get:
    mov r13, [edit_text]
    mov esi, [pos]
    add rsi, r13
    mov rdi, r13
    ccall g_utf8_pointer_to_offset
    mov r14d, eax
    mov rdi, [layout]
    mov rsi, rsp
    ccall pango_layout_get_log_attrs_readonly
    mov ecx, [rsp]
    dec ecx
.scan:
    add r14d, ebx
    jle .start
    cmp r14d, ecx
    jge .end
    test [rax+r14*4], r12d
    jz .scan
    mov rdi, r13
    mov esi, r14d
    ccall g_utf8_offset_to_pointer
    sub rax, r13
    jmp .done
.start:
    xor eax, eax
    jmp .done
.end:
    mov rdi, r13
    ccall strlen
.done:
    finish

func copy_or_cut
    mov ebx, edi
    call selection
    sub edx, eax
    jz .done
    mov rdi, [edit_text]
    add rdi, rax
    mov esi, edx
    ccall g_strndup
    mov r12, rax
    mov rdi, rax
    ccall SDL_SetClipboardText
    movzx r13d, al
    mov rdi, r12
    ccall g_free
    test r13d, r13d
    jz .error
    cmp ebx, 'x'
    jne .done
    lea rdi, [empty]
    call replace_range
    jmp .done
.error:
    lea rdi, [clipboard_fail]
    mov esi, 1
    call notify_user
.done:
    finish

; Teclas de navegación y atajos. La inserción de texto proviene de
; SDL_EVENT_TEXT_INPUT, nunca de traducir códigos de tecla a caracteres.
func edit_key
    mov ebx, edi
    mov r12d, esi
    mov r13d, [edit_mode]
    test r13d, r13d
    jz .pass
    cmp ebx, 27
    je .cancel
    cmp dword [focus], VIEW
    je .pass
    cmp ebx, 13
    je .enter
    cmp ebx, 0x40000058              ; KP Enter
    je .enter
    cmp ebx, 9
    je .tab
    cmp r13d, TRASH_OP
    jne .button
    test r12d, MOD_ALT
    jz .button
    cmp ebx, 'm'
    je .accept
.button:
    cmp dword [focus], FIELD
    je .field
    cmp ebx, ' '
    je .enter
    cmp ebx, 0x4000004f
    je .btn_right
    cmp ebx, 0x40000050
    jne .handled
    mov dword [focus], CANCEL_BTN
    jmp .refocus
.btn_right:
    mov dword [focus], OK_BTN
    jmp .refocus
.field:
    test r12d, MOD_ALT
    jnz .shortcut
    cmp ebx, 0x4000004a
    je .home
    cmp ebx, 0x4000004d
    je .end
    cmp ebx, 0x40000050
    je .left
    cmp ebx, 0x4000004f
    je .right
    cmp ebx, 0x40000051              ; flecha abajo
    je .view
    cmp ebx, 8
    je .backspace
    cmp ebx, 127
    je .delete
    test r12d, MOD_CTRL
    jz .plain
    cmp ebx, 'z'
    je .handled                      ; nunca deshacer archivos al editar texto
    cmp ebx, 'a'
    je .all
    cmp ebx, 'v'
    je .paste
    cmp ebx, 'x'
    je .copy
    cmp ebx, 'c'
    jne .shortcut
    test r12d, MOD_SHIFT
    jnz .shortcut
.copy:
    mov edi, ebx
    call copy_or_cut
    jmp .handled
.paste:
    ccall SDL_GetClipboardText
    test rax, rax
    jz .handled
    mov r14, rax
    mov rdi, rax
    call edit_insert
    mov rdi, r14
    ccall SDL_free
    jmp .handled
.plain:
    cmp ebx, 0x40000000              ; teclas F y aceleradores de ventana
    jb .handled
.shortcut:
    cmp r13d, ADDRESS
    jb .handled                      ; el modal no filtra atajos hacia la vista
    jmp .pass
.all:
    mov dword [anchor], 0
    or r12d, MOD_SHIFT
.end:
    mov rdi, [edit_text]
    ccall strlen
    jmp .move
.home:
    xor eax, eax
    jmp .move
.left:
    mov edi, -1
    jmp .arrow
.right:
    mov edi, 1
.arrow:
    test r12d, MOD_SHIFT|MOD_CTRL
    jnz .step
    call selection
    cmp eax, edx
    je .step
    test edi, edi
    cmovns eax, edx
    jmp .move
.step:
    mov esi, r12d
    call next_boundary
.move:
    mov [pos], eax
    test r12d, MOD_SHIFT
    jnz .update
    mov [anchor], eax
    jmp .update
.backspace:
    mov edi, -1
    jmp .erase
.delete:
    mov edi, 1
.erase:
    mov eax, [pos]
    cmp eax, [anchor]
    jne .erase_range
    mov esi, r12d
    call next_boundary
    cmp [pos], eax
    je .handled
    mov [anchor], eax
.erase_range:
    lea rdi, [empty]
    call replace_range
    jmp .handled
.enter:
    cmp r13d, ADDRESS
    je .address
    cmp r13d, FILTER
    je .filter
    cmp dword [focus], CANCEL_BTN
    je .cancel
.accept:
    call accept_dialog
    jmp .handled
.address:
    mov rdi, [edit_text]
    call submit_address
    jmp .handled
.filter:
    cmp dword [item_count], 1
    je .unique
    mov dword [focus], VIEW
    jmp .refocus
.unique:
    call submit_filter
    jmp .handled
.cancel:
    call edit_end
    jmp .handled
.tab:
    cmp r13d, FILTER
    je .view
    cmp r13d, ADDRESS
    je .handled
    cmp r13d, TRASH_OP
    jne .cycle
    xor dword [focus], 3
    jmp .refocus
.cycle:
    mov eax, [focus]
    test r12d, MOD_SHIFT
    jnz .reverse
    dec eax                          ; campo → aceptar → cancelar
    jns .save
    mov eax, OK_BTN
    jmp .save
.reverse:
    inc eax
    cmp eax, OK_BTN
    jbe .save
    xor eax, eax
.save:
    mov [focus], eax
.refocus:
    call sync_focus
    jmp .handled
.view:
    cmp r13d, FILTER
    jne .handled
    mov dword [focus], VIEW
    call sync_focus
    cmp ebx, 9
    jne .pass                        ; la lista recibe la flecha
    jmp .handled
.update:
    call queue_update
.handled:
    mov eax, 1
    jmp .done
.pass:
    xor eax, eax
.done:
    finish

; Un único cálculo compartido por teclado, clic y dibujo al redimensionar.
position_modal:
    mov eax, [win_w]
    sub eax, 28
    mov edx, 472
    cmp eax, edx
    cmovg eax, edx
    mov [modal_w], eax
    mov ecx, [win_w]
    sub ecx, eax
    sar ecx, 1
    mov [modal_x], ecx
    lea edx, [rcx+rax-BTN_W-24]
    mov [ok_x], edx
    sub edx, BTN_W+12
    mov [cancel_x], edx
    mov edx, [win_h]
    sub edx, 226
    sar edx, 1
    mov [modal_y], edx
    add edx, 164
    mov [button_y], edx
    ret

func edit_click
    mov ebx, edi
    mov r12d, esi
    mov dword [dragging], 0
    mov r13d, [edit_mode]
    test r13d, r13d
    jz .pass
    cmp r13d, ADDRESS
    jae .check_field
    call position_modal
    mov eax, r12d
    sub eax, [button_y]
    cmp eax, BTN_H
    jae .check_field
    mov eax, ebx
    sub eax, [ok_x]
    cmp eax, BTN_W
    jb .accept
    mov eax, ebx
    sub eax, [cancel_x]
    cmp eax, BTN_W
    jb .cancel
.check_field:
    cmp r13d, TRASH_OP
    je .handled
    mov eax, r12d
    sub eax, [field_y]
    cmp eax, [field_h]
    jae .outside
    mov eax, ebx
    sub eax, [field_x]
    cmp eax, [field_w]
    jae .outside
    cmp r13d, FILTER
    jne .index
    cmp dword [field_w], 90
    jl .index
    add eax, 32
    cmp eax, [field_w]
    jae .cancel
.index:
    mov edi, ebx
    call point_index
    mov [pos], eax
    ccall SDL_GetModState
    test eax, MOD_SHIFT
    jnz .select
    mov eax, [pos]
    mov [anchor], eax
.select:
    mov dword [dragging], 1
    mov dword [focus], FIELD
    call sync_focus
    jmp .handled
.outside:
    cmp r13d, ADDRESS
    jb .handled
    je .close_address
    cmp dword [focus], VIEW
    je .pass
    mov dword [focus], VIEW
    call sync_focus
    jmp .pass
.close_address:
    call edit_end
    jmp .pass
.cancel:
    call edit_end
    jmp .handled
.accept:
    call accept_dialog
.handled:
    mov eax, 1
    jmp .return
.pass:
    xor eax, eax
.return:
    finish

; El campo es de una línea. La coordenada horizontal también se acepta fuera
; del recorte al arrastrar, para poder seleccionar una ruta más larga.
func point_index
    mov esi, edi
    sub esi, [content_x]
    add esi, [scroll]
    shl esi, 10                     ; posiciones de Pango en 1/1024 px
    xor edx, edx
    mov rdi, [layout]
    lea rcx, [rsp]
    lea r8, [rsp+4]
    ccall pango_layout_xy_to_index
    mov rdi, [edit_text]
    mov eax, [rsp]
    add rdi, rax
    mov esi, [rsp+4]
    ccall g_utf8_offset_to_pointer
    sub rax, [edit_text]
    finish

func edit_drag
    cmp dword [dragging], 0
    je .done
    cmp dword [focus], FIELD
    jne .done
    call point_index
    cmp eax, [pos]
    je .done
    mov [pos], eax
    call queue_update
.done:
    finish

edit_release:
    mov dword [dragging], 0
    ret

; Pango pinta el fondo de selección incluso si el texto mezcla escritura
; derecha-izquierda e izquierda-derecha o contiene ligaduras.
func set_range
    call selection
    cmp eax, edx
    je .clear
    cmp dword [focus], FIELD
    jne .clear
    mov r12d, eax
    mov r13d, edx
    ccall pango_attr_list_new
    mov rbx, rax
    ; El atributo de Pango recibe componentes de 16 bits, no de 8.
    mov edi, 0x1c625c             ; tono de selección de texto de la paleta
    call paint_rgb
    movzx edx, al
    imul edx, 257
    movzx esi, ah
    imul esi, 257
    shr eax, 16
    imul edi, eax, 257
    ccall pango_attr_background_new
    mov [rax+8], r12d
    mov [rax+12], r13d
    mov rdi, rbx
    mov rsi, rax
    ccall pango_attr_list_insert
    mov rdi, [layout]
    mov rsi, rbx
    ccall pango_layout_set_attributes
    mov rdi, rbx
    ccall pango_attr_list_unref
    jmp .return
.clear:
    mov rdi, [layout]
    xor esi, esi
    ccall pango_layout_set_attributes
.return:
    finish

func show_layout
    mov rbx, rdx
    cvtsi2sd xmm0, edi
    cvtsi2sd xmm1, esi
    mov rdi, [cr]
    ccall cairo_move_to
    mov edi, INK
    call paint_color
    mov rdi, [cr]
    mov rsi, rbx
    ccall pango_cairo_show_layout
    finish

func draw_field
    mov [field_x], edi
    mov [field_y], esi
    mov [field_w], edx
    mov [field_h], ecx
    cmp edx, 32
    jle .done
    cmp ecx, 10
    jle .done
    mov r8d, LINE
    cmp dword [focus], FIELD
    jne .border
    mov r8d, ACCENT
.border:
    mov r9d, 10
    call rect
    mov edi, [field_x]
    inc edi
    mov esi, [field_y]
    inc esi
    mov edx, [field_w]
    sub edx, 2
    mov ecx, [field_h]
    sub ecx, 2
    mov r8d, SIDE
    mov r9d, 9
    call rect
    mov ebx, [field_y]
    mov eax, [field_h]
    sar eax, 1
    add ebx, eax
    mov r12d, [field_x]
    add r12d, 12
    mov r13d, [field_w]
    sub r13d, 24
    cmp dword [edit_mode], FILTER
    jne .content
    cmp r13d, 66
    jl .content
    mov edi, r12d
    lea esi, [rbx-9]
    mov edx, 18
    lea rcx, [search_icon]
    call icon
    lea edi, [r12+r13-16]
    lea esi, [rbx-8]
    mov edx, 16
    lea rcx, [close_icon]
    call icon
    add r12d, 26
    sub r13d, 49
.content:
    mov [content_x], r12d
    mov edi, r12d
    mov esi, [field_y]
    add esi, 2
    mov edx, r13d
    mov ecx, [field_h]
    sub ecx, 4
    call push_clip
    mov rdi, [cr]
    mov rsi, [layout]
    ccall pango_cairo_update_layout
    call set_range
    mov rdi, [layout]
    mov esi, [pos]
    mov rdx, rsp
    xor ecx, ecx
    ccall pango_layout_get_cursor_pos
    mov r14d, [rsp]
    add r14d, 512
    sar r14d, 10
    mov rdi, [layout]
    lea rsi, [rsp+16]
    lea rdx, [rsp+20]
    ccall pango_layout_get_pixel_size
    mov eax, [scroll]
    ; Al borrar parte del nombre se elimina el desplazamiento innecesario.
    mov ecx, [rsp+16]
    sub ecx, r13d
    add ecx, 2
    cmp eax, ecx
    cmovg eax, ecx
    cmp eax, r14d
    cmovg eax, r14d
    mov ecx, r14d
    sub ecx, r13d
    add ecx, 2
    cmp eax, ecx
    cmovl eax, ecx
    xor ecx, ecx
    test eax, eax
    cmovs eax, ecx
    mov [scroll], eax
    mov r15d, [rsp+20]
    sar r15d, 1
    sub ebx, r15d
    mov rax, [edit_text]
    cmp byte [rax], 0
    jne .layout
    cmp dword [edit_mode], FILTER
    jne .layout
    lea edi, [r12+4]
    mov esi, ebx
    mov edx, r13d
    sub edx, 4
    lea rcx, [placeholder]
    cmp dword [recursive_mode], 0
    je .prompt
    lea rcx, [subfolders]
.prompt:
    mov r8d, MUTED
    mov r9d, 14
    call text
    jmp .caret
.layout:
    mov edi, r12d
    sub edi, [scroll]
    mov esi, ebx
    mov rdx, [layout]
    call show_layout
.caret:
    cmp dword [focus], FIELD
    jne .restore
    add r14d, r12d
    sub r14d, [scroll]
    mov edi, r14d
    mov esi, ebx
    mov edx, 2
    mov ecx, [rsp+20]
    mov r8d, ACCENT
    xor r9d, r9d
    call rect
    mov rdi, [fm_window]
    lea rsi, [field_x]
    mov edx, r14d
    sub edx, [field_x]
    ccall SDL_SetTextInputArea
.restore:
    call pop_clip
.done:
    finish

; El nombre de la papelera puede ser mucho más largo que el del botón.
; Se dan tres líneas y, de ser necesario, se conserva también el sufijo.
func draw_question
    mov rdi, [layout]
    ccall pango_layout_copy
    mov rbx, rax
    mov rdi, rax
    mov rsi, [question]
    mov edx, -1
    ccall pango_layout_set_text
    mov rdi, rbx
    mov esi, [modal_w]
    sub esi, 48
    shl esi, 10
    ccall pango_layout_set_width
    mov rdi, rbx
    mov esi, 2
    ccall pango_layout_set_wrap
    mov rdi, rbx
    xor esi, esi                  ; alineada como el resto del diálogo, aun en árabe
    ccall pango_layout_set_auto_dir
    mov rdi, rbx
    ccall set_layout_language
    mov rdi, rbx
    mov esi, -3
    ccall pango_layout_set_height
    mov rdi, rbx
    mov esi, 2
    ccall pango_layout_set_ellipsize
    mov rdi, [cr]
    mov rsi, rbx
    ccall pango_cairo_update_layout
    mov edi, [modal_x]
    add edi, 24
    mov esi, [modal_y]
    add esi, 66
    mov rdx, rbx
    call show_layout
    mov rdi, rbx
    ccall g_object_unref
    finish

; edi=x, esi=id de foco, rdx=etiqueta, ecx=fondo, r8d=texto.
func draw_button
    mov ebx, edi
    mov r12d, esi
    mov r13, rdx
    mov r14d, ecx
    mov r15d, r8d
    mov eax, [mouse_x]
    sub eax, ebx
    cmp eax, BTN_W
    jae .focus
    mov eax, [mouse_y]
    sub eax, [button_y]
    cmp eax, BTN_H
    jae .focus
    cmp r12d, CANCEL_BTN
    jne .hover_ok
    mov r14d, 0x354760
    jmp .focus
.hover_ok:
    mov r14d, 0x8deed6
    cmp dword [edit_mode], TRASH_OP
    jne .focus
    mov r14d, 0xffb1ab
.focus:
    cmp r12d, [focus]
    jne .face
    lea edi, [rbx-3]
    mov esi, [button_y]
    sub esi, 3
    mov edx, BTN_W+6
    mov ecx, BTN_H+6
    mov r8d, ACCENT
    mov r9d, 12
    call rect
    lea edi, [rbx-1]
    mov esi, [button_y]
    dec esi
    mov edx, BTN_W+2
    mov ecx, BTN_H+2
    mov r8d, PANEL
    mov r9d, 10
    call rect
.face:
    mov edi, ebx
    mov esi, [button_y]
    mov edx, BTN_W
    mov ecx, BTN_H
    mov r8d, r14d
    mov r9d, 9
    call rect
    mov edi, ebx
    mov esi, [button_y]
    add esi, 10
    mov edx, BTN_W
    mov rcx, r13
    mov r8d, r15d
    mov r9d, 14|BOLD|CENTER
    call text
    finish

func draw_modal
    call position_modal
    mov rdi, [cr]
    ccall cairo_save
    mov rdi, [cr]
    pxor xmm0, xmm0
    pxor xmm1, xmm1
    pxor xmm2, xmm2
    movsd xmm3, [dim_alpha]
    ccall cairo_set_source_rgba
    mov rdi, [cr]
    ccall cairo_paint
    mov rdi, [cr]
    ccall cairo_restore
    mov ebx, [modal_x]
    mov r12d, [modal_y]
    mov r13d, [modal_w]
    lea edi, [rbx-1]
    lea esi, [r12-1]
    lea edx, [r13+2]
    mov ecx, 228
    mov r8d, 0x37495c
    mov r9d, 17
    call rect
    mov edi, ebx
    mov esi, r12d
    mov edx, r13d
    mov ecx, 226
    mov r8d, PANEL
    mov r9d, 16
    call rect
    add ebx, 24
    sub r13d, 48
    mov edi, ebx
    lea esi, [r12+22]
    mov edx, r13d
    mov rcx, [title]
    mov r8d, INK
    mov r9d, 21|BOLD
    call text
    cmp dword [edit_mode], TRASH_OP
    jne .name
    call draw_question
    mov edi, ebx
    lea esi, [r12+127]
    mov edx, r13d
    lea rcx, [trash_note]
    mov r8d, MUTED
    mov r9d, 13
    call text
    jmp .buttons
.name:
    mov edi, ebx
    lea esi, [r12+64]
    mov edx, r13d
    mov rcx, [question]
    mov r8d, MUTED
    mov r9d, 14
    call text
    mov edi, ebx
    lea esi, [r12+90]
    mov edx, r13d
    mov ecx, 42
    call draw_field
.buttons:
    mov edi, [cancel_x]
    mov esi, CANCEL_BTN
    lea rdx, [cancel_label]
    mov ecx, LINE
    mov r8d, INK
    call draw_button
    mov edi, [ok_x]
    mov esi, OK_BTN
    lea rdx, [create_label]
    mov ecx, ACCENT
    mov r8d, DARKINK
    cmp dword [edit_mode], RENAME_OP
    jne .trash
    lea rdx, [rename_label]
.trash:
    cmp dword [edit_mode], TRASH_OP
    jne .ok
    lea rdx, [trash_label]
    mov ecx, ALERT
    mov r8d, 0x401317
.ok:
    call draw_button
    finish

edit_draw:
    cmp dword [edit_mode], 0
    je .none
    cmp dword [edit_mode], ADDRESS
    jb draw_modal
    jmp draw_field
.none:
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
