; Faro · miniaturas y lectura rápida para el lienzo Cairo.
; NASM x86-64 Linux. El hilo principal posee el índice y las colas. Los dos
; workers solo usan copias de las rutas y memoria privada de cada solicitud.
; Se publican superficies ARGB32 terminadas, nunca píxeles a medio convertir.
%include "light.inc"

global preview_draw, preview_text, preview_reset, preview_shutdown
extern fm_path, cr, queue_update, view_w, view_h
extern g_task_new, g_task_run_in_thread, g_task_set_task_data, g_task_return_boolean
extern g_try_malloc, g_free, g_strndup, g_utf8_validate
extern g_memory_input_stream_new_from_data, g_object_unref
extern gdk_pixbuf_new_from_stream_at_scale, gdk_pixbuf_apply_embedded_orientation
extern open, fstat, read, close

%define MAX_WORKERS 2
%define MAX_PENDING 512
%define MAX_RECORDS 2048
%define CACHE_BYTES (8 * 1024 * 1024)
%define MAX_BYTES   (24 * 1024 * 1024)
%define MAX_PIXELS  36000000
%define MAX_SIDE    16384
%define PROBE       131072
%define SAMPLE      1024
%define LINES       12
%define IN_FLIGHT   1
%define READY       2

struc job
    ; Clave. Las consultas usan una clave temporal en la pila del llamador.
    .name:      resq 1              ; dentro de la copia propia de la ruta
    .size:      resd 1              ; lado solicitado, 0 para texto
    .state:     resd 1
    .bytes:     resq 1
    .mtime:     resq 1
    ; Datos propios de la solicitud y enlace intrusivo de la cola activa.
    .epoch:     resq 1
    .path:      resq 1
    .surface:   resq 1
    .text:      resq 1
    .cost:      resq 1
    .link:      resq 3
endstruc

section .rodata
suffixes: db ".png",0,".jpg",0,".jpeg",0,".jpe",0,".webp",0,0
align 16
round_alpha: times 8 dw 128

section .bss
alignb 8
directory:  resq 1
epoch:      resq 1
index_map:  resq 1
regular:    resq 3                  ; GQueue, miniaturas
priority:   resq 3                  ; GQueue, inspector
ready:      resq 3                  ; GQueue, menos reciente al principio
resident:   resq 1
global previews_active
previews_active:
inflight:   resd 1
stopped:    resd 1

section .text

; int preview_draw(Item *item, int x, int y, int lado)
; Devuelve 0 para dejar que se pinte el icono mientras el worker termina.
func preview_draw
    test ecx, ecx
    jle .miss
    cmp ecx, 512
    jg .miss
    mov r12d, esi
    mov r13d, edx
    mov r14d, ecx
    mov esi, ecx
    ; En una ventana 4K pueden caber más celdas que miniaturas a tamaño
    ; completo. Presupuestar 7 MiB entre las celdas de 134×141 (views.asm),
    ; dejando margen al inspector, evita decodificar y expulsar en bucle.
    cmp esi, 96
    ja .original
    mov eax, [view_w]
    cmp eax, 134
    jl .original
    xor edx, edx
    mov ecx, 134
    div ecx
    mov r8d, eax
    mov eax, [view_h]
    test eax, eax
    jle .original
    add eax, 281                    ; incluir las dos filas parciales
    xor edx, edx
    mov ecx, 141
    div ecx
    imul r8d, eax
    jo .original
    mov eax, 7 * 1024 * 1024
    xor edx, edx
    div r8d
    sub eax, 384                    ; coste del registro y ruta típica
    cmp eax, 16 * 16 * 4
    jge .root
    mov eax, 16 * 16 * 4
.root:
    shr eax, 2
    cvtsi2sd xmm0, eax
    sqrtsd xmm0, xmm0
    cvttsd2si eax, xmm0
    cmp esi, eax
    cmova esi, eax
