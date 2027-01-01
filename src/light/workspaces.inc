; Cada pestaña es una pareja de ranuras estables. Reordenar o cerrar una
; pestaña mueve su número en la tira, nunca su monitor ni las tareas vivas.
; Solo se intercambia contexto en el hilo de UI, fuera del bombeo de GLib.
global other_model_changed, split_active, tab_count, inactive_view
extern model_slot_set, views_slot_set, views_slot_clear, views_index_at
extern edit_slot_set, edit_slot_focus, recursive_mode, model_recursive

%define MAX_TABS 8
struc Pane
    .path: resq 1
    .past: resq 1
    .future: resq 1
    .label: resq 1
    .list: resd 1
    .hidden: resd 1
    .sort: resd 1
    .desc: resd 1
    .reset: resd 1
    .pending: resd 1
endstruc

section .rodata
msg tab_limit, "Puedes tener hasta ocho pestañas abiertas."
msg tab_folder, "Selecciona una carpeta para abrirla en otra pestaña."
msg split_title, "Panel dividido"
msg short_title, "Paneles"
ui_tab: db "ui-tab",0
ui_split: db "ui-split",0
section .data
tab_count: dd 1
section .bss
alignb 8
panes: resb 2 * MAX_TABS * Pane_size
tab_slots: resd MAX_TABS         ; ranura con foco de cada pestaña en orden
current_tab: resd 1
current_slot: resd 1
split_active: resd 1
inactive_view: resd 1
pane_origin: resd 1
pane_width: resd 1
pane_divider: resd 1
pane_top: resd 1
tab_step: resd 1
tab_first: resd 1

section .text
; RAX = dirección de la ranura edi. Las globales de presentación son las
; propietarias mientras una ranura está activa.
pane_at:
    imul eax, edi, Pane_size
    lea rdx, [panes]
    add rax, rdx
    ret

func save_pane
    mov edi, [current_slot]
    call pane_at
%macro save_prop 3
    mov %1, [%2]
    mov [rax+Pane.%3], %1
%endmacro
    save_prop rcx,fm_path,path
    save_prop rcx,past,past
    save_prop rcx,future,future
    save_prop ecx,list_mode,list
    save_prop ecx,hidden,hidden
    save_prop ecx,sort_kind,sort
    save_prop ecx,descending,desc
    save_prop ecx,hard_reset,reset
    finish

func pane_label
    mov edi, [current_slot]
    call pane_at
    mov rbx, rax
    mov rdi, [rbx+Pane.label]
    ccall g_free
    mov rdi, [crumb_labels]
    ccall g_strdup
    mov [rbx+Pane.label], rax
    call save_pane
    finish

func project_pane
    mov ebx, edi
    cmp edi, [current_slot]
    je .pending
    call save_pane
    mov [current_slot], ebx
    mov edi, ebx
    call model_slot_set
    mov edi, ebx
    call views_slot_set
    mov edi, ebx
    call edit_slot_set
    mov edi, ebx
    call pane_at
%macro load_prop 3
    mov %1, [rax+Pane.%3]
    mov [%2], %1
%endmacro
    load_prop rcx,fm_path,path
    load_prop rcx,past,past
    load_prop rcx,future,future
    load_prop ecx,list_mode,list
    load_prop ecx,hidden,hidden
    load_prop ecx,sort_kind,sort
    load_prop ecx,descending,desc
    load_prop ecx,hard_reset,reset
.pending:
    mov edi, ebx
    call pane_at
    cmp dword [rax+Pane.pending], 0
    je .done
    mov dword [rax+Pane.pending], 0
    call model_changed
.done:
    finish

func other_model_changed
    cmp edi, MAX_TABS * 2
    jae .done
    call pane_at
    mov dword [rax+Pane.pending], 1
    ; El caché contiene también imágenes de paneles sin foco.
    call preview_reset
    call queue_update
.done:
    finish

