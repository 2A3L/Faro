; Faro · visor de imágenes. La decodificación, la caché y el dibujo de la
; imagen viven en Rust (visor/). Aquí se decide qué imagen se ve y se atiende
; la entrada. Las acciones de archivo trabajan sobre la selección: antes de
; cada una se vuelve a seleccionar solo la imagen visible.
section .rodata
align 8
v_black:       dq 0.0
v_dim:         dq 0.62
v_one:         dd 1.0
v_minus_one:   dd -1.0
v_codes:       db 0, 5, 6, 2              ; VIEW_FIT, VIEW_IN, VIEW_OUT, VIEW_ROTATE
v_count_fmt:   db "%u de %u",0
v_hint_window: db "←  →  Recorrer     Rueda  Ampliar     Supr  Papelera     Esc  Volver",0
v_hint_card:   db "Intro  Abrir     ←  →  Recorrer     Espacio  Cerrar",0
ui_zoom_in:    db "ui-zoom-in",0
ui_zoom_out:   db "ui-zoom-out",0
ui_fit:        db "ui-fit",0
ui_rotate:     db "ui-rotate",0
ui_fullscreen: db "ui-fullscreen",0

global viewer_mode

section .bss
alignb 8
viewer_name:   resq 1                     ; copia del nombre visible
viewer_base:   resq 1                     ; carpeta en la que se abrió
count_items:   resq 1
v_size:        resq 1                     ; identidad de la imagen visible
v_mtime:       resq 1
viewer_mode:   resd 1                     ; 0, VIEW_PREVIEW o VIEW_WINDOW
viewer_index:  resd 1
viewer_prev:   resd 1
viewer_next:   resd 1
viewer_rank:   resd 1
viewer_total:  resd 1
count_n:       resd 1
count_index:   resd 1
viewer_full:   resd 1                     ; pantalla completa pedida por el visor
v_screen:      resd 1                     ; la ventana está a pantalla completa
v_keep:        resd 1                     ; la vista previa respeta la selección
v_moved:       resd 1                     ; la imagen visible cambió al resolver
viewer_drag:   resd 1
v_drag_x:      resd 1
v_drag_y:      resd 1
v_wheel:       resd 1
v_card_x:      resd 1
v_card_y:      resd 1
v_card_w:      resd 1
v_card_h:      resd 1
v_area_x:      resd 1
v_area_y:      resd 1
v_area_w:      resd 1
v_area_h:      resd 1
v_text:        resb 64

section .text
; eax = 1 si items[edi] se puede mostrar en el visor.
func viewable_index
    xor eax, eax
    cmp edi, [item_count]
    jae .done
    mov rax, [items]
    mov rdi, [rax+rdi*8]
    ccall fv_viewable
.done:
    finish

; viewer_open(índice, modo). No hace nada si el elemento no es una imagen.
func viewer_open
    mov ebx, edi
    mov r12d, esi
    call viewable_index
    test eax, eax
    jz .done
    cmp dword [viewer_mode], 0
    jne .mode
    call cancel_tip
    call dismiss_notice
    call typeahead_reset
    call marquee_cancel
    cmp dword [edit_mode], ADDRESS
    jne .base
    call edit_end
.base:
    mov rdi, [fm_path]
    ccall g_strdup
    mov [viewer_base], rax
    mov qword [count_items], 0
    mov dword [v_wheel], 0
    ; Una pantalla completa previa es del usuario: el visor no la retira.
    mov rdi, [fm_window]
    ccall SDL_GetWindowFlags
    and eax, 1
    mov [v_screen], eax
    mov dword [viewer_full], 0
    ; Abrir y cerrar la vista previa no toca la selección. Recorrer o actuar sí.
    cmp r12d, VIEW_PREVIEW
    jne .mode
    mov [viewer_mode], r12d
    mov dword [v_keep], 1
    mov edi, ebx
    call viewer_remember
    jmp .shown
.mode:
    mov [viewer_mode], r12d
    mov edi, ebx
    call viewer_adopt
.shown:
    call queue_update
.done:
    finish

; Recuerda la imagen por su nombre.
func viewer_remember
    mov ebx, edi
    mov [viewer_index], ebx
    mov rax, [items]
    mov rax, [rax+rbx*8]
    mov rdi, [rax+Item.name]
    ccall g_strdup
    mov r12, rax
    mov rdi, [viewer_name]
    ccall g_free
    mov [viewer_name], r12
    mov rax, [items]
    mov rax, [rax+rbx*8]
    mov rcx, [rax+Item.size]
    mov [v_size], rcx
    mov rcx, [rax+Item.time]
    mov [v_mtime], rcx
    finish

