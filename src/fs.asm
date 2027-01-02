; Faro • operaciones locales. Linux x86-64, NASM, ABI SysV, independiente de GTK.
; char *faro_fs_action(int op, const char *src, const char *dst, GCancellable *cancel)
; Rutas absolutas en bytes. Devuelve NULL o texto para g_free(). Las funciones
; internas devuelven 0 o -errno. Solo la papelera y la cancelación necesitan GIO.
;
; 1,2 crean exclusivamente. 3,5 mueven por renameat2 sin reemplazar. 4 prepara
; una copia en una carpeta privada del volumen de destino y la publica mediante
; el mismo rename atómico. 6 nunca sustituye una papelera fallida por unlink.
; El contador de progreso es informativo. No se cambia el directorio actual.

bits 64
default rel
%include "abi.inc"

global faro_fs_action:function
global faro_fs_action_record:function, faro_fs_action_at:function
global fs_copy_bytes:data hidden
section .bss
alignb 8
fs_copy_bytes: resq 1
extern g_strdup, g_strdup_printf, g_strerror, g_path_get_dirname, g_uuid_string_random
extern g_malloc, g_free, g_cancellable_is_cancelled, g_file_new_for_path
extern g_file_trash, g_object_unref, g_error_free, strrchr
extern undo_before_publish:weak
extern tr:weak                   ; solo el cliente ligero enlaza i18n.asm

%define AT_FDCWD       -100
%define NOFOLLOW       0x100          ; AT_SYMLINK_NOFOLLOW
%define REMOVEDIR      0x200
%define NOREPLACE      1
%define O_CLOEXEC      0x80000
%define O_DIRECTORY    0x10000
%define O_NOFOLLOW     0x20000
%define O_PATH         0x200000
%define O_NONBLOCK     0x800
%define O_NOCTTY       0x100
%define NEW_FILE       (O_CLOEXEC|O_NOFOLLOW|0xc1)    ; WRONLY, CREAT, EXCL
%define OPEN_DIR       (O_CLOEXEC|O_DIRECTORY|O_NOFOLLOW)
%define PATH_DIR       (O_CLOEXEC|O_DIRECTORY|O_PATH)
%define S_IFMT         0xf000
%define S_IFDIR        0x4000
%define S_IFREG        0x8000
%define S_IFLNK        0xa000
%define ST_DEV         0              ; struct stat Linux x86-64 (144 bytes)
%define ST_INO         8
%define ST_MODE        24
%define ST_SIZE        48
%define ST_BLOCKS      64
%define ST_ATIME       72
%define ST_MTIME       88
%define ST_CTIME       104
%define BLOCK          131072
%define MAX_DEPTH      128
%define CANCELLED     -125
%define INSIDE        -1001
%define SPECIAL       -1002
%define CHANGED       -1003
%define DEEP          -1004
%define RESIDUE       -1005
%define RELOCATED     -1006

; Contexto de una sola copia. El bloque para transferencia es reutilizable
; porque solo se procesa un archivo a la vez.
struc Ctx
    .cancel:    resq 1
    .buffer:    resq 1
    .stage_dev: resq 1
    .stage_ino: resq 1
    .copy_dev:  resq 1
    .copy_ino:  resq 1
    .owns_copy: resq 1
    .held:      resq 1      ; archivos escritos que esperan su fsync
endstruc
; Los fsync se agrupan: cada descriptor sigue abierto (detrás del bloque de
; transferencia) hasta juntar HELD, con la escritura a disco ya en marcha.
%define HELD           32

%macro frame 1
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, %1-40                  ; %1 es un múltiplo de 16
%endmacro

%macro done 0
    lea rsp, [rbp-40]
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret
%endmacro

section .rodata
dot:          db ".", 0
up:           db "..", 0
hidden:       db ".faro-%s", 0
item:         db "copia", 0
msg bad_path, "La ruta no es válida. Elige un nombre dentro de una carpeta."
msg exists, "Ya existe un elemento con ese nombre. Elige otro nombre."
msg denied, "Faltan permisos para realizar esta operación."
msg absent, "El elemento o la carpeta ya no existe."
msg space, "No queda espacio suficiente en el destino."
msg readonly, "La unidad es de solo lectura."
msg cross_volume, "Para mover entre unidades, copia primero y comprueba el resultado. Se conserva el original."
msg self_copy, "No puedes copiar o mover una carpeta dentro de sí misma."
msg bad_type, "Este tipo de archivo especial no se puede copiar."
msg modified, "El origen cambió durante la copia. Vuelve a intentarlo."
msg relocated, "Cambió la carpeta de destino. Comprueba la ubicación y vuelve a intentarlo."
msg max_depth, "La carpeta supera los 128 niveles de copia admitidos."
msg cancelled, "Operación cancelada."
msg long_name, "El nombre o la ruta es demasiado largo."
msg cleanup, "La copia falló y quedó una carpeta temporal .faro- en el destino."
msg unsupported, "La unidad no admite esta operación sin reemplazar archivos."
msg bad_parent, "Algún componente de la ruta dejó de ser una carpeta."
msg many_files, "Se alcanzó el límite de archivos abiertos. Cierra otras aplicaciones o copia en grupos más pequeños."
msg too_big, "El archivo supera el tamaño máximo de la unidad de destino."
msg cycle, "La ruta contiene un bucle de enlaces simbólicos."
msg io_error, "La unidad devolvió un error de lectura o escritura."
msg failure, "No se pudo completar la operación (%s)."
msg trash_error, "No se pudo enviar a la papelera. %s"
msg trash_fail, "No se pudo enviar a la papelera. El original se conserva."

