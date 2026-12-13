; Faro · Exportación de archivos a otro cliente Wayland. NASM, Linux x86-64.
; SDL conserva el dispositivo de datos del portapapeles y de las entradas.
; Un wl_pointer de la misma conexión obtiene únicamente el serial del botón
; izquierdo sobre nuestra superficie. Nunca se fabrica ni se reutiliza.
%include "light.inc"

global drag_wl_init, drag_wl_start, drag_wl_tick, drag_wl_close
extern fm_window
extern wl_registry_interface, wl_seat_interface, wl_pointer_interface
extern wl_data_device_manager_interface, wl_data_source_interface, wl_data_device_interface

%define SEAT_VERSION    5           ; permite wl_seat.release
%define DND_VERSION     3           ; negociación explícita de acciones
%define LEFT_BUTTON     0x110
%define COPY_ONLY       1
%define MAX_URI_BYTES   (16 * 1024 * 1024)
%define MAX_SENDERS     4

section .rodata
prop_display: db 'SDL.window.wayland.display',0
prop_surface: db 'SDL.window.wayland.surface',0
seat_name:    db 'wl_seat',0
manager_name: db 'wl_data_device_manager',0
mime:         db 'text/uri-list',0
crlf:         db 13,10,0
writer_name:  db 'faro-uri',0
align 8
pipe_mask:    dq 1 << (13-1)        ; SIGPIPE

section .data.rel.ro
registry_ops: dq global_add, global_remove
seat_ops:     dq capabilities, ignore
pointer_ops:  dq pointer_enter, pointer_leave, ignore, pointer_button, ignore
              dq ignore, ignore, ignore, ignore
source_ops:   dq ignore, source_send, source_end, ignore, source_end, ignore

section .bss
alignb 8
display:       resq 1               ; prestado de SDL
origin:        resq 1               ; prestado de SDL
registry:      resq 1
seat:          resq 1
manager:       resq 1
pointer:       resq 1
source:        resq 1
payload:       resq 1               ; GBytes inmutable
expires:       resq 1
seat_id:       resd 1
manager_id:    resd 1
on_surface:    resd 1
pressed:       resd 1
press_serial:  resd 1
writers:       resd 1

section .text
ignore:
    ret

; Enlazar sin roundtrip adicional. SDL ya atiende la cola predeterminada.
; Mientras no lleguen las capacidades, el arrastre exterior queda inactivo.
func drag_wl_init
    cmp qword [registry], 0
    jne .ok
    mov rdi, [fm_window]
    ccall SDL_GetWindowProperties
    mov ebx, eax
    mov edi, ebx
    lea rsi, [prop_display]
    xor edx, edx
    ccall SDL_GetPointerProperty
    test rax, rax
    jz .fail
    mov [display], rax
    mov edi, ebx
    lea rsi, [prop_surface]
    xor edx, edx
    ccall SDL_GetPointerProperty
    test rax, rax
    jz .fail
    mov [origin], rax
    mov rdi, [display]
    ccall wl_proxy_get_version
    mov ecx, eax
    mov rdi, [display]
    mov esi, 1                      ; wl_display.get_registry
    mov rdx, [wl_registry_interface wrt ..got]
    xor r8d, r8d
    xor r9d, r9d
    xor eax, eax
    ccall wl_proxy_marshal_flags
    test rax, rax
    jz .fail
    mov [registry], rax
    mov rdi, rax
    lea rsi, [registry_ops]
    xor edx, edx
    ccall wl_proxy_add_listener
    test eax, eax
    jnz .fail
    mov rdi, [display]
    ccall wl_display_flush
.ok:
    mov eax, 1
    finish
.fail:
    call drag_wl_close
    xor eax, eax
    finish

; wl_registry.bind(name, interface->name, version, new_id)
; El cliente sólo sigue un asiento y su puntero físico.
func global_add
    mov rbx, rsi
    mov r12d, edx
    mov r13, rcx
    mov r14d, r8d
    mov rdi, r13
    lea rsi, [seat_name]
    ccall strcmp
    test eax, eax
    jnz .manager
    cmp qword [seat], 0
    jne .done
    cmp r14d, SEAT_VERSION
    jb .done
    mov r14d, SEAT_VERSION
    mov rdx, [wl_seat_interface wrt ..got]
    jmp .bind