; rax = título de la ranura rax. Inicio y la raíz se devuelven como texto de
; tr_strings para que también las otras pestañas cambien de idioma.
func pane_title
    mov rbx, rax
    mov rdi, [rbx+Pane.path]
    mov rsi, [home_dir]
    ccall g_strcmp0
    mov edx, eax
    lea rax, [home_label]
    test edx, edx
    jz .done
    mov rdx, [rbx+Pane.path]
    lea rax, [root_label]
    cmp byte [rdx+1], 0
    je .done
    mov rax, [rbx+Pane.label]
.done:
    finish

; Al cambiar foco actualizamos solamente el chrome. No volver a enumerar,
; pues perderíamos selección, desplazamiento e historial de la otra vista.
func pane_focus
    mov ebx, edi
    call views_release
    mov dword [dragging], 0
    mov dword [focus_hit], 0
    call menu_close
    call cancel_tip
    mov edi, ebx
    call project_pane
    mov eax, [current_tab]
    lea rdx, [tab_slots]
    mov [rdx+rax*4], ebx
    call edit_slot_focus
    call inspector_reset
    call update_location
    call geometry
    call layout_workspace
    call queue_update
    finish

; La ruta de la nueva ranura es prestada. El historial y el modelo reciben
; referencias independientes antes de iniciar la lectura.
extern visit_pending
func pane_create
    ; Duplicar la ruta actual con Ctrl+T o F3 no es volver a entrar.
    cmp rsi, [fm_path]
    sete r14b
    mov ebx, edi
    mov r12, rsi
    ; Desde la galería, la ubicación nueva hereda la vista anterior a ella.
    mov r13d, [list_mode]
    cmp dword [gallery_mode], 0
    je .carry
    mov r13d, [gallery_list]
.carry:
    call project_pane
    mov [list_mode], r13d
    mov rdi, [g_free wrt ..got]
    ccall g_ptr_array_new_with_free_func
    mov [past], rax
    mov rdi, [g_free wrt ..got]
    ccall g_ptr_array_new_with_free_func
    mov [future], rax
    mov rdi, r12
    ccall g_strdup
    mov [fm_path], rax
    mov eax, [current_tab]
    lea rdx, [tab_slots]
    mov [rdx+rax*4], ebx
    mov dword [focus_hit], 0
    call edit_slot_focus
    call enter_directory
    test r14b, r14b
    jz .layout
    mov dword [visit_pending], 0
.layout:
    call geometry
    call layout_workspace
    finish

func pane_dispose
    mov ebx, edi
    call pane_at
    cmp qword [rax+Pane.past], 0
    je .done
    mov edi, ebx
    call project_pane
    cmp ebx, [reveal_slot]
    jne .kept
    call reveal_forget               ; «Abrir ubicación» de un panel cerrado
.kept:
    call edit_end
    call model_shutdown
    call views_slot_clear
    call release_nav
    mov edi, ebx
    call pane_at
    mov r12, rax
    mov rdi, [rax+Pane.label]
    ccall g_free
    mov rdi, r12
    xor eax, eax
    mov ecx, Pane_size/8
    rep stosq
    mov qword [fm_path], 0
    mov qword [past], 0
    mov qword [future], 0
    mov dword [list_mode], 0
    mov dword [hidden], 0
    mov dword [sort_kind], 0
    mov dword [descending], 0
    mov dword [hard_reset], 0
.done:
    finish

func workspaces_close
    call save_pane
    xor ebx, ebx
.next:
    mov edi, ebx
    call pane_dispose
    inc ebx
    cmp ebx, MAX_TABS * 2
    jb .next
    finish

func tab_open
    mov r12, rdi
    mov eax, [tab_count]
    cmp eax, MAX_TABS
    jb .space
    lea rdi, [tab_limit]
    xor esi, esi
    call notify_user
    jmp .done
.space:
    call save_pane
    xor ebx, ebx
