; Faro · trazado inmediato sobre el contexto Cairo del fotograma.
; Una caché privada del hilo de interfaz conserva las superficies originales,
; las descripciones de fuente y el layout de Pango entre fotogramas.
%include "light.inc"
global rect, text, text_width, push_clip, pop_clip
global icon, icon_surface, paint_finish
global paint_rgb, paint_color
extern cr, pref_theme, pref_accent

%ifndef MIDDLE_ELLIPSIS
%define MIDDLE_ELLIPSIS 4096
%endif

section .rodata
align 8
unit_rgb:   dq 0.0039215686274509804
half:       dq 0.5
neg_pi_2:   dq -1.5707963267948966
zero:       dq 0.0
pi_2:       dq 1.5707963267948966
pi:         dq 3.141592653589793
three_pi_2: dq 4.71238898038469
family:     db "Adwaita Sans, Noto Sans, Sans",0

; La paleta original también sirve de identificador para los llamadores.
; La vista previa de imágenes y los iconos de archivos conservan sus colores.
align 4
light_colors:
    dd BG,       0xfafcfd
    dd SIDE,     0xeef3f7
    dd BAR,      0xf4f8fa
    dd PANEL,    0xffffff
    dd LINE,     0xc6d2db
    dd INK,      0x152a38
    dd MUTED,    0x485f70
    dd HOVER,    0xdce8ef
    dd ALERT,    0xb7293a
    dd 0xb7cadc, 0x415c70        ; pictogramas
    dd 0xcbd7e4, 0x324b5d        ; lugares
    dd 0x526579, 0x8299ab        ; desplazamiento
    dd 0x46576d, 0x7a90a0
    dd 0x0b1017, 0xc7d3dc        ; sombra de menú
    dd 0x3d5166, 0x99afbf
    dd 0x8091a4, 0x667e8f
    dd 0x425469, 0x99afbf
    dd 0x354760, 0xd1dfe9        ; diálogo
    dd 0xffb1ab, 0x9e2432
    dd 0x37495c, 0x96aab8
    dd 0x401317, 0xffffff
light_end:
; Cada fila contiene acento, selección, hover, texto inverso y selección
; del editor. Los cuatro acentos se pueden elegir en ambos temas.
accents:
    dd ACCENT,   SELECTED, 0x8beed5, DARKINK,  0x1c625c
    dd 0x7ac1ff, 0x173958, 0x98ceff, 0x10233a, 0x235684
    dd 0xc3adff, 0x3b3159, 0xd4c5ff, 0x23193e, 0x574788
    dd 0xffa58f, 0x50322f, 0xffbfae, 0x39190f, 0x80443d
    dd 0x006958, 0xc9efe3, 0x005848, 0xffffff, 0x9bdacf
    dd 0x165b9e, 0xd5eaff, 0x104b85, 0xffffff, 0xa6d2ff
    dd 0x7344ac, 0xe9defe, 0x5c3194, 0xffffff, 0xd4b7f7
    dd 0xa33c27, 0xffded5, 0x8e311e, 0xffffff, 0xffbba9

section .bss
alignb 8
layout: resq 1
fonts:  resq 512                  ; tamaño en píxeles y bit BOLD

; Datos PNG inmutables. Las dos superficies de cada entrada se crean bajo
; demanda. El ejecutable no depende de la carpeta de trabajo al arrancar.
section .data
; Idioma que conoce Pango: elige la variante de las fuentes CJK y la forma de
; otras escrituras. Seis bytes por código, en el orden de i18n.
pango_tags: db "en",0,0,0,0,"zh-cn",0,"hi",0,0,0,0,"es",0,0,0,0,"ar",0,0,0,0
            db "fr",0,0,0,0,"bn",0,0,0,0,"pt-br",0,"ru",0,0,0,0,"id",0,0,0,0
%if ($ - pango_tags) != LANGUAGES * 6
%error "pango_tags no cubre todos los idiomas"
%endif
layout_language: dd -1
align 8
icons:
%macro PIC 1
    %strcat %%path "build/light/icons/", %1, ".png"
    section .rodata
    %%key: db %1,0
    %%png: incbin %%path
    %%end:
    section .data
    dq %%key, %%png, %%end, 0, 0
%endmacro
%include "icons.inc"
%unmacro PIC 1
    dq 0

