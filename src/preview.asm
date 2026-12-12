; Faro | miniaturas y vista rápida. NASM, ABI SysV AMD64 para Linux.
;
; Solo el hilo de GTK toca widgets y la cola. Cada GtkImage posee la solicitud
; activa vía qdata. Reutilizar o destruir la celda descarta su trabajo pendiente
; y desvincula el que ya esté leyendo. GTask entrega el resultado en el contexto
; original y mantiene vivos como máximo dos trabajos fuera de la cola.

bits 64
default rel
global faro_preview_bind, faro_preview_clear

extern g_file_info_get_file_type, g_file_info_get_is_symlink, g_file_info_get_size
extern g_file_info_get_content_type, g_file_info_get_attribute_string
extern g_file_info_get_attribute_object, g_file_get_path
extern g_object_ref, g_object_unref, g_object_set_data, g_object_set_data_full
extern g_object_steal_data, g_malloc0, g_try_malloc, g_free, g_str_has_prefix
extern g_utf8_validate, g_strndup
extern g_queue_push_head_link, g_queue_push_tail_link, g_queue_pop_head_link, g_queue_unlink
extern g_task_new, g_task_run_in_thread, g_task_set_task_data, g_task_return_boolean
extern g_mutex_lock, g_mutex_unlock
extern open, fstat, read, close
extern g_memory_input_stream_new_from_data
extern gdk_pixbuf_new_from_stream_at_scale, gdk_pixbuf_apply_embedded_orientation
extern gdk_pixbuf_get_width, gdk_pixbuf_get_height
extern gdk_texture_new_for_pixbuf, gtk_image_set_from_paintable
extern gtk_widget_set_visible, gtk_label_set_text

%define MAX_WORKERS 2
%define MAX_PENDING 512
%define MAX_BYTES   (24 * 1024 * 1024)
%define MAX_PIXELS  36000000
%define MAX_SIDE    16384
%define PROBE       131072
%define SAMPLE      1024
%define LINES       12
%define CACHE_COUNT 128
%define CACHE_SIDE  96

struc job
    .link:       resq 3             ; GList integrado, no se libera por separado
    .image:      resq 1             ; préstamo ligado a qdata, nunca usado como widget en worker
    .label:      resq 1             ; referencia fuerte solo para el inspector
    .path:       resq 1
    .pixbuf:     resq 1
    .text:       resq 1
    .size:       resd 1
    .started:    resd 1
    .picture:    resd 1
endstruc

; Solo las miniaturas pequeñas de la cuadrícula. La clave corresponde al
; descriptor abierto, nunca a la cadena de la ruta ni a la posición de la fila.
struc thumb
    .dev:       resq 1
    .ino:       resq 1
    .bytes:     resq 1
    .mtime:     resq 2
    .ctime:     resq 2
    .px:        resq 1
    .pixbuf:    resq 1
endstruc

section .rodata
key:            db 'faro-preview-request', 0
file_key:       db 'standard::file', 0
fast_key:       db 'standard::fast-content-type', 0
image_prefix:   db 'image/', 0

section .bss
align 8
pending:        resq 3              ; GQueue, inicializador vacío
active:         resd 1
next_slot:      resd 1
cache_mutex:    resq 1
cache:          resb thumb_size * CACHE_COUNT

section .text

; void faro_preview_clear(GtkImage *image)
; El llamador conserva el control del icono y del texto de reserva.
faro_preview_clear:
    test rdi, rdi
    jz .done
    lea rsi, [key]
    xor edx, edx
    jmp g_object_set_data wrt ..plt
.done:
    ret

; void faro_preview_bind(GtkImage *image, GFileInfo *info, int px, GtkLabel *text_or_null)
faro_preview_bind:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi
    mov r13, rsi
    mov r14d, edx
    mov r15, rcx
    call faro_preview_clear
    test r12, r12
    jz .done
    test r13, r13
    jz .done
    cmp r14d, 1
    jl .done
    cmp r14d, 512
    jg .done
    test r15, r15
    jnz .check
    cmp dword [pending + 16], MAX_PENDING
    jae .done
.check:
    mov rdi, r13
    call g_file_info_get_file_type wrt ..plt
    cmp eax, 1                      ; G_FILE_TYPE_REGULAR
    jne .done
    mov rdi, r13
    call g_file_info_get_is_symlink wrt ..plt
    test eax, eax
    jnz .done
    mov rdi, r13
    call g_file_info_get_content_type wrt ..plt
    test rax, rax
    jnz .mime
    mov rdi, r13
    lea rsi, [fast_key]
    call g_file_info_get_attribute_string wrt ..plt
    test rax, rax
    jz .plain