section .text
faro_fs_action:
    xor r8d, r8d
; r8 apunta al par opcional (st_dev, st_ino) de la creación o la copia.
; Deshacer compara ese recibo con el objeto que encuentra en la ruta.
faro_fs_action_record:
    mov r9d, -1
; r9d es el descriptor del directorio de destino fijado por la interfaz.
faro_fs_action_at:
    frame 208
    mov [rbp-56], r8
    mov [rbp-60], r9d
    test r8, r8
    jz .start
    pxor xmm0, xmm0
    movdqu [r8], xmm0
.start:
    mov ebx, edi
    mov r12, rsi
    mov r13, rdx
    mov r14, rcx
    cmp ebx, 1
    jb .bad
    cmp ebx, 6
    ja .bad
    cmp ebx, 2
    jbe .dest
    mov rdi, r12
    call valid_path
    test eax, eax
    jz .bad
    cmp ebx, 6
    je .check
.dest:
    mov rdi, r13
    call valid_path
    test eax, eax
    jz .bad
.check:
    mov rdi, r14
    call check_cancel
    test eax, eax
    jnz .result
    cmp ebx, 1
    je .mkdir
    cmp ebx, 2
    je .touch
    cmp ebx, 4
    je .copy
    cmp ebx, 6
    je .trash
    ; El núcleo resuelve las colisiones incluso si el destino es un enlace
    ; roto o aparece concurrentemente. Un EXDEV jamás desencadena borrado.
    mov eax, 316                     ; renameat2
    mov edi, AT_FDCWD
    mov rsi, r12
    mov edx, AT_FDCWD
    mov r10, r13
    mov r8d, NOREPLACE
    syscall
    cmp eax, -22                     ; EINVAL, descendiente o FS incompatible
    jne .result
    mov eax, INSIDE
    jmp .result
.mkdir:
    mov eax, 258                     ; mkdirat
    mov edi, AT_FDCWD
    mov rsi, r13
    mov edx, 0o777
    syscall
    test eax, eax
    jnz .result
    cmp qword [rbp-56], 0
    je .ok
    mov eax, 262
    mov edi, AT_FDCWD
    mov rsi, r13
    lea rdx, [rbp-208]
    mov r10d, NOFOLLOW
    syscall
    call .receipt
    jmp .ok
.receipt:
    test eax, eax
    js .no_receipt
    mov rdx, [rbp-56]
    movdqu xmm0, [rbp-208]
    movdqu [rdx], xmm0
.no_receipt:
    ret
.touch:
    mov eax, 257                     ; openat
    mov edi, AT_FDCWD
    mov rsi, r13
    mov edx, NEW_FILE
    mov r10d, 0o666
    syscall
    test eax, eax
    js .result
    mov r15d, eax
    cmp qword [rbp-56], 0
    je .close_file
    mov edi, r15d
    mov eax, 5
    lea rsi, [rbp-208]
    syscall
    call .receipt
.close_file:
    mov edi, r15d
    mov eax, 3                       ; close
    syscall
    jmp .result
.copy:
    mov rdi, r12
    mov rsi, r13
    mov rdx, r14
    mov rcx, [rbp-56]
    mov r8d, [rbp-60]
    call copy_staged
.result:
    test eax, eax
    jz .ok
    mov edi, eax
    call explain
    jmp .exit
.bad:
    lea rdi, [bad_path]
    call copy_message
    jmp .exit
.trash:
    mov qword [rbp-48], 0
    mov rdi, r12
    call g_file_new_for_path wrt ..plt
    mov r15, rax
    mov rdi, rax
    mov rsi, r14
    lea rdx, [rbp-48]
    call g_file_trash wrt ..plt
    mov ebx, eax
    mov rdi, r15
    call g_object_unref wrt ..plt
    test ebx, ebx
    jnz .ok
    mov r15, [rbp-48]
    test r15, r15
    jz .no_error
    lea rdi, [trash_error]
    mov rsi, [r15+8]                ; GError.message (UTF-8)
    call translate
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov rbx, rax
    mov rdi, r15
    call g_error_free wrt ..plt
    mov rax, rbx
    jmp .exit
