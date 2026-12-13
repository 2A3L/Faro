; Faro · origen XDND 3–5 para X11 (Xlib LP64).
; https://wiki.freedesktop.org/Specifications/XDND/
; SDL conserva su captura, su conexión y todos sus eventos. Una ventana
; no mapeada, en una conexión temporal, sirve exclusivamente XdndSelection.
%include "light.inc"
global drag_x_start, drag_x_tick, drag_x_close
extern fm_window

%define XA_ATOM       4
%define XA_INTEGER   19
%define XA_WINDOW    33
%define PROP_MASK    0x400000
%define LEFT_MASK    0x100
%define SEL_CLEAR    29
%define SEL_REQUEST  30
%define SEL_NOTIFY   31
%define CLIENT_MSG   33
%define RELEASED      1
%define DROPPED       2

section .rodata
xid_key: db "SDL.window.x11.window",0
crlf:    db 13,10,0

; Los tres primeros átomos son también la respuesta a TARGETS.
%macro atom 2
    section .rodata
    %%key: db %2,0
    section .data.rel.ro
    dq %%key
    section .bss
    %1: resq 1
%endmacro
section .bss
alignb 8
atoms:
section .data.rel.ro
align 8
names:
    atom a_uri,       "text/uri-list"
    atom a_targets,   "TARGETS"
    atom a_timestamp, "TIMESTAMP"
    atom a_selection, "XdndSelection"
    atom a_aware,     "XdndAware"
    atom a_proxy,     "XdndProxy"
    atom a_enter,     "XdndEnter"
    atom a_leave,     "XdndLeave"
    atom a_position,  "XdndPosition"
    atom a_status,    "XdndStatus"
    atom a_drop,      "XdndDrop"
    atom a_finished,  "XdndFinished"
    atom a_actions,   "XdndActionList"
    atom a_copy,      "XdndActionCopy"
%unmacro atom 2
section .bss
atom_count equ ($-atoms)/8
alignb 8
session:
dpy:           resq 1
old_handler:   resq 1
own_window:    resq 1
source:        resq 1
root:          resq 1
target:        resq 1              ; ventana lógica indicada en el mensaje
receiver:      resq 1              ; destino de XSendEvent, quizá XdndProxy
uris:          resq 1              ; GString con URI separadas por CRLF
stamp:         resq 1              ; hora X11 al adquirir la selección
base_ticks:    resq 1
deadline:      resq 1
child:         resq 1
last_child:    resq 1
recheck_at:    resq 1
px:            resd 1
py:            resd 1
point:         resd 1
position_due:  resd 1
waiting:       resd 1
accepted:      resd 1
phase:         resd 1
failed:        resd 1
session_size equ $-session
in_event:      resb 192            ; sizeof(XEvent) en Xlib LP64
out_event:     resb 192

section .text
; El manejador de Xlib es global. Una ventana externa puede desaparecer
; entre la consulta y el envío. Sólo interceptamos errores de esta conexión.
x_error:
    cmp rdi, [dpy]
    je .ours
    mov rax, [old_handler]
    test rax, rax
    jz .done
    jmp rax
.ours:
    ; Un XdndProxy obsoleto equivale a una propiedad ausente.
    cmp byte [rsi+32], 3           ; BadWindow
    jne .fatal
    cmp byte [rsi+33], 20          ; X_GetProperty
    je .done
.fatal:
    mov dword [failed], 1
.done:
    xor eax, eax
    ret

