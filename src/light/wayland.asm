; Faro · Presentación por memoria compartida para el backend Wayland de SDL3.
; SDL conserva el wl_display, el rol xdg_toplevel, la escala y el viewport.
; Sólo creamos wl_shm y hasta dos wl_buffer, bajo el hilo de eventos de SDL.
; Protocolo y firmas de wl_proxy_marshal_flags: wayland-client-protocol.h.
%include "light.inc"
global wl_init, wl_acquire, wl_present, wl_shutdown, wl_needs_controls
extern fm_window
extern wl_registry_interface, wl_shm_interface, wl_shm_pool_interface
extern wl_buffer_interface, wl_callback_interface

; El prefijo hasta pixels permite que el dibujo lo trate como la descripción
; de una superficie SDL3. No se pasa este objeto a ninguna función de SDL.
struc Frame
    .flags:   resd 1
    .format:  resd 1
    .width:   resd 1
    .height:  resd 1
    .pitch:   resd 1
    .busy:    resd 1
    .pixels:  resq 1
    .length:  resq 1
    .buffer:  resq 1
endstruc
%define XRGB8888        0x16161804   ; SDL_PIXELFORMAT_XRGB8888, B G R X
%define SHM_XRGB8888    1
%define DESTROY         1
%define EAGAIN          11

section .rodata
key_display: db "SDL.window.wayland.display",0
key_surface: db "SDL.window.wayland.surface",0
shm_name:    db "wl_shm",0
decor_name:  db "zxdg_decoration_manager_v1",0
fd_name:     db "faro",0
msg error_init, "Wayland no proporcionó una superficie y memoria compartida."
msg error_map, "No se pudo reservar el búfer de dibujo de Wayland."
msg error_link, "Se perdió la conexión con el compositor Wayland."
align 8
interval:    dq 0, 25000000         ; 25 ms, sólo al descubrir los servicios

section .data.rel.ro
registry_listener: dq registry_global, ignore
sync_listener:     dq registry_done
buffer_listener:   dq buffer_released
format_listener:   dq ignore

section .bss
alignb 8
display:    resq 1
surface:    resq 1
shm:        resq 1
acquired:   resq 1
dimensions: resq 1                   ; width y height físicos del último dibujo
frames:     resb 2*Frame_size
version:    resd 1
synced:     resd 1
has_decor:  resd 1
wl_needs_controls: resd 1

section .text
; No se solicita una versión mayor de wl_shm de la que usa este cliente.
; La cola de eventos es la predeterminada, que ya procesa SDL.
func registry_global
    mov rbx, rsi
    mov r12d, edx
    mov r13, rcx
    mov rdi, rcx
    lea rsi, [decor_name]
    ccall strcmp
    test eax, eax
    jnz .check_shm
    mov dword [has_decor], 1
    jmp .done
.check_shm:
    cmp qword [shm], 0
    jne .done
    mov rdi, r13
    lea rsi, [shm_name]
    ccall strcmp
    test eax, eax
    jnz .done
    mov rdi, rbx
    xor esi, esi                     ; wl_registry.bind
    mov rdx, [wl_shm_interface wrt ..got]
    mov ecx, 1
    xor r8d, r8d
    mov r9d, r12d
    mov rax, [rdx]
    mov [rsp], rax
    mov qword [rsp+8], 1
    mov qword [rsp+16], 0
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov [shm], rax
    test rax, rax
    jz .done
    mov rdi, rax
    lea rsi, [format_listener]
    xor edx, edx
    ccall wl_proxy_add_listener
.done:
    finish

ignore:
    ret

registry_done:
    mov dword [synced], 1
    ret

buffer_released:
    cmp rsi, [rdi+Frame.buffer]
    jne .done
    mov dword [rdi+Frame.busy], 0
    ; El primer configure puede reducir una ventana HiDPI en muchos MiB.
    ; Recuperar esa memoria incluso si el usuario no mueve el ratón.
    mov rax, [rdi+Frame.width]
    cmp rax, [dimensions]
    jne discard
.done:
    ret

