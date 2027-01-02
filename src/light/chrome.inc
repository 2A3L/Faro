; Geometría en coordenadas lógicas de SDL. Los controles de una vista se
; registran durante el mismo dibujo que los hace visibles.
struc Hit
    .id: resd 1
    .x:  resd 1
    .y:  resd 1
    .w:  resd 1
    .h:  resd 1
endstruc
%define HIT_MAX 400
section .rodata
ui_back: db "ui-back",0
ui_forward: db "ui-forward",0
ui_up: db "ui-up",0
ui_down: db "ui-down",0
ui_right: db "ui-right",0
ui_panel: db "ui-panel",0
ui_inspect: db "ui-inspect",0
ui_menu: db "ui-menu",0
ui_search: db "ui-search",0
ui_list: db "ui-list",0
ui_grid: db "ui-grid",0
ui_pictures: db "ui-pictures",0
ui_edit: db "ui-edit",0
ui_refresh: db "ui-refresh",0
ui_star: db "ui-star",0
ui_starred: db "ui-starred",0
ui_sort: db "ui-sort",0
ui_plus: db "ui-plus",0
ui_clipboard: db "ui-clipboard",0
ui_close: db "ui-close",0
msg label_new, "Nuevo"
msg label_tab, "Nueva pestaña"
msg label_tab_short, "Pestaña"
msg name_sort, "Nombre"
msg date_sort, "Fecha"
msg size_sort, "Tamaño"
msg count_fmt, "%u elementos"
msg one_fmt, "1 elemento"
msg filter_fmt, "%u coincidencias"
msg one_filter, "1 coincidencia"
msg sel_fmt, "%u seleccionados   ·   %u elementos"
msg only_sel, "1 elemento seleccionado"
msg one_sel, "1 seleccionado   ·   %u elementos"
msg reading, "Leyendo carpeta…"
msg working, "Operación en curso   ·   Esc para cancelar"
msg gallery_count, "%u imágenes"
msg gallery_one, "1 imagen"
msg gallery_sel, "%u seleccionadas   ·   %u imágenes"
msg gallery_one_sel, "1 seleccionada   ·   %u imágenes"
msg gallery_only, "1 imagen seleccionada"
msg gallery_filter, "%u imágenes coinciden"
msg gallery_one_filter, "1 imagen coincide"
section .data.rel.ro
align 8
gallery_words:
    dq count_fmt, gallery_count, one_fmt, gallery_one, sel_fmt, gallery_sel
    dq one_sel, gallery_one_sel, only_sel, gallery_only
    dq filter_fmt, gallery_filter, one_filter, gallery_one_filter, 0
section .rodata
section .bss
alignb 8
hitlist: resb Hit_size * HIT_MAX
num_hits: resd 1
top_y: resd 1                       ; alto de la tira de pestañas, 0 sin ella
y_shift: resd 1                     ; desplazamiento del dibujo en curso
global y_shift
input_x: resd 1
input_w: resd 1
status_buf: resb 192

%macro fill 6
    mov edi, %1
    mov esi, %2
    mov edx, %3
    mov ecx, %4
    mov r8d, %5
    mov r9d, %6
    call rect
%endmacro
%macro symbol 4
    mov edi, %1
    mov esi, %2
    mov edx, %3
    lea rcx, [%4]
    call icon
%endmacro
%macro label 6
    mov edi, %1
    mov esi, %2
    mov edx, %3
    lea rcx, [%4]
    mov r8d, %5
    mov r9d, %6
    call text
%endmacro
%macro bind 5
    mov edi, %1
    mov esi, %2
    mov edx, %3
    mov ecx, %4
    mov r8d, %5
    call bind_hit
%endmacro
%macro button 4-5 0
    mov edi, %1
    mov esi, %2
    mov edx, %3
    lea rcx, [%4]
    mov r8d, %5
    call tool_button
%endmacro

section .text
bind_hit:
    mov eax, [num_hits]
    cmp eax, HIT_MAX
    jae .done
    imul eax, Hit_size
    lea r9, [hitlist]
    add r9, rax
    mov [r9+Hit.id], edi
    mov [r9+Hit.x], esi
    mov eax, [y_shift]
    add eax, edx
    mov [r9+Hit.y], eax
    mov [r9+Hit.w], ecx
    mov [r9+Hit.h], r8d
    inc dword [num_hits]
.done:
    ret

hit_test:
    mov ecx, [num_hits]
    imul eax, ecx, Hit_size
    lea rdx, [hitlist]
    add rdx, rax