.no_error:
    lea rdi, [trash_fail]
    call copy_message
    jmp .exit
.ok:
    xor eax, eax
.exit:
    done

; Un nombre debe señalar una entrada concreta. Evitamos que GIO y el núcleo
; interpreten de forma distinta los segmentos "." o ".." junto a enlaces.
valid_path:
    xor eax, eax
    test rdi, rdi
    jz .end
    cmp byte [rdi], '/'
    jne .end
.next:
    inc rdi
    cmp byte [rdi], 0
    je .end
    cmp byte [rdi], '/'
    je .end
    cmp byte [rdi], '.'
    jne .scan
    cmp byte [rdi+1], '.'
    jne .one
    inc rdi
.one:
    cmp byte [rdi+1], 0
    je .end
    cmp byte [rdi+1], '/'
    je .end
.scan:
    cmp byte [rdi], '/'
    je .next
    inc rdi
    cmp byte [rdi], 0
    jne .scan
    inc eax
.end:
    ret

check_cancel:
    xor eax, eax
    test rdi, rdi
    jz .end
    sub rsp, 8
    call g_cancellable_is_cancelled wrt ..plt
    add rsp, 8
    test eax, eax
    jz .end
    mov eax, CANCELLED
.end:
    ret

explain:
%macro message 2
    cmp edi, %1
    jne %%next
    lea rdi, [%2]
    jmp copy_message
%%next:
%endmacro
    message -17, exists
    message -39, exists
    message -13, denied
    message -1, denied
    message -2, absent
    message -28, space
    message -30, readonly
    message -18, cross_volume
    message -36, long_name
    message -38, unsupported
    message -95, unsupported
    message -5, io_error
    message -20, bad_parent
    message -23, many_files
    message -24, many_files
    message -27, too_big
    message -40, cycle
    message -122, space
    message CANCELLED, cancelled
    message INSIDE, self_copy
    message SPECIAL, bad_type
    message CHANGED, modified
    message DEEP, max_depth
    message RESIDUE, cleanup
    message RELOCATED, relocated
    neg edi
    sub rsp, 8
    call g_strerror wrt ..plt
    add rsp, 8
    mov rsi, rax
    lea rdi, [failure]
    call translate
    xor eax, eax
    jmp g_strdup_printf wrt ..plt

; Los mensajes se traducen antes de copiarlos: la interfaz ya no reconoce la
; copia. translate cambia rdi por su traducción; solo altera además rax.
copy_message:
    call translate
    jmp g_strdup wrt ..plt
translate:
    mov rax, [rel tr wrt ..got]
    test rax, rax
    jz .done
    call rax
    mov rdi, rax
.done:
    ret

; copy_staged(src, dst, cancel). El directorio padre se abre una sola vez.
; -48 nombre auxiliar, -112 contexto, -256 stat, -264 ruta del padre,
; -416 identidad del padre. Mantener su descriptor abierto impide que
; el cambio de un enlace redirija escrituras o el borrado de temporales.
copy_staged:
    frame 432
    mov [rbp-424], rcx
    mov [rbp-428], r8d
    mov r12, rdi
    mov r15, rsi
    mov [rbp-112+Ctx.cancel], rdx
    mov qword [rbp-112+Ctx.owns_copy], 0
    mov rdi, rsi
    call g_path_get_dirname wrt ..plt
    mov [rbp-264], rax
    mov rsi, rax
    mov eax, 257
    mov edi, AT_FDCWD
    mov edx, PATH_DIR
    syscall
    mov ebx, eax
    test eax, eax
    js .return
    mov r13d, eax
    mov eax, 5
    mov edi, r13d
    lea rsi, [rbp-416]
    syscall
    mov ebx, eax
    test eax, eax
    js .close_parent
    mov edi, [rbp-428]
    test edi, edi
    js .parent_ok
    mov eax, 5
    lea rsi, [rbp-256]
    syscall
    mov ebx, RELOCATED
    test eax, eax
    js .close_parent
    mov rax, [rbp-256+ST_DEV]
    cmp rax, [rbp-416+ST_DEV]
    jne .close_parent
    mov rax, [rbp-256+ST_INO]
    cmp rax, [rbp-416+ST_INO]
    jne .close_parent
