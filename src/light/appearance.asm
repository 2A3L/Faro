; Faro · Apariencia. Se muestra la vista previa en la ventana real. Esc
; repone los cuatro valores originales y Guardar publica sólo los editados.
%include "light.inc"
global appearance_init, appearance_open, appearance_draw, appearance_target
global appearance_click, appearance_key, appearance_zoom, appearance_active
global pref_theme, pref_accent, pref_density, pref_zoom
extern cr, win_w, win_h, mouse_x, mouse_y, queue_update, notify_user
extern rect, text, icon

%define W         568
%define H         394
%define THEME       0
%define ACCENTS     1
%define DENSITY     2
%define ZOOM        3
%define RESET_ALL   4
%define CANCEL      5
%define APPLY       6
%define CLOSE_X     7
%define LITERAL     0x1000000

section .rodata
folder:        db "faro",0
filename:      db "appearance.v1",0
filename_at:   db "/proc/self/fd/%d/appearance.v1",0
msg load_error, "No se pudo leer la apariencia. Se conserva el archivo original."
msg save_error, "No se guardó la apariencia. Revisa el archivo y los permisos de Faro."
; En disco se usan índices desde cero. La base convierte cada índice en su
; valor de ejecución, incluida la densidad (-1,0,+1) y el zoom (-2…+2).
profile:       db "# Faro appearance v1",10,"theme="
theme_at:      db "0",10,"accent="
accent_at:     db "0",10,"density="
density_at:    db "0",10,"zoom="
zoom_at:       db "0",10
profile_size   equ $-profile
align 4
fields:        dd theme_at-profile,accent_at-profile,density_at-profile,zoom_at-profile
bases:         dd 0,0,-1,-2
limits:        dd 1,3,2,4

section .bss
alignb 16
prefs:
pref_theme:    resd 1
pref_accent:   resd 1
pref_density:  resd 1
pref_zoom:     resd 1
previous:      resd 4
latest:        resd 4
appearance_active: resd 1
focus:         resd 1
keyboard:      resd 1
hover_cell:    resd 1

section .text
; Se rechazan enlaces, FIFO, dueños ajenos, formatos desconocidos y archivos
; de longitud inesperada. No se trunca una configuración incompatible.
; int read_latest(int dirfd), deja los cuatro valores en latest.
func read_latest
    sub rsp,224
    pxor xmm0,xmm0
    movdqa [latest],xmm0
    lea rsi,[filename]
    mov edx,0xa0800                 ; CLOEXEC | NOFOLLOW | NONBLOCK
    xor eax,eax
    ccall openat
    test eax,eax
    js .missing
    mov ebx,eax
    mov edi,ebx
    mov rsi,rsp                     ; struct stat, Linux x86-64
    ccall fstat
    test eax,eax
    jnz .bad_file
    mov eax,[rsp+24]
    and eax,0xf000
    cmp eax,0x8000
    jne .bad_file
    cmp qword [rsp+48],profile_size
    jne .bad_file
    ccall getuid
    cmp eax,[rsp+28]
    jne .bad_file
    mov edi,ebx
    lea rsi,[rsp+144]
    mov edx,profile_size+1
    ccall read
    mov r12,rax
    mov edi,ebx
    ccall close
    cmp r12,profile_size
    jne .bad
    lea r8,[fields]
    lea r9,[limits]
    lea r10,[bases]
    lea r11,[latest]
    xor ecx,ecx
.parse:
    mov edx,[r8+rcx*4]
    movzx eax,byte [rsp+144+rdx]
    sub eax,'0'
    cmp eax,[r9+rcx*4]
    ja .bad
    add eax,[r10+rcx*4]
    mov [r11+rcx*4],eax
    mov byte [rsp+144+rdx],'0'
    inc ecx
    cmp ecx,4
    jb .parse
    lea rdi,[rsp+144]
    lea rsi,[profile]
    mov edx,profile_size
    ccall memcmp
    test eax,eax
    sete al
    movzx eax,al
    jmp .done
.bad_file:
    mov edi,ebx
    ccall close
.bad:
    xor eax,eax
    jmp .done
.missing:
    ccall __errno_location
    cmp dword [rax],2                ; sin archivo, usar valores iniciales
    sete al
    movzx eax,al
