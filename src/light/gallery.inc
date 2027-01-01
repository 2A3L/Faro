; Galería: las imágenes de la carpeta y de sus subcarpetas, en iconos y con
; un tope de niveles. El modelo filtra y recorre; aquí sólo se decide la vista.
extern gallery_mode, gallery_depth, gallery_deepest, gallery_trimmed, gallery_list
extern model_gallery

section .rodata
msg gallery_caption, "Subcarpetas"
msg gallery_all, "Todas"
msg gallery_none, "Ninguna"
msg gallery_one_level, "1 nivel"
msg gallery_levels, "%u niveles"
gallery_number:     db "%u",0
minus_glyph:        db "−",0
plus_glyph:         db "+",0

section .bss
gallery_text:       resb 64

section .text
; Al cambiar de carpeta la galería termina. La lectura la inicia model_load.
func gallery_reset
    cmp dword [gallery_mode], 0
    je .done
    mov dword [gallery_mode], 0
    mov eax, [gallery_list]
    mov [list_mode], eax
.done:
    finish

func gallery_enter
    call edit_end
    mov eax, [list_mode]
    mov [gallery_list], eax
    mov dword [list_mode], 0
    mov dword [hard_reset], 1
    mov edi, 1
    call views_reset
    mov edi, 1
    mov esi, GALLERY_ALL                 ; cada galería empieza con todas
    call model_gallery
    finish

func gallery_exit
    call edit_end
    mov eax, [gallery_list]
    mov [list_mode], eax
    mov dword [hard_reset], 1
    mov edi, 1
    call views_reset
    xor edi, edi
    xor esi, esi
    call model_gallery
    finish

; edi = GALLERY_ITEM, GALLERY_HERE, GALLERY_LESS o GALLERY_MORE.
func gallery_command
    mov ebx, edi
    cmp ebx, GALLERY_ITEM
    je .item
    cmp ebx, GALLERY_HERE
    je .toggle
    cmp dword [gallery_mode], 0
    je .done
    mov eax, [gallery_depth]
    cmp ebx, GALLERY_LESS
    je .less
    cmp eax, GALLERY_ALL
    jae .done
    inc eax
    ; Si la última lectura no dejó carpetas por debajo, no hay más niveles.
    cmp dword [gallery_trimmed], 0
    jne .apply
    mov eax, GALLERY_ALL
    jmp .apply
.less:
    cmp eax, GALLERY_ALL
    jb .lower
    ; Desde «Todas», un nivel menos que el más hondo con imágenes. Sin una
    ; lectura publicada se desconoce (-1) y no se cambia.
    mov eax, [gallery_deepest]
.lower:
    test eax, eax
    jle .done
    dec eax
.apply:
    mov dword [hard_reset], 1
    mov edi, 1
    mov esi, eax
    call model_gallery
    jmp .done
.toggle:
    cmp dword [gallery_mode], 0
    jne .exit
    call gallery_enter
    jmp .done
.exit:
    call gallery_exit
    jmp .done
.item:
    ; El menú sólo lo activa con una carpeta seleccionada.
    cmp dword [selection_count], 1
    jne .done
    mov rdx, [items]
    test rdx, rdx
    jz .done
    xor ecx, ecx
.find:
    cmp ecx, [item_count]
    jae .done
    mov rax, [rdx+rcx*8]
    inc ecx
    cmp dword [rax+Item.selected], 0
    je .find
    cmp dword [rax+Item.dir], 0
    je .done
    ; Igual que Intro: identidad comprobada y el original de un acceso.
    mov rdi, rax
    call activation_path
    test rax, rax
    jz .done
    mov r13, rax
    mov r12, [fm_path]
    mov rdi, r13
    call navigate
    mov rdi, r13
    ccall g_free
    cmp r12, [fm_path]
    je .done                         ; la carpeta ya no existe
    call gallery_enter
.done:
    finish