; Recuerda la imagen y la deja como única selección.
func viewer_adopt
    mov ebx, edi
    call viewer_remember
    mov dword [v_keep], 0
    mov edi, ebx
    ccall views_pick
    finish

func viewer_close
    cmp dword [viewer_mode], 0
    je .done
    mov dword [viewer_mode], 0
    mov dword [viewer_drag], 0
    mov dword [v_keep], 0
    ccall fv_close
    mov rdi, [viewer_name]
    mov qword [viewer_name], 0
    ccall g_free
    mov rdi, [viewer_base]
    mov qword [viewer_base], 0
    ccall g_free
    cmp dword [viewer_full], 0
    je .redraw
    mov dword [viewer_full], 0
    mov rdi, [fm_window]
    xor esi, esi
    ccall SDL_SetWindowFullscreen
.redraw:
    call queue_update
.done:
    finish

; eax = índice de la imagen visible, o -1 tras cerrar el visor. Si el modelo
; cambió se busca el mismo nombre y, si ya no está, la imagen que ocupa su
; lugar: después de enviar una a la papelera se ve la siguiente.
func viewer_resolve
    mov rdi, [fm_path]
    mov rsi, [viewer_base]
    ccall g_strcmp0
    test eax, eax
    jnz .lost
    mov r13, [items]
    mov ebx, [viewer_index]
    cmp ebx, [item_count]
    jae .search
    mov rax, [r13+rbx*8]
    mov rdi, [rax+Item.name]
    mov rsi, [viewer_name]
    ccall strcmp
    test eax, eax
    jz .check
.search:
    xor ebx, ebx
.scan:
    cmp ebx, [item_count]
    jae .renamed
    mov rax, [r13+rbx*8]
    mov rdi, [rax+Item.name]
    mov rsi, [viewer_name]
    ccall strcmp
    test eax, eax
    jz .check
    inc ebx
    jmp .scan
.renamed:
    ; Cambiar el nombre (F2, Ctrl+Z o desde fuera) conserva el tamaño y la
    ; fecha de modificación. Si una sola imagen coincide, es la misma foto.
    mov r12d, -1
    xor ebx, ebx
.twin:
    cmp ebx, [item_count]
    jae .twin_done
    mov rax, [r13+rbx*8]
    mov rcx, [rax+Item.size]
    cmp rcx, [v_size]
    jne .twin_next
    mov rcx, [rax+Item.time]
    cmp rcx, [v_mtime]
    jne .twin_next
    mov edi, ebx
    call viewable_index
    test eax, eax
    jz .twin_next
    test r12d, r12d
    jns .neighbor                   ; dos candidatas: no se adivina
    mov r12d, ebx
.twin_next:
    inc ebx
    jmp .twin
.twin_done:
    test r12d, r12d
    js .neighbor
    mov ebx, r12d
    mov dword [v_moved], 1          ; aún no se ha mostrado con su nombre nuevo
    jmp .pick
.neighbor:
    mov ebx, [viewer_index]
    mov eax, [item_count]
    test eax, eax
    jz .lost
    cmp ebx, eax
    jb .forward
    lea ebx, [rax-1]
.forward:
    mov r12d, ebx
.following:
    mov edi, r12d
    call viewable_index
    test eax, eax
    jnz .adopt
    inc r12d
    cmp r12d, [item_count]
    jb .following
    mov r12d, ebx
.preceding:
    dec r12d
    js .lost
    mov edi, r12d
    call viewable_index
    test eax, eax
    jz .preceding
.adopt:
    mov ebx, r12d
    mov dword [v_moved], 1
    jmp .pick
.check:
    mov edi, ebx
    call viewable_index
    test eax, eax
    jnz .selected
    mov [viewer_index], ebx
    jmp .neighbor
.selected:
    cmp dword [v_keep], 0
    jne .same
    cmp dword [selection_count], 1
    jne .pick
    cmp ebx, [cursor_index]
    jne .pick
    mov rax, [r13+rbx*8]
    cmp dword [rax+Item.selected], 0
    je .pick
.same:
    mov [viewer_index], ebx
    jmp .found