.mime:
    mov rdi, rax
    lea rsi, [image_prefix]
    call g_str_has_prefix wrt ..plt
    test eax, eax
    jz .plain
    mov rdi, r13
    call g_file_info_get_size wrt ..plt
    cmp rax, MAX_BYTES
    ja .done
    mov ebx, 1
    jmp .prepare
.plain:
    ; Para texto sin extensión o código se comprueba una muestra en el worker.
    test r15, r15
    jz .done
    xor ebx, ebx
.prepare:
    mov rdi, r13
    lea rsi, [file_key]
    call g_file_info_get_attribute_object wrt ..plt
    test rax, rax
    jz .done
    mov rdi, rax
    call g_file_get_path wrt ..plt
    test rax, rax
    jz .done                        ; no se abren URI remotas
    mov r13, rax
    mov edi, job_size
    call g_malloc0 wrt ..plt
    mov [rax + job.picture], ebx
    mov rbx, rax
    mov [rbx + job.image], r12
    mov [rbx + job.path], r13
    mov [rbx + job.size], r14d
    test r15, r15
    jz .queue
    mov rdi, r15
    call g_object_ref wrt ..plt
    mov [rbx + job.label], rax
.queue:
    mov rdi, r12
    lea rsi, [key]
    mov rdx, rbx
    lea rcx, [invalidate]
    call g_object_set_data_full wrt ..plt
    lea rdi, [pending]
    mov rsi, rbx
    test r15, r15
    jz .grid
    call g_queue_push_head_link wrt ..plt     ; prioridad a la selección
    jmp .run
.grid:
    call g_queue_push_tail_link wrt ..plt
.run:
    call dispatch
.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; GDestroyNotify del GtkImage. Una escritura alineada a .image basta en x86-64.
; Si el worker está en marcha, solo la continuación de GTask liberará el trabajo.
invalidate:
    mov qword [rdi + job.image], 0
    cmp dword [rdi + job.started], 0
    jne .done
    push rdi
    mov rsi, rdi
    lea rdi, [pending]
    call g_queue_unlink wrt ..plt
    pop rdi
    jmp release
.done:
    ret

dispatch:
    push rbx
.next:
    cmp dword [active], MAX_WORKERS
    jae .done
    lea rdi, [pending]
    call g_queue_pop_head_link wrt ..plt
    test rax, rax
    jz .done
    mov rbx, rax
    mov dword [rbx + job.started], 1
    inc dword [active]
    xor edi, edi
    xor esi, esi
    lea rdx, [finish]
    mov rcx, rbx
    call g_task_new wrt ..plt
    mov rdi, rax
    mov rsi, rbx
    mov rbx, rax
    xor edx, edx
    call g_task_set_task_data wrt ..plt
    mov rdi, rbx
    lea rsi, [worker]
    call g_task_run_in_thread wrt ..plt
    mov rdi, rbx
    call g_object_unref wrt ..plt
    jmp .next
.done:
    pop rbx
    ret

; GAsyncReadyCallback. La invalidación puede ocurrir incluso en una notificación
; síncrona del widget, por eso se vuelve a comprobar .image antes de cada cambio.
finish:
    push rbx
    push r12
    push r13
    mov rbx, rdx
    cmp qword [rbx + job.image], 0
    je .dispose
    mov rdi, [rbx + job.pixbuf]
    test rdi, rdi
    jz .text
    call gdk_texture_new_for_pixbuf wrt ..plt
    mov r12, rax
    mov rdi, [rbx + job.image]
    mov rsi, r12
    call gtk_image_set_from_paintable wrt ..plt
    mov rdi, r12
    call g_object_unref wrt ..plt
    jmp .detach
.text:
    mov rsi, [rbx + job.text]
    test rsi, rsi
    jz .detach
    mov rdi, [rbx + job.label]
    call gtk_label_set_text wrt ..plt
    cmp qword [rbx + job.image], 0
    je .dispose
    mov rdi, [rbx + job.label]
    mov esi, 1
    call gtk_widget_set_visible wrt ..plt
    mov rdi, [rbx + job.image]
    test rdi, rdi
    jz .dispose
    xor esi, esi
    call gtk_widget_set_visible wrt ..plt
.detach:
    mov rdi, [rbx + job.image]
    test rdi, rdi
    jz .dispose
    lea rsi, [key]
    call g_object_steal_data wrt ..plt
.dispose:
    mov rdi, rbx
    call release
    dec dword [active]
    pop r13
    pop r12
    pop rbx
    jmp dispatch

release:
    push rbx
    mov rbx, rdi
    mov rdi, [rbx + job.label]
    test rdi, rdi
    jz .pixbuf
    call g_object_unref wrt ..plt
.pixbuf:
    mov rdi, [rbx + job.pixbuf]
    test rdi, rdi
    jz .buffers
    call g_object_unref wrt ..plt