; int drag_x_start(GPtrArray *paths). El llamador conserva el array.
; Una segunda solicitud no reemplaza los datos que todavía usa el destino.
func drag_x_start
    cmp qword [dpy], 0
    jne .reject
    test rdi, rdi
    jz .reject
    cmp dword [rdi+8], 0
    je .reject
    mov r12, rdi
    lea rdi, [session]
    xor esi, esi
    mov edx, session_size
    ccall memset
    mov rdi, [fm_window]
    ccall SDL_GetWindowProperties
    mov edi, eax
    lea rsi, [xid_key]
    xor edx, edx
    ccall SDL_GetNumberProperty
    test rax, rax
    jz .reject
    mov [own_window], rax
    xor edi, edi
    ccall XOpenDisplay
    test rax, rax
    jz .reject
    mov [dpy], rax
    lea rdi, [x_error]
    ccall XSetErrorHandler
    mov [old_handler], rax
    mov rdi, [dpy]
    ccall XDefaultRootWindow
    mov [root], rax
    call pointer
    test eax, LEFT_MASK
    jz .abort

    ; Un único ChangeProperty, incluso con BIG-REQUESTS. Jamás truncar el lote.
    mov rdi, [dpy]
    ccall XExtendedMaxRequestSize
    test rax, rax
    jnz .limit
    mov rdi, [dpy]
    ccall XMaxRequestSize
.limit:
    lea r14, [rax*4-32]
    mov eax, 0x7fffffff
    cmp r14, rax
    cmova r14, rax
    xor edi, edi
    ccall g_string_new
    mov [uris], rax
    xor r13d, r13d
.path:
    mov rax, [r12]
    mov rdi, [rax+r13*8]
    test rdi, rdi
    jz .abort
    cmp byte [rdi], '/'
    jne .abort
    xor esi, esi
    xor edx, edx
    ccall g_filename_to_uri
    test rax, rax
    jz .abort
    mov rbx, rax
    mov rdi, [uris]
    mov rsi, rax
    ccall g_string_append
    mov rdi, rbx
    ccall g_free
    mov rdi, [uris]
    lea rsi, [crlf]
    ccall g_string_append
    cmp [rax+8], r14
    ja .abort
    inc r13d
    cmp r13d, [r12+8]
    jb .path

    mov rdi, [dpy]
    lea rsi, [names]
    mov edx, atom_count
    xor ecx, ecx
    lea r8, [atoms]
    ccall XInternAtoms
    test eax, eax
    jz .abort
    mov rdi, [dpy]
    mov rsi, [root]
    xor edx, edx
    xor ecx, ecx
    mov r8d, 1
    mov r9d, 1
    mov qword [rsp], 0
    mov qword [rsp+8], 0
    mov qword [rsp+16], 0
    ccall XCreateSimpleWindow
    mov [source], rax
    test rax, rax
    jz .abort
    mov rdi, [dpy]
    mov rsi, rax
    mov edx, PROP_MASK
    ccall XSelectInput
    ; Sólo se ofrece copia. El propio PropertyNotify da la hora del servidor.
    mov rdi, [dpy]
    mov rsi, [source]
    mov rdx, [a_actions]
    mov ecx, XA_ATOM
    mov r8d, 32
    xor r9d, r9d
    lea rax, [a_copy]
    mov [rsp], rax
    mov qword [rsp+8], 1
    ccall XChangeProperty
    mov rdi, [dpy]
    xor esi, esi
    ccall XSync
    mov rdi, [dpy]
    mov rsi, [source]
    mov edx, PROP_MASK
    lea rcx, [in_event]
    ccall XCheckWindowEvent
    test eax, eax
    jz .abort
    mov rax, [in_event+48]         ; XPropertyEvent.time
    mov [stamp], rax
    ccall SDL_GetTicks
    mov [base_ticks], rax
    mov rdi, [dpy]
    mov rsi, [a_selection]
    mov rdx, [source]
    mov rcx, [stamp]
    ccall XSetSelectionOwner
    mov rdi, [dpy]
    mov rsi, [a_selection]
    ccall XGetSelectionOwner
    cmp rax, [source]
    jne .abort
    call drag_x_tick
    jmp .out
.abort:
    call drag_x_close
.reject:
    xor eax, eax
.out:
    finish

; Consulta pasiva. SDL debe recibir el ButtonUp aunque el ratón esté fuera.
func pointer
    sub rsp, 16
    mov rdi, [dpy]
    mov rsi, [root]
    lea rdx, [rsp+24]
    lea rcx, [child]
    lea r8, [px]
    lea r9, [py]
    lea rax, [rsp+32]
    mov [rsp], rax
    lea rax, [rsp+36]
    mov [rsp+8], rax
    lea rax, [rsp+40]
    mov [rsp+16], rax
    ccall XQueryPointer
    mov edx, [rsp+40]
    add rsp, 16
    test eax, eax
    jnz .ok
    ; Pantalla X distinta. Nunca soltar sobre el destino anterior.
    mov dword [failed], 1
    jmp .out
