; Faro · Marcadores privados de la aplicación. Una URI local canónica por
; línea conserva los bytes de una ruta incluso si incluye LF, % o bytes
; que no son UTF-8. Los nombres de pantalla nunca se convierten en rutas.
bits 64
default rel

global favorites_init, favorites_update, favorites_toggle, favorites_remove
global favorite_paths, favorite_active
extern queue_update, notify_user
extern g_get_user_config_dir, g_build_filename, g_mkdir_with_parents
extern g_malloc0, g_free, g_strfreev, g_strdup, g_strcmp0
extern g_filename_to_uri, g_filename_from_uri
extern g_string_new, g_string_append, g_string_free, g_file_set_contents_full
extern open, close, fstat, read, getuid, flock, __errno_location
extern strlen, strchr, strcmp, strncmp
%define MAX_FAVORITES 64
%define MAX_BYTES     1048576
%define MAX_PATH      4095
%define O_DIRECTORY   0x10000
%define O_NOFOLLOW    0x20000
%define O_CLOEXEC     0x80000
%define O_NONBLOCK    0x800
%define ENOENT        2

section .rodata
folder:         db 'faro',0
filename:       db 'favorites.v1',0
signature:      db '# Faro favorites v1',10
signature_size  equ $-signature
                db 0
lf:             db 10,0
read_error:     db 'No se pudieron leer los favoritos de Faro. Se conserva el archivo original.',0
write_error:    db 'No se pudieron guardar los favoritos. Revisa los permisos e inténtalo de nuevo.',0
busy_error:     db 'Otra ventana está guardando los favoritos. Inténtalo de nuevo.',0
too_many:       db 'Ya tienes 64 favoritos. Quita uno antes de añadir otra carpeta.',0

section .bss
alignb 8
config_dir:      resq 1
config_file:     resq 1
current:         resq 1          ; nunca retiene fm_path del llamador
favorite_paths:  resq 1          ; char ** propio, termina en NULL
favorite_active: resd 1          ; valor 0 ó 1 para la estrella

section .text
; void favorites_init(void). Leer la configuración no crea ningún archivo.
; Se permite recargar conservando la última colección válida ante errores.
favorites_init:
    push rbx
    cmp qword [config_file], 0
    jne .load
    call g_get_user_config_dir wrt ..plt
    mov rdi, rax
    lea rsi, [folder]
    xor edx, edx
    xor eax, eax
    call g_build_filename wrt ..plt
    mov [config_dir], rax
    mov rdi, rax
    lea rsi, [filename]
    xor edx, edx
    xor eax, eax
    call g_build_filename wrt ..plt
    mov [config_file], rax
.load:
    call load
    test rax, rax
    jnz .commit
    lea rdi, [read_error]
    mov esi, 1
    call notify_user wrt ..plt
    jmp .out
.commit:
    mov rdi, [favorite_paths]
    mov [favorite_paths], rax
    call g_strfreev wrt ..plt
    call update_star
.out:
    pop rbx
    ret

; void favorites_update(const char *path). No hay E/S al navegar.
favorites_update:
    push rbx
    call g_strdup wrt ..plt
    mov rdi, [current]
    mov [current], rax
    call g_free wrt ..plt
    pop rbx
    jmp update_star

update_star:
    push rbx
    mov dword [favorite_active], 0
    mov rbx, [favorite_paths]
    test rbx, rbx
    jz .out
.next:
    mov rdi, [rbx]
    test rdi, rdi
    jz .out
    mov rsi, [current]
    call g_strcmp0 wrt ..plt
    test eax, eax
    jz .found
    add rbx, 8
    jmp .next
.found:
    mov dword [favorite_active], 1
.out:
    pop rbx
    ret

; Se guarda la intención de la estrella según su estado visible. Si en otra
; ventana ya se añadió o quitó la misma carpeta, no se deshace ese cambio.
favorites_toggle:
    mov rdi, [current]
    mov esi, [favorite_active]   ; 0: añadir, 1: quitar
    jmp change