func wl_init
    mov dword [synced], 0
    mov dword [has_decor], 0
    mov dword [wl_needs_controls], 0
    mov rdi, [fm_window]
    ccall SDL_GetWindowProperties
    mov ebx, eax
    mov edi, ebx
    lea rsi, [key_display]
    xor edx, edx
    ccall SDL_GetPointerProperty
    test rax, rax
    jz .fail
    mov [display], rax
    mov edi, ebx
    lea rsi, [key_surface]
    xor edx, edx
    ccall SDL_GetPointerProperty
    test rax, rax
    jz .fail
    mov [surface], rax
    mov rdi, rax
    ccall wl_proxy_get_version
    mov [version], eax
    mov rdi, [display]
    ccall wl_proxy_get_version
    mov r14d, eax
    mov ecx, eax
    mov rdi, [display]
    mov esi, 1                       ; wl_display.get_registry
    mov rdx, [wl_registry_interface wrt ..got]
    xor r8d, r8d
    xor r9d, r9d
    xor eax, eax
    ccall wl_proxy_marshal_flags
    test rax, rax
    jz .fail
    mov rbx, rax
    xor r13d, r13d
    mov rdi, rax
    lea rsi, [registry_listener]
    xor edx, edx
    ccall wl_proxy_add_listener
    test eax, eax
    jnz .destroy
    ; La presencia de wl_shm no marca el fin de los anuncios. Un callback
    ; sync en la misma cola certifica que se recibió el registro inicial.
    mov rdi, [display]
    xor esi, esi                     ; wl_display.sync
    mov rdx, [wl_callback_interface wrt ..got]
    mov ecx, r14d
    xor r8d, r8d
    xor r9d, r9d
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov r13, rax
    test rax, rax
    jz .destroy
    mov rdi, r13
    lea rsi, [sync_listener]
    xor edx, edx
    ccall wl_proxy_add_listener
    test eax, eax
    jnz .destroy
    ccall SDL_GetTicks
    lea r12, [rax+2000]
.wait:
    mov rdi, [display]
    lea rsi, [interval]
    ccall wl_display_dispatch_timeout
    test eax, eax
    js .destroy
    cmp dword [synced], 0
    jne .destroy
    ccall SDL_GetTicks
    cmp rax, r12
    jb .wait
.destroy:
    test r13, r13
    jz .registry
    mov rdi, r13
    ccall wl_proxy_destroy
.registry:
    mov rdi, rbx
    ccall wl_proxy_destroy
    cmp dword [synced], 0
    je .fail
    cmp qword [shm], 0
    je .fail
    mov eax, 1
    sub eax, [has_decor]
    mov [wl_needs_controls], eax
    mov eax, 1
    finish
.fail:
    call wl_shutdown
    ltr rdi, error_init
    xor eax, eax
    ccall SDL_SetError
    xor eax, eax
    finish

; No se toca la memoria de un búfer enviado hasta recibir wl_buffer.release.
; Al salir sólo se desmapea la copia del proceso. El compositor conserva su
; propio descriptor y no se vuelve a escribir el almacenamiento.
func discard
    mov rbx, rdi
    xor edi, edi
    xchg rdi, [rbx+Frame.buffer]
    test rdi, rdi
    jz .unmap
    xor esi, esi                     ; wl_buffer.destroy
    xor edx, edx
    mov ecx, 1
    mov r8d, DESTROY
    xor eax, eax
    ccall wl_proxy_marshal_flags
.unmap:
    xor edi, edi
    xchg rdi, [rbx+Frame.pixels]
    test rdi, rdi
    jz .done
    mov rsi, [rbx+Frame.length]
    ccall munmap
.done:
    mov dword [rbx+Frame.busy], 0
    finish

; rdi = slot libre, esi = anchura física, edx = altura física.
func allocate
    mov rbx, rdi
    mov [rbx+Frame.width], esi
    mov [rbx+Frame.height], edx
    mov dword [rbx+Frame.format], XRGB8888
    lea eax, [rsi*4]
    mov [rbx+Frame.pitch], eax
    imul rax, rdx
    cmp rax, 0x7fffffff              ; wl_shm usa longitudes int32_t
    ja .failed
    mov [rbx+Frame.length], rax
    lea rdi, [fd_name]
    mov esi, 1                       ; MFD_CLOEXEC
    ccall memfd_create
    test eax, eax
    js .failed
    mov r12d, eax
    mov edi, eax
    mov rsi, [rbx+Frame.length]
    ccall ftruncate
    test eax, eax
    jnz .close_failed
    xor edi, edi
    mov rsi, [rbx+Frame.length]
    mov edx, 3                       ; PROT_READ | PROT_WRITE
    mov ecx, 1                       ; MAP_SHARED
    mov r8d, r12d
    xor r9d, r9d
    ccall mmap
    cmp rax, -1
    je .close_failed
    mov [rbx+Frame.pixels], rax
    mov rdi, [shm]
    xor esi, esi                     ; wl_shm.create_pool
    mov rdx, [wl_shm_pool_interface wrt ..got]
    mov ecx, 1
    xor r8d, r8d
    xor r9d, r9d
    mov [rsp], r12
    mov rax, [rbx+Frame.length]
    mov [rsp+8], rax
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov r13, rax
    mov edi, r12d
    ccall close
    test r13, r13
    jz .failed
    mov rdi, r13
    xor esi, esi                     ; wl_shm_pool.create_buffer
    mov rdx, [wl_buffer_interface wrt ..got]
    mov ecx, 1
    xor r8d, r8d
    xor r9d, r9d
    mov qword [rsp], 0               ; offset
    mov eax, [rbx+Frame.width]
    mov [rsp+8], rax
    mov eax, [rbx+Frame.height]
    mov [rsp+16], rax
    mov eax, [rbx+Frame.pitch]
    mov [rsp+24], rax
    mov qword [rsp+32], SHM_XRGB8888
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov [rbx+Frame.buffer], rax
    mov rdi, r13
    mov esi, 1                       ; wl_shm_pool.destroy
    xor edx, edx
    mov ecx, 1
    mov r8d, DESTROY
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov rdi, [rbx+Frame.buffer]
    test rdi, rdi
    jz .failed
    lea rsi, [buffer_listener]
    mov rdx, rbx
    ccall wl_proxy_add_listener
    test eax, eax
    jnz .failed
    mov eax, 1
    finish
