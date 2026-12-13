; Faro · menús y ayuda. La misma tabla define orden, dibujo y activación.
; Evita conservar punteros al modelo cuando una notificación cambia la carpeta.
%include "light.inc"
global menu_kind, popup_menu, menu_draw, menu_close, menu_key, menu_click, menu_motion
extern win_w, win_h, sort_kind, descending, hidden, inspecting, side_w
extern favorite_active, selection_count, rect, icon, text, dispatch, queue_update

%define PAD 7
%define ROW_H 36
%define MENU_W 298
%define HELP_W 612
%define HELP_H 404

struc Row
    .cmd:    resd 1
    .line:   resd 1
    .name:   resq 1
    .keys:   resq 1
    .pic:    resq 1
endstruc

section .rodata
check_pic:   db "ui-check",0
close_pic:   db "ui-close",0
unfavorite:  db "Quitar de favoritos",0
help_title:  db "Atajos de teclado",0
help_close:  db "Esc",0
help_nav:    db "NAVEGACIÓN",0
help_files:  db "ARCHIVOS",0

%macro row 4-5 0
section .rodata
%%name: db %2,0
%%keys: db %3,0
%%pic:  db %4,0
section .data.rel.ro
    dd %1, %5
    dq %%name, %%keys, %%pic
%endmacro

section .data.rel.ro
align 8
new_rows:
    row 1, "Nueva carpeta", "Ctrl+Mayús+N", "ui-folder"
    row 2, "Nuevo archivo", "Ctrl+N", "ui-file"
    row 7, "Pegar", "Ctrl+V", "ui-paste", 1
new_n equ ($-new_rows)/Row_size
sort_rows:
    row SORT_NAME, "Nombre", "", ""
    row SORT_DATE, "Fecha de modificación", "", ""
    row SORT_SIZE, "Tamaño", "", ""
    row SORT_ZA, "Descendente", "", "", 1
sort_n equ ($-sort_rows)/Row_size
more_rows:
    row SHOW_HIDDEN, "Mostrar ocultos", "Ctrl+H", "ui-eye"
    row REFRESH, "Actualizar", "F5", "ui-refresh"
    row FAVORITE, "Añadir a favoritos", "Ctrl+D", "ui-star"
    row SIDEBAR, "Panel lateral", "F9", "ui-panel", 1
    row INSPECT, "Detalles", "F4", "ui-inspect"
    row HELP, "Atajos de teclado", "F1", "ui-info", 1
    row QUIT, "Salir", "Ctrl+Q", "ui-close"
more_n equ ($-more_rows)/Row_size
item_rows:
    row OPEN, "Abrir", "Intro", "ui-right"
    row 4, "Copiar", "Ctrl+C", "ui-copy", 1
    row 5, "Cortar", "Ctrl+X", "ui-cut"
    row 7, "Pegar", "Ctrl+V", "ui-paste"
    row 8, "Copiar ruta", "Ctrl+Mayús+C", "ui-clipboard"
    row 3, "Cambiar nombre", "F2", "ui-rename", 1
    row INSPECT, "Detalles", "F4", "ui-inspect"
    row 6, "Mover a la papelera", "Supr", "ui-trash", 1
item_n equ ($-item_rows)/Row_size
; Por cada MENU_* consecutivo desde MENU_NEW hasta MENU_ITEM.
tables:
    dq new_rows, new_n, sort_rows, sort_n, more_rows, more_n, item_rows, item_n

%macro hint 2
section .rodata
%%name: db %1,0
%%keys: db %2,0
section .data.rel.ro
    dq %%name, %%keys
%endmacro
help_left:
    hint "Abrir", "Intro"
    hint "Editar ruta", "Ctrl+L"
    hint "Filtrar por nombre", "Ctrl+F"
    hint "Atrás y adelante", "Alt+← / →"
    hint "Subir un nivel", "Alt+↑"
    hint "Ir al inicio", "Alt+Inicio"
    hint "Iconos y lista", "Ctrl+1 / 2"
    hint "Mostrar ocultos", "Ctrl+H"
    hint "Panel lateral", "F9"
    hint "Detalles", "F4"
help_right:
    hint "Nueva carpeta", "Ctrl+Mayús+N"
    hint "Nuevo archivo", "Ctrl+N"
    hint "Cambiar nombre", "F2"
    hint "Copiar", "Ctrl+C"
    hint "Cortar", "Ctrl+X"
    hint "Pegar", "Ctrl+V"
    hint "Copiar ruta", "Ctrl+Mayús+C"
    hint "Seleccionar todo", "Ctrl+A"
    hint "Mover a la papelera", "Supr"
    hint "Alternar favorito", "Ctrl+D"