; void favorites_remove(int index). Traducir el índice a su ruta antes de
; releer el archivo evita eliminar el vecino si el orden externo cambió.
favorites_remove:
    cmp edi, MAX_FAVORITES
    jae .out
    mov rax, [favorite_paths]
    test rax, rax
    jz .out
    xor ecx, ecx
.next:
    mov rdx, [rax+rcx*8]
    test rdx, rdx
    jz .out
    cmp ecx, edi
    je .found
    inc ecx
    jmp .next
.found:
    mov rdi, rdx
    mov esi, 1
    jmp change
.out:
    ret

; Bloqueo cooperativo entre ventanas. Si otra ventana está publicando
; cambios no se bloquea el hilo de interfaz esperando el bloqueo.
change:
    push rbx
    push r12
    push r13
    push r14
    push r15
    test rdi, rdi
    jz .out
    cmp qword [config_dir], 0
    je .out
    mov r12, rdi                ; prestada hasta .commit
    mov r13d, esi
    mov rdi, [config_dir]
    mov esi, 0o700
    call g_mkdir_with_parents wrt ..plt
    test eax, eax
    jnz .failure
    mov rdi, [config_dir]
    mov esi, O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC
    xor eax, eax
    call open wrt ..plt
    test eax, eax
    js .failure
    mov r14d, eax
    mov edi, eax
    mov esi, 6                  ; LOCK_EX | LOCK_NB
    call flock wrt ..plt
    test eax, eax
    jnz .locked
    call load
    test rax, rax
    jz .damaged
    mov r15, rax
    xor ebx, ebx
.find:
    mov rdi, [r15+rbx*8]
    test rdi, rdi
    jz .missing
    mov rsi, r12
    call strcmp wrt ..plt
    test eax, eax
    jz .remove
    inc ebx
    jmp .find
.remove:
    test r13d, r13d
    jz .commit
    mov rdi, [r15+rbx*8]
    call g_free wrt ..plt
.shift:
    mov rax, [r15+rbx*8+8]
    mov [r15+rbx*8], rax
    inc ebx
    test rax, rax
    jnz .shift
    jmp .save
.missing:
    test r13d, r13d
    jnz .commit
    cmp ebx, MAX_FAVORITES
    jae .full
    mov rdi, r12
    call g_strdup wrt ..plt
    mov [r15+rbx*8], rax
.save:
    mov rdi, r15
    call save
    test eax, eax
    jz .discard
.commit:
    mov edi, r14d
    call close wrt ..plt
    mov rdi, [favorite_paths]
    mov [favorite_paths], r15
    call g_strfreev wrt ..plt
    call update_star
    call queue_update wrt ..plt
    jmp .out
.discard:
    mov rdi, r15
    call g_strfreev wrt ..plt
    lea rbx, [write_error]
    jmp .release
.full:
    mov rdi, r15
    call g_strfreev wrt ..plt
    lea rbx, [too_many]
    jmp .release
.locked:
    lea rbx, [busy_error]
    jmp .release
.damaged:
    lea rbx, [read_error]
.release:
    mov edi, r14d
    call close wrt ..plt
    mov rdi, rbx
    jmp .warn
.failure:
    lea rdi, [write_error]
.warn:
    mov esi, 1
    call notify_user wrt ..plt
.out:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; char **load(void). ENOENT da un vector vacío, un error devuelve NULL.
; Se comprueba el descriptor abierto para rechazar enlaces, FIFO, ficheros
; ajenos, entradas incompletas, ubicaciones remotas y tamaños excesivos.
load:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 160                ; struct stat Linux x86-64 + temporales
    mov edi, (MAX_FAVORITES+1)*8
    call g_malloc0 wrt ..plt
    mov r12, rax
    xor r13d, r13d
    mov rdi, [config_file]
    mov esi, O_NOFOLLOW|O_CLOEXEC|O_NONBLOCK
    xor eax, eax
    call open wrt ..plt
    test eax, eax
    jns .opened
    call __errno_location wrt ..plt
    cmp dword [rax], ENOENT
    je .success
    jmp .bad