.pick:
    mov edi, ebx
    call viewer_adopt
.found:
    mov eax, ebx
    jmp .done
.lost:
    call viewer_close
    mov eax, -1
.done:
    finish

; Índices de las imágenes vecinas, -1 si no hay.
func viewer_neighbors
    mov ebx, [viewer_index]
    mov r12d, ebx
.back:
    dec r12d
    js .no_previous
    mov edi, r12d
    call viewable_index
    test eax, eax
    jz .back
    jmp .previous
.no_previous:
    mov r12d, -1
.previous:
    mov [viewer_prev], r12d
    mov r12d, ebx
.ahead:
    inc r12d
    cmp r12d, [item_count]
    jae .no_next
    mov edi, r12d
    call viewable_index
    test eax, eax
    jz .ahead
    jmp .next
.no_next:
    mov r12d, -1
.next:
    mov [viewer_next], r12d
    finish

; «12 de 1075». Solo se recuenta si cambian la lista o la imagen.
func viewer_count
    mov rax, [items]
    cmp rax, [count_items]
    jne .recount
    mov eax, [item_count]
    cmp eax, [count_n]
    jne .recount
    mov eax, [viewer_index]
    cmp eax, [count_index]
    je .done
.recount:
    mov rax, [items]
    mov [count_items], rax
    mov eax, [item_count]
    mov [count_n], eax
    mov eax, [viewer_index]
    mov [count_index], eax
    xor ebx, ebx
    xor r12d, r12d
    xor r13d, r13d
.loop:
    cmp ebx, [item_count]
    jae .format
    mov edi, ebx
    call viewable_index
    test eax, eax
    jz .skip
    inc r12d
    cmp ebx, [viewer_index]
    ja .skip
    mov r13d, r12d
.skip:
    inc ebx
    jmp .loop
.format:
    mov [viewer_rank], r13d
    mov [viewer_total], r12d
    lea rdi, [v_text]
    mov esi, 64
    lea rdx, [v_count_fmt]
    mov ecx, r13d
    mov r8d, r12d
    xor eax, eax
    ccall g_snprintf
.done:
    finish

; Pinta el visor. En vista previa, sobre la carpeta atenuada.
func viewer_draw
    cmp dword [viewer_mode], 0
    je .done
    mov dword [num_hits], 0
    mov rdi, [fm_window]
    ccall SDL_GetWindowFlags
    and eax, 1                      ; SDL_WINDOW_FULLSCREEN
    ; Un cambio real (aplicado o hecho desde el gestor de ventanas) manda
    ; sobre lo pedido. Si el gestor rechaza la petición, Esc la retira.
    cmp eax, [v_screen]
    je .same_screen
    mov [v_screen], eax
    mov [viewer_full], eax
.same_screen:
    ; Durante una lectura de la carpeta se conserva la imagen visible.
    cmp dword [loading], 0
    jne .draw
    call viewer_resolve
    test eax, eax
    js .done
    call viewer_neighbors
    call viewer_count
    mov rax, [items]
    mov ecx, [viewer_index]
    mov rsi, [rax+rcx*8]
    xor edx, edx
    mov ecx, [viewer_prev]
    test ecx, ecx
    js .alone
    mov rdx, [rax+rcx*8]
.alone:
    mov r8d, [viewer_next]
    xor ecx, ecx
    test r8d, r8d
    js .show
    mov rcx, [rax+r8*8]
.show:
    mov rdi, [fm_path]
    ccall fv_show
.draw:
    cmp dword [viewer_mode], VIEW_PREVIEW
    je .card
    call viewer_window
    jmp .done
.card:
    call viewer_card
.done:
    finish

; rcx = etiqueta visible de la imagen actual, o NULL.
viewer_label:
    xor ecx, ecx
    mov eax, [viewer_index]
    cmp eax, [item_count]
    jae .done
    mov rcx, [items]
    mov rcx, [rcx+rax*8]
    mov rcx, [rcx+Item.label]
.done:
    ret