.buffers:
    mov rdi, [rbx + job.path]
    call g_free wrt ..plt
    mov rdi, [rbx + job.text]
    call g_free wrt ..plt
    mov rdi, rbx
    pop rbx
    jmp g_free wrt ..plt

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
    cmp qword [rbx + job.image], 0
    je .done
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
    cmp dword [rbx + job.picture], 0
    je .read_text
    cmp r14, MAX_BYTES
    ja .close
    cmp r14, 24
    jb .close
    mov rdi, rsp
    call cached
    test rax, rax
    jz .load
    mov [rbx + job.pixbuf], rax
    jmp .close
.load:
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
    cmp qword [rbx + job.image], 0
    je .free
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
    mov [rbx + job.pixbuf], rax
    mov rdi, [rsp + 144]
    call g_object_unref wrt ..plt
    mov rdi, rsp
    call remember
.free:
    mov rdi, r15
    call g_free wrt ..plt
    jmp .close
.read_text:
    mov edi, r13d
    mov rsi, r14
    call text_sample
    mov [rbx + job.text], rax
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

; Ambas funciones se ejecutan en los workers, con rbx = job y rdi = stat.
; El mutex solo cubre el intercambio de referencias, jamás la decodificación.
cached:
    cmp dword [rbx + job.size], CACHE_SIDE
    ja .miss
    push r12
    mov r12, rdi
    lea rdi, [cache_mutex]
    call g_mutex_lock wrt ..plt
    lea rsi, [cache]
    mov ecx, CACHE_COUNT
.scan:
    mov eax, [rbx + job.size]
    cmp [rsi + thumb.px], eax
    jne .next
    mov rax, [r12 + 8]
    cmp rax, [rsi + thumb.ino]
    jne .next
    mov rax, [r12]
    cmp rax, [rsi + thumb.dev]
    jne .next
    mov rax, [r12 + 48]
    cmp rax, [rsi + thumb.bytes]
    jne .next
    mov rax, [r12 + 88]
    cmp rax, [rsi + thumb.mtime]
    jne .next
    mov rax, [r12 + 96]
    cmp rax, [rsi + thumb.mtime + 8]
    jne .next
    mov rax, [r12 + 104]
    cmp rax, [rsi + thumb.ctime]
    jne .next
    mov rax, [r12 + 112]
    cmp rax, [rsi + thumb.ctime + 8]
    jne .next
    mov rdi, [rsi + thumb.pixbuf]
    call g_object_ref wrt ..plt
    mov r12, rax
    jmp .unlock
.next:
    add rsi, thumb_size
    dec ecx
    jnz .scan
    xor r12d, r12d
.unlock:
    lea rdi, [cache_mutex]
    call g_mutex_unlock wrt ..plt
    mov rax, r12
    pop r12
    ret
.miss:
    xor eax, eax
    ret

remember:
    cmp dword [rbx + job.size], CACHE_SIDE
    ja .done
    cmp qword [rbx + job.pixbuf], 0
    je .done
    push r12
    mov r12, rdi
    mov rdi, [rbx + job.pixbuf]
    call gdk_pixbuf_get_width wrt ..plt
    cmp eax, CACHE_SIDE
    ja .skip
    mov rdi, [rbx + job.pixbuf]
    call gdk_pixbuf_get_height wrt ..plt
    cmp eax, CACHE_SIDE
    ja .skip
    lea rdi, [cache_mutex]
    call g_mutex_lock wrt ..plt
    mov rdi, [rbx + job.pixbuf]
    call g_object_ref wrt ..plt
    mov ecx, [next_slot]
    inc dword [next_slot]
    and dword [next_slot], CACHE_COUNT - 1
    imul ecx, thumb_size
    lea rsi, [cache]
    add rsi, rcx
    mov rdx, [rsi + thumb.pixbuf]
    mov [rsi + thumb.pixbuf], rax
    mov eax, [rbx + job.size]
    mov [rsi + thumb.px], eax
    movdqu xmm0, [r12]
    movdqu [rsi + thumb.dev], xmm0   ; dev e ino
    mov rax, [r12 + 48]
    mov [rsi + thumb.bytes], rax
    movdqu xmm0, [r12 + 88]
    movdqu [rsi + thumb.mtime], xmm0
    movdqu xmm0, [r12 + 104]
    movdqu [rsi + thumb.ctime], xmm0
    mov r12, rdx
    lea rdi, [cache_mutex]
    call g_mutex_unlock wrt ..plt
    test r12, r12
    jz .skip
    mov rdi, r12
    call g_object_unref wrt ..plt
.skip:
    pop r12
.done:
    ret

; Lee una cantidad acotada comprobando si la celda sigue vinculada. rbx = job.
read_exact:
    push r12
    push r13
    push r14
    mov r12d, edi
    mov r13, rsi
    mov r14d, edx
.next:
    cmp qword [rbx + job.image], 0
    je .fail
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