.parent_ok:
    mov rdi, r15
    mov esi, '/'
    call strrchr wrt ..plt
    lea r15, [rax+1]
    ; Cortocircuito de colisión. La garantía real es RENAME_NOREPLACE.
    mov eax, 262                     ; newfstatat
    mov edi, r13d
    mov rsi, r15
    lea rdx, [rbp-256]
    mov r10d, NOFOLLOW
    syscall
    mov ebx, -17
    test eax, eax
    jz .close_parent
    mov ebx, eax
    cmp eax, -2
    jne .close_parent
    mov eax, 262
    mov edi, AT_FDCWD
    mov rsi, r12
    lea rdx, [rbp-256]
    mov r10d, NOFOLLOW
    syscall
    mov ebx, eax
    test eax, eax
    js .close_parent
    mov eax, [rbp-256+ST_MODE]
    and eax, S_IFMT
    cmp eax, S_IFDIR
    jne .stage
    mov edi, r13d
    lea rsi, [rbp-256]
    call outside_source
    mov ebx, eax
    test eax, eax
    jnz .close_parent
.stage:
    call g_uuid_string_random wrt ..plt
    mov rbx, rax
    lea rdi, [hidden]
    mov rsi, rax
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov [rbp-48], rax
    mov rdi, rbx
    call g_free wrt ..plt
    mov eax, 258
    mov edi, r13d
    mov rsi, [rbp-48]
    mov edx, 0o700
    syscall
    mov ebx, eax
    test eax, eax
    js .free_name
    ; Guardar la identidad del auxiliar para no quitar una carpeta ajena
    ; que aparezca con su nombre mientras se copian los archivos.
    mov eax, 262
    mov edi, r13d
    mov rsi, [rbp-48]
    lea rdx, [rbp-256]
    mov r10d, NOFOLLOW
    syscall
    mov ebx, eax
    test eax, eax
    js .free_name
    mov rax, [rbp-256+ST_DEV]
    mov [rbp-112+Ctx.stage_dev], rax
    mov rax, [rbp-256+ST_INO]
    mov [rbp-112+Ctx.stage_ino], rax
    mov eax, 257
    mov edi, r13d
    mov rsi, [rbp-48]
    mov edx, OPEN_DIR
    syscall
    mov ebx, eax
    test eax, eax
    js .rmdir
    mov r14d, eax
    mov eax, 5                       ; fstat
    mov edi, r14d
    lea rsi, [rbp-256]
    syscall
    mov ebx, eax
    test eax, eax
    js .close_stage
    call .same_stage
    mov ebx, eax
    test eax, eax
    jnz .close_stage
    mov edi, BLOCK+HELD*4
    call g_malloc wrt ..plt
    mov [rbp-112+Ctx.buffer], rax
    mov qword [rbp-112+Ctx.held], 0
    mov edi, AT_FDCWD
    mov rsi, r12
    mov edx, r14d
    lea rcx, [item]
    lea r8, [rbp-112]
    mov r9d, MAX_DEPTH
    call copy_node
    lea rdi, [rbp-112]
    mov esi, eax
    call flush_held                  ; nada se publica sin todos sus fsync
    mov ebx, eax
    mov rdi, [rbp-112+Ctx.buffer]
    call g_free wrt ..plt
    test ebx, ebx
    jnz .rollback
    ; El cliente con historial firma el árbol todavía privado. De este modo
    ; una edición de terceros posterior al rename no se toma como propia.
    ; El ABI simple y la variante GTK no necesitan un historial.
    mov rdx, [rbp-424]
    test rdx, rdx
    jz .revalidate
    mov rax, [rel undo_before_publish wrt ..got]
    test rax, rax
    jz .revalidate
    mov edi, r14d
    lea rsi, [item]
    call rax
.revalidate:
    ; Volver a comprobar la ruta visible al usuario antes de publicar.
    mov eax, 262
    mov edi, AT_FDCWD
    mov rsi, [rbp-264]
    lea rdx, [rbp-256]
    xor r10d, r10d
    syscall
    mov ebx, RELOCATED
    test eax, eax
    js .rollback
    mov rax, [rbp-256+ST_DEV]
    cmp rax, [rbp-416+ST_DEV]
    jne .rollback
    mov rax, [rbp-256+ST_INO]
    cmp rax, [rbp-416+ST_INO]
    jne .rollback
    call .lookup_stage
    test eax, eax
    jnz .rollback
    call .same_copy
    test eax, eax
    jnz .residue
    mov rdi, [rbp-112+Ctx.cancel]
    call check_cancel
    mov ebx, eax
    test eax, eax
    jnz .rollback
    mov eax, 316                     ; punto de publicación de la copia completa
    mov edi, r14d
    lea rsi, [item]
    mov edx, r13d
    mov r10, r15
    mov r8d, NOREPLACE
    syscall
    mov ebx, eax
    test eax, eax
    jnz .publish_failed
    mov rcx, [rbp-424]
    test rcx, rcx
    jz .close_stage
    movdqu xmm0, [rbp-112+Ctx.copy_dev]
    movdqu [rcx], xmm0
    jmp .close_stage