; edi = borde derecho libre de la barra. Devuelve en eax el borde izquierdo.
; Si falta sitio, el control abrevia la cifra y el título de la carpeta cede.
func draw_gallery
    mov ebx, edi
    mov r15d, edi
    sub r15d, 48
    sub r15d, [view_x]               ; espacio para el control y el título
    mov r12d, 208                    ; −, «Subcarpetas» y valor, +, cerrar
    cmp r15d, 208 + 60
    jge .size
    mov r12d, 186                    ; el valor pasa a ser solo la cifra
    cmp r15d, 186 + 40
    jge .size
    mov r12d, 128                    ; solo −, cifra y +; quedan Esc y Ctrl+G
.size:
    sub ebx, 10
    sub ebx, r12d
    fill ebx,80,r12d,40,LINE,10
    lea r13d, [rbx+1]
    lea r14d, [r12-2]
    fill r13d,81,r14d,38,SIDE,9
    lea r13d, [rbx+6]
    mov edx, [gallery_depth]
    cmp edx, GALLERY_ALL
    jb .down
    mov edx, [gallery_deepest]
    test edx, edx
    jg .down
    xor edx, edx
.down:
    mov edi, GALLERY_LESS
    mov esi, r13d
    lea rcx, [minus_glyph]
    call gallery_step
    add r13d, 36
    lea r14d, [r12-124]              ; 84 o 62 px para el valor
    cmp r12d, 128
    jne .value
    mov r14d, 44
.value:
    mov edi, r13d
    mov esi, r14d
    call gallery_value
    add r13d, r14d
    xor edx, edx
    cmp dword [gallery_depth], GALLERY_ALL
    setb dl
    mov edi, GALLERY_MORE
    mov esi, r13d
    lea rcx, [plus_glyph]
    call gallery_step
    cmp r12d, 128
    je .placed
    add r13d, 38
    button GALLERY_HERE,r13d,82,ui_close
.placed:
    mov eax, ebx
    finish

; edi = orden, esi = x, edx = 0 si no hay otro nivel, rcx = signo.
func gallery_step
    mov ebx, edi
    mov r12d, esi
    mov r13d, edx
    mov r14, rcx
    mov r15d, LINE
    test r13d, r13d
    jz .glyph
    mov r15d, INK
    bind ebx,r12d,82,36,36
    mov edi, r12d
    mov esi, 82
    mov edx, 36
    mov ecx, 36
    call hover
    test eax, eax
    jz .glyph
    fill r12d,82,36,36,HOVER,8
.glyph:
    mov edi, r12d
    mov esi, 87
    mov edx, 36
    mov rcx, r14
    mov r8d, r15d
    mov r9d, 18|BOLD|CENTER
    call text
    finish

; edi = x, esi = ancho. Con menos de 84 px el valor es solo la cifra y con
; menos de 60 px va sin rótulo.
func gallery_value
    mov ebx, edi
    mov r12d, esi
    mov r13d, 99
    cmp r12d, 60
    jae .caption
    mov r13d, 91
    jmp .value
.caption:
    mov edi, ebx
    mov esi, 84
    mov edx, r12d
    lea rcx, [gallery_caption]
    mov r8d, MUTED
    mov r9d, 11|CENTER
    call text
.value:
    mov eax, [gallery_depth]
    lea rcx, [gallery_all]
    cmp eax, GALLERY_ALL
    jae .show
    lea rdx, [gallery_number]
    cmp r12d, 84
    jb .format
    lea rcx, [gallery_none]
    test eax, eax
    jz .show
    lea rcx, [gallery_one_level]
    cmp eax, 1
    je .show
    lea rdx, [gallery_levels]
.format:
    mov ecx, eax                   ; tr cambia rax
    mov rdi, rdx
    call tr
    mov rdx, rax
    lea rdi, [gallery_text]
    mov esi, 64
    xor eax, eax
    ccall g_snprintf
    lea rcx, [gallery_text]
.show:
    mov edi, ebx
    mov esi, r13d
    mov edx, r12d
    mov r8d, INK
    mov r9d, 13|BOLD|CENTER
    call text
    finish