.next:
    test ecx, ecx
    jz .no
    dec ecx
    sub rdx, Hit_size
    mov eax, edi
    sub eax, [rdx+Hit.x]
    cmp eax, [rdx+Hit.w]
    jae .next
    mov eax, esi
    sub eax, [rdx+Hit.y]
    cmp eax, [rdx+Hit.h]
    jae .next
    mov eax, [rdx+Hit.id]
    ret
.no:
    xor eax, eax
    ret

; Busca el rectángulo de una acción.
find_hit:
    mov ecx, [num_hits]
    lea rax, [hitlist]
.next:
    test ecx, ecx
    jz .no
    cmp edi, [rax+Hit.id]
    je .found
    add rax, Hit_size
    dec ecx
    jmp .next
.no:
    xor eax, eax
.found:
    ret

hit_position:
    push rbp
    mov rbp, rsp
    call find_hit
    mov esi, [view_x]
    mov edx, [view_y]
    test rax, rax
    jz .done
    mov esi, [rax+Hit.x]
    mov edx, [rax+Hit.y]
    add edx, [rax+Hit.h]
    add edx, 5
.done:
    pop rbp
    ret

; El mismo comando puede activarse con controles diferentes. Recordar la
; posición física permite recorrerlos todos y regresar al área de archivos.
func tab_focus
    mov eax, [focus_slot]
    cmp dword [focus_hit], 0
    jne .advance
    mov eax, -1
    test edi, edi
    cmovnz eax, [num_hits]
.advance:
    test edi, edi
    jnz .back
    inc eax
    jmp .set
.back:
    dec eax
.set:
    xor edx, edx
    cmp eax, [num_hits]
    jae .clear
    mov [focus_slot], eax
    imul eax, Hit_size
    lea rcx, [hitlist]
    mov edx, [rcx+rax+Hit.id]
    mov [focus_hit], edx
    cmp edx, SIDE_BASE
    jb .panel
    mov edi, edx
    call sidebar_reveal
    jmp .changed
.panel:
    cmp edx, 8
    je .inside
    cmp edx, ADDRESS
    je .inside
    cmp edx, INSPECT
    jne .changed
.inside:
    mov edi, [win_w]
    sub edi, [inspector_w]
    cmp [rcx+rax+Hit.x], edi
    jl .changed
    mov esi, [top_y]
    add esi, 62
    cmp [rcx+rax+Hit.y], esi
    jl .changed
    mov edi, 0x7fffffff
    cmp edx, INSPECT
    jne .scroll
    mov edi, -0x7fffffff
.scroll:
    call inspector_scroll
    jmp .changed
.clear:
    mov [focus_hit], edx
.changed:
    call queue_update
    finish

func draw_focus
    mov edi, [focus_hit]
    test edi, edi
    jz .done
    mov ecx, [focus_slot]
    cmp ecx, [num_hits]
    jae .clear
    imul ecx, Hit_size
    lea rax, [hitlist]
    add rax, rcx
    cmp edi, [rax+Hit.id]
    jne .clear
    mov ebx, [rax+Hit.x]
    mov r12d, [rax+Hit.y]
    mov r13d, [rax+Hit.w]
    mov r14d, [rax+Hit.h]
    test r14d, r14d
    jz .done
    cmp edi, MENU_NEW
    jne .frame
    sub ebx, 4
    sub r12d, 4
    add r13d, 8
    add r14d, 8
.frame:
    fill ebx,r12d,r13d,2,ACCENT,1
    fill ebx,r12d,2,r14d,ACCENT,1
    lea r15d, [rbx+r13-2]
    fill r15d,r12d,2,r14d,ACCENT,1
    add r12d, r14d
    sub r12d, 2
    fill ebx,r12d,r13d,2,ACCENT,1
    jmp .done
.clear:
    mov dword [focus_hit], 0
.done:
    finish

; eax = cursor dentro de [x,y,w,h). No iluminar controles bajo un menú.
hover:
    cmp dword [menu_kind], 0
    jne .no
    mov eax, [edit_mode]
    test eax, eax
    jz .test
    cmp eax, ADDRESS
    jb .no
.test:
    mov eax, [mouse_x]
    sub eax, edi
    cmp eax, edx
    jae .no
    mov eax, [mouse_y]
    sub eax, esi
    sub eax, [y_shift]
    cmp eax, ecx
    jae .no
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