.publish_failed:
.rollback:
    ; Si ha aparecido otra entrada con el nombre temporal, no publicarla
    ; ni limpiarla. Solo se revierte la raíz creada por esta operación.
    cmp qword [rbp-112+Ctx.owns_copy], 0
    je .close_stage
    call .same_copy
    test eax, eax
    jnz .residue
    mov edi, r14d
    lea rsi, [item]
    mov edx, MAX_DEPTH
    call purge_node
    test eax, eax
    jz .close_stage
.residue:
    mov ebx, RESIDUE
.close_stage:
    mov eax, 3
    mov edi, r14d
    syscall
.rmdir:
    call .lookup_stage
    test eax, eax
    jnz .free_name
    mov eax, 263                     ; unlinkat solo sobre el auxiliar vacío
    mov edi, r13d
    mov rsi, [rbp-48]
    mov edx, REMOVEDIR
    syscall
.free_name:
    mov rdi, [rbp-48]
    call g_free wrt ..plt
.close_parent:
    mov eax, 3
    mov edi, r13d
    syscall
.return:
    mov rdi, [rbp-264]
    call g_free wrt ..plt
    mov eax, ebx
    done

.lookup_stage:
    mov eax, 262
    mov edi, r13d
    mov rsi, [rbp-48]
    lea rdx, [rbp-256]
    mov r10d, NOFOLLOW
    syscall
    test eax, eax
    js .different
.same_stage:
    mov eax, RELOCATED
    mov rdx, [rbp-256+ST_DEV]
    cmp rdx, [rbp-112+Ctx.stage_dev]
    jne .different
    mov rdx, [rbp-256+ST_INO]
    cmp rdx, [rbp-112+Ctx.stage_ino]
    jne .different
    xor eax, eax
.different:
    ret

.same_copy:
    mov eax, RESIDUE
    cmp qword [rbp-112+Ctx.owns_copy], 0
    je .different
    mov eax, 262
    mov edi, r14d
    lea rsi, [item]
    lea rdx, [rbp-256]
    mov r10d, NOFOLLOW
    syscall
    test eax, eax
    js .different
    mov eax, RESIDUE
    mov rdx, [rbp-256+ST_DEV]
    cmp rdx, [rbp-112+Ctx.copy_dev]
    jne .different
    mov rdx, [rbp-256+ST_INO]
    cmp rdx, [rbp-112+Ctx.copy_ino]
    jne .different
    xor eax, eax
    ret

; Asciende desde el descriptor de destino hasta la raíz y compara dispositivo
; e inodo. Esto detecta alias por enlaces de los antecesores, sin prefijos.
outside_source:
    frame 208
    mov r12, rsi
    mov r13d, 4096
    mov eax, 257
    lea rsi, [dot]
    mov edx, PATH_DIR
    syscall
    test eax, eax
    js .return
    mov ebx, eax
    mov r14, -1
    mov r15, -1
.next:
    mov eax, 5
    mov edi, ebx
    lea rsi, [rbp-208]
    syscall
    test eax, eax
    js .close
    mov r8, [rbp-208+ST_DEV]
    mov r9, [rbp-208+ST_INO]
    cmp r8, [r12+ST_DEV]
    jne .root
    mov eax, INSIDE
    cmp r9, [r12+ST_INO]
    je .close
.root:
    xor eax, eax
    cmp r8, r14
    jne .ascend
    cmp r9, r15
    je .close
.ascend:
    mov r14, r8
    mov r15, r9
    mov eax, DEEP
    dec r13d
    jz .close
    mov eax, 257
    mov edi, ebx
    lea rsi, [up]
    mov edx, PATH_DIR
    syscall
    test eax, eax
    js .close
    mov edi, ebx
    mov ebx, eax
    mov eax, 3
    syscall
    jmp .next
.close:
    mov r12d, eax
    mov eax, 3
    mov edi, ebx
    syscall
    mov eax, r12d
.return:
    done