.done:
    add rsp,224
    finish

; int publish(int dirfd). La ruta del descriptor apunta al directorio que
; se acaba de bloquear, incluso si el usuario renombra la carpeta mientras
; se guarda. La sustitución atómica mantiene válidas las lecturas simultáneas.
func publish
    sub rsp,64
    mov ebx,edi
    mov rdi,rsp
    lea rsi,[profile]
    mov ecx,profile_size
    rep movsb
    lea r8,[fields]
    lea r9,[prefs]
    lea r10,[bases]
    lea r11,[latest]
    lea r12,[previous]
    xor ecx,ecx
.merge:
    mov eax,[r9+rcx*4]
    cmp eax,[r12+rcx*4]
    jne .changed
    mov eax,[r11+rcx*4]
.changed:
    mov [r11+rcx*4],eax
    sub eax,[r10+rcx*4]
    mov edx,[r8+rcx*4]
    add [rsp+rdx],al
    inc ecx
    cmp ecx,4
    jb .merge
    lea rdi,[filename_at]
    mov esi,ebx
    xor eax,eax
    ccall g_strdup_printf
    mov rbx,rax
    mov rdi,rax
    mov rsi,rsp
    mov edx,profile_size
    mov ecx,1                        ; G_FILE_SET_CONTENTS_CONSISTENT
    mov r8d,0o600
    xor r9d,r9d
    ccall g_file_set_contents_full
    mov r12d,eax
    mov rdi,rbx
    ccall g_free
    mov eax,r12d
    add rsp,64
    finish

; int profile_io(bool guardar). No crea nada hasta el primer cambio.
func profile_io
    mov ebx,edi
    xor r14d,r14d
    ccall g_get_user_config_dir
    mov rdi,rax
    lea rsi,[folder]
    xor edx,edx
    xor eax,eax
    ccall g_build_filename
    mov r12,rax
    test ebx,ebx
    jz .open
    mov rdi,rax
    mov esi,0o700
    ccall g_mkdir_with_parents
    test eax,eax
    jnz .out
.open:
    mov rdi,r12
    mov esi,0xb0000                  ; DIRECTORY | CLOEXEC | NOFOLLOW
    xor eax,eax
    ccall open
    test eax,eax
    js .absent
    mov r13d,eax
    test ebx,ebx
    jz .load
    mov edi,r13d
    mov esi,6                        ; LOCK_EX | LOCK_NB
    ccall flock
    test eax,eax
    jnz .close
.load:
    mov edi,r13d
    call read_latest
    test eax,eax
    jz .close
    test ebx,ebx
    jz .accept
    mov edi,r13d
    call publish
    test eax,eax
    jz .close
.accept:
    movdqa xmm0,[latest]
    movdqa [prefs],xmm0
    mov r14d,1
.close:
    mov edi,r13d
    ccall close
    jmp .out
.absent:
    test ebx,ebx
    jnz .out
    ccall __errno_location
    cmp dword [rax],2
    sete r14b
.out:
    mov rdi,r12
    ccall g_free
    mov eax,r14d
    finish

func appearance_init
    pxor xmm0,xmm0
    movdqa [prefs],xmm0
    xor edi,edi
    call profile_io
    test eax,eax
    jnz .done
    lea rdi,[load_error]
    mov esi,1
    call notify_user
.done:
    finish

appearance_open:
    cmp dword [appearance_active],0
    jne .done
    movdqa xmm0,[prefs]
    movdqa [previous],xmm0
    mov dword [appearance_active],1
    mov dword [focus],0
    mov dword [keyboard],1
    jmp queue_update
.done:
    ret

cancel_changes:
    movdqa xmm0,[previous]
    movdqa [prefs],xmm0
    mov dword [appearance_active],0
    jmp queue_update

func save_changes
    mov dword [appearance_active],0
    mov edi,1
    call profile_io
    test eax,eax
    jnz .refresh
    movdqa xmm0,[previous]
    movdqa [prefs],xmm0
    lea rdi,[save_error]
    mov esi,1
    call notify_user
.refresh:
    call queue_update
    finish