.find:
    mov edi, ebx
    call pane_at
    cmp qword [rax+Pane.past], 0
    jne .used
    cmp qword [rax+Pane_size+Pane.past], 0
    je .found
.used:
    add ebx, 2
    cmp ebx, MAX_TABS*2
    jb .find
    jmp .done
.found:
    mov eax, [tab_count]
    mov [current_tab], eax
    inc dword [tab_count]
    mov edi, ebx
    mov rsi, r12
    call pane_create
.done:
    finish

func tab_from_index
    cmp edi, [item_count]
    jae .bad
    mov rax, [items]
    mov rdi, [rax+rdi*8]
    cmp dword [rdi+Item.dir], 0
    je .bad
    call activation_path
    test rax, rax
    jz .done
    mov rbx, rax
    mov rdi, rax
    call tab_open
    mov rdi, rbx
    ccall g_free
    jmp .done
.bad:
    lea rdi, [tab_folder]
    xor esi, esi
    call notify_user
.done:
    finish

func tab_close
    cmp edi, [tab_count]
    jae .done
    cmp dword [tab_count], 1
    ja .close
    mov edi, QUIT
    call dispatch
    jmp .done
.close:
    mov ebx, edi
    lea r12, [tab_slots]
    mov r13d, [r12+rbx*4]
    and r13d, -2
    mov edi, r13d
    call pane_dispose
    lea edi, [r13+1]
    call pane_dispose
    dec dword [tab_count]
    cmp ebx, [current_tab]
    jb .prev
    mov eax, [current_tab]
    cmp eax, [tab_count]
    jb .move
.prev:
    dec dword [current_tab]
.move:
    cmp ebx, [tab_count]
    jae .activate
    mov eax, [r12+rbx*4+4]
    mov [r12+rbx*4], eax
    inc ebx
    jmp .move
.activate:
    mov eax, [current_tab]
    mov edi, [r12+rax*4]
    call pane_focus
.done:
    finish

func split_toggle
    mov ebx, [current_slot]
    mov edi, ebx
    xor edi, 1
    cmp dword [split_active], 0
    jne .close
    mov rsi, [fm_path]
    call pane_create
    jmp .done
.close:
    call pane_dispose
    mov edi, ebx
    call pane_focus
.done:
    finish

func workspace_dispatch
    mov ebx, edi
    cmp ebx, TAB_BASE
    jae .tabs
    route NEW_TAB,.new
    route CLOSE_TAB,.close
    route TAB_ITEM,.item
    route SPLIT,.split
    route OTHER_PANE,.other
    route NEXT_TAB,.next
    route PREV_TAB,.prev
    jmp .done
.tabs:
    cmp ebx, PANE_LEFT
    jae .pane
    cmp ebx, CLOSE_BASE
    jae .close_id
    lea eax, [rbx-TAB_BASE]
    jmp .go
.close_id:
    lea edi, [rbx-CLOSE_BASE]
    call tab_close
    jmp .done
.pane:
    cmp dword [split_active], 0
    je .done
    mov edi, [current_slot]
    and edi, -2
    sub ebx, PANE_LEFT
    or edi, ebx
    call pane_focus
    jmp .done
.item:
    cmp dword [selection_count], 1
    jne .done
    xor edi, edi
    mov rdx, [items]
.selected:
    cmp edi, [item_count]
    jae .done
    mov rax, [rdx+rdi*8]
    cmp dword [rax+Item.selected], 0
    jne .open_item
    inc edi
    jmp .selected
.open_item:
    call tab_from_index
    jmp .done
.new:
    mov rdi, [fm_path]
    call tab_open
    jmp .done
.close:
    mov edi, [current_tab]
    call tab_close
    jmp .done
.split:
    call split_toggle
    jmp .done
.other:
    cmp dword [split_active], 0
    je .split
    mov edi, [current_slot]
    xor edi, 1
    call pane_focus
    jmp .done