; copy_node(src_fd, src_name, dst_fd, dst_name, ctx, depth)
; No confiar en d_type. Comprobar la identidad después de abrir y de nuevo
; al terminar la lectura. Ningún open de un hijo sigue un enlace simbólico.
; -44 profundidad, -48 tipo, -192 stat original, -336 stat de verificación,
; -340 banderas del destino para repetir su apertura.
copy_node:
    frame 352
    mov r12d, edi
    mov r13, rsi
    mov r14d, edx
    mov r15, rcx
    mov rbx, r8
    mov [rbp-44], r9d
    mov rdi, [rbx+Ctx.cancel]
    call check_cancel
    test eax, eax
    jnz .exit
    mov eax, 262
    mov edi, r12d
    mov rsi, r13
    lea rdx, [rbp-192]
    mov r10d, NOFOLLOW
    syscall
    test eax, eax
    js .exit
    mov edx, [rbp-192+ST_MODE]
    and edx, S_IFMT
    mov [rbp-48], edx
    cmp edx, S_IFLNK
    je .symlink
    cmp edx, S_IFREG
    je .regular
    mov eax, SPECIAL
    cmp edx, S_IFDIR
    jne .exit
    mov eax, DEEP
    cmp dword [rbp-44], 0
    je .exit
    mov rax, [rbp-192+ST_DEV]
    cmp rax, [rbx+Ctx.stage_dev]
    jne .directory
    mov rdx, [rbp-192+ST_INO]
    mov eax, INSIDE
    cmp rdx, [rbx+Ctx.stage_ino]
    je .exit
.directory:
    mov edx, OPEN_DIR
    jmp .open
.regular:
    mov edx, O_CLOEXEC|O_NOFOLLOW|O_NONBLOCK|O_NOCTTY
.open:
    mov eax, 257
    mov edi, r12d
    mov rsi, r13
    syscall
    cmp eax, -24                     ; EMFILE: soltar los pendientes y repetir
    jne .opened
    cmp qword [rbx+Ctx.held], 0
    je .opened
    mov rdi, rbx
    xor esi, esi
    call flush_held
    test eax, eax
    jnz .exit
    mov edx, [rbp-48]
    cmp edx, S_IFREG
    je .regular
    jmp .directory
.opened:
    test eax, eax
    js .exit
    mov r12d, eax
    call .verify
    test eax, eax
    jnz .close_src
    cmp dword [rbp-48], S_IFDIR
    jne .new_file
    mov eax, 258
    mov edi, r14d
    mov rsi, r15
    mov edx, 0o700
    syscall
    test eax, eax
    js .close_src
    call .mark_root
    test eax, eax
    js .close_src
    mov edx, OPEN_DIR
    jmp .open_dest
.new_file:
    mov edx, NEW_FILE
    mov r10d, 0o600
.open_dest:
    mov [rbp-340], edx               ; banderas, por si hay que repetir
    mov eax, 257
    mov edi, r14d
    mov rsi, r15
    syscall
    cmp eax, -24
    jne .opened_dest
    cmp qword [rbx+Ctx.held], 0
    je .opened_dest
    mov rdi, rbx
    xor esi, esi
    call flush_held
    test eax, eax
    jnz .close_src
    mov edx, [rbp-340]
    mov r10d, 0o600
    jmp .open_dest
.opened_dest:
    test eax, eax
    js .close_src
    mov r13d, eax
    cmp dword [rbp-48], S_IFDIR
    je .dir_ready
    call .mark_root
    mov r14d, r13d
    test eax, eax
    js .close_dest
.dir_ready:
    mov r14d, r13d
    mov edi, r12d
    mov esi, r14d
    mov rdx, rbx
    cmp dword [rbp-48], S_IFDIR
    jne .data
    mov ecx, [rbp-44]
    dec ecx
    call walk
    jmp .post
.data:
    mov rcx, [rbp-192+ST_SIZE]
    mov r8, [rbp-192+ST_BLOCKS]
    call transfer
.post:
    test eax, eax
    jnz .close_dest
    call .verify
    test eax, eax
    jnz .close_dest
    ; No propagar setuid, setgid ni sticky. Mantener lectura y acceso del
    ; propietario en carpetas para poder limpiar el auxiliar si falla el lote.
    mov esi, [rbp-192+ST_MODE]
    and esi, 0o777
    cmp dword [rbp-48], S_IFDIR
    jne .mode
    or esi, 0o500
.mode:
    mov eax, 91                      ; fchmod
    mov edi, r14d
    syscall
    test eax, eax
    js .close_dest
    mov eax, 280                     ; utimensat(fd, NULL, tiempos, 0)
    mov edi, r14d
    xor esi, esi
    lea rdx, [rbp-192+ST_ATIME]
    xor r10d, r10d
    syscall
    test eax, eax
    js .close_dest
    cmp dword [rbp-48], S_IFDIR
    je .close_dest
    mov eax, 277                     ; sync_file_range(WRITE): adelantar la
    mov edi, r14d                    ; escritura. Sus errores cuentan: el fsync
    xor esi, esi                     ; posterior puede no repetirlos.
    xor edx, edx
    mov r10d, 2
    syscall
    cmp eax, -38                     ; sin la llamada, queda el fsync
    je .queued
    test eax, eax
    js .close_dest