.manager:
    cmp qword [manager], 0
    jne .done
    cmp r14d, DND_VERSION
    jb .done
    mov rdi, r13
    lea rsi, [manager_name]
    ccall strcmp
    test eax, eax
    jnz .done
    mov r14d, DND_VERSION
    mov rdx, [wl_data_device_manager_interface wrt ..got]
.bind:
    mov rdi, rbx
    xor esi, esi
    mov ecx, r14d
    xor r8d, r8d
    mov r9d, r12d
    mov [rsp], r13
    mov [rsp+8], r14
    mov qword [rsp+16], 0
    xor eax, eax
    ccall wl_proxy_marshal_flags
    test rax, rax
    jz .done
    cmp r14d, SEAT_VERSION
    je .seat
    mov [manager], rax
    mov [manager_id], r12d
    jmp .done
.seat:
    mov [seat], rax
    mov [seat_id], r12d
    mov rdi, rax
    lea rsi, [seat_ops]
    xor edx, edx
    ccall wl_proxy_add_listener
    test eax, eax
    jz .done
    call release_seat
.done:
    finish

global_remove:
    cmp edx, [seat_id]
    je release_seat
    cmp edx, [manager_id]
    je release_manager
    ret

func capabilities
    cmp rsi, [seat]
    jne .done
    test edx, 1                     ; WL_SEAT_CAPABILITY_POINTER
    jz .detach
    cmp qword [pointer], 0
    jne .done
    mov rdi, rsi
    xor esi, esi                    ; wl_seat.get_pointer
    mov rdx, [wl_pointer_interface wrt ..got]
    mov ecx, SEAT_VERSION
    xor r8d, r8d
    xor r9d, r9d
    xor eax, eax
    ccall wl_proxy_marshal_flags
    test rax, rax
    jz .done
    mov [pointer], rax
    mov rdi, rax
    lea rsi, [pointer_ops]
    xor edx, edx
    ccall wl_proxy_add_listener
    test eax, eax
    jz .done
.detach:
    call release_pointer
.done:
    finish

pointer_enter:
    xor eax, eax
    cmp rcx, [origin]
    sete al
    mov [on_surface], eax
    mov dword [pressed], 0
    ret

pointer_leave:
    mov dword [on_surface], 0
    mov dword [pressed], 0
    ret

pointer_button:
    cmp r8d, LEFT_BUTTON
    jne .done
    mov dword [pressed], 0
    cmp r9d, 1                      ; WL_POINTER_BUTTON_STATE_PRESSED
    jne .done
    cmp dword [on_surface], 0
    je .done
    mov [press_serial], edx
    mov dword [pressed], 1
.done:
    ret

; El fd lo suministra el destinatario en wl_data_source.send. Un lector
; lento o ausente no debe congelar la ventana. Cada envío posee una referencia
; a los bytes incluso si el compositor ya ha enviado dnd_finished.
struc Send
    .data: resq 1
    .fd:   resd 1
    .pad:  resd 1
endstruc

func source_send
    mov ebx, ecx
    cmp rsi, [source]
    jne .close
    cmp dword [writers], MAX_SENDERS
    jae .close
    mov rdi, rdx
    lea rsi, [mime]
    ccall strcmp
    test eax, eax
    jnz .close
    mov edi, Send_size
    ccall g_malloc
    mov r12, rax
    mov [r12+Send.fd], ebx
    mov rdi, [payload]
    ccall g_bytes_ref
    mov [r12+Send.data], rax
    lock inc dword [writers]
    lea rdi, [writer_name]
    lea rsi, [send_thread]
    mov rdx, r12
    xor ecx, ecx
    ccall g_thread_try_new
    test rax, rax
    jz .failed
    mov rdi, rax
    ccall g_thread_unref
    jmp .done
.failed:
    mov rdi, r12
    call free_send
    jmp .done
.close:
    mov edi, ebx
    ccall close
.done:
    finish

func free_send
    mov rbx, rdi
    mov edi, [rbx+Send.fd]
    ccall close
    mov rdi, [rbx+Send.data]
    ccall g_bytes_unref
    mov rdi, rbx
    ccall g_free
    lock dec dword [writers]
    finish