func tool_button
    mov ebx, edi
    mov r12d, esi
    mov r13d, edx
    mov r14, rcx
    mov r15d, r8d
    bind ebx,r12d,r13d,36,36
    mov edi, r12d
    mov esi, r13d
    mov edx, 36
    mov ecx, 36
    call hover
    test eax, eax
    jnz .hover
    test r15d, r15d
    jz .icon
    fill r12d,r13d,36,36,SELECTED,8
    jmp .icon
.hover:
    fill r12d,r13d,36,36,HOVER,8
.icon:
    lea edi, [r12+8]
    lea esi, [r13+8]
    mov edx, 20
    mov rcx, r14
    call icon
    finish

func geometry
    call split_state
    xor ebx, ebx
    mov eax, [win_w]
    cmp dword [side_hidden], 1
    je .inspector
    cmp dword [side_hidden], 2
    je .check
    cmp eax, 780
    jb .inspector
.check:
    cmp dword [inspecting], 0
    je .wide
    cmp eax, 968
    jb .inspector
.wide:
    mov ebx, 220
.inspector:
    cmp dword [split_active], 0
    je .side_ok
    cmp dword [side_hidden], 2
    jne .auto_side
    cmp dword [inspecting], 0
    je .side_ok
.auto_side:
    mov ecx, eax
    sub ecx, ebx
    cmp dword [inspecting], 0
    je .test_width
    sub ecx, 262
.test_width:
    cmp ecx, 580
    jge .side_ok
    xor ebx, ebx
.side_ok:
    mov [side_w], ebx
    mov [view_x], ebx
    sub eax, ebx
    xor edx, edx
    cmp dword [inspecting], 0
    je .view
    mov edx, 262
    sub eax, edx
.view:
    mov [inspector_w], edx
    mov [view_w], eax
    ; Con más de una pestaña, la tira ocupa la franja superior y lo demás baja.
    xor eax, eax
    cmp dword [tab_count], 1
    jbe .top
    mov eax, TABS_H
.top:
    mov [top_y], eax
    add eax, 136
    mov [view_y], eax
    mov eax, [win_h]
    sub eax, 176
    sub eax, [top_y]
    mov [view_h], eax
    finish

; edi = desplazamiento vertical de lo que se dibuja hasta shift_up. Las zonas
; que se registran y el cursor se corrigen con y_shift.
func shift_down
    mov [y_shift], edi
    mov rdi, [cr]
    ccall cairo_save
    mov rdi, [cr]
    pxor xmm0, xmm0
    cvtsi2sd xmm1, dword [y_shift]
    ccall cairo_translate
    finish

func shift_up
    mov dword [y_shift], 0
    mov rdi, [cr]
    ccall cairo_restore
    finish

func render_ui
    call geometry
    mov dword [num_hits], 0
    ; El visor a ventana completa no dibuja ni registra la carpeta debajo.
    cmp dword [viewer_mode], VIEW_WINDOW
    jne .browser
    call viewer_draw
    cmp dword [viewer_mode], 0
    jne .dialog_layer
    mov dword [num_hits], 0
.browser:
    fill 0,0,[win_w],[win_h],BG,0
    mov ebx, [top_y]
    fill 0,ebx,[win_w],61,BAR,0
    lea r12d, [rbx+61]
    fill 0,r12d,[win_w],1,LINE,0
    test ebx, ebx
    jz .side
    fill 0,0,[win_w],ebx,SIDE,0
.side:
    call draw_tabs                   ; primero en el orden de Tab, como se ve
    mov ebx, [side_w]
    test ebx, ebx
    jz .compact
    fill 0,0,ebx,[win_h],SIDE,0
    fill ebx,0,1,[win_h],LINE,0
    cmp dword [win_w], 810
    jb .small_side
    symbol 21,13,36,key_logo
    label 66,16,94,app_name,INK,22|BOLD
    bind HOME,12,7,138,48
    button SIDEBAR,168,13,ui_panel
    jmp .side_draw
.small_side:
    button SIDEBAR,10,13,ui_panel
.side_draw:
    call sidebar_draw
    jmp .header
.compact:
    mov edi, [top_y]
    call shift_down
    button SIDEBAR,10,13,ui_panel
    call shift_up
.header:
    mov edi, [top_y]
    call shift_down
    call draw_toolbar
    call draw_tools
    call shift_up
    call draw_workspace
    cmp dword [inspector_w], 0
    je .footer
    mov edi, [top_y]
    call shift_down
    call inspector_draw
    call shift_up
.footer:
    call draw_footer
    call draw_focus
    call viewer_draw