.opened:
    mov ebx, eax
    mov edi, eax
    mov rsi, rsp
    call fstat wrt ..plt
    test eax, eax
    jnz .close_bad
    mov eax, [rsp+24]
    and eax, 0xf000
    cmp eax, 0x8000
    jne .close_bad
    cmp qword [rsp+16], 1
    jne .close_bad
    call getuid wrt ..plt
    cmp eax, [rsp+28]
    jne .close_bad
    mov r14, [rsp+48]
    cmp r14, MAX_BYTES
    ja .close_bad
    cmp r14, signature_size
    jb .close_bad
    lea rdi, [r14+1]
    call g_malloc0 wrt ..plt
    mov r13, rax
    mov edi, ebx
    mov rsi, rax
    lea rdx, [r14+1]
    call read wrt ..plt
    cmp rax, r14
    jne .close_bad
    mov edi, ebx
    call close wrt ..plt
    mov rdi, r13
    call strlen wrt ..plt
    cmp rax, r14
    jne .bad
    mov rdi, r13
    lea rsi, [signature]
    mov edx, signature_size
    call strncmp wrt ..plt
    test eax, eax
    jnz .bad
    lea r14, [r13+signature_size]
    xor ebx, ebx
.line:
    cmp byte [r14], 0
    je .success
    cmp ebx, MAX_FAVORITES
    jae .bad
    mov rdi, r14
    mov esi, 10
    call strchr wrt ..plt
    test rax, rax
    jz .bad
    mov byte [rax], 0
    lea r15, [rax+1]
    mov rdi, r14
    xor esi, esi
    xor edx, edx
    call g_filename_from_uri wrt ..plt
    test rax, rax
    jz .bad
    mov [r12+rbx*8], rax
    mov rdi, rax
    call encode
    test rax, rax
    jz .bad
    mov [rsp+144], rax
    mov rdi, rax
    mov rsi, r14
    call strcmp wrt ..plt
    mov [rsp+152], eax
    mov rdi, [rsp+144]
    call g_free wrt ..plt
    cmp dword [rsp+152], 0
    jne .bad
    xor r14d, r14d
.duplicate:
    cmp r14d, ebx
    je .advance
    mov rdi, [r12+r14*8]
    mov rsi, [r12+rbx*8]
    call strcmp wrt ..plt
    test eax, eax
    jz .bad
    inc r14d
    jmp .duplicate
.advance:
    mov r14, r15
    inc ebx
    jmp .line
.close_bad:
    mov edi, ebx
    call close wrt ..plt
.bad:
    mov rdi, r12
    call g_strfreev wrt ..plt
    xor r12d, r12d
.success:
    mov rdi, r13
    call g_free wrt ..plt
    mov rax, r12
    add rsp, 160
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

encode:
    push rdi
    call strlen wrt ..plt
    pop rdi
    cmp rax, MAX_PATH
    ja .bad
    cmp byte [rdi], '/'
    jne .bad
    xor esi, esi
    xor edx, edx
    jmp g_filename_to_uri wrt ..plt
.bad:
    xor eax, eax
    ret

save:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    lea rdi, [signature]
    call g_string_new wrt ..plt
    mov r12, rax
.next:
    mov rdi, [rbx]
    test rdi, rdi
    jz .publish
    call encode
    test rax, rax
    jz .failed
    mov r13, rax
    mov rdi, r12
    mov rsi, rax
    call g_string_append wrt ..plt
    mov rdi, r13
    call g_free wrt ..plt
    mov rdi, r12
    lea rsi, [lf]
    call g_string_append wrt ..plt
    add rbx, 8
    jmp .next
.publish:
    mov rdi, [config_file]
    mov rsi, [r12]
    mov rdx, [r12+8]
    mov ecx, 3                  ; CONSISTENT | DURABLE, renombrado atómico
    mov r8d, 0o600
    xor r9d, r9d
    call g_file_set_contents_full wrt ..plt
    mov ebx, eax
    jmp .free
.failed:
    xor ebx, ebx
.free:
    mov rdi, r12
    mov esi, 1
    call g_string_free wrt ..plt
    mov eax, ebx
    pop r13
    pop r12
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
