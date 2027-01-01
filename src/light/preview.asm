; Faro · miniaturas y lectura rápida para el lienzo Cairo.
; NASM x86-64 Linux. El hilo principal posee el índice y las colas. Los dos
; workers solo usan copias de las rutas y memoria privada de cada solicitud.
; Se publican superficies ARGB32 terminadas, nunca píxeles a medio convertir.
%include "light.inc"

global preview_draw, preview_text, preview_reset, preview_shutdown
extern fm_path, cr, queue_update, view_w, view_h, win_w
extern g_task_new, g_task_run_in_thread, g_task_set_task_data, g_task_return_boolean
extern g_try_malloc, g_free, g_strndup, g_utf8_validate
extern g_memory_input_stream_new_from_data, g_object_unref
extern gdk_pixbuf_new_from_stream_at_scale, gdk_pixbuf_apply_embedded_orientation
extern open, fstat, read, close
extern fv_thumbnail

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

; Los formatos no nativos pasan por un proceso aislado con formato de
; entrada explícito. No se sondean listas de reproducción ni se pasan rutas.
%define NATIVE      1
%define GIF         2
%define TIFF        3
%define BMP         4
%define HEIF        5
%define JXL         6
%define ICO         7
%define PDF         8
%define QUICKTIME   9
%define MATROSKA    10
%define AVI         11
%define OGG         12
%define MPEG        13
%define MPEGTS      14
%define FLV         15
%define ASF         16
; Imágenes que el visor lee y cuya miniatura hace FFmpeg con un lector fijo.
%define SVG         17
%define PSD         18
%define J2K         19
%define QOI         20
%define DDS         21
%define EXR         22
%define HDR         23
%define PBM         24
%define PGM         25
%define PPM         26
%define PAM         27
; Sin lector externo: la biblioteca del visor entrega el mismo PNG pequeño.
%define RAW         28              ; vista previa JPEG que guarda la cámara
%define TGA         29              ; Targa no tiene firma
%define PNM         30              ; P1 a P7 bajo una misma extensión
%define JPEG        31              ; solo para fv_thumbnail: NATIVE reducido
%define PDF_LIMIT   (64 * 1024 * 1024)
%define VIDEO_LIMIT (64 * 1024 * 1024 * 1024)
%define THUMB_LIMIT (2 * 1024 * 1024)
%define DEADLINE_US 4000000

struc job
    ; Clave. Las consultas usan una clave temporal en la pila del llamador.
    .name:      resq 1              ; nombre relativo entero, incluidas subcarpetas
    .size:      resd 1              ; lado solicitado, 0 para texto
    .state:     resd 1
    .bytes:     resq 1
    .mtime:     resq 1
    .path:      resq 1              ; base del panel al hacer la consulta
    ; Datos propios de la solicitud y enlace intrusivo de la cola activa.
    .epoch:     resq 1
    .surface:   resq 1
    .text:      resq 1
    .cost:      resq 1
    .link:      resq 3
    .kind:      resd 1
    .nested:    resd 1
endstruc

section .rodata
%macro formats 2-*
    %assign %%kind %1
    %rep %0-1
        %rotate 1
        %strlen %%length %1
        %if %%length < 3 || %%length > 4
            %error "Cada extensión debe tener tres o cuatro caracteres"
        %endif
        dd %1, %%kind
    %endrep
%endmacro
suffixes:
    formats NATIVE, "png","jpg","jpeg","jpe","webp"
    formats GIF, "gif"
    formats TIFF, "tif","tiff"
    formats BMP, "bmp"
    formats HEIF, "avif","heic","heif"
    formats JXL, "jxl"
    formats ICO, "ico"
    formats PDF, "pdf"
    formats QUICKTIME, "mp4","m4v","mov","3gp","3g2"
    formats MATROSKA, "mkv","webm"
    formats AVI, "avi"
    formats OGG, "ogv"
    formats MPEG, "mpeg","mpg"
    formats MPEGTS, "mts","m2ts"    ; .ts conserva la vista de código
    formats FLV, "flv"
    formats ASF, "wmv"
    formats SVG, "svg","svgz"
    formats PSD, "psd"
    formats J2K, "jp2","j2k","j2c","jpf","jpx"
    formats QOI, "qoi"
    formats DDS, "dds"
    formats EXR, "exr"
    formats HDR, "hdr"
    formats PBM, "pbm"
    formats PGM, "pgm"
    formats PPM, "ppm"
    formats PAM, "pam"
    formats PNM, "pnm"
    formats TGA, "tga"
    formats RAW, "dng","cr2","cr3","crw","nef","nrw","arw","srf","sr2","orf","rw2"
    formats RAW, "raf","pef","srw","3fr","iiq","erf","kdc","dcr","mos","mef","mrw"
    formats RAW, "x3f","rwl","raw"