.dialog_layer:
    mov eax, [edit_mode]
    test eax, eax
    jz .overlay
    cmp eax, ADDRESS
    jae .overlay
    xor edi, edi
    xor esi, esi
    xor edx, edx
    xor ecx, ecx
    call edit_draw
.overlay:
    call menu_draw
    cmp dword [menu_kind], 0
    jne .dialogs
    call draw_tip
    call draw_drag
    cmp dword [conflict_active], 0
    jne .dialogs
    cmp qword [notice], 0
    je .dialogs
    call draw_notice
.dialogs:
    call appearance_draw
    call activity_draw
    call transfer_draw
    call disk_draw
.done:
    finish

func draw_toolbar
    mov ebx, [side_w]
    test ebx, ebx
    jz .compact
    cmp dword [win_w], 810
    jae .pad
    ; Con la tira de pestañas, el panel lateral conserva su cabecera como en una
    ; ventana ancha y la barra empieza a su derecha.
    cmp dword [top_y], 0
    jne .pad
.compact:
    mov ebx, 40
.pad:
    add ebx, 12
    button BACK,ebx,13,ui_back
    add ebx, 36
    button FORWARD,ebx,13,ui_forward
    add ebx, 36
    button UP,ebx,13,ui_up
    add ebx, 44
    mov [input_x], ebx
    mov r12d, [win_w]
    sub r12d, 136
    imul eax, [wl_needs_controls], 112
    sub r12d, eax
    sub r12d, ebx
    mov [input_w], r12d
    cmp dword [edit_mode], ADDRESS
    jae .edit
    fill ebx,11,r12d,40,LINE,10
    inc ebx
    sub r12d, 2
    fill ebx,12,r12d,38,SIDE,9
    bind ADDRESS,ebx,12,r12d,38
    lea r13d, [rbx+r12-40]
    button ADDRESS,r13d,13,ui_edit
    cmp r12d, 120                    ; sin sitio para la estrella en la ventana mínima
    jl .trail
    sub r13d, 36
    cmp dword [favorite_active], 0
    je .off
    button FAVORITE,r13d,13,ui_starred
    jmp .trail
.off:
    button FAVORITE,r13d,13,ui_star
.trail:
    lea edi, [rbx+6]
    lea esi, [r12-86]
    xor eax, eax
    test esi, esi
    cmovs esi, eax
    call draw_trail
    jmp .more
.edit:
    ; El editor guarda su rectángulo para el cursor y el IME: coordenadas reales.
    call shift_up
    mov edi, ebx
    mov esi, [top_y]
    add esi, 11
    mov edx, r12d
    mov ecx, 40
    call edit_draw
    mov edi, [top_y]
    call shift_down
.more:
    mov r12d, [win_w]
    sub r12d, 124
    imul eax, [wl_needs_controls], 112
    sub r12d, eax
    xor ebx, ebx
    cmp dword [edit_mode], FILTER
    sete bl
    button FILTER,r12d,13,ui_search,ebx
    add r12d, 38
    button INSPECT,r12d,13,ui_inspect,[inspecting]
    add r12d, 38
    button MENU_MORE,r12d,13,ui_menu
    call window_controls
    finish

; Distribuir el espacio entre los últimos tres segmentos. El último recibe
; todo el sobrante. En una ventana estrecha se mantienen los más próximos.
func draw_trail
    mov r12d, edi
    mov r13d, esi
    mov ebx, [crumb_count]
    test ebx, ebx
    jz .done
    cmp r13d, 275
    jae .start
    cmp ebx, 2
    jbe .narrow
    mov ebx, 2
.narrow:
    cmp r13d, 165
    jge .start
    mov ebx, 1
.start:
    dec ebx
    lea rax, [crumb_labels]
    mov r14, [rax+rbx*8]
    mov rdi, r14
    mov esi, 14|BOLD
    call text_width
    lea r15d, [rax+14]
    mov eax, r13d
    test ebx, ebx
    jz .limit
    xor edx, edx
    lea ecx, [rbx+1]
    div ecx
    sub eax, 17
.limit:
    cmp r15d, eax
    cmovg r15d, eax
    cmp r15d, 8
    jle .done
    mov edi, r12d
    mov esi, 15
    mov edx, r15d
    mov ecx, 32
    call hover
    test eax, eax
    jz .crumb
    fill r12d,15,r15d,32,HOVER,6