.original:
    mov [rsp], esi
    call request
    test rax, rax
    jz .miss
    mov rbx, [rax + job.surface]
    test rbx, rbx
    jz .miss
    mov r15, [cr]
    test r15, r15
    jz .miss
    mov rdi, r15
    ccall cairo_save
    cmp r14d, [rsp]
    je .center
    ; El filtro bilineal puede extender la última fila un píxel al ampliar.
    ; El recorte se fija en el sistema de coordenadas final, antes de escalar.
    mov rdi, r15
    ccall cairo_new_path
    mov rdi, r15
    cvtsi2sd xmm0, r12d
    cvtsi2sd xmm1, r13d
    cvtsi2sd xmm2, r14d
    movsd xmm3, xmm2
    ccall cairo_rectangle
    mov rdi, r15
    ccall cairo_clip
    mov rdi, r15
    cvtsi2sd xmm0, r12d
    cvtsi2sd xmm1, r13d
    ccall cairo_translate
    mov rdi, r15
    cvtsi2sd xmm0, r14d
    mov r14d, [rsp]
    cvtsi2sd xmm1, r14d
    divsd xmm0, xmm1
    movsd xmm1, xmm0
    ccall cairo_scale
    xor r12d, r12d
    xor r13d, r13d
.center:
    mov rdi, rbx
    ccall cairo_image_surface_get_width
    mov edx, r14d
    sub edx, eax
    sar edx, 1
    add r12d, edx
    mov rdi, rbx
    ccall cairo_image_surface_get_height
    sub r14d, eax
    sar r14d, 1
    add r13d, r14d
    mov rdi, r15
    mov esi, 2                      ; CAIRO_OPERATOR_OVER
    ccall cairo_set_operator
    mov rdi, r15
    mov rsi, rbx
    cvtsi2sd xmm0, r12d
    cvtsi2sd xmm1, r13d
    ccall cairo_set_source_surface
    mov rdi, r15
    ccall cairo_paint
    mov rdi, r15
    ccall cairo_restore
    mov eax, 1
    jmp .done
.miss:
    xor eax, eax
.done:
    finish

; const char *preview_text(Item *item). Préstamo para el dibujo inmediato.
func preview_text
    xor esi, esi
    call request
    test rax, rax
    jz .done
    mov rax, [rax + job.text]
.done:
    finish

; Nunca conservar Item*, ni siquiera entre fotogramas. Se indexa por el nombre
; en bytes, el tamaño solicitado y la versión que vio el enumerador.
func request
    cmp dword [stopped], 0
    jne .absent
    test rdi, rdi
    jz .absent
    mov rbx, rdi
    mov r12d, esi
    mov eax, [rbx + Item.mode]
    and eax, 0xf000
    cmp eax, 0x8000                 ; S_IFREG, sin seguir enlaces
    jne .absent
    cmp dword [rbx + Item.dir], 0
    jne .absent
    cmp qword [rbx + Item.size], 0
    jle .absent
    mov r13, [rbx + Item.name]
    test r13, r13
    jz .absent
    cmp byte [r13], 0
    je .absent
    mov rdi, r13
    mov esi, '/'
    ccall strchr
    test rax, rax
    jnz .absent
    mov rdi, r13
    call is_picture
    test r12d, r12d
    jz .as_text
    test eax, eax
    jz .absent
    cmp qword [rbx + Item.size], MAX_BYTES
    ja .absent
    jmp .check_dir
.as_text:
    test eax, eax
    jnz .absent
.check_dir:
    mov r14, [fm_path]
    test r14, r14
    jz .absent
    cmp byte [r14], '/'
    jne .absent
    mov rdi, [directory]
    test rdi, rdi
    jz .set_dir
    mov rsi, r14
    ccall strcmp
    test eax, eax
    jz .lookup
    call preview_reset
.set_dir:
    mov rdi, r14
    ccall g_strdup
    mov [directory], rax
    cmp qword [index_map], 0
    jne .lookup
    lea rdi, [key_hash]
    lea rsi, [key_equal]
    ccall g_hash_table_new
    mov [index_map], rax