; Fuera del diálogo Ctrl+rueda y Ctrl+± se guardan directamente. El valor
; cero restablece el nivel estándar. Acotar antes de convertir de 64 a 32 bits.
appearance_zoom:
    movsxd rax,edi
    test eax,eax
    jz .apply
    movsxd rcx,dword [pref_zoom]
    add rax,rcx
    mov rcx,-2
    cmp rax,rcx
    cmovl rax,rcx
    mov ecx,2
    cmp rax,rcx
    cmovg rax,rcx
.apply:
    cmp eax,[pref_zoom]
    je .done
    cmp dword [appearance_active],0
    jne .preview
    movdqa xmm0,[prefs]
    movdqa [previous],xmm0
    mov [pref_zoom],eax
    jmp save_changes
.preview:
    mov [pref_zoom],eax
    jmp queue_update
.done:
    ret

; Un único inventario proporciona los límites visibles y los de pulsación.
struc Choice
    .group: resd 1
    .value: resd 1
    .x:     resd 1
    .y:     resd 1
    .w:     resd 1
    .h:     resd 1
    .label: resq 1
endstruc
%macro choice 7
    section .rodata
%strlen %%largo %7
%if %%largo
    msg %%label, %7
%else
    %%label: db 0
%endif
    section .data.rel.ro
    dd %1,%2,%3,%4,%5,%6
    dq %%label
%endmacro
section .data.rel.ro
align 8
choices:
    choice THEME,    0,152, 60,191,66,"Oscuro"
    choice THEME,    1,353, 60,191,66,"Claro"
    choice ACCENTS,  0,152,142, 92,42,"Menta"
    choice ACCENTS,  1,252,142, 92,42,"Azul"
    choice ACCENTS,  2,352,142, 92,42,"Lila"
    choice ACCENTS,  3,452,142, 92,42,"Coral"
    choice DENSITY, -1,152,200,125,42,"Compacta"
    choice DENSITY,  0,285,200,126,42,"Normal"
    choice DENSITY,  1,419,200,125,42,"Holgada"
    choice ZOOM,    -2,152,258, 72,42,"Muy pequeños"
    choice ZOOM,    -1,232,258, 72,42,"Pequeños"
    choice ZOOM,     0,312,258, 72,42,"Medianos"
    choice ZOOM,     1,392,258, 72,42,"Grandes"
    choice ZOOM,     2,472,258, 72,42,"Muy grandes"
    choice RESET_ALL,0, 24,342,128,36,"Restablecer"
    choice CANCEL,   0,314,342,106,36,"Cancelar"
    choice APPLY,    0,430,342,114,36,"Guardar"
    choice CLOSE_X,  0,514, 12, 34,34,""
choices_end:
%unmacro choice 7

section .text
; Coordenadas de esquina superior izquierda en eax y edx.
origin:
    mov eax,[win_w]
    mov edx,[win_h]
    sub eax,W
    sub edx,H
    sar eax,1
    sar edx,1
    ret

; int appearance_target(x,y), devuelve 1..18 o cero fuera de los controles.
appearance_target:
    xor eax,eax
    cmp dword [appearance_active],0
    je .done
    mov eax,[win_w]
    mov edx,[win_h]
    sub eax,W
    sub edx,H
    sar eax,1
    sar edx,1
    sub edi,eax
    sub esi,edx
    lea rdx,[choices]
    lea rcx,[choices_end]
    xor eax,eax
.loop:
    inc eax
    mov r8d,edi
    sub r8d,[rdx+Choice.x]
    cmp r8d,[rdx+Choice.w]
    jae .next
    mov r8d,esi
    sub r8d,[rdx+Choice.y]
    cmp r8d,[rdx+Choice.h]
    jb .done
.next:
    add rdx,Choice_size
    cmp rdx,rcx
    jb .loop
    xor eax,eax
.done:
    ret

; edi es un botón del pie o de cierre.
command:
    cmp edi,APPLY
    je save_changes
    cmp edi,RESET_ALL
    jne cancel_changes
    pxor xmm0,xmm0
    movdqa [prefs],xmm0
    jmp queue_update

func appearance_click
    xor eax,eax
    cmp dword [appearance_active],0
    je .out
    call appearance_target
    test eax,eax
    jz .consumed
    dec eax
    imul eax,Choice_size
    lea rbx,[choices]
    add rbx,rax
    mov edi,[rbx+Choice.group]
    mov [focus],edi
    mov dword [keyboard],0
    cmp edi,RESET_ALL
    jae .button
    mov edx,[rbx+Choice.value]
    lea rcx,[prefs]
    mov [rcx+rdi*4],edx
    call queue_update
    jmp .consumed