help_count equ ($-help_right)/16

section .bss
alignb 8
rows:       resq 1
menu_kind:  resd 1
row_count:  resd 1
focus:      resd 1
origin_x:   resd 1
origin_y:   resd 1
box_x:      resd 1
box_y:      resd 1
box_w:      resd 1
box_h:      resd 1
row_h:      resd 1

section .text
; Recalcular para que el clic y el dibujo coincidan tras redimensionar.
; Conserva edi,esi.
geometry:
    mov eax,[win_w]
    sub eax,16
    mov ecx,[win_h]
    sub ecx,16
    cmp dword [menu_kind],HELP
    je .help
    mov edx,MENU_W
    cmp eax,edx
    cmovg eax,edx
    mov [box_w],eax
    mov r8d,[win_w]
    sub r8d,eax
    sub r8d,8
    cmp r8d,[origin_x]
    cmovg r8d,[origin_x]
    mov edx,8
    cmp r8d,edx
    cmovl r8d,edx
    mov [box_x],r8d
    lea eax,[rcx-PAD*2]
    cdq
    idiv dword [row_count]
    mov edx,ROW_H
    cmp eax,edx
    cmovg eax,edx
    mov edx,1
    cmp eax,edx
    cmovl eax,edx
    mov [row_h],eax
    imul eax,[row_count]
    add eax,PAD*2
    mov [box_h],eax
    mov r8d,[win_h]
    sub r8d,eax
    sub r8d,8
    cmp r8d,[origin_y]
    cmovg r8d,[origin_y]
    mov edx,8
    cmp r8d,edx
    cmovl r8d,edx
    mov [box_y],r8d
    ret
.help:
    mov edx,HELP_W
    cmp eax,edx
    cmovg eax,edx
    mov [box_w],eax
    mov edx,[win_w]
    sub edx,eax
    sar edx,1
    mov [box_x],edx
    mov edx,HELP_H
    cmp ecx,edx
    cmovg ecx,edx
    mov [box_h],ecx
    mov edx,[win_h]
    sub edx,ecx
    sar edx,1
    mov [box_y],edx
    ret

; Índice en eax -> comando en eax, o 0 si no se puede activar.
command:
    cmp eax,[row_count]
    jae .no
    shl eax,5
    add rax,[rows]
    mov eax,[rax+Row.cmd]
    cmp dword [menu_kind],MENU_ITEM
    jne .ok
    cmp eax,7
    je .ok
    cmp dword [selection_count],1
    je .ok
    jb .no
    cmp eax,OPEN
    je .no
    cmp eax,3
    jne .ok
.no:
    xor eax,eax
.ok:
    ret

; Busca la fila disponible más cercana, con retorno al extremo opuesto.
; edi = dirección 1/-1. Una selección vacía no puede bloquear la navegación.
func advance
    mov ebx,[focus]
    mov r12d,[row_count]
.next:
    add ebx,edi
    cmp ebx,[row_count]
    jb .check
    xor ebx,ebx
    test edi,edi
    jns .check
    mov ebx,[row_count]
    dec ebx
.check:
    mov eax,ebx
    call command
    test eax,eax
    jnz .accept
    dec r12d
    jnz .next
    mov ebx,-1
.accept:
    mov [focus],ebx
    call queue_update
    finish

popup_menu:
    cmp edi,HELP
    je .help
    mov eax,edi
    sub eax,MENU_NEW
    cmp eax,MENU_ITEM-MENU_NEW
    ja menu_close
    mov [menu_kind],edi
    mov [origin_x],esi
    mov [origin_y],edx
    lea rcx,[tables]
    shl eax,4
    mov rdx,[rcx+rax]
    mov [rows],rdx
    mov edx,[rcx+rax+8]
    mov [row_count],edx
    mov dword [focus],-1
    cmp edi,MENU_SORT
    jne .first
    mov edx,[sort_kind]
    cmp edx,2
    ja .first
    dec edx
    mov [focus],edx
.first:
    mov edi,1
    jmp advance
.help:
    mov [menu_kind],edi
    mov dword [focus],-1
    mov dword [row_count],0
    jmp queue_update

menu_close:
    mov dword [menu_kind],0
    mov dword [row_count],0
    mov dword [focus],-1
    jmp queue_update

func activate
    call command
    mov ebx,eax
    call menu_close
    test ebx,ebx
    jz .done
    mov edi,ebx
    call dispatch
.done:
    finish