.next:
    mov eax, [current_tab]
    inc eax
    cmp eax, [tab_count]
    jb .go
    xor eax, eax
    jmp .go
.prev:
    mov eax, [current_tab]
    test eax, eax
    jnz .dec
    mov eax, [tab_count]
.dec:
    dec eax
.go:
    cmp eax, [tab_count]
    jae .done
    mov [current_tab], eax
    lea rdx, [tab_slots]
    mov edi, [rdx+rax*4]
    call pane_focus
.done:
    finish

; Geometría de ambos paneles. El encabezado general conserva el ancho
; completo y cada vista limita su dibujo a su mitad.
func split_state
    mov edi, [current_slot]
    xor edi, 1
    call pane_at
    xor ecx, ecx
    cmp qword [rax+Pane.past], 0
    setne cl
    mov [split_active], ecx
    finish

func layout_workspace
    mov eax, [view_x]
    mov [pane_origin], eax
    mov ecx, [view_w]
    mov [pane_width], ecx
    shr ecx, 1
    add eax, ecx
    mov [pane_divider], eax
    cmp dword [tab_count], 1
    jbe .panes
    add dword [view_y], 38
    sub dword [view_h], 38
.panes:
    mov eax, [view_y]
    mov [pane_top], eax
    cmp dword [split_active], 0
    je .done
    add dword [view_y], 36
    sub dword [view_h], 36
    call pane_rect
.done:
    finish

pane_rect:
    mov eax, [pane_origin]
    mov edx, [pane_width]
    cmp dword [split_active], 0
    je .set
    test dword [current_slot], 1
    jnz .right
    mov edx, [pane_divider]
    sub edx, eax
    jmp .set
.right:
    add edx, eax
    mov eax, [pane_divider]
    inc eax
    sub edx, eax
.set:
    mov [view_x], eax
    mov [view_w], edx
    ret

; Retorna -1 fuera del área de trabajo, o la ranura exacta bajo el puntero.
pane_at_xy:
    mov eax, -1
    sub esi, [pane_top]
    js .end
    mov edx, [win_h]
    sub edx, 40
    sub edx, [pane_top]
    cmp esi, edx
    jae .end
    mov edx, edi
    sub edx, [pane_origin]
    cmp edx, [pane_width]
    jae .end
    mov eax, [current_slot]
    cmp dword [split_active], 0
    je .end
    and eax, -2
    cmp edi, [pane_divider]
    jb .end
    inc eax
.end:
    ret

func workspace_scroll
    mov ebx, edi
    mov r12d, [current_slot]
    mov edi, esi
    mov esi, [view_y]
    call pane_at_xy
    cmp eax, -1
    je .outside
    mov edi, eax
    call project_pane
    call pane_rect
    mov edi, ebx
    call views_scroll
    mov edi, r12d
    call project_pane
    call pane_rect
    jmp .done
.outside:
    mov edi, ebx
    call inspector_scroll
.done:
    finish

func draw_tabs
    cmp dword [tab_count], 1
    jbe .done
    mov eax, [pane_width]
    sub eax, 64
    xor edx, edx
    mov ecx, 124
    div ecx
    test eax, eax
    jnz .limit
    inc eax
.limit:
    cmp eax, [tab_count]
    cmova eax, [tab_count]
    mov r15d, eax                       ; máximo visible
    mov ecx, [tab_first]
    mov edx, [tab_count]
    sub edx, eax
    cmp ecx, edx
    cmova ecx, edx
    mov ebx, [current_tab]
    cmp ecx, ebx
    cmova ecx, ebx
    sub ebx, ecx
    cmp ebx, eax
    jb .window
    mov ecx, [current_tab]
    sub ecx, eax
    inc ecx