section .text
; int paint_rgb(int rgb). Los colores literales del muestrario llevan el
; bit 24 para poder mostrar también el tema no seleccionado.
paint_rgb:
    mov eax,edi
    and eax,0xffffff
    cmp edi,eax
    jne .done
    mov ecx,[pref_theme]
    shl ecx,2
    add ecx,[pref_accent]
    jz .done
    cmp ecx,7
    ja .done
    imul ecx,20
    lea rdx,[accents]
    add rdx,rcx
    cmp eax,ACCENT
    je .accent
    cmp eax,SELECTED
    je .selected
    cmp eax,0x8beed5
    je .hover
    cmp eax,0x8deed6
    je .hover
    cmp eax,DARKINK
    je .inverse
    cmp eax,0x1c625c
    je .editor
    cmp dword [pref_theme],0
    je .done
    lea rdx,[light_colors]
    lea rcx,[light_end]
.lookup:
    cmp [rdx],eax
    je .selected
    add rdx,8
    cmp rdx,rcx
    jb .lookup
.done:
    ret
.accent:
    mov eax,[rdx]
    ret
.selected:
    mov eax,[rdx+4]
    ret
.hover:
    mov eax,[rdx+8]
    ret
.inverse:
    mov eax,[rdx+12]
    ret
.editor:
    mov eax,[rdx+16]
    ret

; EDI = 0xRRGGBB. Conversión a los tres double de cairo_set_source_rgb.
paint_color:
source:
    sub rsp,8
    call paint_rgb
    add rsp,8
    mov edi,eax
    movzx eax,dil
    cvtsi2sd xmm2,eax
    shr edi,8
    movzx eax,dil
    cvtsi2sd xmm1,eax
    shr edi,8
    movzx eax,dil
    cvtsi2sd xmm0,eax
    mulsd xmm0,[unit_rgb]
    mulsd xmm1,[unit_rgb]
    mulsd xmm2,[unit_rgb]
    mov rdi,[cr]
    extern cairo_set_source_rgb
    jmp cairo_set_source_rgb wrt ..plt

%macro box_args 0
    mov r12d,edi
    mov r13d,esi
    mov r14d,edx
    mov r15d,ecx
%endmacro

%macro box_path 0
    cvtsi2sd xmm0,r12d
    cvtsi2sd xmm1,r13d
    cvtsi2sd xmm2,r14d
    cvtsi2sd xmm3,r15d
    mov rdi,[cr]
    ccall cairo_rectangle
%endmacro

; Un recorte con ancho o alto negativo debe tapar todo, no invertir el eje.
func push_clip
    box_args
    xor eax,eax
    test r14d,r14d
    cmovs r14d,eax
    test r15d,r15d
    cmovs r15d,eax
    mov rdi,[cr]
    ccall cairo_save
    mov rdi,[cr]
    ccall cairo_new_path
    box_path
    mov rdi,[cr]
    ccall cairo_clip
    finish

pop_clip:
    mov rdi,[cr]
    extern cairo_restore
    jmp cairo_restore wrt ..plt

; [rsp] contiene el radio, [rsp+8..32] los límites de los centros.
%macro corner 4
    mov rdi,[cr]
    movsd xmm0,[rsp+%1]
    movsd xmm1,[rsp+%2]
    movsd xmm2,[rsp]
    movsd xmm3,[%3]
    movsd xmm4,[%4]
    ccall cairo_arc
%endmacro

func rect
    test edx,edx
    jle .done
    test ecx,ecx
    jle .done
    box_args
    mov ebx,r9d
    mov edi,r8d
    call source
    mov rdi,[cr]
    ccall cairo_new_path
    test ebx,ebx
    jg .round
    box_path
    jmp .fill
.round:
    cvtsi2sd xmm0,r12d
    cvtsi2sd xmm1,r13d
    cvtsi2sd xmm2,r14d
    cvtsi2sd xmm3,r15d
    cvtsi2sd xmm4,ebx
    movapd xmm5,xmm2
    minsd xmm5,xmm3
    mulsd xmm5,[half]
    minsd xmm4,xmm5
    movsd [rsp],xmm4
    addsd xmm2,xmm0
    addsd xmm3,xmm1
    addsd xmm0,xmm4
    addsd xmm1,xmm4
    subsd xmm2,xmm4
    subsd xmm3,xmm4
    movsd [rsp+8],xmm0
    movsd [rsp+16],xmm1
    movsd [rsp+24],xmm2
    movsd [rsp+32],xmm3
    corner 24,16,neg_pi_2,zero
    corner 24,32,zero,pi_2
    corner 8,32,pi_2,pi
    corner 8,16,pi,three_pi_2