.lookup:
    mov [rsp + job.name], r13
    mov [rsp + job.size], r12d
    mov rax, [rbx + Item.size]
    mov [rsp + job.bytes], rax
    mov rax, [rbx + Item.time]
    mov [rsp + job.mtime], rax
    mov rdi, [index_map]
    mov rsi, rsp
    ccall g_hash_table_lookup
    test rax, rax
    jz .create
    mov rbx, rax
    cmp dword [rbx + job.state], READY
    je .hit
    cmp dword [rbx + job.state], IN_FLIGHT
    je .absent
    ; Al desplazarse, los elementos aún a la vista adelantan a los antiguos.
    call waiting_queue
    mov r15, rdi
    lea rsi, [rbx + job.link]
    ccall g_queue_unlink
    mov rdi, r15
    lea rsi, [rbx + job.link]
    ccall g_queue_push_head_link
    jmp .absent
.hit:
    lea rsi, [rbx + job.link]
    cmp [ready + 8], rsi
    je .return
    lea rdi, [ready]
    ccall g_queue_unlink
    lea rdi, [ready]
    lea rsi, [rbx + job.link]
    ccall g_queue_push_tail_link
.return:
    mov rax, rbx
    jmp .done
.create:
    mov eax, [regular + 16]
    add eax, [priority + 16]
    cmp eax, MAX_PENDING
    jae .absent
    mov edi, job_size
    ccall g_malloc0
    mov rbx, rax
    mov [rbx + job.size], r12d
    mov rax, [rsp + job.bytes]
    mov [rbx + job.bytes], rax
    mov rax, [rsp + job.mtime]
    mov [rbx + job.mtime], rax
    mov rax, [epoch]
    mov [rbx + job.epoch], rax
    mov rdi, r14
    mov rsi, r13
    xor edx, edx
    xor eax, eax
    ccall g_build_filename
    mov [rbx + job.path], rax
    mov rdi, rax
    mov esi, '/'
    ccall strrchr
    inc rax
    mov [rbx + job.name], rax
    mov rdi, [rbx + job.path]
    ccall strlen
    add rax, job_size + 1
    mov [rbx + job.cost], rax
    mov rdi, [index_map]
    mov rsi, rbx
    mov rdx, rbx
    ccall g_hash_table_insert
    call waiting_queue
    lea rsi, [rbx + job.link]
    ccall g_queue_push_head_link
    call launch
.absent:
    xor eax, eax
.done:
    finish

waiting_queue:
    lea rdi, [priority]
    mov eax, [rbx + job.size]
    test eax, eax
    jz .done
    cmp eax, 96
    ja .done
    lea rdi, [regular]
.done:
    ret

func is_picture
    mov esi, '.'
    ccall strrchr
    test rax, rax
    jz .no
    mov rbx, rax
    lea r12, [suffixes]
.try:
    mov rdi, rbx
    mov rsi, r12
    ccall g_ascii_strcasecmp
    test eax, eax
    jz .yes
.next:
    inc r12
    cmp byte [r12 - 1], 0
    jne .next
    cmp byte [r12], 0
    jne .try
.no:
    xor eax, eax
    jmp .done
.yes:
    mov eax, 1
.done:
    finish

func key_hash
    mov rbx, rdi
    mov rdi, [rbx + job.name]
    ccall g_str_hash
    xor eax, [rbx + job.size]
    finish

key_equal:
    mov eax, [rdi + job.size]
    cmp eax, [rsi + job.size]
    jne .different
    mov rax, [rdi + job.bytes]
    cmp rax, [rsi + job.bytes]
    jne .different
    mov rax, [rdi + job.mtime]
    cmp rax, [rsi + job.mtime]
    jne .different
    mov rdi, [rdi + job.name]
    mov rsi, [rsi + job.name]
    extern g_str_equal
    jmp g_str_equal wrt ..plt
.different:
    xor eax, eax
    ret

; Los GTask entregan su callback en el contexto GLib que los creó.
func launch
.next:
    cmp dword [inflight], MAX_WORKERS
    jae .done
    lea rdi, [priority]
    ccall g_queue_pop_head_link
    test rax, rax
    jnz .picked
    lea rdi, [regular]
    ccall g_queue_pop_head_link
    test rax, rax
    jz .done