.window:
    mov [tab_first], ecx
    mov ebx, ecx
    mov eax, [pane_width]
    sub eax, 64
    xor edx, edx
    div r15d
    mov ecx, 214
    cmp eax, ecx
    cmova eax, ecx
    mov [tab_step], eax
    mov r12d, [pane_origin]
    add r12d, 14
    add r15d, ebx
.next:
    mov r13d, [tab_step]
    sub r13d, 4
    lea rax, [tab_slots]
    mov edi, [rax+rbx*4]
    call pane_at
    call pane_title
    mov r14, rax
    lea edi, [rbx+TAB_BASE]
    mov esi, r12d
    mov edx, 133
    mov ecx, r13d
    mov r8d, 34
    call bind_hit
    mov edi, r12d
    mov esi, 133
    mov edx, r13d
    mov ecx, 34
    call hover
    mov r8d, BAR
    test eax, eax
    jz .tone
    mov r8d, HOVER
.tone:
    cmp ebx, [current_tab]
    jne .base
    mov r8d, SELECTED
.base:
    mov edi, r12d
    mov esi, 133
    mov edx, r13d
    mov ecx, 34
    mov r9d, 8
    call rect
    lea edi, [r12+12]
    mov esi, 140
    lea edx, [r13-47]
    mov rcx, r14
    mov r8d, MUTED
    mov r9d, 14|4096
    cmp ebx, [current_tab]
    jne .title
    mov r8d, ACCENT
    or r9d, BOLD
.title:
    call text
    lea r14d, [r12+r13-29]
    lea edi, [rbx+CLOSE_BASE]
    mov esi, r14d
    mov edx, 136
    mov ecx, 26
    mov r8d, 28
    call bind_hit
    add r14d, 5
    symbol r14d,142,16,ui_close
    add r12d, [tab_step]
    inc ebx
    cmp ebx, r15d
    jb .next
    cmp dword [tab_count], MAX_TABS
    je .full
    button NEW_TAB,r12d,132,ui_tab
    jmp .done
.full:
    button NEXT_TAB,r12d,132,ui_forward
.done:
    finish

func pane_header
    mov ebx, [view_x]
    mov r12d, [pane_top]
    mov r13d, [view_w]
    mov r14d, edi                      ; 1 si tiene el foco
    mov edi, [current_slot]
    and edi, 1
    add edi, PANE_LEFT
    mov esi, ebx
    mov edx, r12d
    mov ecx, r13d
    mov r8d, 34
    call bind_hit
    mov r8d, BAR
    test r14d, r14d
    jz .bg
    mov r8d, PANEL
.bg:
    mov edi, ebx
    mov esi, r12d
    mov edx, r13d
    mov ecx, 34
    xor r9d, r9d
    call rect
    lea r15d, [r12+32]
    mov r8d, LINE
    test r14d, r14d
    jz .line
    mov r8d, ACCENT
.line:
    mov edi, ebx
    mov esi, r15d
    mov edx, r13d
    mov ecx, 2
    xor r9d, r9d
    call rect
    mov edi, [current_slot]
    call pane_at
    call pane_title
    mov rcx, rax
    lea edi, [rbx+16]
    lea esi, [r12+6]
    lea edx, [r13-32]
    mov r8d, MUTED
    mov r9d, 14|BOLD|4096
    test r14d, r14d
    jz .text
    mov r8d, INK
.text:
    call text
    finish

func draw_workspace
    call layout_workspace
    call draw_tabs
    cmp dword [split_active], 0
    je .active
    mov ebx, [current_slot]
    mov edi, ebx
    xor edi, 1
    call project_pane
    call pane_rect
    xor edi, edi
    call pane_header
    mov dword [inactive_view], 1
    call views_draw
    mov dword [inactive_view], 0
    mov edi, ebx
    call project_pane
    call pane_rect
    mov r13d, [win_h]
    sub r13d, 40
    sub r13d, [pane_top]
    fill [pane_divider],[pane_top],1,r13d,LINE,0
    mov edi, 1
    call pane_header
.active:
    call views_draw
    finish