.button:
    call command
.consumed:
    mov eax,1
.out:
    finish

; El diálogo captura la entrada mientras sea visible. Tab y las flechas
; verticales recorren grupos. El valor del grupo se elige horizontalmente.
func appearance_key
    xor eax,eax
    cmp dword [appearance_active],0
    je .out
    mov dword [keyboard],1
    mov ebx,[focus]
    cmp edi,27
    je .cancel
    cmp edi,13
    je .enter
    cmp edi,0x40000058             ; Intro numérico
    je .enter
    cmp edi,9
    je .tab
    cmp edi,0x40000052
    je .back
    cmp edi,0x40000051
    je .next
    cmp edi,0x40000050
    je .left
    cmp edi,0x4000004f
    je .right
    cmp edi,32
    je .space
    test esi,MOD_CTRL
    jz .consumed
    cmp edi,'0'
    je .normal
    cmp edi,'+'
    je .larger
    cmp edi,'='
    je .larger
    cmp edi,'-'
    jne .consumed
    mov edi,-1
    jmp .zoom
.larger:
    mov edi,1
    jmp .zoom
.normal:
    xor edi,edi
.zoom:
    mov dword [focus],ZOOM
    call appearance_zoom
    jmp .draw
.enter:
    mov edi,APPLY
    cmp ebx,RESET_ALL
    jb .run
    test esi,MOD_CTRL
    jnz .run
    mov edi,ebx
    jmp .run
.cancel:
    mov edi,CANCEL
.run:
    call command
    jmp .consumed
.tab:
    test esi,MOD_SHIFT
    jnz .back
.next:
    inc ebx
    cmp ebx,APPLY
    jle .focus
    xor ebx,ebx
    jmp .focus
.back:
    dec ebx
    jns .focus
    mov ebx,APPLY
    jmp .focus
.space:
    cmp ebx,RESET_ALL
    jae .enter
.right:
    mov eax,1
    jmp .adjust
.left:
    mov eax,-1
.adjust:
    cmp ebx,RESET_ALL
    jb .option
    add ebx,eax
    cmp ebx,RESET_ALL
    jge .foot_right
    mov ebx,APPLY
.foot_right:
    cmp ebx,APPLY
    jle .focus
    mov ebx,RESET_ALL
.focus:
    mov [focus],ebx
    jmp .draw
.option:
    lea r8,[prefs]
    lea r9,[bases]
    lea r10,[limits]
    add eax,[r8+rbx*4]
    sub eax,[r9+rbx*4]
    mov edx,[r10+rbx*4]
    test eax,eax
    jns .upper
    mov eax,edx
.upper:
    cmp eax,edx
    jle .store
    xor eax,eax
.store:
    add eax,[r9+rbx*4]
    mov [r8+rbx*4],eax
.draw:
    call queue_update
.consumed:
    mov eax,1
.out:
    finish

section .rodata
align 8
shade:         dq 0.48
swatches:      dd 0x66e2c4,0x7ac1ff,0xc3adff,0xffa58f
               dd 0x006958,0x165b9e,0x7344ac,0xa33c27
msg heading, "Apariencia"
msg hint, "Tab para navegar   ·   ← → para elegir"
msg theme_title, "Tema"
msg accent_title, "Acento"
msg density_title, "Densidad"
msg zoom_title, "Iconos"
msg zoom_hint, "Ctrl + rueda para ajustar el tamaño"
cross:         db "ui-close",0
folder_icon:   db "folder",0

; Macros de dibujo en coordenadas locales respecto a (r12,r13).
%macro box 6
    lea edi,[r12+%1]
    lea esi,[r13+%2]
    mov edx,%3
    mov ecx,%4
    mov r8d,%5
    mov r9d,%6
    call rect
%endmacro
%macro caption_at 6
    lea edi,[r12+%1]
    lea esi,[r13+%2]
    mov edx,%3
    lea rcx,[%4]
    mov r8d,%5
    mov r9d,%6
    call text
%endmacro