suffixes_end:
%unmacro formats 2-*
align 16
round_alpha: times 8 dw 128
; struct open_how { flags, mode, resolve }. El ancla es un directorio
; O_PATH. La segunda apertura se resuelve atómicamente bajo su descriptor.
anchor_how: dq 0x290000, 0, 4       ; O_PATH | O_CLOEXEC | O_DIRECTORY
result_how: dq 0xA0800, 0, 12       ; RESOLVE_BENEATH | RESOLVE_NO_SYMLINKS

section .bss
alignb 8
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
    ; Reservar 7 MiB para las celdas de ambos paneles y el resto para
    ; detalles. Usar la anchura de ventana, ya que view_w se parte en dos.
    ; Cotas mínimas de la cuadrícula compacta en views.asm para cada zoom.
    cmp esi, 112
    ja .original
    mov eax, [view_w]
    cmp eax, [win_w]
    cmovl eax, [win_w]
    lea ecx, [rsi + 36]
    mov edx, 98
    cmp ecx, edx
    cmovb ecx, edx
    cmp eax, ecx
    jl .original
    xor edx, edx
    div ecx
    mov r8d, eax
    mov eax, [view_h]
    test eax, eax
    jle .original
    lea ecx, [rsi + 51]
    lea eax, [rax + rcx*2 - 1]      ; incluir las dos filas parciales
    xor edx, edx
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

; Nunca conservar Item*, ni siquiera entre fotogramas. La clave incluye
; la base del panel, el nombre relativo, el lado y la versión enumerada.
; Ambos paneles comparten la misma LRU sin invalidarse al alternar de base.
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
    mov rdi, r13
    call relative_name
    test eax, eax
    js .absent
    mov [rsp + job.state], eax
    mov rdi, r13
    call classify
    mov r15d, eax
    test r12d, r12d
    jz .as_text
    test eax, eax
    jz .absent
    call input_limit
    cmp [rbx + Item.size], rax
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
    mov [rsp + job.path], r14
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
    mov [rbx + job.kind], r15d
    mov rax, [rsp + job.bytes]
    mov [rbx + job.bytes], rax
    mov rax, [rsp + job.mtime]
    mov [rbx + job.mtime], rax
    mov rax, [epoch]
    mov [rbx + job.epoch], rax
    mov eax, [rsp + job.state]
    mov [rbx + job.nested], eax
    mov rdi, r14
    ccall g_strdup
    mov [rbx + job.path], rax
    mov rdi, r13
    ccall g_strdup
    mov [rbx + job.name], rax
    mov rdi, rax
    ccall strlen
    inc rax
    mov [rbx + job.cost], rax
    mov rdi, [rbx + job.path]
    ccall strlen
    add rax, job_size + 1
    add [rbx + job.cost], rax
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

; -1 inválido, 0 nombre simple, 1 ruta de búsqueda. Ni siquiera se admite
; "a/../b", que BENEATH permitiría por no escapar de la raíz.
relative_name:
    xor eax, eax
.component:
    cmp byte [rdi], 0
    je .bad
    cmp byte [rdi], '/'
    je .bad
    cmp byte [rdi], '.'
    jne .scan
    cmp byte [rdi + 1], 0
    je .bad
    cmp byte [rdi + 1], '/'
    je .bad
    cmp byte [rdi + 1], '.'
    jne .scan
    cmp byte [rdi + 2], 0
    je .bad
    cmp byte [rdi + 2], '/'
    je .bad