.ok:
    mov eax, edx
.out:
    finish

; Leer el primer valor de una propiedad de 32 bits. Xlib expande a long.
; rdi = ventana, rsi = propiedad, edx = tipo esperado.
func prop32
    sub rsp, 48
    mov ebx, edx
    mov rdx, rsi
    mov rsi, rdi
    mov rdi, [dpy]
    xor ecx, ecx
    mov r8d, 1
    xor r9d, r9d
    mov [rsp], rbx
    lea rax, [rsp+48]              ; tipo real
    mov [rsp+8], rax
    lea rax, [rsp+56]              ; formato real
    mov [rsp+16], rax
    lea rax, [rsp+64]              ; elementos
    mov [rsp+24], rax
    lea rax, [rsp+72]              ; bytes restantes
    mov [rsp+32], rax
    lea rax, [rsp+80]              ; datos asignados por Xlib
    mov [rsp+40], rax
    mov qword [rsp+80], 0
    ccall XGetWindowProperty
    xor r12d, r12d
    mov rdi, [rsp+80]
    test rdi, rdi
    jz .out
    test eax, eax
    jnz .free
    cmp [rsp+48], rbx
    jne .free
    cmp dword [rsp+56], 32
    jne .free
    cmp qword [rsp+64], 1
    jne .free
    mov r12d, [rdi]
.free:
    ccall XFree
.out:
    mov eax, r12d
    add rsp, 48
    finish

; Encontrar el cliente bajo los marcos del gestor de ventanas. Un proxy es
; válido sólo si también se identifica a sí mismo como XdndProxy.
; Devuelve rax = ventana lógica, rdx = destinatario, ecx = versión.
func locate
    mov rbx, [child]
    mov r14d, 24
.next:
    test rbx, rbx
    jz .none
    cmp rbx, [own_window]
    je .none
    mov r12, rbx
    mov rdi, rbx
    mov rsi, [a_proxy]
    mov edx, XA_WINDOW
    call prop32
    test rax, rax
    jz .aware
    mov r13, rax
    mov rdi, rax
    mov rsi, [a_proxy]
    mov edx, XA_WINDOW
    call prop32
    cmp rax, r13
    cmove r12, r13
.aware:
    mov rdi, r12
    mov rsi, [a_aware]
    mov edx, XA_ATOM
    call prop32
    cmp eax, 3
    jae .found
    dec r14d
    jz .none
    mov rdi, [dpy]
    mov rsi, [root]
    mov rdx, rbx
    mov ecx, [px]
    mov r8d, [py]
    lea r9, [rsp+16]
    lea rax, [rsp+20]
    mov [rsp], rax
    lea rax, [rsp+24]
    mov [rsp+8], rax
    ccall XTranslateCoordinates
    test eax, eax
    jz .none
    mov rbx, [rsp+24]
    jmp .next
.found:
    mov ecx, 5
    cmp eax, ecx
    cmovb ecx, eax
    mov rdx, r12
    mov rax, rbx
    jmp .out
.none:
    xor eax, eax
    xor edx, edx
.out:
    finish

; XClientMessageEvent LP64: window +32, message_type +40, format +48,
; data.l[0..4] desde +56. XSendEvent sólo transmite los 32 bits de cada long.
message:
    mov dword [out_event], CLIENT_MSG
    mov rax, [dpy]
    mov [out_event+24], rax
    mov rax, [target]
    mov [out_event+32], rax
    mov [out_event+40], rdi
    mov qword [out_event+48], 32
    mov rax, [source]
    mov [out_event+56], rax
    xor eax, eax
    mov [out_event+64], rax
    mov [out_event+72], rax
    mov [out_event+80], rax
    mov [out_event+88], rax
    ret

send_message:
    mov rsi, [receiver]