.close_failed:
    mov edi, r12d
    ccall close
.failed:
    mov rdi, rbx
    call discard
    xor eax, eax
    finish

; NULL = error, -1 = repetir tras procesar eventos. No se espera al servidor
; aquí, ni se amplía la cola si la ventana está oculta o el compositor se para.
func wl_acquire
    mov rdi, [display]
    ccall wl_display_get_error
    test eax, eax
    jnz .link
    mov rdi, [fm_window]
    lea rsi, [rsp]
    lea rdx, [rsp+4]
    ccall SDL_GetWindowSizeInPixels
    test al, al
    jz .fail
    mov r12d, [rsp]
    mov r13d, [rsp+4]
    test r12d, r12d
    jle .later
    cmp r12d, 0x1fffffff
    ja .fail
    test r13d, r13d
    jle .later
    mov rax, [rsp]
    cmp rax, [dimensions]
    je .select
    mov [dimensions], rax
    ; Los búferes ocupados se retirarán al recibir release.
    lea rbx, [frames]
    lea r14, [frames+2*Frame_size]
.resize:
    cmp dword [rbx+Frame.busy], 0
    jne .next
    mov rdi, rbx
    call discard
.next:
    add rbx, Frame_size
    cmp rbx, r14
    jb .resize
.select:
    lea rbx, [frames]
    cmp dword [rbx+Frame.busy], 0
    je .available
    add rbx, Frame_size
    cmp dword [rbx+Frame.busy], 0
    jne .later
.available:
    cmp qword [rbx+Frame.buffer], 0
    jne .return
    mov rdi, rbx
    mov esi, r12d
    mov edx, r13d
    call allocate
    test eax, eax
    jz .fail
.return:
    mov [acquired], rbx
    mov rax, rbx
    finish
.later:
    mov rax, -1
    finish
.fail:
    lea rdi, [error_map]
    jmp .message
.link:
    lea rdi, [error_link]
.message:
    call tr
    mov rdi, rax
    xor eax, eax
    ccall SDL_SetError
    xor eax, eax
    finish

func wl_present
    xor ebx, ebx
    xchg rbx, [acquired]
    test rbx, rbx
    jz .error
    mov dword [rbx+Frame.busy], 1
    mov rdi, [surface]
    mov esi, 1                       ; wl_surface.attach
    xor edx, edx
    mov ecx, [version]
    xor r8d, r8d
    mov r9, [rbx+Frame.buffer]
    mov qword [rsp], 0
    mov qword [rsp+8], 0
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov rdi, [surface]
    mov esi, 2                       ; wl_surface.damage, en unidades lógicas
    xor edx, edx
    mov ecx, [version]
    xor r8d, r8d
    xor r9d, r9d
    mov qword [rsp], 0
    mov qword [rsp+8], 0x7fffffff
    mov qword [rsp+16], 0x7fffffff
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov rdi, [surface]
    mov esi, 6                       ; wl_surface.commit
    xor edx, edx
    mov ecx, [version]
    xor r8d, r8d
    xor eax, eax
    ccall wl_proxy_marshal_flags
    mov rdi, [display]
    ccall wl_display_flush
    test eax, eax
    jns .ok
    ccall __errno_location
    cmp dword [rax], EAGAIN          ; SDL también vacía la cola al esperar
    jne .error
.ok:
    mov eax, 1
    finish
.error:
    ltr rdi, error_link
    xor eax, eax
    ccall SDL_SetError
    xor eax, eax
    finish

func wl_shutdown
    mov qword [acquired], 0
    mov qword [dimensions], 0
    lea rdi, [frames]
    call discard
    lea rdi, [frames+Frame_size]
    call discard
    xor edi, edi
    xchg rdi, [shm]
    test rdi, rdi
    jz .done
    ccall wl_proxy_destroy
.done:
    mov qword [display], 0
    mov qword [surface], 0
    mov dword [wl_needs_controls], 0
    finish
section .note.GNU-stack noalloc noexec nowrite progbits