.scan:
    mov dl, [rdi]
    test dl, dl
    jz .done
    inc rdi
    cmp dl, '/'
    jne .scan
    mov eax, 1
    jmp .component
.bad:
    mov eax, -1
.done:
    ret

waiting_queue:
    lea rdi, [priority]
    mov eax, [rbx + job.size]
    test eax, eax
    jz .done
    cmp eax, 112
    ja .done
    lea rdi, [regular]
.done:
    ret

; Un único acceso de cuatro bytes tras validar la longitud. En extensiones
; de tres caracteres el último byte es el terminador. Solo ASCII y dígitos.
func classify
    mov esi, '.'
    ccall strrchr
    test rax, rax
    jz .no
    lea rbx, [rax + 1]
    mov rdi, rbx
    ccall strlen
    cmp rax, 3
    jb .no
    cmp rax, 4
    ja .no
    mov ecx, [rbx]
    ; Evitar que un byte de control se transforme en un dígito al poner
    ; el bit de minúscula. Excluir del control el terminador de longitud 3.
    mov edx, ecx
    cmp eax, 3
    jne .chars
    or edx, 0x20000000
.chars:
    sub edx, 0x20202020
    test edx, 0x80808080
    jnz .no
    or ecx, 0x20202020
    cmp eax, 3
    jne .lookup
    and ecx, 0x00ffffff
.lookup:
    lea rdx, [suffixes]
    lea rsi, [suffixes_end]
.try:
    cmp ecx, [rdx]
    je .yes
    add rdx, 8
    cmp rdx, rsi
    jb .try
.no:
    xor eax, eax
    jmp .done
.yes:
    mov eax, [rdx + 4]
.done:
    finish

; eax = formato. Vídeos por descriptor, sin copiar el archivo a RAM.
; Del RAW solo se leen los primeros 32 MiB.
input_limit:
    cmp eax, RAW
    je .video
    cmp eax, SVG                    ; las imágenes de FFmpeg, como las demás
    jae .still
    cmp eax, PDF
    ja .video
    je .document
.still:
    mov eax, MAX_BYTES
    ret
.document:
    mov eax, PDF_LIMIT
    ret
.video:
    mov rax, VIDEO_LIMIT
    ret

func key_hash
    mov rbx, rdi
    mov rdi, [rbx + job.name]
    ccall g_str_hash
    mov r12d, eax
    mov rdi, [rbx + job.path]
    ccall g_str_hash
    rol eax, 13
    xor eax, r12d
    xor eax, [rbx + job.size]
    xor eax, [rbx + job.bytes]
    xor eax, [rbx + job.mtime]
    finish

func key_equal
    mov eax, [rdi + job.size]
    cmp eax, [rsi + job.size]
    jne .different
    mov rax, [rdi + job.bytes]
    cmp rax, [rsi + job.bytes]
    jne .different
    mov rax, [rdi + job.mtime]
    cmp rax, [rsi + job.mtime]
    jne .different
    mov rbx, rdi
    mov r12, rsi
    mov rdi, [rbx + job.name]
    mov rsi, [r12 + job.name]
    ccall g_str_equal
    test eax, eax
    jz .different
    mov rdi, [rbx + job.path]
    mov rsi, [r12 + job.path]
    ccall g_str_equal
    jmp .done
.different:
    xor eax, eax
.done:
    finish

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
    mov rdi, [rbx + job.name]
    call g_free wrt ..plt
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
    cmp dword [rbx + job.nested], 0
    je .simple
    ; Linux openat2. Si el núcleo no permite la resolución restringida,
    ; conservar el icono de reserva sin recurrir a una apertura insegura.
    mov eax, 437
    mov edi, -100                   ; AT_FDCWD
    mov rsi, [rbx + job.path]
    lea rdx, [anchor_how]
    mov r10d, 24
    syscall
    test rax, rax
    js .done
    mov r13d, eax
    mov edi, eax
    mov eax, 437
    mov rsi, [rbx + job.name]
    lea rdx, [result_how]
    mov r10d, 24
    syscall
    mov r15d, eax
    mov edi, r13d
    call close wrt ..plt
    mov eax, r15d
    jmp .opened