.picked:
    lea rbx, [rax - job.link]
    mov dword [rbx + job.state], IN_FLIGHT
    inc dword [inflight]
    xor edi, edi
    xor esi, esi
    lea rdx, [complete]
    mov rcx, rbx
    ccall g_task_new
    mov rdi, rax
    mov rsi, rbx
    mov rbx, rax
    xor edx, edx
    ccall g_task_set_task_data
    mov rdi, rbx
    lea rsi, [worker]
    ccall g_task_run_in_thread
    mov rdi, rbx
    call g_object_unref wrt ..plt
    jmp .next
.done:
    finish

func complete
    dec dword [inflight]
    mov rbx, rdx
    mov rax, [epoch]
    cmp rax, [rbx + job.epoch]
    jne .stale
    mov dword [rbx + job.state], READY
    mov rax, [rbx + job.cost]
    add [resident], rax
    lea rdi, [ready]
    lea rsi, [rbx + job.link]
    ccall g_queue_push_tail_link
.trim:
    cmp qword [resident], CACHE_BYTES
    ja .drop
    cmp dword [ready + 16], MAX_RECORDS
    jbe .published
.drop:
    lea rdi, [ready]
    ccall g_queue_pop_head_link
    lea r12, [rax - job.link]
    mov rax, [r12 + job.cost]
    sub [resident], rax
    mov rdi, [index_map]
    mov rsi, r12
    ccall g_hash_table_remove
    mov rdi, r12
    call release
    jmp .trim
.published:
    ; Los fallos también se recuerdan para no volver a abrir una imagen
    ; dañada en cada repintado. El icono de reserva ya estaba en pantalla.
    mov rax, [rbx + job.surface]
    or rax, [rbx + job.text]
    jz .more
    call queue_update wrt ..plt
    jmp .more
.stale:
    mov rdi, rbx
    call release
.more:
    call launch
    finish

func release
    mov rbx, rdi
    mov rdi, [rbx + job.surface]
    test rdi, rdi
    jz .buffers
    ccall cairo_surface_destroy
.buffers:
    mov rdi, [rbx + job.path]
    call g_free wrt ..plt
    mov rdi, [rbx + job.text]
    call g_free wrt ..plt
    mov rdi, rbx
    call g_free wrt ..plt
    finish

func drain_queue
    mov rbx, rdi
.next:
    mov rdi, rbx
    ccall g_queue_pop_head_link
    test rax, rax
    jz .done
    lea rdi, [rax - job.link]
    call release
    jmp .next
.done:
    finish

; Al renovar el modelo no se espera por la E/S. Las peticiones en curso
; solo consultan la generación alineada de 64 bits y se descartan al volver.
func preview_reset
    inc qword [epoch]
    mov rdi, [index_map]
    test rdi, rdi
    jz .clear
    ccall g_hash_table_remove_all
.clear:
    lea rdi, [regular]
    call drain_queue
    lea rdi, [priority]
    call drain_queue
    lea rdi, [ready]
    call drain_queue
    mov qword [resident], 0
    xor edi, edi
    xchg rdi, [directory]
    call g_free wrt ..plt
    finish

func preview_shutdown
    mov dword [stopped], 1
    call preview_reset
    xor edi, edi
    xchg rdi, [index_map]
    test rdi, rdi
    jz .done
    ccall g_hash_table_unref
.done:
    finish