menu_key:
    cmp dword [menu_kind],0
    je .ignore
    cmp edi,27                     ; Esc
    je menu_close
    cmp edi,0x4000003a             ; F1
    je .help
    test esi,MOD_CTRL
    jnz .ctrl
    cmp edi,13                     ; Intro
    je .choose
    cmp edi,0x40000058             ; Intro numérico
    je .choose
    cmp edi,32
    je .choose
    cmp dword [menu_kind],HELP
    je .ignore
    cmp edi,0x4000004a             ; Inicio
    je .home
    cmp edi,0x4000004d             ; Fin
    je .end
    cmp edi,0x40000052             ; Arriba
    je .prev
    cmp edi,0x40000051             ; Abajo
    je .next
    cmp edi,9                      ; Tab / Mayús+Tab
    jne .ignore
    test esi,MOD_SHIFT
    jnz .prev
.next:
    mov edi,1
    jmp advance
.prev:
    mov edi,-1
    jmp advance
.home:
    mov dword [focus],-1
    jmp .next
.end:
    mov dword [focus],0
    jmp .prev
.choose:
    mov eax,[focus]
    jmp activate
.help:
    cmp dword [menu_kind],HELP
    je menu_close
    mov edi,HELP
    jmp popup_menu
.ctrl:
    cmp edi,'q'
    je .quit
    cmp edi,'w'
    jne .ignore
.quit:
    mov dword [menu_kind],0
    mov edi,QUIT
    jmp dispatch
.ignore:
    ret

; Devuelve índice, -1 fuera del menú o -2 sobre el cuerpo de la ayuda.
func hit_row
    call geometry
    sub edi,[box_x]
    sub esi,[box_y]
    cmp edi,[box_w]
    jae .outside
    cmp esi,[box_h]
    jae .outside
    cmp dword [menu_kind],HELP
    je .help
    sub edi,PAD
    mov edx,[box_w]
    sub edx,PAD*2
    cmp edi,edx
    jae .outside
    mov eax,esi
    sub eax,PAD
    js .outside
    xor edx,edx
    div dword [row_h]
    cmp eax,[row_count]
    jb .done
.outside:
    mov eax,-1
    jmp .done
.help:
    mov eax,-2
    mov edx,[box_w]
    sub edx,82
    cmp edi,edx
    jl .done
    cmp esi,58
    jge .done
    xor eax,eax
.done:
    finish

func menu_click
    cmp dword [menu_kind],0
    je .done
    call hit_row
    cmp eax,-2
    je .done
    call activate                   ; el exterior no propaga el clic
.done:
    finish

func menu_motion
    cmp dword [menu_kind],0
    je .done
    call hit_row
    cmp dword [menu_kind],HELP
    je .change
    mov ebx,eax
    call command
    test eax,eax
    mov eax,-1
    cmovnz eax,ebx
.change:
    cmp [focus],eax
    je .done
    mov [focus],eax
    call queue_update
.done:
    finish

; Marca de verificación en ajustes activos, independiente del foco.
checked:
    cmp eax,SORT_NAME
    jb .toggle
    cmp eax,SORT_SIZE
    ja .toggle
    sub eax,SORT_NAME
    cmp eax,[sort_kind]
    sete al
    movzx eax,al
    ret
.toggle:
    xor edx,edx
    cmp eax,SORT_ZA
    cmove edx,[descending]
    cmp eax,SHOW_HIDDEN
    cmove edx,[hidden]
    cmp eax,SIDEBAR
    cmove edx,[side_w]
    cmp eax,INSPECT
    cmove edx,[inspecting]
    cmp eax,FAVORITE
    cmove edx,[favorite_active]
    mov eax,edx
    ret

; Panel con sombra, borde y relleno. Los componentes usan píxeles lógicos.
%macro layer 6
    lea edi,[r12+%1]
    lea esi,[r13+%2]
    lea edx,[r14+%3]
    mov ecx,[box_h]
    add ecx,%4
    mov r8d,%5
    mov r9d,%6
    call rect
%endmacro

func menu_draw
    cmp dword [menu_kind],0
    je .done
    call geometry
    mov r12d,[box_x]
    mov r13d,[box_y]
    mov r14d,[box_w]
    layer -2,3,4,3,0x0b1017,14
    layer 0,0,0,0,0x3d5166,12
    layer 1,1,-2,-2,PANEL,11
    cmp dword [menu_kind],HELP
    je .help
    mov rbx,[rows]
    add r13d,PAD
    xor r15d,r15d
.row:
    cmp dword [rbx+Row.line],0
    je .focus
    lea edi,[r12+16]
    mov esi,r13d
    lea edx,[r14-32]
    mov ecx,1
    mov r8d,LINE
    xor r9d,r9d
    call rect