func viewer_card
    mov rdi, [cr]
    ccall cairo_save
    mov rdi, [cr]
    movsd xmm0, [v_black]
    movapd xmm1, xmm0
    movapd xmm2, xmm0
    movsd xmm3, [v_dim]
    ccall cairo_set_source_rgba
    mov rdi, [cr]
    ccall cairo_paint
    mov rdi, [cr]
    ccall cairo_restore
    mov eax, [win_w]
    sub eax, 64
    mov ecx, 1180
    cmp eax, ecx
    cmovg eax, ecx
    mov [v_card_w], eax
    mov edx, [win_w]
    sub edx, eax
    sar edx, 1
    mov [v_card_x], edx
    mov eax, [win_h]
    sub eax, 48
    mov ecx, 880
    cmp eax, ecx
    cmovg eax, ecx
    mov [v_card_h], eax
    mov edx, [win_h]
    sub edx, eax
    sar edx, 1
    mov [v_card_y], edx
    mov ebx, [v_card_x]
    mov r12d, [v_card_y]
    mov r13d, [v_card_w]
    mov r14d, [v_card_h]
    lea edi, [rbx-1]
    lea esi, [r12-1]
    lea edx, [r13+2]
    lea ecx, [r14+2]
    mov r8d, LINE
    mov r9d, 15
    call rect
    fill ebx,r12d,r13d,r14d,PANEL,14
    lea eax, [rbx+12]
    mov [v_area_x], eax
    lea eax, [r12+56]
    mov [v_area_y], eax
    lea eax, [r13-24]
    mov [v_area_w], eax
    lea eax, [r14-56-44]
    mov [v_area_h], eax
    call viewer_image
    ; Cabecera: nombre, posición, abrir en el visor y cerrar.
    lea r15d, [rbx+r13-48]
    lea eax, [r12+10]
    mov [rsp], eax
    button VIEW_CLOSE,r15d,[rsp],ui_close
    sub r15d, 40
    button VIEW_EXPAND,r15d,[rsp],ui_fullscreen
    lea edi, [r15-152]
    lea esi, [r12+20]
    mov edx, 144
    lea rcx, [v_text]
    mov r8d, MUTED
    mov r9d, 13|RIGHT_ALIGN
    call text
    call viewer_label
    lea edi, [rbx+20]
    lea esi, [r12+17]
    lea edx, [r13-20-196-40]
    mov r8d, INK
    mov r9d, 15|BOLD
    call text
    ; Pie: dimensiones, tamaño y escala, y los atajos si caben.
    ccall fv_caption
    mov rcx, rax
    lea edi, [rbx+20]
    lea esi, [r12+r14-31]
    mov edx, r13d
    sub edx, 40
    cmp r13d, 760
    jb .caption
    shr edx, 1
.caption:
    mov r8d, MUTED
    mov r9d, 13
    call text
    cmp r13d, 760
    jb .done
    mov eax, r13d
    shr eax, 1
    lea edi, [rbx+rax]
    lea esi, [r12+r14-31]
    lea edx, [rax-20]
    lea rcx, [v_hint_card]
    mov r8d, MUTED
    mov r9d, 13|RIGHT_ALIGN
    call text
.done:
    finish

func viewer_window
    fill 0,0,[win_w],[win_h],BG,0
    cmp dword [v_screen], 0
    jne .bare
    fill 0,0,[win_w],56,BAR,0
    fill 0,56,[win_w],1,LINE,0
    mov r13d, [win_h]
    sub r13d, 36
    fill 0,r13d,[win_w],36,BAR,0
    fill 0,r13d,[win_w],1,LINE,0
    mov dword [v_area_x], 0
    mov dword [v_area_y], 57
    mov eax, [win_w]
    mov [v_area_w], eax
    lea eax, [r13-57]
    mov [v_area_h], eax
    call viewer_image
    button VIEW_CLOSE,10,10,ui_back
    mov ebx, [win_w]
    sub ebx, 48
    cmp dword [wl_needs_controls], 0
    je .tools
    call window_controls
    sub ebx, 120
.tools:
    button VIEW_FULL,ebx,10,ui_fullscreen
    sub ebx, 40
    button VIEW_ROTATE,ebx,10,ui_rotate
    sub ebx, 40
    button VIEW_FIT,ebx,10,ui_fit
    sub ebx, 40
    button VIEW_IN,ebx,10,ui_zoom_in
    sub ebx, 40
    button VIEW_OUT,ebx,10,ui_zoom_out
    lea r12d, [rbx-156]
    mov edi, r12d
    mov esi, 20
    mov edx, 148
    lea rcx, [v_text]
    mov r8d, MUTED
    mov r9d, 13|RIGHT_ALIGN
    call text
    call viewer_label
    mov edi, 58
    mov esi, 17
    lea edx, [r12-62]
    mov r8d, INK
    mov r9d, 15|BOLD
    call text
    ccall fv_caption
    mov rcx, rax
    mov edi, 16
    lea esi, [r13+10]
    mov edx, [win_w]
    sub edx, 32
    cmp dword [win_w], 900
    jb .caption
    shr edx, 1