.simple:
    mov rdi, [rbx + job.path]
    mov rsi, [rbx + job.name]
    xor edx, edx
    xor eax, eax
    ccall g_build_filename
    mov r13, rax
    mov rdi, rax
    mov esi, 0xA0800                ; O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK
    xor eax, eax
    call open wrt ..plt
    mov r15d, eax
    mov rdi, r13
    call g_free wrt ..plt
    mov eax, r15d
.opened:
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
    cmp dword [rbx + job.nested], 0
    je .read
    cmp r14, [rbx + job.bytes]
    jne .close
    mov rax, [rsp + 88]             ; st_mtim.tv_sec
    cmp rax, [rbx + job.mtime]
    jne .close
.read:
    cmp dword [rbx + job.size], 0
    je .read_text
    mov eax, [rbx + job.kind]
    call input_limit
    cmp r14, rax
    ja .close
    cmp r14, 24
    jb .close
    ; La biblioteca del visor decodifica JPEG ya reducido (1/2, 1/4 u 1/8)
    ; y lee RAW, Targa y PNM. Entrega la superficie de la caché. PNG, WebP
    ; y lo que no pueda leer siguen con gdk-pixbuf.
    mov esi, [rbx + job.kind]
    cmp esi, NATIVE
    je .library
    cmp esi, RAW
    jb .external
.library:
    mov eax, JPEG
    cmp esi, NATIVE
    cmove esi, eax
    mov edi, r13d
    mov edx, [rbx + job.size]
    lea rcx, [rsp + 144]
    call fv_thumbnail wrt ..plt
    test rax, rax
    jz .unreduced
    mov rcx, [epoch]
    cmp rcx, [rbx + job.epoch]
    jne .stale
    mov [rbx + job.surface], rax
    mov rax, [rsp + 144]
    add [rbx + job.cost], rax
    jmp .close
.stale:
    mov rdi, rax
    ccall cairo_surface_destroy
    jmp .close
.unreduced:
    cmp dword [rbx + job.kind], NATIVE
    je .decode_image
    jmp .close
.external:
    mov edi, r13d
    mov rdx, [rbx + job.epoch]
    call external_thumb
    test eax, eax
    js .close
    mov r15d, eax
    mov r14d, edx
    mov edi, r13d
    call close wrt ..plt
    mov r13d, r15d
.decode_image:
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
    ; El lector auxiliar solo puede publicar un PNG pequeño. No hereda
    ; el límite de dimensiones, mayor, de las fotografías de entrada.
    cmp dword [rbx + job.kind], NATIVE
    je .validate
    mov rax, 0x0a1a0a0d474e5089
    cmp [r15], rax
    jne .free
    mov eax, [r15 + 16]
    mov edx, [r15 + 20]
    bswap eax
    bswap edx
    cmp eax, 512
    ja .free
    cmp edx, 512
    ja .free
.validate:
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

; ── Medios adicionales: un único fotograma o la primera página ───────────
; La selección por extensión es solo una pista. Se valida la firma antes
; de crear el proceso. FFmpeg recibe un demultiplexor fijo y exclusivamente
; el protocolo fd. Los dos lectores operan en un espacio sin red, con la
; entrada estándar ya abierta y sin montar las carpetas personales.
section .rodata
output_name:  db "faro-thumbnail",0
root_path:    db "/",0
decoder_pdf:  db "/usr/bin/pdftoppm",0
decoder_av:   db "/usr/bin/ffmpeg",0
sandbox_path: db "/usr/bin/bwrap",0
dem_gif:      db "gif",0
dem_tiff:     db "tiff_pipe",0
dem_bmp:      db "bmp_pipe",0
dem_jxl:      db "jpegxl_pipe",0
dem_ico:      db "ico",0
dem_mov:      db "mov",0
dem_mkv:      db "matroska",0
dem_avi:      db "avi",0
dem_ogg:      db "ogg",0
dem_mpeg:     db "mpeg",0
dem_ts:       db "mpegts",0
dem_flv:      db "flv",0
dem_asf:      db "asf",0
dem_svg:      db "svg_pipe",0
dem_psd:      db "psd_pipe",0
dem_j2k:      db "j2k_pipe",0
dem_qoi:      db "qoi_pipe",0
dem_dds:      db "dds_pipe",0
dem_exr:      db "exr_pipe",0
dem_hdr:      db "hdr_pipe",0
dem_pbm:      db "pbm_pipe",0
dem_pgm:      db "pgm_pipe",0
dem_ppm:      db "ppm_pipe",0
dem_pam:      db "pam_pipe",0
align 8
; Pares (rlim_cur, rlim_max) para el hijo, en segundos o bytes.
limit_cpu:    dq 3,3
limit_output: dq THUMB_LIMIT,THUMB_LIMIT
limit_core:   dq 0,0
limit_space:  dq 768*1024*1024,768*1024*1024