.fill:
    mov rdi,[cr]
    ccall cairo_fill
.done:
    finish

; RDI = layout de Pango. Le da el idioma activo, con el que Pango elige la
; variante de las fuentes CJK y la forma de otras escrituras.
global set_layout_language
func set_layout_language
    mov rbx,rdi
    mov eax,[i18n_index]
    imul eax,eax,6
    lea rdi,[pango_tags]
    add rdi,rax
    ccall pango_language_from_string
    mov r12,rax
    mov rdi,rbx
    ccall pango_layout_get_context
    mov rdi,rax
    mov rsi,r12
    ccall pango_context_set_language
    mov rdi,rbx
    ccall pango_layout_context_changed
    finish

; RDI = UTF-8, ESI = estilo, EDX = ancho en px o -1 para medir.
; El contexto de fuentes también permite medir antes del primer fotograma.
func set_line
    call tr                           ; textos de la interfaz en el idioma activo
    mov r12,rax
    mov r13d,esi
    mov r14d,edx
    mov rbx,[layout]
    test rbx,rbx
    jnz .sync
    ccall pango_cairo_font_map_get_default
    mov rdi,rax
    ccall pango_font_map_create_context
    mov r15,rax
    mov rdi,rax
    ccall pango_layout_new
    mov [layout],rax
    mov rbx,rax
    mov rdi,r15
    ccall g_object_unref
    ; No mostrar guiones que no pertenezcan al nombre del archivo.
    ccall pango_attr_list_new
    mov r15,rax
    xor edi,edi
    ccall pango_attr_insert_hyphens_new
    mov rdi,r15
    mov rsi,rax
    ccall pango_attr_list_insert
    mov rdi,rbx
    mov rsi,r15
    ccall pango_layout_set_attributes
    mov rdi,r15
    ccall pango_attr_list_unref
    mov rdi,rbx
    mov esi,1
    ccall pango_layout_set_single_paragraph_mode
    mov rdi,rbx
    mov esi,2                     ; PANGO_WRAP_WORD_CHAR
    ccall pango_layout_set_wrap
    mov rdi,rbx
    xor esi,esi                   ; respetar los márgenes aun con nombres RTL
    ccall pango_layout_set_auto_dir
.sync:
    mov eax,[i18n_index]
    cmp eax,[layout_language]
    je .draw
    mov [layout_language],eax
    mov rdi,rbx
    call set_layout_language
.draw:
    mov rdi,[cr]
    test rdi,rdi
    jz .font
    mov rsi,rbx
    ccall pango_cairo_update_layout
.font:
    mov eax,r13d
    and eax,511
    lea r15,[fonts]
    lea r15,[r15+rax*8]
    cmp qword [r15],0
    jne .use
    ccall pango_font_description_new
    mov [r15],rax
    mov rdi,rax
    lea rsi,[family]
    ccall pango_font_description_set_family
    movzx eax,r13b
    test eax,eax
    jnz .px
    mov eax,14
.px:
    shl eax,10                    ; PANGO_SCALE = 1024
    cvtsi2sd xmm0,eax
    mov rdi,[r15]
    ccall pango_font_description_set_absolute_size
    test r13d,BOLD
    jz .use
    mov rdi,[r15]
    mov esi,700
    ccall pango_font_description_set_weight
.use:
    mov rdi,rbx
    mov rsi,[r15]
    ccall pango_layout_set_font_description
    mov rdi,rbx
    mov esi,3                     ; PANGO_ELLIPSIZE_END
    mov eax,2                     ; PANGO_ELLIPSIZE_MIDDLE para rutas
    test r13d,MIDDLE_ELLIPSIS
    cmovnz esi,eax
    mov eax,1                     ; PANGO_ELLIPSIZE_START
    test r13d,START_ELLIPSIS
    cmovnz esi,eax
    ccall pango_layout_set_ellipsize
    mov rdi,rbx
    mov esi,-1                    ; restablecer una línea tras un mosaico
    mov eax,-2
    test r13d,TWO_LINES
    cmovnz esi,eax
    ccall pango_layout_set_height
    mov rdi,rbx
    mov esi,-1
    test r14d,r14d
    js .width
    mov esi,0x1fffff
    cmp r14d,esi
    cmovb esi,r14d
    shl esi,10