send_event:
    mov rdi, [dpy]
    xor edx, edx
    xor ecx, ecx
    lea r8, [out_event]
    jmp XSendEvent wrt ..plt
extern XSendEvent

func leave_target
    cmp qword [target], 0
    je .done
    mov rdi, [a_leave]
    call message
    call send_message
    mov qword [target], 0
.done:
    finish

; Cambiar de destino invalida la autorización anterior. Se mantiene una sola
; posición pendiente hasta recibir el correspondiente XdndStatus.
func update_target
    mov eax, [px]
    shl eax, 16
    movzx edx, word [py]
    or eax, edx
    cmp eax, [point]
    je .still
    mov [point], eax
    mov dword [position_due], 1
    jmp .resolve
.still:
    ; El botón y la ventana superior se consultan en cada tick. Si no varían,
    ; evitar recorrer el árbol en cada fotograma. Al soltar, validar siempre.
    test edi, LEFT_MASK
    jz .resolve
    mov rax, [child]
    cmp rax, [last_child]
    jne .resolve
    ccall SDL_GetTicks
    cmp rax, [recheck_at]
    jb .done
.resolve:
    ccall SDL_GetTicks
    add rax, 125
    mov [recheck_at], rax
    mov rax, [child]
    mov [last_child], rax
    call locate
    mov rbx, rax
    mov r12, rdx
    mov r13d, ecx
    cmp rax, [target]
    jne .change
    cmp rdx, [receiver]
    je .done
.change:
    call leave_target
    mov [target], rbx
    mov [receiver], r12
    mov dword [accepted], 0
    mov dword [waiting], 0
    mov dword [position_due], 0
    test rbx, rbx
    jz .done
    mov rdi, [a_enter]
    call message
    shl r13d, 24
    mov [out_event+64], r13d
    mov rax, [a_uri]
    mov [out_event+72], rax
    call send_message
    mov dword [position_due], 1
.done:
    finish

func x_time
    ccall SDL_GetTicks
    sub eax, [base_ticks]
    add eax, [stamp]
    finish

; ICCCM. XSelectionRequestEvent y XSelectionEvent difieren en el campo
; owner. Sólo se convierten las URI y sus metadatos, nunca DELETE.
func selection_request
    mov rax, [source]
    cmp [in_event+32], rax
    jne .done
    mov rax, [a_selection]
    cmp [in_event+48], rax
    jne .done
    mov dword [out_event], SEL_NOTIFY
    mov rax, [dpy]
    mov [out_event+24], rax
    mov rax, [in_event+40]
    mov [out_event+32], rax       ; requestor
    mov rax, [in_event+48]
    mov [out_event+40], rax       ; selection
    mov rax, [in_event+56]
    mov [out_event+48], rax       ; target
    mov qword [out_event+56], 0   ; property None si se rechaza
    mov rax, [in_event+72]
    mov [out_event+64], rax       ; time
    cmp qword [target], 0
    je .notify
    test eax, eax
    jz .time_ok
    sub eax, [stamp]
    js .notify
.time_ok:
    mov rdx, [in_event+64]
    test rdx, rdx
    cmovz rdx, [in_event+56]
    mov rcx, [in_event+56]
    cmp rcx, [a_uri]
    je .list
    cmp rcx, [a_targets]
    je .types
    cmp rcx, [a_timestamp]
    jne .notify
    lea rax, [stamp]
    mov ecx, XA_INTEGER
    mov r8d, 32
    mov qword [rsp+8], 1
    jmp .property
.types:
    lea rax, [atoms]
    mov ecx, XA_ATOM
    mov r8d, 32
    mov qword [rsp+8], 3
    jmp .property
.list:
    mov rax, [uris]
    mov r8d, 8
    mov r9, [rax+8]
    mov [rsp+8], r9
    mov rax, [rax]
.property:
    mov [out_event+56], rdx
    mov [rsp], rax
    xor r9d, r9d
    mov rdi, [dpy]
    mov rsi, [in_event+40]
    ccall XChangeProperty
.notify:
    mov rsi, [in_event+40]
    call send_event
