; Al pasar el ratón por una celda solo cambia el fotograma si cambia la
; celda destacada. El movimiento dentro de un botón no invalida la ventana.
section .bss
alignb 8
tip_deadline: resq 1
point_target: resd 1               ; acción, 0 fondo, -(índice+1) archivo
tip_visible: resd 1
section .rodata
%macro tip 2
    section .rodata
    %%msg: db %2,0
    section .data.rel.ro
    dq %1, %%msg
%endmacro
section .data.rel.ro
align 8
tips:
    tip BACK, "Atrás   Alt+←"
    tip FORWARD, "Adelante   Alt+→"
    tip HOME, "Ir a Inicio   Alt+Inicio"
    tip UP, "Subir un nivel   Alt+↑"
    tip ADDRESS, "Editar la ruta   Ctrl+L"
    tip FAVORITE, "Alternar favorito   Ctrl+D"
    tip FAVORITE + 1000, "Quitar de favoritos   Ctrl+D"
    tip SIDEBAR, "Mostrar u ocultar Lugares   F9"
    tip FILTER, "Filtrar por nombre   Ctrl+F"
    tip INSPECT, "Mostrar u ocultar detalles   F4"
    tip GRID, "Ver como iconos   Ctrl+1"
    tip LIST, "Ver como lista   Ctrl+2"
    tip GALLERY_VIEW, "Ver solo imágenes, también de subcarpetas   Ctrl+3"
    tip MENU_MORE, "Más opciones"
    tip NEW_TAB, "Nueva pestaña   Ctrl+T"
    tip NEXT_TAB, "Pestaña siguiente   Ctrl+Tab"
    tip SPLIT, "Dividir o unir paneles   F3"
    tip PANE_LEFT, "Activar panel izquierdo"
    tip PANE_RIGHT, "Activar panel derecho"
    tip MENU_SORT, "Ordenar archivos"
    tip MENU_NEW, "Crear o pegar"
    tip REFRESH, "Actualizar   F5"
    tip 8, "Copiar ruta   Ctrl+Mayús+C"
    tip MINIMIZE, "Minimizar"
    tip MAXIMIZE, "Maximizar o restaurar"
    tip QUIT, "Cerrar   Ctrl+Q"
    tip FAV_REMOVE, "Quitar de favoritos"
    tip VIEW_CLOSE, "Cerrar el visor   Esc"
    tip VIEW_PREV, "Imagen anterior   ←"
    tip VIEW_NEXT, "Imagen siguiente   →"
    tip VIEW_FIT, "Ajustar a la ventana   0"
    tip VIEW_IN, "Acercar   +"
    tip VIEW_OUT, "Alejar   −"
    tip VIEW_ROTATE, "Girar   R"
    tip VIEW_FULL, "Pantalla completa   F"
    tip VIEW_EXPAND, "Abrir en el visor   Intro"
    tip GALLERY_LESS, "Menos niveles de subcarpetas   Alt+−"
    tip GALLERY_MORE, "Más niveles de subcarpetas   Alt++"
    tip GALLERY_HERE, "Salir de la galería   Esc"
    dq 0,0
%unmacro tip 2

section .text
cancel_tip:
    mov qword [tip_deadline], 0
    cmp dword [tip_visible], 0
    je .end
    mov dword [tip_visible], 0
    jmp queue_update
.end:
    ret

func target_at_pointer
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call hit_test
    test eax, eax
    jnz .done
    cmp dword [viewer_mode], 0
    jne .done
    mov edi, [mouse_x]
    mov esi, [mouse_y]
    call views_target
    cmp eax, -2
    je .thumb
    not eax
    jmp .done
.thumb:
    mov eax, 999
.done:
    finish

func pointer_motion
    call target_at_pointer
    cmp eax, [point_target]
    je .stable
    mov [point_target], eax
    mov ebx, eax
    call queue_update
    call cancel_tip
    test ebx, ebx
    jz .arrow
    cmp ebx, 999
    je .arrow
    ccall SDL_GetTicks
    add rax, 575
    mov [tip_deadline], rax
    test ebx, ebx
    js .arrow
    mov ebx, 1
    jmp .cursor
.arrow:
    xor ebx, ebx
.cursor:
    cmp ebx, [hand_active]
    je .done
    mov [hand_active], ebx
    mov rdi, [arrow_cursor]
    test ebx, ebx
    cmovnz rdi, [hand_cursor]
    test rdi, rdi
    jz .done
    ccall SDL_SetCursor
    jmp .done
.stable:
    mov eax, [edit_mode]
    test eax, eax
    jz .done
    cmp eax, ADDRESS
    jae .done
    call queue_update
.done:
    finish

func tick_tip
    cmp qword [tip_deadline], 0
    je .done
    ccall SDL_GetTicks
    cmp rax, [tip_deadline]
    jb .done
    mov qword [tip_deadline], 0
    mov dword [tip_visible], 1
    call queue_update
.done:
    finish

func draw_tip
    cmp dword [appearance_active], 0
    jne .done
    cmp dword [conflict_active], 0
    jne .done
    cmp dword [tip_visible], 0
    je .done
    cmp dword [edit_mode], 0
    jne .done
    cmp dword [menu_kind], 0
    jne .done
    cmp qword [notice], 0
    jne .done
    call target_at_pointer
    cmp eax, [point_target]
    jne .done
    test eax, eax
    js .file
    cmp eax, FAV_REMOVE
    jb .fav
    mov eax, FAV_REMOVE
.fav:
    cmp eax, FAVORITE
    jne .table
    cmp dword [favorite_active], 0
    je .table
    add eax, 1000
.table:
    lea rbx, [tips]
.next:
    cmp dword [rbx], 0
    je .done
    cmp eax, [rbx]
    je .found
    add rbx, 16
    jmp .next
.found:
    mov rbx, [rbx+8]
    jmp .width
.file:
    not eax
    cmp eax, [item_count]
    jae .done
    mov rbx, [items]
    mov rbx, [rbx+rax*8]
    mov rbx, [rbx+Item.label]
    mov rdi, rbx
    mov esi, 14
    call text_width
    cmp eax, 135
    jle .done
.width:
    mov rdi, rbx
    mov esi, 13
    call text_width
    lea r14d, [rax+24]
    mov eax, [win_w]
    sub eax, 36
    cmp eax, 544
    jle .clip
    mov eax, 544
.clip:
    mov r15d, 34
    cmp r14d, eax
    jle .place
    mov r14d, eax
    mov r15d, 52
.place:
    mov r12d, [mouse_x]
    add r12d, 12
    mov eax, [win_w]
    sub eax, 10
    sub eax, r14d
    cmp r12d, eax
    cmovg r12d, eax
    mov r13d, [mouse_y]
    add r13d, 24
    mov eax, [win_h]
    sub eax, r15d
    sub eax, 10
    cmp r13d, eax
    jle .show
    sub r13d, 36
    sub r13d, r15d
.show:
    fill r12d,r13d,r14d,r15d,0x425469,8
    inc r12d
    inc r13d
    sub r14d, 2
    sub r15d, 2
    fill r12d,r13d,r14d,r15d,PANEL,7
    lea edi, [r12+10]
    lea esi, [r13+7]
    lea edx, [r14-20]
    mov rcx, rbx
    mov r8d, INK
    mov r9d, 13|TWO_LINES|4096
    call text
.done:
    finish