.caption:
    mov r8d, MUTED
    mov r9d, 13
    call text
    cmp dword [win_w], 900
    jb .done
    mov eax, [win_w]
    shr eax, 1
    mov edi, eax
    lea esi, [r13+10]
    lea edx, [rax-16]
    lea rcx, [v_hint_window]
    mov r8d, MUTED
    mov r9d, 13|RIGHT_ALIGN
    call text
    jmp .done
.bare:
    mov dword [v_area_x], 0
    mov dword [v_area_y], 0
    mov eax, [win_w]
    mov [v_area_w], eax
    mov eax, [win_h]
    mov [v_area_h], eax
    call viewer_image
.done:
    finish

; Imagen, mensaje de carga o de error, y flechas a las imágenes vecinas.
func viewer_image
    mov rdi, [cr]
    mov esi, [v_area_x]
    mov edx, [v_area_y]
    mov ecx, [v_area_w]
    mov r8d, [v_area_h]
    ccall fv_draw
    cmp eax, 1
    je .arrows
    ccall fv_caption
    mov rcx, rax
    mov edi, [v_area_x]
    add edi, 24
    mov esi, [v_area_h]
    shr esi, 1
    add esi, [v_area_y]
    sub esi, 12
    mov edx, [v_area_w]
    sub edx, 48
    mov r8d, MUTED
    mov r9d, 15|CENTER
    call text
.arrows:
    mov ebx, [v_area_h]
    shr ebx, 1
    add ebx, [v_area_y]
    sub ebx, 18
    cmp dword [viewer_prev], 0
    jl .following
    mov r12d, [v_area_x]
    add r12d, 14
    fill r12d,ebx,36,36,BAR,18
    button VIEW_PREV,r12d,ebx,ui_back
.following:
    cmp dword [viewer_next], 0
    jl .done
    mov r12d, [v_area_x]
    add r12d, [v_area_w]
    sub r12d, 50
    fill r12d,ebx,36,36,BAR,18
    button VIEW_NEXT,r12d,ebx,ui_forward
.done:
    finish

; viewer_seek(desde, paso). Busca la imagen más cercana en esa dirección,
; sin dar la vuelta, y la muestra.
func viewer_seek
    mov r12d, edi
    mov ebx, esi
.find:
    add r12d, ebx
    js .done
    cmp r12d, [item_count]
    jae .done
    mov edi, r12d
    call viewable_index
    test eax, eax
    jz .find
    mov edi, r12d
    call viewer_adopt
    call queue_update
.done:
    finish

; viewer_step(-1 o 1) desde la imagen visible.
func viewer_step
    mov ebx, edi
    cmp dword [loading], 0
    jne .done
    call viewer_resolve
    test eax, eax
    js .done
    mov edi, eax
    mov esi, ebx
    call viewer_seek
.done:
    finish

func viewer_fullscreen
    mov dword [viewer_mode], VIEW_WINDOW
    ; Alterna lo que se ve, aunque la pantalla completa no fuera del visor.
    mov eax, [viewer_full]
    or eax, [v_screen]
    xor esi, esi
    test eax, eax
    sete sil
    mov [viewer_full], esi
    mov rdi, [fm_window]
    ccall SDL_SetWindowFullscreen
    call queue_update
    finish

; Botones del visor y «Abrir con otra aplicación» del menú.
func viewer_command
    cmp edi, OPEN_EXTERNAL
    je .external
    cmp dword [viewer_mode], 0
    je .done
    cmp edi, VIEW_CLOSE
    je .close
    cmp edi, VIEW_PREV
    je .previous
    cmp edi, VIEW_NEXT
    je .next
    cmp edi, VIEW_FULL
    je .full
    cmp edi, VIEW_EXPAND
    je .expand
    lea eax, [rdi-VIEW_FIT]
    cmp eax, VIEW_ROTATE-VIEW_FIT
    ja .done
    lea rcx, [v_codes]
    movzx edi, byte [rcx+rax]
    mov esi, -1
    mov edx, -1
    ccall fv_command
    jmp .done
.external:
    call open_external
    jmp .done