.crumb:
    lea edi, [rbx+CRUMB_A]
    mov esi, r12d
    mov edx, 15
    mov ecx, r15d
    mov r8d, 32
    call bind_hit
    lea edi, [r12+7]
    mov esi, 22
    lea edx, [r15-12]
    mov rcx, r14
    mov r8d, MUTED
    mov r9d, 14|4096
    test ebx, ebx
    jnz .dim
    mov r8d, INK
    or r9d, BOLD
.dim:
    call text
    test ebx, ebx
    jz .done
    add r12d, r15d
    symbol r12d,24,14,ui_right
    add r12d, 14
    sub r13d, r15d
    sub r13d, 14
    jmp .start
.done:
    finish

func draw_tools
    ; Vistas: iconos, lista e imágenes. La galería apaga las otras dos.
    mov ebx, [view_x]
    add ebx, [view_w]
    sub ebx, 150
    fill ebx,80,128,40,LINE,10
    lea r12d, [rbx+1]
    fill r12d,81,126,38,SIDE,9
    add ebx, 6
    mov r13d, [gallery_mode]
    xor r13d, 1                      ; 1 fuera de la galería
    mov r12d, [list_mode]
    xor r12d, 1
    and r12d, r13d
    button GRID,ebx,82,ui_grid,r12d
    add ebx, 40
    mov r12d, [list_mode]
    and r12d, r13d
    button LIST,ebx,82,ui_list,r12d
    add ebx, 40
    button GALLERY_VIEW,ebx,82,ui_pictures,[gallery_mode]
    sub ebx, 98
    mov r13d, 132
    mov r14d, 104
    cmp dword [view_w], 580
    jge .layout
    mov r13d, 42
    mov r14d, 88
    cmp dword [view_w], 428
    jge .layout
    mov r14d, 42
.layout:
    sub ebx, r13d
    mov edi, ebx
    mov esi, 80
    mov edx, r13d
    mov ecx, 40
    call hover
    mov r15d, PANEL
    test eax, eax
    jz .sort
    mov r15d, HOVER
.sort:
    fill ebx,80,r13d,40,r15d,9
    bind MENU_SORT,ebx,80,r13d,40
    lea r12d, [rbx+11]
    symbol r12d,90,20,ui_sort
    cmp r13d, 42
    je .new
    lea edi, [rbx+37]
    mov esi, 90
    mov edx, 69
    lea rcx, [name_sort]
    cmp dword [sort_kind], 1
    jne .size
    lea rcx, [date_sort]
    jmp .sort_label
.size:
    cmp dword [sort_kind], 2
    jne .sort_label
    lea rcx, [size_sort]
.sort_label:
    mov r8d, INK
    mov r9d, 14|BOLD
    call text
    lea r12d, [rbx+106]
    cmp dword [descending], 0
    jne .desc
    symbol r12d,92,16,ui_down
    jmp .new
.desc:
    symbol r12d,92,16,ui_up
.new:
    ; En la galería, el tope de niveles ocupa el sitio de Nuevo y Pestaña.
    cmp dword [gallery_mode], 0
    je .create
    mov edi, ebx
    call draw_gallery
    mov ebx, eax
    jmp .title
.create:
    sub ebx, 10
    sub ebx, r14d
    mov edi, ebx
    mov esi, 80
    mov edx, r14d
    mov ecx, 40
    call hover
    mov r15d, ACCENT
    test eax, eax
    jz .paint
    mov r15d, 0x8beed5
.paint:
    fill ebx,80,r14d,40,r15d,9
    bind MENU_NEW,ebx,80,r14d,40
    lea r12d, [rbx+11]
    cmp r14d, 104
    jne .plus
    add r12d, 3
.plus:
    symbol r12d,90,20,ui_plus
    cmp r14d, 42
    je .tab
    add r12d, 24
    label r12d,90,64,label_new,DARKINK,15|BOLD
.tab:
    ; El botón para duplicar la ubicación debe descubrirse antes de que
    ; exista una tira de pestañas. Reservar también espacio para el título.
    mov eax, ebx
    sub eax, [view_x]
    mov r13d, 162
    cmp eax, 334
    jge .tab_layout
    mov r13d, 112
    cmp eax, 256
    jge .tab_layout
    mov r13d, 42
.tab_layout:
    sub ebx, 10
    sub ebx, r13d
    mov edi, ebx
    mov esi, 80
    mov edx, r13d
    mov ecx, 40
    call hover
    mov r15d, PANEL
    test eax, eax
    jz .tab_paint
    mov r15d, HOVER