section .text
func appearance_draw
    cmp dword [appearance_active],0
    je .done
    mov rdi,[cr]
    ccall cairo_save
    mov rdi,[cr]
    xorpd xmm0,xmm0
    xorpd xmm1,xmm1
    xorpd xmm2,xmm2
    movsd xmm3,[shade]
    ccall cairo_set_source_rgba
    mov rdi,[cr]
    ccall cairo_paint
    mov rdi,[cr]
    ccall cairo_restore
    mov edi,[mouse_x]
    mov esi,[mouse_y]
    call appearance_target
    mov [hover_cell],eax
    call origin
    mov r12d,eax
    mov r13d,edx
    box -1,-1,W+2,H+2,0x37495c,18
    box 0,0,W,H,PANEL,17
    ; La ayuda se aparta solo si el título, según el idioma, llega hasta ella.
    lea rdi,[heading]
    mov esi,23|BOLD
    ccall text_width
    lea ebx,[rax+40]
    mov eax,167
    cmp ebx,eax
    cmovl ebx,eax
    mov eax,W-124
    cmp ebx,eax
    cmovg ebx,eax
    lea edi,[r12+24]
    lea esi,[r13+14]
    lea edx,[rbx-36]
    lea rcx,[heading]
    mov r8d,INK
    mov r9d,23|BOLD
    call text
    lea edi,[r12+rbx]
    lea esi,[r13+22]
    mov edx,W-24
    sub edx,ebx
    lea rcx,[hint]
    mov r8d,MUTED
    mov r9d,13
    call text
    caption_at 24,83,118,theme_title,INK,15|BOLD
    caption_at 24,153,118,accent_title,INK,15|BOLD
    caption_at 24,211,118,density_title,INK,15|BOLD
    caption_at 24,257,118,zoom_title,INK,15|BOLD
    mov eax,[pref_zoom]
    add eax,11                     ; primer nivel en la posición 9
    imul eax,Choice_size
    lea rcx,[choices]
    mov rcx,[rcx+rax+Choice.label]
    lea edi,[r12+24]
    lea esi,[r13+279]
    mov edx,118
    mov r8d,MUTED
    mov r9d,13
    call text
    caption_at 152,305,392,zoom_hint,MUTED,12
    box 24,328,W-48,1,LINE,0
    lea rbx,[choices]
    mov r14d,1
.choice:
    mov rdi,rbx
    mov esi,r12d
    mov edx,r13d
    mov ecx,r14d
    call draw_choice
    add rbx,Choice_size
    inc r14d
    cmp r14d,(choices_end-choices)/Choice_size
    jbe .choice
.done:
    finish

; RDI = control, ESI y EDX = origen del diálogo, ECX = índice de control.
; El foco de teclado tiene una segunda línea independiente de la selección.
func draw_choice
    mov rbx,rdi
    mov r12d,esi
    mov r13d,edx
    add r12d,[rbx+Choice.x]
    add r13d,[rbx+Choice.y]
    mov r14d,[rbx+Choice.w]
    mov r15d,[rbx+Choice.h]
    xor eax,eax
    cmp [hover_cell],ecx
    sete al
    mov [rsp],eax                   ; puntero
    mov eax,[rbx+Choice.group]
    cmp eax,RESET_ALL
    jae .button
    lea rdx,[prefs]
    mov ecx,[rbx+Choice.value]
    cmp [rdx+rax*4],ecx
    jne .idle
    call focus_ring
    box 0,0,r14d,r15d,ACCENT,10
    lea edx,[r14-4]
    lea ecx,[r15-4]
    box 2,2,edx,ecx,SELECTED,8
    jmp .content
.idle:
    mov eax,LINE
    cmp dword [rsp],0
    je .edge
    mov eax,MUTED
.edge:
    box 0,0,r14d,r15d,eax,10
    mov eax,BG
    cmp dword [rsp],0
    je .inside
    mov eax,HOVER
.inside:
    lea edx,[r14-2]
    lea ecx,[r15-2]
    box 1,1,edx,ecx,eax,9