%macro arg 1
    section .rodata
    %%s: db %1,0
    section .data.rel.ro
    dq %%s
%endmacro
%macro args 1-*
    %rep %0
        arg %1
        %rotate 1
    %endrep
%endmacro
%macro isolate 1
    dq sandbox_path
    args "--unshare-all","--die-with-parent","--new-session","--ro-bind"
    dq %1
    args "/helper","--ro-bind","/usr/lib","/usr/lib"
    args "--symlink","usr/lib","/lib","--symlink","usr/lib","/lib64"
    args "--ro-bind-try","/etc/ld.so.cache","/etc/ld.so.cache"
    args "--dev","/dev","--chdir","/"
%endmacro

section .data.rel.ro
align 8
demuxers:
    dq 0,0,dem_gif,dem_tiff,dem_bmp,dem_mov,dem_jxl,dem_ico,0,dem_mov
    dq dem_mkv,dem_avi,dem_ogg,dem_mpeg,dem_ts,dem_flv,dem_asf
    dq dem_svg,dem_psd,dem_j2k,dem_qoi,dem_dds,dem_exr,dem_hdr
    dq dem_pbm,dem_pgm,dem_ppm,dem_pam
    dq 0,0,0                         ; RAW, TGA y PNM: fv_thumbnail
%if ($ - demuxers) / 8 != PNM + 1
    %error "La tabla de lectores debe tener una entrada por formato"
%endif
media_env:
    args "LANG=C","HOME=/nonexistent"
    dq 0
pdf_args:
    isolate decoder_pdf
    args "--ro-bind-try","/etc/fonts","/etc/fonts"
    args "--ro-bind-try","/usr/share/fonts","/usr/share/fonts"
    args "--ro-bind-try","/usr/share/fontconfig","/usr/share/fontconfig"
    args "--ro-bind-try","/var/cache/fontconfig","/var/cache/fontconfig"
    args "--ro-bind-try","/usr/share/poppler","/usr/share/poppler"
    args "--","/helper","-q","-f","1","-l","1","-singlefile","-hide-annotations"
    args "-scale-to","256","-png","-"
    dq 0
av_args:
    isolate decoder_av
    ; Solo lectura: el texto de un SVG necesita las fuentes del sistema.
    args "--ro-bind-try","/etc/fonts","/etc/fonts"
    args "--ro-bind-try","/usr/share/fonts","/usr/share/fonts"
    args "--ro-bind-try","/usr/share/fontconfig","/usr/share/fontconfig"
    args "--ro-bind-try","/var/cache/fontconfig","/var/cache/fontconfig"
    args "--","/helper","-nostdin","-hide_banner","-loglevel","error"
    args "-cpucount","1","-threads","1","-filter_threads","1"
    args "-max_alloc","134217728","-max_pixels","36000000","-max_streams","32"
    args "-protocol_whitelist","fd","-probesize","1048576","-analyzeduration","250000","-f"
av_format:
    dq 0                             ; se rellena solo en la copia del worker
    args "-i","fd:","-map","0:v:0","-an","-sn","-dn","-frames:v","1"
    args "-vf","scale=256:256:force_original_aspect_ratio=decrease:flags=bilinear"
    args "-c:v","png","-threads","1","-f","image2pipe","pipe:1"
    dq 0