.width:
    ccall pango_layout_set_width
    mov rdi,rbx
    xor esi,esi
    test r13d,CENTER
    setnz sil
    mov eax,2
    test r13d,RIGHT_ALIGN
    cmovnz esi,eax
    ccall pango_layout_set_alignment
    mov rdi,rbx
    mov rsi,r12
    mov edx,-1
    ccall pango_layout_set_text
    finish

func text_width
    xor eax,eax
    test rdi,rdi
    jz .done
    cmp byte [rdi],0
    je .done
    mov edx,-1
    call set_line
    mov rdi,[layout]
    mov rsi,rsp
    xor edx,edx
    ccall pango_layout_get_pixel_size
    mov eax,[rsp]
.done:
    finish

func text
    test edx,edx
    jle .done
    test rcx,rcx
    jz .done
    cmp byte [rcx],0
    je .done
    mov r12d,edi
    mov r13d,esi
    mov r14d,edx
    mov r15d,r8d
    mov ebx,r9d
    mov rdi,rcx
    mov esi,ebx
    call set_line
    ; Una caja más estrecha que el propio carácter «…» requiere recorte.
    mov edi,r12d
    mov esi,r13d
    mov edx,r14d
    movzx ecx,bl
    lea ecx,[rcx+rcx*2+16]
    call push_clip
    mov edi,r15d
    call source
    mov rdi,[cr]
    cvtsi2sd xmm0,r12d
    cvtsi2sd xmm1,r13d
    ccall cairo_move_to
    mov rdi,[cr]
    mov rsi,[layout]
    ccall pango_cairo_show_layout
    mov rdi,[cr]
    ccall cairo_new_path
    call pop_clip
.done:
    finish

; cairo_read_func(lector, destino, n). El lector es un par cursor/fin que
; vive en la pila durante la decodificación síncrona del recurso incrustado.
png_read:
    mov r8,rdi
    mov rdi,rsi
    mov rsi,[r8]
    mov ecx,edx
    lea rax,[rsi+rcx]
    cmp rax,[r8+8]
    ja .truncated
    mov [r8],rax
    rep movsb
    xor eax,eax
    ret
.truncated:
    mov eax,10                     ; CAIRO_STATUS_READ_ERROR
    ret

; cairo_surface_t *icon_surface(const char *key). Devuelve una referencia
; prestada hasta paint_finish o NULL si la clave no existe.
func icon_surface
    mov r12,rdi
    test rdi,rdi
    jz .miss
    lea rbx,[icons]
.find:
    mov rsi,[rbx]
    test rsi,rsi
    jz .miss
    mov rdi,r12
    ccall strcmp
    test eax,eax
    jz .hit
    add rbx,40
    jmp .find
.hit:
    mov rax,[rbx+24]
    test rax,rax
    jnz .done
    movdqu xmm0,[rbx+8]
    movdqu [rsp],xmm0
    lea rdi,[png_read]
    mov rsi,rsp
    ccall cairo_image_surface_create_from_png_stream
    mov r12,rax
    mov rdi,rax
    ccall cairo_surface_status
    test eax,eax
    jnz .bad
    mov [rbx+24],r12
    mov rax,r12
    jmp .done
.bad:
    mov rdi,r12
    ccall cairo_surface_destroy
.miss:
    xor eax,eax
.done:
    lea rdx,[rbx+32]              ; ranura de miniatura sólo para uso interno
    finish

; Una miniatura por clave para el tamaño físico más reciente. Si la escala
; no corresponde a píxeles completos o amplía el original, se usa la
; superficie original. No se retiene memoria por ruta ni por elemento.
; RDI = superficie original, RSI = ranura de caché, EDX = píxeles lógicos.
func reduced_surface
    mov r12,rdi
    mov r13,rsi
    cvtsi2sd xmm0,edx
    movsd [rsp],xmm0
    mov qword [rsp+8],0
    mov rdi,[cr]
    mov rsi,rsp
    lea rdx,[rsp+8]
    ccall cairo_user_to_device_distance
    movsd xmm0,[rsp]
    cvtsd2si r14d,xmm0
    test r14d,r14d
    jle .original
    cvtsi2sd xmm1,r14d
    ucomisd xmm1,xmm0
    jne .original
    mov rdi,[r13]
    test rdi,rdi
    jz .create
    ccall cairo_image_surface_get_width
    cmp eax,r14d
    je .hit