.focus:
    cmp r15d,[focus]
    jne .label
    lea edi,[r12+PAD]
    lea esi,[r13+1]
    lea edx,[r14-PAD*2]
    mov ecx,[row_h]
    sub ecx,2
    mov r8d,SELECTED
    mov r9d,7
    call rect
    lea edi,[r12+PAD]
    lea esi,[r13+9]
    mov edx,3
    mov ecx,[row_h]
    sub ecx,18
    mov r8d,ACCENT
    mov r9d,1
    call rect
.label:
    mov eax,r15d
    call command
    mov r8d,0x8091a4
    mov rcx,[rbx+Row.pic]
    test eax,eax
    jz .icon
    mov r8d,INK
    cmp eax,6
    jne .check
    mov r8d,ALERT
.check:
    call checked
    test eax,eax
    jz .icon
    lea rcx,[check_pic]
    mov r8d,ACCENT
.icon:
    mov [rsp],r8d
    mov esi,[row_h]
    shr esi,1
    lea esi,[r13+rsi-9]
    mov [rsp+4],esi
    cmp byte [rcx],0
    je .name
    lea edi,[r12+18]
    mov edx,18
    call icon
.name:
    lea edi,[r12+46]
    mov esi,[rsp+4]
    lea edx,[r14-164]
    cmp dword [menu_kind],MENU_SORT
    jne .normal
    lea edx,[r14-64]
.normal:
    mov rcx,[rbx+Row.name]
    cmp dword [rbx+Row.cmd],FAVORITE
    jne .print
    cmp dword [favorite_active],0
    je .print
    lea rcx,[unfavorite]
.print:
    mov r8d,[rsp]
    mov r9d,14
    call text
    lea edi,[r12+r14-116]
    mov esi,[rsp+4]
    inc esi
    mov edx,98
    mov rcx,[rbx+Row.keys]
    mov r8d,MUTED
    mov r9d,12|RIGHT_ALIGN
    call text
    add rbx,Row_size
    add r13d,[row_h]
    inc r15d
    cmp r15d,[row_count]
    jb .row
    jmp .done
.help:
    call draw_help
.done:
    finish

; Las dos columnas comparten parrilla aun si cambia la altura disponible.
func draw_help
    lea edi,[r12+24]
    lea esi,[r13+16]
    lea edx,[r14-112]
    lea rcx,[help_title]
    mov r8d,INK
    mov r9d,21|BOLD
    call text
    lea edi,[r12+r14-82]
    lea esi,[r13+13]
    mov edx,66
    mov ecx,32
    mov r8d,BG
    cmp dword [focus],0
    jne .bg
    mov r8d,SELECTED
.bg:
    mov r9d,8
    call rect
    lea edi,[r12+r14-72]
    lea esi,[r13+21]
    mov edx,28
    lea rcx,[help_close]
    mov r8d,INK
    mov r9d,13
    call text
    lea edi,[r12+r14-42]
    lea esi,[r13+20]
    mov edx,18
    lea rcx,[close_pic]
    call icon
    shr r14d,1
    lea edi,[r12+r14]
    lea esi,[r13+64]
    mov edx,1
    mov ecx,[box_h]
    sub ecx,84
    mov r8d,LINE
    xor r9d,r9d
    call rect
    mov eax,[box_h]
    sub eax,108
    mov edx,10
    cmp eax,edx
    cmovl eax,edx
    xor edx,edx
    mov ecx,help_count
    div ecx
    mov [rsp],eax
    lea rbx,[help_left]
.column:
    lea edi,[r12+24]
    mov esi,[box_y]
    add esi,64
    lea edx,[r14-46]
    lea rcx,[help_nav]
    lea rax,[help_right]
    cmp rax,rbx
    jne .title
    lea rcx,[help_files]
.title:
    mov r8d,ACCENT
    mov r9d,12|BOLD
    call text
    mov r13d,[box_y]
    add r13d,93
    mov r15d,help_count
.hint:
    lea edi,[r12+24]
    mov esi,r13d
    lea edx,[r14-152]
    mov rcx,[rbx]
    mov r8d,INK
    mov r9d,14
    call text
    lea edi,[r12+r14-125]
    lea esi,[r13+1]
    mov edx,101
    mov rcx,[rbx+8]
    mov r8d,MUTED
    mov r9d,12|BOLD|RIGHT_ALIGN
    call text
    add rbx,16
    add r13d,[rsp]
    dec r15d
    jnz .hint
    add r12d,r14d
    lea rax,[help_right]
    cmp rbx,rax
    je .column
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