.done:
    finish

; int drag_x_tick(void). Una tanda acotada conserva el bucle SDL interactivo.
; Al soltar, congelar el destino hasta su respuesta, incluso si el ratón sale.
func drag_x_tick
    cmp qword [dpy], 0
    je .inactive
    mov ebx, 32
.events:
    mov rdi, [dpy]
    ccall XPending
    test eax, eax
    jz .state
    mov rdi, [dpy]
    lea rsi, [in_event]
    ccall XNextEvent
    mov eax, [in_event]
    cmp eax, SEL_CLEAR
    je .close
    cmp eax, SEL_REQUEST
    je .request
    cmp eax, CLIENT_MSG
    jne .next
    cmp dword [in_event+48], 32
    jne .next
    mov rax, [source]
    cmp [in_event+32], rax
    jne .next
    mov rax, [target]
    test rax, rax
    jz .next
    cmp [in_event+56], rax
    jne .next
    mov rax, [in_event+40]
    cmp dword [phase], DROPPED
    jne .status
    cmp rax, [a_finished]
    je .close
    jmp .next
.status:
    cmp rax, [a_status]
    jne .next
    cmp dword [waiting], 0
    je .next
    mov dword [waiting], 0
    mov dword [accepted], 0
    test byte [in_event+64], 1
    jz .next
    mov rax, [a_copy]
    cmp [in_event+88], rax
    jne .next
    mov dword [accepted], 1
    jmp .next
.request:
    call selection_request
.next:
    dec ebx
    jnz .events
.state:
    cmp dword [failed], 0
    jne .close
    cmp dword [phase], 0
    jne .timed
    call pointer
    cmp dword [failed], 0
    jne .close
    mov ebx, eax
    mov edi, eax
    call update_target
    cmp dword [failed], 0
    jne .close
    test ebx, LEFT_MASK
    jnz .schedule
    mov dword [phase], RELEASED
    ccall SDL_GetTicks
    add rax, 1500
    mov [deadline], rax
    jmp .schedule
.timed:
    ccall SDL_GetTicks
    cmp rax, [deadline]
    jae .close
    cmp dword [phase], DROPPED
    je .flush
.schedule:
    cmp qword [target], 0
    jne .active
    cmp dword [phase], RELEASED
    je .close
    jmp .flush
.active:
    cmp dword [waiting], 0
    jne .flush
    cmp dword [position_due], 0
    je .can_drop
    mov rdi, [a_position]
    call message
    mov eax, [point]
    mov [out_event+72], eax
    call x_time
    mov [out_event+80], eax
    mov rax, [a_copy]
    mov [out_event+88], rax
    call send_message
    mov dword [position_due], 0
    mov dword [waiting], 1
    jmp .flush
.can_drop:
    cmp dword [phase], RELEASED
    jne .flush
    cmp dword [accepted], 0
    je .close
    mov rdi, [a_drop]
    call message
    call x_time
    mov [out_event+72], eax
    call send_message
    mov dword [phase], DROPPED
    ccall SDL_GetTicks
    add rax, 10000
    mov [deadline], rax
.flush:
    mov rdi, [dpy]
    ccall XFlush
    cmp dword [failed], 0
    jne .close
    mov eax, 1
    jmp .done
.close:
    call drag_x_close
.inactive:
    xor eax, eax
.done:
    finish

; Cancelar o cerrar. Cerrar la conexión destruye la ventana auxiliar y sólo
; libera la selección si todavía pertenece a esa ventana.
func drag_x_close
    cmp qword [dpy], 0
    je .done
    cmp dword [phase], DROPPED
    je .disconnect
    call leave_target
.disconnect:
    mov rdi, [dpy]
    ccall XCloseDisplay
    mov qword [dpy], 0
    mov rdi, [old_handler]
    ccall XSetErrorHandler
    lea rdx, [x_error]
    cmp rax, rdx
    je .release
    mov rdi, rax
    ccall XSetErrorHandler
.release:
    mov rdi, [uris]
    test rdi, rdi
    jz .done
    mov esi, 1
    ccall g_string_free
.done:
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