av_end:
%unmacro isolate 1
%unmacro args 1-*
%unmacro arg 1

section .text
; rdi = prefijo, esi = formato, edx = bytes disponibles (al menos 24).
media_signature:
    cmp esi, PDF
    jne .gif
    cmp dword [rdi], "%PDF"
    jne .reject
    cmp byte [rdi + 4], '-'
    je .accept
    jmp .reject
.gif:
    cmp esi, GIF
    jne .tiff
    cmp dword [rdi], "GIF8"
    jne .reject
    cmp word [rdi + 4], "7a"
    je .accept
    cmp word [rdi + 4], "9a"
    je .accept
    jmp .reject
.tiff:
    cmp esi, TIFF
    jne .bmp
    cmp dword [rdi], 0x002a4949
    je .accept
    cmp dword [rdi], 0x2a004d4d
    je .accept
    jmp .reject
.bmp:
    cmp esi, BMP
    jne .jxl
    cmp word [rdi], "BM"
    je .accept
    jmp .reject
.jxl:
    cmp esi, JXL
    jne .ico
    cmp word [rdi], 0x0aff
    je .accept
    cmp dword [rdi], 0x0c000000
    jne .reject
    cmp dword [rdi + 4], "JXL "
    jne .reject
    cmp dword [rdi + 8], 0x0a870a0d
    je .accept
    jmp .reject
.ico:
    cmp esi, ICO
    jne .mov
    cmp dword [rdi], 0x00010000
    jne .reject
    cmp word [rdi + 4], 0
    jne .accept
    jmp .reject
.mov:
    cmp esi, QUICKTIME
    je .quicktime
    cmp esi, HEIF
    jne .mkv
    cmp dword [rdi + 4], "ftyp"
    jne .reject
    mov eax, [rdi + 8]
    cmp eax, "avif"
    je .accept
    cmp eax, "avis"
    je .accept
    cmp eax, "mif1"
    je .accept
    cmp eax, "heic"
    je .accept
    cmp eax, "heix"
    je .accept
    jmp .reject
.quicktime:
    mov eax, [rdi + 4]
    cmp eax, "ftyp"
    je .accept
    cmp eax, "moov"
    je .accept
    cmp eax, "mdat"
    je .accept
    cmp eax, "wide"
    je .accept
    jmp .reject
.mkv:
    cmp esi, MATROSKA
    jne .avi
    cmp dword [rdi], 0xa3df451a
    je .accept
    jmp .reject
.avi:
    cmp esi, AVI
    jne .ogg
    cmp dword [rdi], "RIFF"
    jne .reject
    cmp dword [rdi + 8], "AVI "
    je .accept
    jmp .reject
.ogg:
    cmp esi, OGG
    jne .mpeg
    cmp dword [rdi], "OggS"
    je .accept
    jmp .reject
.mpeg:
    cmp esi, MPEG
    jne .transport
    cmp dword [rdi], 0xba010000
    je .accept
    jmp .reject
.transport:
    cmp esi, MPEGTS
    jne .flv
    cmp edx, 389
    jb .reject
    cmp byte [rdi], 0x47
    jne .m2ts
    cmp byte [rdi + 188], 0x47
    jne .reject
    cmp byte [rdi + 376], 0x47
    je .accept
    jmp .reject
.m2ts:
    cmp byte [rdi + 4], 0x47
    jne .reject
    cmp byte [rdi + 196], 0x47
    jne .reject
    cmp byte [rdi + 388], 0x47
    je .accept
    jmp .reject
.flv:
    cmp esi, FLV
    jne .asf
    cmp dword [rdi], 0x01564c46
    je .accept
    jmp .reject
.asf:
    cmp esi, ASF
    jne .stills
    mov rax, 0x11cf668e75b22630
    cmp [rdi], rax
    jne .reject
    mov rax, 0x6cce6200aa00d9a6
    cmp [rdi + 8], rax
    jne .reject