; GTaskThreadFunc. fstat del descriptor abierto impide confiar en metadatos
; caducados. No se vuelven a resolver las rutas después de esta apertura.
worker:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 160                    ; struct stat (144 bytes) y temporales
    mov r12, rdi
    mov rbx, rdx
    mov rax, [epoch]
    cmp rax, [rbx + job.epoch]
    jne .done
    mov rdi, [rbx + job.path]
    mov esi, 0xA0800                ; O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK
    xor eax, eax
    call open wrt ..plt
    test eax, eax
    js .done
    mov r13d, eax
    mov edi, r13d
    mov rsi, rsp
    call fstat wrt ..plt
    test eax, eax
    jnz .close
    mov eax, [rsp + 24]             ; st_mode
    and eax, 0xf000
    cmp eax, 0x8000                 ; S_IFREG
    jne .close
    mov r14, [rsp + 48]             ; st_size
    test r14, r14
    jle .close
    cmp dword [rbx + job.size], 0
    je .read_text
    cmp r14, MAX_BYTES
    ja .close
    cmp r14, 24
    jb .close
    mov rdi, r14
    call g_try_malloc wrt ..plt
    test rax, rax
    jz .close
    mov r15, rax
    mov edx, PROBE
    cmp r14d, edx
    cmovb edx, r14d
    mov [rsp + 144], edx
    mov edi, r13d
    mov rsi, r15
    call read_exact
    test eax, eax
    jz .free
    mov rdi, r15
    mov esi, [rsp + 144]
    call valid_header
    test eax, eax
    jz .free
    mov eax, [rsp + 144]
    cmp eax, r14d
    je .decode
    mov edi, r13d
    lea rsi, [r15 + rax]
    mov edx, r14d
    sub edx, eax
    call read_exact
    test eax, eax
    jz .free
.decode:
    mov rax, [epoch]
    cmp rax, [rbx + job.epoch]
    jne .free
    mov rdi, r15
    mov rsi, r14
    xor edx, edx
    call g_memory_input_stream_new_from_data wrt ..plt
    mov r14, rax
    mov rdi, rax
    mov esi, [rbx + job.size]
    mov edx, esi
    mov ecx, 1                      ; conservar proporciones
    xor r8d, r8d
    xor r9d, r9d
    call gdk_pixbuf_new_from_stream_at_scale wrt ..plt
    mov [rsp + 144], rax
    mov rdi, r14
    call g_object_unref wrt ..plt
    mov rdi, [rsp + 144]
    test rdi, rdi
    jz .free
    call gdk_pixbuf_apply_embedded_orientation wrt ..plt
    mov r14, rax
    mov rdi, [rsp + 144]
    call g_object_unref wrt ..plt
    test r14, r14
    jz .free
    mov rax, [epoch]
    cmp rax, [rbx + job.epoch]
    jne .discard
    mov rdi, r14
    mov rsi, rbx
    call convert
.discard:
    mov rdi, r14
    call g_object_unref wrt ..plt
.free:
    mov rdi, r15
    call g_free wrt ..plt
    jmp .close
.read_text:
    mov edi, r13d
    mov rsi, r14
    call text_sample
    mov [rbx + job.text], rax
    test rax, rax
    jz .close
    add qword [rbx + job.cost], SAMPLE + 1
.close:
    mov edi, r13d
    call close wrt ..plt
.done:
    mov rdi, r12
    mov esi, 1
    add rsp, 160
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    jmp g_task_return_boolean wrt ..plt

; convert(GdkPixbuf *pixbuf, job *request). Convierte directamente las filas
; RGB o RGBA a BGRA premultiplicado (CAIRO_FORMAT_ARGB32 en little endian).
; La salida tiene memoria propia. No se mantienen originales ni metadatos.
func convert
    mov rbx, rdi
    mov r12, rsi
    ccall gdk_pixbuf_get_width
    cmp eax, [r12 + job.size]
    ja .done
    test eax, eax
    jz .done
    mov r13d, eax
    mov rdi, rbx
    ccall gdk_pixbuf_get_height
    cmp eax, [r12 + job.size]
    ja .done
    test eax, eax
    jz .done
    mov r14d, eax
    mov rdi, rbx
    ccall gdk_pixbuf_get_n_channels
    cmp eax, 3
    jb .done
    cmp eax, 4
    ja .done
    mov [rsp], eax
    mov rdi, rbx
    ccall gdk_pixbuf_get_rowstride
    mov [rsp + 4], eax
    mov rdi, rbx
    ccall gdk_pixbuf_read_pixels
    test rax, rax
    jz .done
    mov [rsp + 8], rax
    xor edi, edi
    mov esi, r13d
    mov edx, r14d
    ccall cairo_image_surface_create
    mov r15, rax
    mov rdi, r15
    ccall cairo_surface_status
    test eax, eax
    jz .copy
    mov rdi, r15
    ccall cairo_surface_destroy
    jmp .done