func send_thread
    mov rbx, rdi
    ; Este hilo es de un único uso. Bloquear SIGPIPE sólo aquí protege del
    ; receptor que cierra la tubería antes de tiempo, sin tocar SDL ni GIO.
    mov eax, 14                     ; rt_sigprocmask(SIG_BLOCK, &mask, 0, 8)
    xor edi, edi
    lea rsi, [pipe_mask]
    xor edx, edx
    mov r10d, 8
    syscall
    test rax, rax
    jnz .done
    mov edi, [rbx+Send.fd]
    mov [rsp], edi                  ; pollfd
    mov dword [rsp+4], 4            ; POLLOUT
    mov esi, 3                      ; F_GETFL
    xor eax, eax
    ccall fcntl
    test eax, eax
    js .done
    mov edx, eax
    or edx, 0x800                   ; O_NONBLOCK
    mov esi, 4                      ; F_SETFL
    mov edi, [rbx+Send.fd]
    xor eax, eax
    ccall fcntl
    test eax, eax
    jnz .done
    mov rdi, [rbx+Send.data]
    lea rsi, [rsp+8]
    ccall g_bytes_get_data
    mov r12, rax
    mov r13, [rsp+8]
    ccall g_get_monotonic_time
    lea r14, [rax+15000000]
.loop:
    ccall g_get_monotonic_time
    cmp rax, r14
    jae .done
    mov eax, 1                      ; write sin el bloqueo de una tubería llena
    mov edi, [rbx+Send.fd]
    mov rsi, r12
    mov rdx, r13
    syscall
    test rax, rax
    jg .written
    cmp rax, -4                     ; EINTR
    je .loop
    cmp rax, -11                    ; EAGAIN
    jne .done
    mov rdi, rsp
    mov esi, 1
    mov edx, 500
    ccall poll
    test eax, eax
    js .done
    test word [rsp+6], 0x38         ; POLLERR | POLLHUP | POLLNVAL
    jnz .done
    jmp .loop
.written:
    add r12, rax
    sub r13, rax
    jnz .loop
.done:
    mov rdi, rbx
    call free_send
    xor eax, eax
    finish

; Se construye la lista completa antes de anunciarla. No se interpretan como
; texto visible los bytes nativos de las rutas ni se publican lotes parciales.
func encode_paths
    mov rbx, rdi
    mov r13d, [rbx+8]               ; GPtrArray.len
    mov rbx, [rbx]
    test r13d, r13d
    jz .bad
    xor edi, edi
    ccall g_string_new
    mov r12, rax
.next:
    mov rdi, [rbx]
    test rdi, rdi
    jz .fail
    cmp byte [rdi], '/'
    jne .fail
    xor esi, esi
    xor edx, edx
    ccall g_filename_to_uri
    test rax, rax
    jz .fail
    mov r14, rax
    mov rdi, r12
    mov rsi, rax
    ccall g_string_append
    mov rdi, r14
    ccall g_free
    mov rdi, r12
    lea rsi, [crlf]
    ccall g_string_append
    cmp qword [r12+8], MAX_URI_BYTES
    ja .fail
    add rbx, 8
    dec r13d
    jnz .next
    mov rdi, r12
    ccall g_string_free_to_bytes
    finish
.fail:
    mov rdi, r12
    mov esi, 1
    ccall g_string_free
.bad:
    xor eax, eax
    finish