.accept:
    mov eax, 1
    ret
.reject:
    xor eax, eax
    ret
.stills:
    cmp esi, SVG
    jne .psd
    ; SVGZ: gzip con deflate. librsvg lo descomprime dentro del aislamiento.
    cmp word [rdi], 0x8b1f
    jne .svg_text
    cmp byte [rdi + 2], 8
    je .accept
    jmp .reject
.svg_text:
    ; Texto XML: BOM UTF-8 opcional y espacios antes de «<».
    xor ecx, ecx
    cmp word [rdi], 0xbbef
    jne .svg_space
    cmp byte [rdi + 2], 0xbf
    jne .svg_space
    mov ecx, 3
.svg_space:
    cmp ecx, edx
    jae .reject
    movzx eax, byte [rdi + rcx]
    cmp al, '<'
    je .accept
    cmp al, ' '
    je .svg_next
    sub al, 9                       ; \t \n \v \f \r
    cmp al, 4
    ja .reject
.svg_next:
    inc ecx
    jmp .svg_space
.psd:
    cmp esi, PSD
    jne .j2k
    cmp dword [rdi], "8BPS"
    jne .reject
    cmp word [rdi + 4], 0x0100      ; versión 1; FFmpeg no lee PSB
    je .accept
    jmp .reject
.j2k:
    cmp esi, J2K
    jne .qoi
    cmp dword [rdi], 0x51ff4fff     ; flujo de código desnudo
    je .accept
    cmp dword [rdi], 0x0c000000
    jne .reject
    cmp dword [rdi + 4], "jP  "
    jne .reject
    cmp dword [rdi + 8], 0x0a870a0d
    je .accept
    jmp .reject
.qoi:
    cmp esi, QOI
    jne .dds
    cmp dword [rdi], "qoif"
    je .accept
    jmp .reject
.dds:
    cmp esi, DDS
    jne .exr
    cmp dword [rdi], "DDS "
    je .accept
    jmp .reject
.exr:
    cmp esi, EXR
    jne .hdr
    cmp dword [rdi], 0x01312f76
    je .accept
    jmp .reject
.hdr:
    cmp esi, HDR
    jne .netpbm
    mov rax, "#?RADIAN"             ; la misma firma que exige el visor
    cmp [rdi], rax
    jne .reject
    cmp word [rdi + 8], "CE"
    je .accept
    jmp .reject
.netpbm:
    ; PBM P1/P4, PGM P2/P5, PPM P3/P6 y PAM P7.
    cmp byte [rdi], 'P'
    jne .reject
    movzx eax, byte [rdi + 1]
    mov ecx, '1'
    mov r8d, '4'
    cmp esi, PBM
    je .netpbm_kind
    mov ecx, '2'
    mov r8d, '5'
    cmp esi, PGM
    je .netpbm_kind
    mov ecx, '3'
    mov r8d, '6'
    cmp esi, PPM
    je .netpbm_kind
    mov ecx, '7'
    mov r8d, '7'
    cmp esi, PAM
    jne .reject
.netpbm_kind:
    cmp eax, ecx
    je .accept
    cmp eax, r8d
    je .accept
    jmp .reject

; API interna: (fd abierto, formato, generación) -> eax = memfd PNG o -1,
; edx = bytes. El descriptor de entrada sigue perteneciendo al worker.
%define AV_STACK (((av_end - av_args) + 15) & ~15)
func external_thumb
    sub rsp, 64 + AV_STACK + 512
    mov ebx, edi
    mov r12d, esi
    mov r13, rdx
    lea rsi, [rsp + 64 + AV_STACK]
    mov edx, 512
    xor ecx, ecx
    ccall pread
    cmp rax, 24
    jl .fail
    mov edx, eax
    lea rdi, [rsp + 64 + AV_STACK]
    mov esi, r12d
    call media_signature
    test eax, eax
    jz .fail
    cmp r13, [epoch]
    jne .fail
    lea rdi, [sandbox_path]
    mov esi, 1                      ; X_OK
    ccall access
    test eax, eax
    jnz .fail
    lea rdi, [decoder_av]
    lea rax, [decoder_pdf]
    cmp r12d, PDF
    cmove rdi, rax
    mov esi, 1
    ccall access
    test eax, eax
    jnz .fail
    mov eax, 319                    ; memfd_create, sin ruta temporal
    lea rdi, [output_name]
    mov esi, 1                      ; MFD_CLOEXEC
    syscall
    test rax, rax
    js .fail
    mov r14d, eax
    lea rsi, [pdf_args]
    cmp r12d, PDF
    je .spawn
    lea rdi, [rsp + 64]
    lea rsi, [av_args]
    mov ecx, (av_end - av_args) / 8
    rep movsq
    lea rax, [demuxers]
    mov rax, [rax + r12 * 8]
    mov [rsp + 64 + (av_format - av_args)], rax
    lea rsi, [rsp + 64]