.queued:
    mov rax, [rbx+Ctx.held]
    mov rcx, [rbx+Ctx.buffer]
    mov [rcx+rax*4+BLOCK], r14d
    inc rax
    mov [rbx+Ctx.held], rax
    cmp rax, HELD
    mov eax, 0                       ; mov conserva las banderas
    jb .held
    mov rdi, rbx
    xor esi, esi
    call flush_held
.held:
    jmp .close_src
.close_dest:
    mov r13d, eax
    mov eax, 3
    mov edi, r14d
    syscall
    test r13d, r13d
    cmovnz eax, r13d
.close_src:
    mov r13d, eax
    mov eax, 3
    mov edi, r12d
    syscall
    mov eax, r13d
.exit:
    done

.symlink:
    mov eax, 267                     ; readlinkat, conservar el texto literal
    mov edi, r12d
    mov rsi, r13
    mov rdx, [rbx+Ctx.buffer]
    mov r10d, BLOCK-1
    syscall
    test eax, eax
    js .exit
    cmp eax, BLOCK-1
    jb .link
    mov eax, -36
    jmp .exit
.link:
    mov rdi, [rbx+Ctx.buffer]
    mov byte [rdi+rax], 0
    mov eax, 266                     ; symlinkat
    mov esi, r14d
    mov rdx, r15
    syscall
    test eax, eax
    js .exit
    call .mark_root
    jmp .exit

.mark_root:
    xor eax, eax
    cmp dword [rbp-44], MAX_DEPTH
    jne .marked
    mov eax, 262
    mov edi, r14d
    mov rsi, r15
    lea rdx, [rbp-336]
    mov r10d, NOFOLLOW
    syscall
    test eax, eax
    js .marked
    mov rdx, [rbp-336+ST_DEV]
    mov [rbx+Ctx.copy_dev], rdx
    mov rdx, [rbp-336+ST_INO]
    mov [rbx+Ctx.copy_ino], rdx
    mov qword [rbx+Ctx.owns_copy], 1
.marked:
    ret

.verify:
    mov eax, 5
    mov edi, r12d
    lea rsi, [rbp-336]
    syscall
    test eax, eax
    js .verified
    mov eax, CHANGED
%macro compare_field 1
    mov rdx, [rbp-192+%1]
    cmp rdx, [rbp-336+%1]
    jne .verified
%endmacro
    compare_field ST_DEV
    compare_field ST_INO
    compare_field ST_SIZE
    compare_field ST_MTIME
    compare_field ST_MTIME+8
    compare_field ST_CTIME
    compare_field ST_CTIME+8
    xor eax, eax
.verified:
    ret

; flush_held(ctx, error) asegura y cierra los descriptores pendientes. Con un
; error previo o una cancelación solo cierra. Devuelve el primer error.
flush_held:
    frame 48
    mov rbx, rdi
    mov r12d, esi
    xor r13d, r13d
.next:
    cmp r13, [rbx+Ctx.held]
    jae .done
    mov rax, [rbx+Ctx.buffer]
    mov r14d, [rax+r13*4+BLOCK]
    test r12d, r12d
    jnz .close
    mov rdi, [rbx+Ctx.cancel]
    call check_cancel
    mov r12d, eax
    test eax, eax
    jnz .close
    mov eax, 74                      ; fsync, errores diferidos antes de publicar
    mov edi, r14d
    syscall
    mov r12d, eax
.close:
    mov eax, 3
    mov edi, r14d
    syscall
    test r12d, r12d
    cmovz r12d, eax
    inc r13
    jmp .next
.done:
    mov qword [rbx+Ctx.held], 0
    mov eax, r12d
    done

; transfer(fd_in, fd_out, ctx, expected_size, blocks). Gestiona EINTR,
; escrituras parciales y cancelación por bloque. Si hay huecos grandes,
; saltarlos en ambos descriptores para no materializar gigabytes de ceros.
transfer:
    frame 64
    mov r12d, edi
    mov r13d, esi
    mov rbx, rdx
    mov [rbp-48], rcx
    mov [rbp-56], rcx
    shr rcx, 9                      ; st_blocks cuenta sectores de 512 bytes
    cmp r8, rcx
    setb byte [rbp-57]