.tab_paint:
    fill ebx,80,r13d,40,r15d,9
    bind NEW_TAB,ebx,80,r13d,40
    lea r12d, [rbx+9]
    symbol r12d,88,24,ui_tab
    cmp r13d, 42
    je .title
    lea edi, [rbx+39]
    mov esi, 90
    lea edx, [r13-46]
    lea rcx, [label_tab]
    cmp r13d, 112
    jne .tab_label
    lea rcx, [label_tab_short]
.tab_label:
    mov r8d, INK
    mov r9d, 14|BOLD
    call text
.title:
    mov edi, [view_x]
    add edi, 24
    mov esi, 82
    mov edx, ebx
    sub edx, edi
    sub edx, 14
    mov rcx, [crumb_labels]
    cmp dword [split_active], 0
    je .scale
    lea rcx, [split_title]
    cmp edx, 184
    jae .scale
    lea rcx, [short_title]
.scale:
    mov r8d, INK
    mov r9d, 26|BOLD|4096
    cmp edx, 240
    jge .draw
    mov r9d, 21|BOLD|4096
    mov esi, 86
.draw:
    call text
    finish

func draw_footer
    mov ebx, [side_w]
    inc ebx
    mov r12d, [win_h]
    sub r12d, 40
    mov r13d, [win_w]
    sub r13d, ebx
    fill ebx,r12d,r13d,40,BG,0
    fill ebx,r12d,r13d,1,LINE,0
    mov r14d, [win_w]
    sub r14d, 46
    add r12d, 2
    button REFRESH,r14d,r12d,ui_refresh
    sub r14d, 38
    button 8,r14d,r12d,ui_clipboard
    sub r14d, 38
    button SPLIT,r14d,r12d,ui_split,[split_active]
    lea rcx, [working]
    cmp dword [action_busy], 0
    jne .show
    lea rcx, [reading]
    cmp dword [loading], 0
    jne .show
    mov ecx, [selection_count]
    mov r8d, [item_count]
    lea rdx, [sel_fmt]
    cmp ecx, 1
    ja .format
    mov ecx, r8d
    jne .unselected
    lea rdx, [one_sel]
    cmp ecx, 1
    jne .format
    lea rdx, [only_sel]
    jmp .format
.unselected:
    cmp dword [edit_mode], FILTER
    jne .base
    mov rax, [edit_text]
    cmp byte [rax], 0
    je .base
    lea rdx, [filter_fmt]
    cmp ecx, 1
    jne .format
    lea rdx, [one_filter]
    jmp .format
.base:
    lea rdx, [count_fmt]
    cmp ecx, 1
    jne .format
    lea rdx, [one_fmt]
.format:
    cmp dword [gallery_mode], 0
    je .print
    lea rax, [gallery_words]
.word:
    cmp qword [rax], 0
    je .print
    cmp rdx, [rax]
    je .swap
    add rax, 16
    jmp .word
.swap:
    mov rdx, [rax+8]
.print:
    mov rdi, rdx                   ; el formato elegido, ya traducido
    call tr
    mov rdx, rax
    lea rdi, [status_buf]
    mov esi, 192
    xor eax, eax
    ccall g_snprintf
    lea rcx, [status_buf]
.show:
    lea edi, [rbx+23]
    lea esi, [r12+9]
    lea edx, [r13-158]
    mov r8d, MUTED
    mov r9d, 13
    call text
    finish

func draw_notice
    mov rdi, [notice]
    mov esi, 14
    call text_width
    lea r13d, [rax+44]
    mov eax, [win_w]
    sub eax, 60
    cmp eax, 700
    jle .fit
    mov eax, 700
.fit:
    mov r14d, 44
    cmp r13d, eax
    jle .height
    mov r13d, eax
    mov r14d, 60
.height:
    mov ebx, [win_w]
    sub ebx, r13d
    sar ebx, 1
    mov r12d, [win_h]
    sub r12d, r14d
    sub r12d, 53
    cmp dword [progress_shown], 0
    je .level
    sub r12d, 154
.level:
    mov r15d, ACCENT
    cmp dword [notice_error], 0
    je .paint
    mov r15d, ALERT
.paint:
    fill ebx,r12d,r13d,r14d,r15d,11
    inc ebx
    inc r12d
    sub r13d, 2
    sub r14d, 2
    fill ebx,r12d,r13d,r14d,PANEL,10
    lea edi, [rbx+18]
    lea esi, [r12+11]
    lea edx, [r13-36]
    mov rcx, [notice]
    mov r8d, INK
    mov r9d, 14|CENTER|TWO_LINES
    call text
    finish