.close:
    call viewer_close
    jmp .done
.previous:
    mov edi, -1
    call viewer_step
    jmp .done
.next:
    mov edi, 1
    call viewer_step
    jmp .done
.full:
    call viewer_fullscreen
    jmp .done
.expand:
    mov dword [viewer_mode], VIEW_WINDOW
.done:
    call queue_update
    finish

; viewer_press(botón, clics). mouse_x y mouse_y ya están actualizados.
func viewer_press
    mov ebx, edi
    mov r12d, esi
    mov dword [viewer_drag], 0
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call hit_test
    test eax, eax
    jz .free
    cmp ebx, 1
    jne .done
    mov edi, eax
    call dispatch
    jmp .done
.free:
    cmp ebx, 4
    je .previous
    cmp ebx, 5
    je .following
    cmp ebx, 3
    je .context
    cmp ebx, 1
    jne .done
    cmp dword [viewer_mode], VIEW_PREVIEW
    jne .inside
    ; Un clic fuera de la tarjeta la cierra.
    mov eax, [mouse_x]
    sub eax, [v_card_x]
    cmp eax, [v_card_w]
    jae .close
    mov eax, [mouse_y]
    sub eax, [v_card_y]
    cmp eax, [v_card_h]
    jae .close
.inside:
    mov eax, [mouse_x]
    sub eax, [v_area_x]
    cmp eax, [v_area_w]
    jae .done
    mov eax, [mouse_y]
    sub eax, [v_area_y]
    cmp eax, [v_area_h]
    jae .done
    cmp r12d, 2
    jb .grab
    cmp dword [viewer_mode], VIEW_PREVIEW
    je .expand
    mov edi, 4                      ; alternar ajuste y tamaño real
    mov esi, [mouse_x]
    mov edx, [mouse_y]
    ccall fv_command
    jmp .done
.expand:
    mov dword [viewer_mode], VIEW_WINDOW
    jmp .done
.grab:
    mov dword [viewer_drag], 1
    mov eax, [mouse_x]
    mov [v_drag_x], eax
    mov eax, [mouse_y]
    mov [v_drag_y], eax
    jmp .done
.close:
    call viewer_close
    jmp .done
.previous:
    mov edi, -1
    call viewer_step
    jmp .done
.following:
    mov edi, 1
    call viewer_step
    jmp .done
.context:
    mov dword [v_keep], 0
    call viewer_resolve
    test eax, eax
    js .done
    mov edi, MENU_ITEM
    mov esi, [mouse_x]
    mov edx, [mouse_y]
    call popup_menu
.done:
    call queue_update
    finish

func viewer_motion
    cmp dword [viewer_drag], 0
    je .hover
    test byte [event+24], 1
    jz .released
    mov edi, [mouse_x]
    sub edi, [v_drag_x]
    mov esi, [mouse_y]
    sub esi, [v_drag_y]
    mov eax, [mouse_x]
    mov [v_drag_x], eax
    mov eax, [mouse_y]
    mov [v_drag_y], eax
    ccall fv_pan
    test eax, eax
    jz .done
    call queue_update
    jmp .done
.released:
    mov dword [viewer_drag], 0
.hover:
    call pointer_motion
.done:
    finish

; La rueda amplía hacia el puntero. Los paneles táctiles envían fracciones
; que se acumulan hasta completar un paso.
func viewer_wheel
    movss xmm0, [event+28]
    cmp dword [event+32], 0
    je .sum
    xorps xmm1, xmm1
    subss xmm1, xmm0
    movaps xmm0, xmm1
.sum:
    addss xmm0, [v_wheel]
    comiss xmm0, [v_one]
    jae .in
    comiss xmm0, [v_minus_one]
    jbe .out
    movss [v_wheel], xmm0
    jmp .done
.in:
    subss xmm0, [v_one]
    movss [v_wheel], xmm0
    mov edi, 5
    jmp .apply
.out:
    addss xmm0, [v_one]
    movss [v_wheel], xmm0
    mov edi, 6
.apply:
    cvttss2si esi, [event+36]
    cvttss2si edx, [event+40]
    ccall fv_command
    call queue_update
.done:
    finish