.content:
    mov eax,[rbx+Choice.group]
    cmp eax,THEME
    je .theme
    cmp eax,ACCENTS
    je .accent
    cmp eax,DENSITY
    je .density
    ; Una muestra de carpeta más grande en cada nivel del control.
    mov edx,[rbx+Choice.value]
    lea edx,[rdx*4+26]
    mov eax,edx
    sar eax,1
    lea edi,[r12+36]
    sub edi,eax
    lea esi,[r13+21]
    sub esi,eax
    lea rcx,[folder_icon]
    call icon
    jmp .done
.theme:
    ; Miniaturas literales para poder comparar los dos temas a la vez.
    cmp dword [rbx+Choice.value],0
    jne .light
    box 12,11,69,44,LITERAL|0x41566e,6
    box 13,12,67,42,LITERAL|BG,5
    box 13,12,67,10,LITERAL|LINE,4
    box 17,26,13,23,LITERAL|HOVER,2
    box 36,28,35,3,LITERAL|0xc8d6e3,1
    box 36,35,26,3,LITERAL|0x70869e,1
    mov eax,[pref_accent]
    jmp .accent_bar
.light:
    box 12,11,69,44,LITERAL|0xb4c1cb,6
    box 13,12,67,42,LITERAL|0xffffff,5
    box 13,12,67,10,LITERAL|0xd5e0e9,4
    box 17,26,13,23,LITERAL|0xe3ebf1,2
    box 36,28,35,3,LITERAL|0x385365,1
    box 36,35,26,3,LITERAL|0x8da1b1,1
    mov eax,[pref_accent]
    add eax,4
.accent_bar:
    lea rdx,[swatches]
    mov eax,[rdx+rax*4]
    or eax,LITERAL
    box 36,43,21,4,eax,2
    lea edi,[r12+96]
    lea esi,[r13+23]
    mov edx,86
    mov r8d,INK
    mov r9d,15|BOLD
    jmp .caption
.accent:
    mov eax,[pref_theme]
    shl eax,2
    add eax,[rbx+Choice.value]
    lea rdx,[swatches]
    mov eax,[rdx+rax*4]
    or eax,LITERAL
    box 11,14,14,14,eax,7
    lea edi,[r12+32]
    lea esi,[r13+12]
    mov edx,56
    mov r8d,INK
    mov r9d,14
    jmp .caption
.density:
    mov eax,[rbx+Choice.value]
    lea r15d,[rax*2+6]
    sub r13d,r15d
    box 11,20,15,2,MUTED,1
    add r13d,r15d
    box 11,20,15,2,MUTED,1
    add r13d,r15d
    box 11,20,15,2,MUTED,1
    sub r13d,r15d
    lea edi,[r12+32]
    lea esi,[r13+12]
    mov edx,86
    mov r8d,INK
    mov r9d,14
    jmp .caption
.button:
    call focus_ring
    cmp dword [rbx+Choice.group],CLOSE_X
    je .cross
    cmp dword [rbx+Choice.group],APPLY
    je .apply
    mov eax,SIDE
    cmp dword [rbx+Choice.group],RESET_ALL
    jne .secondary
    mov eax,PANEL
.secondary:
    cmp dword [rsp],0
    je .paint
    mov eax,HOVER
.paint:
    box 0,0,r14d,r15d,eax,8
    mov r8d,INK
    jmp .button_text
.apply:
    mov eax,ACCENT
    cmp dword [rsp],0
    je .primary
    mov eax,0x8beed5
.primary:
    box 0,0,r14d,r15d,eax,8
    mov r8d,DARKINK
.button_text:
    mov edi,r12d
    lea esi,[r13+9]
    mov edx,r14d
    mov r9d,14|CENTER|BOLD
.caption:
    mov rcx,[rbx+Choice.label]
    call text
    jmp .done
.cross:
    cmp dword [rsp],0
    je .cross_icon
    box 0,0,r14d,r15d,HOVER,8
.cross_icon:
    lea edi,[r12+8]
    lea esi,[r13+8]
    mov edx,18
    lea rcx,[cross]
    call icon
.done:
    finish

func focus_ring
    cmp dword [keyboard],0
    je .done
    mov eax,[focus]
    cmp eax,[rbx+Choice.group]
    jne .done
    lea edx,[r14+8]
    lea ecx,[r15+8]
    box -4,-4,edx,ecx,INK,13
    lea edx,[r14+4]
    lea ecx,[r15+4]
    box -2,-2,edx,ecx,PANEL,11
.done:
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