.spawn:
    lea rdi, [root_path]
    lea rdx, [media_env]
    mov ecx, 18                     ; DO_NOT_REAP_CHILD | STDERR_TO_DEV_NULL
    lea r8, [child_limits]
    xor r9d, r9d
    lea rax, [rsp + 40]             ; GPid
    mov [rsp], rax
    mov [rsp + 8], rbx              ; stdin: archivo regular comprobado
    mov [rsp + 16], r14             ; stdout: únicamente el PNG
    mov qword [rsp + 24], -1
    mov qword [rsp + 32], 0
    ccall g_spawn_async_with_fds
    test eax, eax
    jz .close
    mov r12d, [rsp + 40]
    ccall g_get_monotonic_time
    lea r15, [rax + DEADLINE_US]
.poll:
    mov edi, r12d
    lea rsi, [rsp + 44]
    mov edx, 1                      ; WNOHANG
    ccall waitpid
    test eax, eax
    js .interrupted
    jnz .finished
    cmp [epoch], r13
    jne .cancel
    ccall g_get_monotonic_time
    cmp rax, r15
    jae .cancel
    mov edi, 8000
    ccall g_usleep
    jmp .poll
.interrupted:
    ccall __errno_location
    cmp dword [rax], 4              ; EINTR
    je .poll
    jmp .close
.cancel:
    mov edi, r12d
    mov esi, 9                      ; SIGKILL, bwrap propaga al lector
    ccall kill
.reap:
    mov edi, r12d
    xor esi, esi
    xor edx, edx
    ccall waitpid
    test eax, eax
    jns .close
    ccall __errno_location
    cmp dword [rax], 4
    je .reap
    jmp .close
.finished:
    cmp dword [rsp + 44], 0
    jne .close
    cmp [epoch], r13
    jne .close
    mov edi, r14d
    xor esi, esi
    mov edx, 2                      ; SEEK_END
    ccall lseek
    cmp rax, THUMB_LIMIT
    ja .close
    cmp rax, 24
    jb .close
    mov ebx, eax
    mov edi, r14d
    xor esi, esi
    xor edx, edx                    ; SEEK_SET
    ccall lseek
    test rax, rax
    jnz .close
    mov eax, r14d
    mov edx, ebx
    jmp .done
.close:
    mov edi, r14d
    call close wrt ..plt
.fail:
    mov eax, -1
.done:
    add rsp, 64 + AV_STACK + 512
    finish

; Tras fork, solo llamadas al núcleo, sin malloc ni cerrojos de libc.
%macro restrict_resource 2
    mov eax, 160                    ; setrlimit
    mov edi, %1
    lea rsi, [%2]
    syscall
    test rax, rax
    js .failed
%endmacro
child_limits:
    mov eax, 157                    ; prctl(PR_SET_PDEATHSIG, SIGKILL)
    mov edi, 1
    mov esi, 9
    syscall
    test rax, rax
    js .failed
    restrict_resource 0, limit_cpu
    restrict_resource 1, limit_output
    restrict_resource 4, limit_core
    restrict_resource 9, limit_space
    ret
.failed:
    mov eax, 231                    ; exit_group
    mov edi, 125
    syscall
    ud2
%unmacro restrict_resource 2

section .note.GNU-stack noalloc noexec nowrite progbits