.create:
    mov rdi,r12
    ccall cairo_image_surface_get_width
    cmp r14d,eax
    jge .original
    mov r15d,eax
    xor edi,edi                   ; CAIRO_FORMAT_ARGB32
    mov esi,r14d
    mov edx,r14d
    ccall cairo_image_surface_create
    mov [rsp+16],rax
    mov rdi,rax
    ccall cairo_create
    mov rbx,rax
    mov rdi,rax
    cvtsi2sd xmm0,r14d
    cvtsi2sd xmm1,r15d
    divsd xmm0,xmm1
    movapd xmm1,xmm0
    ccall cairo_scale
    mov rdi,rbx
    mov rsi,r12
    xorpd xmm0,xmm0
    xorpd xmm1,xmm1
    ccall cairo_set_source_surface
    mov rdi,rbx
    ccall cairo_paint
    mov rdi,rbx
    ccall cairo_status
    mov r15d,eax
    mov rdi,rbx
    ccall cairo_destroy
    mov rdi,[rsp+16]
    test r15d,r15d
    jnz .failed
    xchg rdi,[r13]
    test rdi,rdi
    jz .hit
    ccall cairo_surface_destroy
.hit:
    mov rax,[r13]
    jmp .done
.failed:
    ccall cairo_surface_destroy
.original:
    mov rax,r12
.done:
    finish

func icon
    test edx,edx
    jle .done
    mov r12d,edi
    mov r13d,esi
    mov r14d,edx
    mov rdi,rcx
    call icon_surface
    test rax,rax
    jz .done
    ; Solo los pictogramas ui-* son monocromos. Su máscara alfa permite
    ; cambiar el contraste sin duplicar ni modificar la caché del PNG.
    mov rcx,[rdx-32]
    mov [rsp],rcx
    mov rdi,rax
    mov rsi,rdx
    mov edx,r14d
    call reduced_surface
    mov rbx,rax
    mov rdi,rbx
    ccall cairo_image_surface_get_width
    mov r15d,eax
    mov rdi,[cr]
    ccall cairo_save
    mov rdi,[cr]
    cvtsi2sd xmm0,r12d
    cvtsi2sd xmm1,r13d
    ccall cairo_translate
    mov rdi,[cr]
    cvtsi2sd xmm0,r14d
    cvtsi2sd xmm1,r15d
    divsd xmm0,xmm1
    movapd xmm1,xmm0
    ccall cairo_scale
    mov rcx,[rsp]
    cmp byte [rcx],'u'
    jne .file
    cmp word [rcx+1],'i-'
    jne .file
    mov edi,0xb7cadc
    cmp dword [rcx+3],'plus'
    jne .star
    mov edi,DARKINK
    jmp .mask
.star:
    cmp dword [rcx+3],'star'
    jne .mask
    cmp byte [rcx+7],'r'
    jne .mask
    mov edi,ACCENT
.mask:
    call source
    mov rdi,[cr]
    mov rsi,rbx
    xorpd xmm0,xmm0
    xorpd xmm1,xmm1
    ccall cairo_mask_surface
    jmp .restore
.file:
    mov rdi,[cr]
    mov rsi,rbx
    xorpd xmm0,xmm0
    xorpd xmm1,xmm1
    ccall cairo_set_source_surface
    mov rdi,[cr]
    ccall cairo_new_path
    mov rdi,[cr]
    xorpd xmm0,xmm0
    xorpd xmm1,xmm1
    cvtsi2sd xmm2,r15d
    movapd xmm3,xmm2
    ccall cairo_rectangle
    mov rdi,[cr]
    ccall cairo_fill
.restore:
    call pop_clip
.done:
    finish

func paint_finish
    xor edi,edi
    xchg rdi,[layout]
    test rdi,rdi
    jz .clear_fonts
    ccall g_object_unref
.clear_fonts:
    lea rbx,[fonts]
    lea r12,[fonts+512*8]
.font:
    xor edi,edi
    xchg rdi,[rbx]
    test rdi,rdi
    jz .next_font
    ccall pango_font_description_free
.next_font:
    add rbx,8
    cmp rbx,r12
    jb .font
    lea rbx,[icons]
.entry:
    cmp qword [rbx],0
    je .done
    xor edi,edi
    xchg rdi,[rbx+24]
    test rdi,rdi
    jz .next_entry
    ccall cairo_surface_destroy
    xor edi,edi
    xchg rdi,[rbx+32]
    test rdi,rdi
    jz .next_entry
    ccall cairo_surface_destroy
.next_entry:
    add rbx,40
    jmp .entry
.done:
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