.copy:
    mov rdi, r15
    ccall cairo_image_surface_get_stride
    mov [rsp + 16], eax
    imul eax, r14d
    add [r12 + job.cost], rax
    mov rdi, r15
    ccall cairo_surface_flush
    mov rdi, r15
    ccall cairo_image_surface_get_data
    mov rdi, rax
    mov rsi, [rsp + 8]
    mov r8d, [rsp]                  ; canales
    mov r9d, [rsp + 4]              ; paso de la fila de entrada
    mov r10d, [rsp + 16]            ; paso de la fila de salida
    pxor xmm2, xmm2
.row:
    mov ecx, r13d
    mov rdx, rsi
    mov r11, rdi
    cmp r8d, 3
    je .rgb
.rgba:
    mov eax, [rdx]
    bswap eax
    ror eax, 8                      ; eax = 0xAARRGGBB
    cmp eax, 0xff000000
    jae .opaque
    ; Para cada canal p = color * alfa + 128. El cociente redondeado
    ; (p + (p >> 8)) >> 8 evita una división por 255 por componente.
    movd xmm0, eax
    punpcklbw xmm0, xmm2
    pshuflw xmm1, xmm0, 0xff
    pmullw xmm0, xmm1
    paddw xmm0, [round_alpha]
    movdqa xmm1, xmm0
    psrlw xmm1, 8
    paddw xmm0, xmm1
    psrlw xmm0, 8
    packuswb xmm0, xmm2
    movd ebx, xmm0
    and ebx, 0x00ffffff
    and eax, 0xff000000
    or eax, ebx
.opaque:
    mov [r11], eax
    add rdx, 4
    add r11, 4
    dec ecx
    jnz .rgba
    jmp .next
.rgb:
    ; No leer un cuarto byte al final de la última fila RGB.
    movzx eax, byte [rdx]
    shl eax, 16
    mov ah, [rdx + 1]
    mov al, [rdx + 2]
    or eax, 0xff000000
    mov [r11], eax
    add rdx, 3
    add r11, 4
    dec ecx
    jnz .rgb
.next:
    add rsi, r9
    add rdi, r10
    dec r14d
    jnz .row
    mov rdi, r15
    ccall cairo_surface_mark_dirty
    mov [r12 + job.surface], r15
.done:
    finish

; Lee una cantidad acotada comprobando si la generación sigue activa. rbx = job.
read_exact:
    push r12
    push r13
    push r14
    mov r12d, edi
    mov r13, rsi
    mov r14d, edx
.next:
    mov rax, [epoch]
    cmp rax, [rbx + job.epoch]
    jne .fail
    mov edi, r12d
    mov rsi, r13
    mov edx, 262144
    cmp r14d, edx
    cmovb edx, r14d
    call read wrt ..plt
    test rax, rax
    jle .fail
    add r13, rax
    sub r14d, eax
    jnz .next
    mov eax, 1
    jmp .done
.fail:
    xor eax, eax
.done:
    pop r14
    pop r13
    pop r12
    ret

; Muestra plana de UTF-8. No se interpreta marcado ni se recortan caracteres
; multibyte si el prefijo leído termina a mitad de un punto de código.
text_sample:
    push rbx
    push r12
    push r13
    sub rsp, SAMPLE + 16
    mov r12, rsi
    mov rsi, rsp
    mov edx, SAMPLE
    call read wrt ..plt
    test rax, rax
    jle .reject
    mov rbx, rax
    mov rdi, rsp
    mov rsi, rbx
    lea rdx, [rsp + SAMPLE]
    call g_utf8_validate wrt ..plt
    test eax, eax
    jnz .scan
    cmp r12, rbx
    jbe .reject
    mov rax, [rsp + SAMPLE]
    sub rax, rsp
    sub rbx, rax
    cmp rbx, 3
    ja .reject
    mov rbx, rax