.read:
    mov rdi, [rbx+Ctx.cancel]
    call check_cancel
    test eax, eax
    jnz .exit
    cmp byte [rbp-57], 0
    je .plain
    cmp qword [rbp-48], BLOCK
    jbe .plain
    mov eax, 8                      ; lseek(fd_in, posición, SEEK_DATA)
    mov edi, r12d
    mov rsi, [rbp-56]
    sub rsi, [rbp-48]
    mov edx, 3
    syscall
    cmp rax, -6                     ; ENXIO, hueco hasta el final
    je .last_hole
    test rax, rax
    js .fallback
    cmp rax, rsi
    je .plain
    jb .changed
    cmp rax, [rbp-56]
    ja .changed
    mov rsi, rax
    mov eax, 8                      ; lseek(fd_out, posición, SEEK_SET)
    mov edi, r13d
    xor edx, edx
    syscall
    test rax, rax
    js .exit
    mov rdx, [rbp-56]
    sub rdx, rax
    mov rcx, [rbp-48]
    sub rcx, rdx
    lock add [fs_copy_bytes], rcx
    mov [rbp-48], rdx
    jmp .plain
.last_hole:
    mov eax, 77                     ; ftruncate para conservar la longitud
    mov edi, r13d
    mov rsi, [rbp-56]
    syscall
    test rax, rax
    js .exit
    mov rdx, [rbp-48]
    lock add [fs_copy_bytes], rdx
    jmp .exit
.fallback:
    cmp eax, -22
    je .disable_seek
    cmp eax, -95
    jne .exit
.disable_seek:
    mov byte [rbp-57], 0
.plain:
    xor eax, eax                     ; read
    mov edi, r12d
    mov rsi, [rbx+Ctx.buffer]
    mov edx, BLOCK
    syscall
    cmp eax, -4
    je .read
    test eax, eax
    js .exit
    jz .eof
    sub [rbp-48], rax
    jc .changed
    mov r14, [rbx+Ctx.buffer]
    mov r15, rax
.write:
    mov eax, 1                       ; write
    mov edi, r13d
    mov rsi, r14
    mov rdx, r15
    syscall
    cmp eax, -4
    je .write
    test eax, eax
    js .exit
    jz .short
    lock add [fs_copy_bytes], rax
    add r14, rax
    sub r15, rax
    jnz .write
    jmp .read
.short:
    mov eax, -5
    jmp .exit
.eof:
    cmp qword [rbp-48], 0
    je .exit
.changed:
    mov eax, CHANGED
.exit:
    done

; walk(dir_in, dir_out, ctx, depth). ctx=NULL únicamente durante la
; reversión de nuestra copia privada. Cada nivel conserva su propio lote
; de entradas y no depende de que la ruta concatenada quepa en PATH_MAX.
walk:
    frame 4160
    mov r12d, edi
    mov r13d, esi
    mov rbx, rdx
    mov [rbp-44], ecx
.more:
    mov eax, 217                     ; getdents64
    mov edi, r12d
    lea rsi, [rbp-4160]
    mov edx, 4096
    syscall
    cmp eax, -4
    je .more
    test eax, eax
    jle .exit
    lea r14, [rbp-4160]
    lea r15, [r14+rax]
.next:
    lea rsi, [r14+19]                ; linux_dirent64.d_name
    cmp byte [rsi], '.'
    jne .child
    cmp byte [rsi+1], 0
    je .skip
    cmp word [rsi+1], '.'
    je .skip
.child:
    mov edi, r12d
    test rbx, rbx
    jz .purge
    mov edx, r13d
    mov rcx, rsi
    mov r8, rbx
    mov r9d, [rbp-44]
    call copy_node
    jmp .test
.purge:
    mov edx, [rbp-44]
    call purge_node
.test:
    test eax, eax
    jnz .exit
.skip:
    movzx eax, word [r14+16]         ; d_reclen
    add r14, rax
    cmp r14, r15
    jb .next
    jmp .more
.exit:
    done

; purge_node(dirfd, name, depth) solo recibe el descriptor privado o el de
; sus hijos. No sigue enlaces y se ejecuta incluso después de cancelar.
purge_node:
    frame 48
    mov r12d, edi
    mov r13, rsi
    mov r14d, edx
    mov eax, 263
    xor edx, edx
    syscall
    cmp eax, -2
    je .gone
    cmp eax, -21                    ; EISDIR
    jne .exit
    mov eax, DEEP
    test r14d, r14d
    jz .exit
    mov eax, 257
    mov edx, OPEN_DIR
    syscall
    test eax, eax
    js .exit
    mov r15d, eax
    mov eax, 91                     ; fchmod de un hijo ya hecho de solo lectura
    mov edi, r15d
    mov esi, 0o700
    syscall
    mov edi, r15d
    mov esi, -1
    xor edx, edx
    lea ecx, [r14-1]
    call walk
    mov ebx, eax
    mov eax, 3
    mov edi, r15d
    syscall
    mov eax, ebx
    test eax, eax
    jnz .exit
    mov eax, 263
    mov edi, r12d
    mov rsi, r13
    mov edx, REMOVEDIR
    syscall
    jmp .exit
.gone:
    xor eax, eax
.exit:
    done

section .note.GNU-stack noalloc noexec nowrite progbits