; viewer_key(tecla, modificadores) -> eax 1 si se consumió, 0 si debe
; seguir la acción normal de Faro (papelera, copiar, cambiar nombre…).
func viewer_key
    mov ebx, edi
    mov r12d, esi
    test r12d, MOD_CTRL
    jnz .ctrl
    test r12d, MOD_ALT
    jnz .swallow
    cmp ebx, 27
    je .escape
    cmp ebx, 13
    je .enter
    cmp ebx, 0x40000058
    je .enter
    cmp ebx, ' '
    je .space
    cmp ebx, 0x4000004f             ; →
    je .next
    cmp ebx, 0x40000051             ; ↓
    je .next
    cmp ebx, 0x4000004e             ; Av Pág
    je .next
    cmp ebx, 0x40000050             ; ←
    je .previous
    cmp ebx, 0x40000052             ; ↑
    je .previous
    cmp ebx, 0x4000004b             ; Re Pág
    je .previous
    cmp ebx, 8                      ; Retroceso
    je .previous
    cmp ebx, 0x4000004a             ; Inicio
    je .first
    cmp ebx, 0x4000004d             ; Fin
    je .last
    cmp ebx, 'r'
    je .rotate
    cmp ebx, 'R'
    je .rotate_back
    cmp ebx, 'f'
    je .full
    cmp ebx, 'F'
    je .full
    cmp ebx, 0x40000044             ; F11
    je .full
    cmp ebx, 127                    ; Supr
    je .pass
    cmp ebx, 0x4000003b             ; F2
    je .pass
    cmp ebx, 0x40000065             ; Menú
    je .pass
    cmp ebx, 0x4000003a             ; F1
    je .plain
.zoom_keys:
    mov edi, 5
    cmp ebx, '+'
    je .zoom
    cmp ebx, '='
    je .zoom
    cmp ebx, 0x40000057
    je .zoom
    mov edi, 6
    cmp ebx, '-'
    je .zoom
    cmp ebx, 0x40000056
    je .zoom
    xor edi, edi
    cmp ebx, '0'
    je .zoom
    cmp ebx, 0x40000062
    je .zoom
    test r12d, MOD_CTRL
    jnz .swallow
    mov edi, 1
    cmp ebx, '1'
    je .zoom
    cmp ebx, 0x40000059
    je .zoom
.swallow:
    mov eax, 1
    jmp .done
.ctrl:
    test r12d, MOD_ALT
    jnz .swallow
    cmp ebx, 'c'
    je .pass
    cmp ebx, 'x'
    je .pass
    cmp ebx, 'v'
    je .plain
    cmp ebx, 'q'
    je .plain
    cmp ebx, 'z'
    jne .zoom_keys
    test r12d, MOD_SHIFT
    jnz .swallow
.plain:
    xor eax, eax
    jmp .done
.pass:
    ; Las acciones usan la selección: que sea exactamente la imagen visible.
    mov dword [v_keep], 0
    mov dword [v_moved], 0
    call viewer_resolve
    test eax, eax
    js .swallow
    ; Si la imagen visible desapareció, la tecla no actúa sobre otra que
    ; todavía no se ha mostrado.
    cmp dword [v_moved], 0
    jne .unseen
    xor eax, eax
    jmp .done
.unseen:
    call queue_update
    jmp .swallow
.zoom:
    mov esi, -1
    mov edx, -1
    ccall fv_command
    call queue_update
    jmp .swallow
.rotate:
    mov edi, 2
    test r12d, MOD_SHIFT
    jz .zoom
.rotate_back:
    mov edi, 3
    jmp .zoom
.escape:
    cmp dword [viewer_full], 0
    je .close
    call viewer_fullscreen
    jmp .swallow
.close:
    call viewer_close
    jmp .swallow
.enter:
    cmp dword [viewer_mode], VIEW_PREVIEW
    jne .swallow
    mov dword [viewer_mode], VIEW_WINDOW
    call queue_update
    jmp .swallow
.space:
    cmp dword [viewer_mode], VIEW_PREVIEW
    je .close
.next:
    mov edi, 1
    call viewer_step
    jmp .swallow
.previous:
    mov edi, -1
    call viewer_step
    jmp .swallow
.first:
    cmp dword [loading], 0
    jne .swallow
    mov edi, -1
    mov esi, 1
    call viewer_seek
    jmp .swallow
.last:
    cmp dword [loading], 0
    jne .swallow
    mov edi, [item_count]
    mov esi, -1
    call viewer_seek
    jmp .swallow
.full:
    call viewer_fullscreen
    jmp .swallow
.done:
    finish