.scan:
    xor ecx, ecx
    mov edx, LINES
.next:
    cmp rcx, rbx
    jae .trim
    movzx eax, byte [rsp + rcx]
    cmp al, 127
    je .reject
    cmp al, 32
    jae .advance
    cmp al, 9
    je .advance
    cmp al, 13
    je .advance
    cmp al, 10
    jne .reject
    dec edx
    jz .trim
.advance:
    inc ecx
    jmp .next
.trim:
    test ecx, ecx
    jz .reject
    cmp byte [rsp + rcx - 1], 32
    ja .copy
    dec ecx
    jmp .trim
.copy:
    mov rdi, rsp
    mov esi, ecx
    call g_strndup wrt ..plt
    jmp .done
.reject:
    xor eax, eax
.done:
    add rsp, SAMPLE + 16
    pop r13
    pop r12
    pop rbx
    ret

; Barrera previa a la decodificación. No se envían datos arbitrarios, SVG,
; imágenes enormes ni animaciones WebP al cargador de miniaturas.
; rdi = comienzo, esi = longitud de sondeo, al menos 24 bytes.
valid_header:
    mov rax, 0x0a1a0a0d474e5089
    cmp [rdi], rax
    jne .jpeg
    cmp dword [rdi + 12], 'IHDR'
    jne .bad
    mov eax, [rdi + 16]
    mov edx, [rdi + 20]
    bswap eax
    bswap edx
    jmp .dimensions
.jpeg:
    cmp word [rdi], 0xd8ff
    jne .webp
    lea rcx, [rdi + rsi]
    add rdi, 2
.marker:
    cmp rdi, rcx
    jae .bad
    cmp byte [rdi], 0xff
    jne .bad
.fill:
    inc rdi
    cmp rdi, rcx
    jae .bad
    movzx edx, byte [rdi]
    cmp dl, 0xff
    je .fill
    lea rax, [rdi + 3]
    cmp rax, rcx
    ja .bad
    movzx eax, word [rdi + 1]
    rol ax, 8
    cmp eax, 2
    jb .bad
    sub edx, 0xc0
    cmp edx, 2                      ; SOF0, SOF1, SOF2
    jbe .sof
    lea rdi, [rdi + rax + 1]
    jmp .marker
.sof:
    cmp eax, 7
    jb .bad
    lea rax, [rdi + 8]
    cmp rax, rcx
    ja .bad
    movzx edx, word [rdi + 4]
    movzx eax, word [rdi + 6]
    rol dx, 8
    rol ax, 8
    jmp .dimensions
.webp:
    cmp esi, 30
    jb .bad
    cmp dword [rdi], 'RIFF'
    jne .bad
    cmp dword [rdi + 8], 'WEBP'
    jne .bad
    mov ecx, [rdi + 12]
    cmp ecx, 'VP8X'
    jne .lossless
    test byte [rdi + 20], 2         ; ANIMATION_FLAG
    jnz .bad
    mov eax, [rdi + 24]
    and eax, 0xffffff
    mov edx, [rdi + 26]
    shr edx, 8
    inc eax
    inc edx
    jmp .dimensions
.lossless:
    cmp ecx, 'VP8L'
    jne .lossy
    cmp byte [rdi + 20], 0x2f
    jne .bad
    mov eax, [rdi + 21]
    mov edx, eax
    shr edx, 14
    and edx, 0x3fff
    and eax, 0x3fff
    inc eax
    inc edx
    jmp .dimensions
.lossy:
    cmp ecx, 'VP8 '
    jne .bad
    movzx eax, word [rdi + 26]
    movzx edx, word [rdi + 28]
    and eax, 0x3fff
    and edx, 0x3fff
.dimensions:
    test eax, eax
    jz .bad
    test edx, edx
    jz .bad
    cmp eax, MAX_SIDE
    ja .bad
    cmp edx, MAX_SIDE
    ja .bad
    imul eax, edx
    cmp eax, MAX_PIXELS
    setbe al
    movzx eax, al
    ret
.bad:
    xor eax, eax
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