; int drag_wl_start(GPtrArray *paths prestado). Un 1 certifica el envío de
; la petición, no la acción de la aplicación receptora sobre el contenido.
func drag_wl_start
    test rdi, rdi
    jz .fail
    cmp dword [on_surface], 0
    je .fail
    cmp qword [manager], 0
    je .fail
    cmp qword [seat], 0
    je .fail
    xor eax, eax
    xchg eax, [pressed]
    test eax, eax
    jz .fail
    mov r12d, [press_serial]
    call encode_paths
    test rax, rax
    jz .fail
    mov rbx, rax
    ; Una pulsación física nueva puede reemplazar una petición ignorada.
    call release_source
    mov [payload], rbx
    mov rdi, [manager]
    xor esi, esi                    ; wl_data_device_manager.create_data_source
    mov rdx, [wl_data_source_interface wrt ..got]
    mov ecx, DND_VERSION
    xor r8d, r8d
    xor r9d, r9d
    xor eax, eax
    ccall wl_proxy_marshal_flags
    test rax, rax
    jz .discard
    mov [source], rax
    mov rdi, rax
    lea rsi, [source_ops]
    xor edx, edx
    ccall wl_proxy_add_listener
    test eax, eax
    jnz .discard
    mov rdi, [source]
    xor esi, esi                    ; wl_data_source.offer
    xor edx, edx
    mov ecx, DND_VERSION
    xor r8d, r8d
    lea r9, [mime]
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov rdi, [source]
    mov esi, 2                      ; wl_data_source.set_actions
    xor edx, edx
    mov ecx, DND_VERSION
    xor r8d, r8d
    mov r9d, COPY_ONLY
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov rdi, [manager]
    mov esi, 1                      ; wl_data_device_manager.get_data_device
    mov rdx, [wl_data_device_interface wrt ..got]
    mov ecx, DND_VERSION
    xor r8d, r8d
    xor r9d, r9d
    mov rax, [seat]
    mov [rsp], rax
    xor eax, eax
    ccall wl_proxy_marshal_flags
    test rax, rax
    jz .discard
    mov rbx, rax
    mov rdi, rbx
    xor esi, esi                    ; wl_data_device.start_drag
    xor edx, edx
    mov ecx, DND_VERSION
    xor r8d, r8d
    mov r9, [source]
    mov rax, [origin]
    mov [rsp], rax
    mov qword [rsp+8], 0            ; icono opcional
    mov [rsp+16], r12
    xor eax, eax
    ccall wl_proxy_marshal_flags
    ; El dispositivo es temporal y la fuente sigue viva. El único receptor
    ; permanente del portapapeles y de las ofertas entrantes sigue siendo SDL.
    mov rdi, rbx
    mov esi, 2                      ; wl_data_device.release
    xor edx, edx
    mov ecx, DND_VERSION
    mov r8d, 1
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov rdi, [display]
    ccall wl_display_flush
    test eax, eax
    jns .started
    ccall __errno_location
    cmp dword [rax], 11             ; EAGAIN, se vaciará al esperar eventos
    jne .discard
.started:
    ccall SDL_GetTicks
    add rax, 120000
    mov [expires], rax
    mov eax, 1
    finish
.discard:
    call release_source
.fail:
    xor eax, eax
    finish

func drag_wl_tick
    cmp qword [source], 0
    je .done
    ccall SDL_GetTicks
    cmp rax, [expires]
    jb .done
    call release_source
.done:
    finish

; En cancelled y dnd_finished se libera la oferta. Ni siquiera en éxito
; se elimina o mueve un archivo del origen.
source_end:
    cmp rsi, [source]
    jne ignore
func release_source
    xor edi, edi
    xchg rdi, [source]
    test rdi, rdi
    jz .bytes
    mov esi, 1                      ; wl_data_source.destroy
    xor edx, edx
    mov ecx, DND_VERSION
    mov r8d, 1
    xor eax, eax
    ccall wl_proxy_marshal_flags
.bytes:
    xor edi, edi
    xchg rdi, [payload]
    test rdi, rdi
    jz .done
    ccall g_bytes_unref
.done:
    finish

func release_pointer
    call pointer_leave
    xor edi, edi
    xchg rdi, [pointer]
    test rdi, rdi
    jz .done
    mov esi, 1                      ; wl_pointer.release
    xor edx, edx
    mov ecx, SEAT_VERSION
    mov r8d, 1
    xor eax, eax
    ccall wl_proxy_marshal_flags
.done:
    finish

func release_seat
    call release_pointer
    mov dword [seat_id], 0
    xor edi, edi
    xchg rdi, [seat]
    test rdi, rdi
    jz .done
    mov esi, 3                      ; wl_seat.release
    xor edx, edx
    mov ecx, SEAT_VERSION
    mov r8d, 1
    xor eax, eax
    ccall wl_proxy_marshal_flags
.done:
    finish

func release_manager
    mov dword [manager_id], 0
    xor edi, edi
    xchg rdi, [manager]
    test rdi, rdi
    jz .done
    ccall wl_proxy_destroy
.done:
    finish

func drag_wl_close
    xor edi, edi
    xchg rdi, [registry]
    test rdi, rdi
    jz .devices
    ccall wl_proxy_destroy
.devices:
    call release_source
    call release_seat
    call release_manager
    mov qword [origin], 0
    mov qword [display], 0
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
