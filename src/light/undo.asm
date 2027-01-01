; Faro · deshacer local por elemento, Linux x86-64, SysV.
;
; La cola de acciones llama a undo_begin() una vez por lote. En el mismo
; trabajador llama a undo_before(op, origen, destino) antes de la operación
; y a undo_after(op, origen, destino) SOLO si se publicó correctamente.
; Los nombres son rutas absolutas visibles, nunca /proc/self/fd/N.
;
; Cada entrada conserva descriptores O_PATH del objeto y sus padres. La
; identidad se comprueba también por ruta. Para árboles se cotejan los
; nombres, inodos, tamaños, permisos, mtime y ctime de todos los miembros.
; Si no se puede demostrar la correspondencia, no se toca el elemento.
; No hay borrado definitivo de archivos del usuario. La única desvinculación
; directa es el recibo .trashinfo verificado, después de restaurar su objeto.

%include "abi.inc"
bits 64
default rel
global undo_begin, undo_before, undo_after, undo_request
global undo_cancel, undo_available, undo_clear
global undo_receipt:data, undo_before_publish:function, undo_interrupt:function
extern action_busy, faro_fs_action, notify_user, refresh_view, queue_update, fm_path
extern tr:weak                   ; las pruebas enlazan este módulo sin i18n.asm

%define DIR_NEW        1
%define FILE_NEW       2
%define RENAME         3
%define COPY           4
%define MOVE           5
%define TRASH          6
%define MAX_ENTRIES   24
%define MAX_NODES  32768
%define MAX_DEPTH    128
%define AT_FDCWD    -100
%define NOFOLLOW    0x100
%define OPEN_PARENT 0x290000     ; O_PATH | O_DIRECTORY | O_CLOEXEC
%define OPEN_LEAF   0x2a0000     ; O_PATH | O_NOFOLLOW | O_CLOEXEC
%define OPEN_DIR    0x0b0000     ; O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
%define OPEN_INFO   0x0a0800     ; O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC

; struct stat de Linux x86-64
%define DEV            0
%define INO            8
%define LINKS         16
%define MODE          24
%define UID           28
%define SIZE          48
%define MTIME         88
%define CTIME        104
%define S_IFMT    0xf000
%define S_IFDIR   0x4000
%define S_IFREG   0x8000
%define S_IFLNK   0xa000

struc Route
    .full:     resq 1
    .dir:      resq 1
    .name:     resq 1
    .dirfd:    resd 1
    .pad:      resd 1
endstruc

struc Sig
    .tree:     resb 32             ; SHA-256 de metadatos, sin atime
    .change:   resb 16             ; ctime de la raíz, cambia en renameat2
endstruc

struc Rec
    .next:     resq 1
    .op:       resd 1
    .ready:    resd 1
    .sealed:   resq 1              ; número de nodos firmados antes de publicar
    .objfd:    resd 1
    .infofd:   resd 1
    .old:      resb Route_size     ; ruta de origen inicial
    .now:      resb Route_size     ; resultado de la operación
    .info:     resb Route_size     ; recibo de la papelera XDG
    .before:   resb 144
    .current:  resb Sig_size
    .receipt:  resb Sig_size
endstruc

section .rodata
trash_files: db "Trash/files",0
trash_info:  db "Trash/info",0
info_suffix: db ".trashinfo",0
info_group:  db "Trash Info",0
info_path:   db "Path",0
info_date:   db "DeletionDate",0
msg busy_msg, "Hay una operación de archivos en curso."
msg empty_msg, "No hay acciones que deshacer en esta ventana."
msg working_msg, "Comprobando el último cambio…"
msg stop_msg, "Cancelando…"
msg stopped_msg, "Se canceló Deshacer."
msg stale_msg, "El elemento o su ubicación cambió. No se deshizo la acción."
msg lost_msg, "No se pudo comprobar el último cambio. No se modificó nada."
msg trash_msg, "No se identificó el elemento con certeza. Revisa la papelera del sistema."
msg taken_msg, "El nombre original está ocupado. Libéralo y vuelve a pulsar Ctrl+Z."
msg failed_msg, "No se pudo recuperar el elemento en su ubicación original."
msg sent_msg, "«%s» se movió a la papelera."
msg restored_msg, "Se recuperó «%s»."
msg info_msg, "Se recuperó el elemento. No se retiró su recibo de la papelera."

section .bss
alignb 16
undo_receipt: resq 2        ; dev, ino publicados por faro_fs_action_record
history:      resq 1
pending:      resq 1
token:        resq 1
stop:         resd 1
discard:      resd 1
changed:      resd 1
receipt_left: resd 1

section .text

; rdi = su traducción, antes de copiar o usar como formato un texto de msg.
; Solo cambia rax, rdi y las banderas.
translate:
    mov rax, [rel tr wrt ..got]
    test rax, rax
    jz .done
    call rax
    mov rdi, rax
.done:
    ret

; Estas funciones solo se invocan con action_busy a cero en el hilo gráfico,
; o desde el único trabajador autorizado a mutar el historial.
func new_entry
    mov edi, Rec_size
    ccall g_malloc0
    mov dword [rax+Rec.objfd], -1
    mov dword [rax+Rec.infofd], -1
    mov dword [rax+Rec.old+Route.dirfd], -1
    mov dword [rax+Rec.now+Route.dirfd], -1
    mov dword [rax+Rec.info+Route.dirfd], -1
    finish

close_fd:
    test edi, edi
    js .end
    mov eax, 3
    syscall
.end:
    ret

func route_release
    mov rbx, rdi
    mov edi, [rbx+Route.dirfd]
    call close_fd
    mov rdi, [rbx+Route.full]
    ccall g_free
    mov rdi, [rbx+Route.dir]
    ccall g_free
    mov rdi, [rbx+Route.name]
    ccall g_free
    finish

func release
    mov rbx, rdi
    test rbx, rbx
    jz .end
    mov edi, [rbx+Rec.objfd]
    call close_fd
    mov edi, [rbx+Rec.infofd]
    call close_fd
    lea rdi, [rbx+Rec.old]
    call route_release
    lea rdi, [rbx+Rec.now]
    call route_release
    lea rdi, [rbx+Rec.info]
    call route_release
    mov rdi, rbx
    ccall g_free
.end:
    finish

func pop_entry
    mov rdi, [history]
    test rdi, rdi
    jz .end
    mov rax, [rdi+Rec.next]
    mov [history], rax
    call release
.end:
    finish

func push_entry
    mov rax, [history]
    mov [rdi+Rec.next], rax
    mov [history], rdi
    mov ecx, MAX_ENTRIES-1
.next:
    cmp qword [rdi+Rec.next], 0
    je .end
    mov rdi, [rdi+Rec.next]
    dec ecx
    jnz .next
    xor eax, eax
    xchg rax, [rdi+Rec.next]
    mov rdi, rax
    call release
.end:
    finish

undo_begin:
    ; Una sola vez por lote. No reiniciar la cancelación entre dos elementos.
    mov dword [stop], 0
    mov dword [changed], 0
drop_pending:
    xor edi, edi
    xchg rdi, [pending]
    jmp release

func undo_clear
    cmp dword [action_busy], 0
    jne .end
    call undo_begin
.next:
    cmp qword [history], 0
    je .end
    call pop_entry
    jmp .next
.end:
    finish

undo_available:
    xor eax, eax
    cmp dword [action_busy], 0
    jne .end
    cmp qword [history], 0
    setne al
.end:
    ret

; route_init(Route *, ruta) fija el directorio aunque la ruta contenga un
; enlace. Comparar su identidad antes de operar detecta cambios de destino.
func route_init
    mov rbx, rdi
    test rsi, rsi
    jz .bad
    cmp byte [rsi], '/'
    jne .bad
    cmp byte [rsi+1], 0
    je .bad
    mov rdi, rsi
    ccall g_strdup
    mov [rbx+Route.full], rax
    mov rdi, rax
    ccall g_path_get_basename
    mov [rbx+Route.name], rax
    cmp word [rax], '.'
    je .bad
    cmp word [rax], '..'
    jne .parent
    cmp byte [rax+2], 0
    je .bad
.parent:
    mov rdi, [rbx+Route.full]
    ccall g_path_get_dirname
    mov [rbx+Route.dir], rax
    mov rsi, rax
    mov eax, 257                   ; openat
    mov edi, AT_FDCWD
    mov edx, OPEN_PARENT
    syscall
    test eax, eax
    js .bad
    mov [rbx+Route.dirfd], eax
    mov eax, 1
    jmp .end
.bad:
    xor eax, eax
.end:
    finish

; same_id(fd, dirfd, name, flags). Los descriptores abiertos impiden
; confundir un inode reutilizado con el que intervino en la operación.
same_id:
    sub rsp, 288
    mov r10d, ecx
    mov r8d, esi
    mov r9, rdx
    mov rsi, rsp
    mov eax, 5                     ; fstat
    syscall
    test eax, eax
    js .bad
    mov edi, r8d
    mov rsi, r9
    lea rdx, [rsp+144]
    mov eax, 262                   ; newfstatat
    syscall
    test eax, eax
    js .bad
    mov rax, [rsp+DEV]
    cmp rax, [rsp+144+DEV]
    jne .bad
    mov rax, [rsp+INO]
    cmp rax, [rsp+144+INO]
    jne .bad
    mov eax, 1
    jmp .end
.bad:
    xor eax, eax
.end:
    add rsp, 288
    ret

parent_ok:
    mov rdx, [rdi+Route.dir]
    mov edi, [rdi+Route.dirfd]
    mov esi, AT_FDCWD
    xor ecx, ecx
    jmp same_id

leaf_ok:
    mov eax, esi
    mov rdx, [rdi+Route.name]
    mov esi, [rdi+Route.dirfd]
    mov edi, eax
    mov ecx, NOFOLLOW
    jmp same_id

open_leaf:
    mov rsi, [rdi+Route.name]
    mov edi, [rdi+Route.dirfd]
    mov edx, OPEN_LEAF
    mov eax, 257
    syscall
    ret

absent:
    sub rsp, 144
    mov rsi, [rdi+Route.name]
    mov edi, [rdi+Route.dirfd]
    mov rdx, rsp
    mov r10d, NOFOLLOW
    mov eax, 262
    syscall
    cmp eax, -2                    ; solo ENOENT acredita que falta
    sete al
    movzx eax, al
    add rsp, 144
    ret

; signature(Route *, fd, Sig *) -> número de entradas o cero al fallar.
; Incluye descendientes, también si el mtime del directorio no cambió.
func signature
    mov rbx, rdi
    mov r12d, esi
    mov r13, rdx
    call parent_ok
    test eax, eax
    jz .end
    mov rdi, rbx
    mov esi, r12d
    call leaf_ok
    test eax, eax
    jz .end
    mov edi, [rbx+Route.dirfd]
    mov rsi, [rbx+Route.name]
    mov rdx, r13
    call tree_hash
    test eax, eax
    jz .end
    mov r15d, eax
    mov rdi, rbx
    mov esi, r12d
    call leaf_ok
    test eax, eax
    jz .end
    ; El nombre visible del padre también puede haber cambiado durante
    ; el recorrido de una carpeta grande. Volver a resolverlo al finalizar.
    mov rdi, rbx
    call parent_ok
    test eax, eax
    jz .end
    mov eax, r15d
.end:
    finish

; tree_hash(dirfd, nombre, Sig*) -> cantidad de nodos o cero si no es fiable.
; Se llama tanto sobre el temporal privado como sobre el árbol publicado.
func tree_hash
    mov ebx, edi
    mov r12, rsi
    mov r13, rdx
    mov edi, 2                      ; G_CHECKSUM_SHA256
    ccall g_checksum_new
    mov r14, rax
    mov dword [rbp-48], 0
    mov edi, ebx
    mov rsi, r12
    mov rdx, r14
    lea rcx, [rbp-48]
    mov r8d, MAX_DEPTH
    mov r9, r13
    call hash_node
    mov r15d, eax
    test eax, eax
    jz .free
    mov qword [rbp-56], 32
    mov rdi, r14
    lea rsi, [r13+Sig.tree]
    lea rdx, [rbp-56]
    ccall g_checksum_get_digest
    mov r15d, [rbp-48]
.free:
    mov rdi, r14
    ccall g_checksum_free
    mov eax, r15d
    finish

; Hook opcional de fs.asm. El árbol sigue dentro del directorio de preparación.
; Si se modifica un descendiente al aparecer el nombre definitivo, la firma
; ya es inmutable. Nunca se adopta esa edición como parte de la copia.
func undo_before_publish
    lea rax, [undo_receipt]
    cmp rdx, rax
    jne .end
    mov rbx, [pending]
    test rbx, rbx
    jz .end
    cmp dword [rbx+Rec.op], COPY
    jne .end
    cmp dword [rbx+Rec.ready], 1
    jne .end
    lea rdx, [rbx+Rec.current]
    call tree_hash
    mov [rbx+Rec.sealed], eax
.end:
    finish

undo_interrupt:
    mov dword [stop], 1
    ret

; Los nombres se delimitan con NUL. El orden nativo es conservador ante
; reordenaciones. No se lee el contenido ni se sigue ningún enlace hijo.
; hash_node(dirfd, name, hash, contador, profundidad, firma_raíz_o_NULL)
func hash_node
    sub rsp, 4384                   ; dos struct stat y 4096 de getdents64
    mov r12d, edi
    mov r13, rsi
    mov rbx, rdx
    mov r14, rcx
    mov [rbp-48], r8d
    mov [rbp-56], r9
    cmp dword [stop], 0
    je .continue
    cmp dword [changed], 0           ; tras la publicación completar el recibo
    je .bad
.continue:
    inc dword [r14]
    cmp dword [r14], MAX_NODES
    ja .bad
    mov eax, 262
    mov rdx, rsp
    mov r10d, NOFOLLOW
    syscall
    test eax, eax
    js .bad
    mov rax, [rbp-56]
    test rax, rax
    jz .child
    movdqu xmm0, [rsp+CTIME]
    movdqu [rax+Sig.change], xmm0
    jmp .fields
.child:
    mov rdi, r13
    ccall strlen
    lea rdx, [rax+1]
    mov rdi, rbx
    mov rsi, r13
    ccall g_checksum_update
.fields:
    mov rdi, rbx
    mov rsi, rsp
    mov edx, 36                      ; dev, ino, nlink, mode, uid, gid
    ccall g_checksum_update
    mov rdi, rbx
    lea rsi, [rsp+SIZE]
    mov edx, 8
    ccall g_checksum_update
    mov rdi, rbx
    lea rsi, [rsp+MTIME]
    mov edx, 32
    cmp qword [rbp-56], 0
    je .times
    mov edx, 16                     ; el ctime raíz se guarda aparte
.times:
    ccall g_checksum_update
    mov eax, [rsp+MODE]
    and eax, S_IFMT
    cmp eax, S_IFDIR
    jne .ok
    cmp dword [rbp-48], 0
    je .bad
    mov edi, r12d
    mov rsi, r13
    mov edx, OPEN_DIR
    mov eax, 257
    syscall
    test eax, eax
    js .bad
    mov r12d, eax
    call .stable
    test eax, eax
    jz .close
.more:
    mov eax, 217                     ; getdents64
    mov edi, r12d
    lea rsi, [rsp+288]
    mov edx, 4096
    syscall
    cmp eax, -4
    je .more
    test eax, eax
    js .fail_close
    jz .final
    lea r13, [rsp+288]
    lea r15, [r13+rax]
.next:
    lea rsi, [r13+19]
    cmp byte [rsi], '.'
    jne .node
    cmp byte [rsi+1], 0
    je .skip
    cmp word [rsi+1], '.'
    je .skip
.node:
    mov edi, r12d
    mov rdx, rbx
    mov rcx, r14
    mov r8d, [rbp-48]
    dec r8d
    xor r9d, r9d
    call hash_node
    test eax, eax
    jz .close
.skip:
    movzx eax, word [r13+16]
    add r13, rax
    cmp r13, r15
    jb .next
    jmp .more
.final:
    call .stable
    jmp .close
.fail_close:
    xor eax, eax
.close:
    mov r13d, eax
    mov edi, r12d
    call close_fd
    mov eax, r13d
    jmp .end
.ok:
    mov eax, 1
    jmp .end
.bad:
    xor eax, eax
.end:
    add rsp, 4384
    finish
.stable:
    ; Al entrar por call, el stat original queda en rsp+8.
    mov eax, 5
    mov edi, r12d
    lea rsi, [rsp+8+144]
    syscall
    test eax, eax
    js .no
    lea rdi, [rsp+8]
    mov ecx, 2
    repe cmpsq
    jne .no
    lea rdi, [rsp+8+MTIME]
    lea rsi, [rsp+8+144+MTIME]
    mov ecx, 4
    repe cmpsq
    jne .no
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

; La papelera de GIO no devuelve el nombre final. Solo se acepta la papelera
; XDG local cuando el inode original SIGUE abierto, hay una única referencia
; al archivo y el recibo regular del usuario indica exactamente la misma ruta.
; En otras unidades o ante cualquier ambigüedad se remite a la papelera.
func find_trash
    sub rsp, 4096
    mov rbx, rdi
    ccall g_get_user_data_dir
    mov r14, rax
    mov rdi, rax
    lea rsi, [trash_files]
    xor edx, edx
    xor eax, eax
    ccall g_build_filename
    mov r15, rax
    mov rsi, rax
    mov edi, AT_FDCWD
    mov edx, OPEN_DIR
    mov eax, 257
    syscall
    mov r12d, eax
    test eax, eax
    js .bad
.more:
    mov edi, r12d
    mov rsi, rsp
    mov edx, 4096
    mov eax, 217
    syscall
    cmp eax, -4
    je .more
    test eax, eax
    jle .bad
    mov r13, rsp
    add rax, rsp
    mov [rbp-48], rax
.next:
    mov rax, [r13]                  ; d_ino es solo un filtro, no una prueba
    cmp rax, [rbx+Rec.before+INO]
    jne .skip
    cmp word [r13+19], '.'
    je .skip
    cmp word [r13+19], '..'
    jne .candidate
    cmp byte [r13+21], 0
    je .skip
.candidate:
    mov edi, [rbx+Rec.objfd]
    mov esi, r12d
    lea rdx, [r13+19]
    mov ecx, NOFOLLOW
    call same_id
    test eax, eax
    jnz .found
.skip:
    movzx eax, word [r13+16]
    add r13, rax
    cmp r13, [rbp-48]
    jb .next
    jmp .more
.found:
    mov rdi, r15
    lea rsi, [r13+19]
    xor edx, edx
    xor eax, eax
    ccall g_build_filename
    mov [rbp-56], rax
    lea rdi, [rbx+Rec.now]
    mov rsi, rax
    call route_init
    mov [rbp-64], eax
    mov rdi, [rbp-56]
    ccall g_free
    cmp dword [rbp-64], 0
    je .bad
    lea rdi, [r13+19]
    lea rsi, [info_suffix]
    xor edx, edx
    xor eax, eax
    ccall g_strconcat
    mov r13, rax
    mov rdi, r14
    lea rsi, [trash_info]
    mov rdx, rax
    xor ecx, ecx
    xor eax, eax
    ccall g_build_filename
    mov r14, rax
    mov rdi, r13
    ccall g_free
    lea rdi, [rbx+Rec.info]
    mov rsi, r14
    call route_init
    mov r13d, eax
    mov rdi, r14
    ccall g_free
    test r13d, r13d
    jz .bad
    mov edi, [rbx+Rec.info+Route.dirfd]
    mov rsi, [rbx+Rec.info+Route.name]
    mov rdx, rsp
    mov r10d, NOFOLLOW
    mov eax, 262
    syscall
    test eax, eax
    js .bad
    mov eax, [rsp+MODE]
    and eax, S_IFMT
    cmp eax, S_IFREG
    jne .bad
    mov edx, OPEN_INFO
    mov eax, 257
    syscall
    test eax, eax
    js .bad
    mov [rbx+Rec.infofd], eax
    lea rdi, [rbx+Rec.info]
    mov esi, eax
    lea rdx, [rbx+Rec.receipt]
    call signature
    cmp eax, 1
    jne .bad
    mov rdi, rbx
    call metadata_ok
    jmp .finish
.bad:
    xor eax, eax
.finish:
    mov r13d, eax
    mov edi, r12d
    call close_fd
    mov rdi, r15
    ccall g_free
    mov eax, r13d
    add rsp, 4096
    finish

; Parsear un recibo completo y acotado. pread sobre el descriptor original
; evita volver a resolver la ruta para leer su contenido.
func metadata_ok
    sub rsp, 16384
    mov rbx, rdi
    mov edi, [rbx+Rec.infofd]
    mov rsi, rsp
    mov eax, 5
    syscall
    test eax, eax
    js .bad
    mov eax, [rsp+MODE]
    and eax, S_IFMT
    cmp eax, S_IFREG
    jne .bad
    cmp qword [rsp+LINKS], 1
    jne .bad
    mov eax, 102                    ; getuid
    syscall
    cmp eax, [rsp+UID]
    jne .bad
    mov r12, [rsp+SIZE]
    test r12, r12
    jz .bad
    cmp r12, 16384
    ja .bad
    mov edi, [rbx+Rec.infofd]
    mov rsi, rsp
    mov rdx, r12
    xor r10d, r10d
    mov eax, 17                     ; pread64
    syscall
    cmp rax, r12
    jne .bad
    mov rdi, rsp
    xor esi, esi
    mov rdx, r12
    ccall memchr
    test rax, rax
    jnz .bad
    ccall g_key_file_new
    mov r13, rax
    xor r15d, r15d
    mov rdi, rax
    mov rsi, rsp
    mov rdx, r12
    xor ecx, ecx
    xor r8d, r8d
    ccall g_key_file_load_from_data
    test eax, eax
    jz .free
    mov rdi, r13
    lea rsi, [info_group]
    lea rdx, [info_date]
    xor ecx, ecx
    ccall g_key_file_has_key
    test eax, eax
    jz .free
    mov rdi, r13
    lea rsi, [info_group]
    lea rdx, [info_path]
    xor ecx, ecx
    ccall g_key_file_get_value
    test rax, rax
    jz .free
    mov r12, rax
    mov rdi, rax
    xor esi, esi
    ccall g_uri_unescape_string
    mov r14, rax
    mov rdi, r12
    ccall g_free
    test r14, r14
    jz .free
    mov rdi, r14
    mov rsi, [rbx+Rec.old+Route.full]
    ccall strcmp
    test eax, eax
    setz r15b
    mov rdi, r14
    ccall g_free
.free:
    mov rdi, r13
    ccall g_key_file_unref
    mov eax, r15d
    jmp .end
.bad:
    xor eax, eax
.end:
    add rsp, 16384
    finish

; Preparar una entrada pendiente. No se inserta si faro_fs_action falla.
func undo_before
    mov r12d, edi
    mov r13, rsi
    mov r14, rdx
    call drop_pending
    pxor xmm0, xmm0
    movdqu [undo_receipt], xmm0
    call new_entry
    mov rbx, rax
    mov [pending], rax
    mov [rbx+Rec.op], r12d
    cmp r12d, DIR_NEW
    jb .end
    cmp r12d, TRASH
    ja .end
    cmp r12d, FILE_NEW
    jbe .dest
    lea rdi, [rbx+Rec.old]
    mov rsi, r13
    call route_init
    test eax, eax
    jz .end
    lea rdi, [rbx+Rec.old]
    call open_leaf
    test eax, eax
    js .end
    mov [rbx+Rec.objfd], eax
    mov edi, eax
    lea rsi, [rbx+Rec.before]
    mov eax, 5
    syscall
    test eax, eax
    js .end
    cmp r12d, TRASH
    jne .copy
    mov eax, [rbx+Rec.before+MODE]
    and eax, S_IFMT
    cmp eax, S_IFDIR
    je .ready
    cmp qword [rbx+Rec.before+LINKS], 1
    jne .end
    jmp .ready
.copy:
    cmp r12d, COPY
    jne .dest
    ; El objeto que se deshará será la copia, no el original.
    mov edi, [rbx+Rec.objfd]
    call close_fd
    mov dword [rbx+Rec.objfd], -1
    mov edi, [rbx+Rec.old+Route.dirfd]
    call close_fd
    mov dword [rbx+Rec.old+Route.dirfd], -1
.dest:
    lea rdi, [rbx+Rec.now]
    mov rsi, r14
    call route_init
    test eax, eax
    jz .end
    lea rdi, [rbx+Rec.now]
    call absent
    test eax, eax
    jz .end
.ready:
    cmp r12d, FILE_NEW
    jbe .accept
    cmp r12d, COPY
    je .accept
    ; Mover, renombrar y enviar a papelera conservan el inode. Registrar
    ; sus descendientes en origen, antes de que aparezca la nueva ubicación.
    lea rdi, [rbx+Rec.old]
    mov esi, [rbx+Rec.objfd]
    lea rdx, [rbx+Rec.current]
    call signature
    test eax, eax
    jz .end
    mov [rbx+Rec.sealed], eax
.accept:
    mov dword [rbx+Rec.ready], 1
.end:
    finish

; Si hubo una publicación pero no hay evidencia fiable, insertar una barrera:
; el siguiente Ctrl+Z nunca debe revertir en silencio una operación anterior.
func undo_after
    sub rsp, 144
    mov r12d, edi
    mov r13, rsi
    mov r14, rdx
    xor ebx, ebx
    xchg rbx, [pending]
    test rbx, rbx
    jz .block
    cmp dword [rbx+Rec.ready], 1
    jne .block
    cmp r12d, [rbx+Rec.op]
    jne .block
    mov rdi, r13
    mov rsi, [rbx+Rec.old+Route.full]
    ccall g_strcmp0
    test eax, eax
    jnz .block
    mov rdi, r14
    mov rsi, [rbx+Rec.now+Route.full]
    ccall g_strcmp0
    test eax, eax
    jnz .block
    cmp r12d, TRASH
    jne .identify
    mov rdi, rbx
    call find_trash
    test eax, eax
    jz .block
.identify:
    cmp dword [rbx+Rec.objfd], 0
    jge .held
    lea rdi, [rbx+Rec.now]
    call open_leaf
    test eax, eax
    js .block
    mov [rbx+Rec.objfd], eax
.held:
    mov edi, [rbx+Rec.objfd]
    mov rsi, rsp
    mov eax, 5
    syscall
    test eax, eax
    js .block
    cmp r12d, FILE_NEW
    jbe .receipt
    cmp r12d, COPY
    jne .type
.receipt:
    ; El descriptor abierto después de la publicación tiene que corresponder
    ; al resultado que vio fs.asm. Un nombre recién sustituido no es prueba.
    mov rax, [undo_receipt]
    mov rdx, [undo_receipt+8]
    cmp rax, [rsp+DEV]
    jne .block
    cmp rdx, [rsp+INO]
    jne .block
    or rax, rdx
    jz .block
.type:
    mov eax, [rsp+MODE]
    and eax, S_IFMT
    cmp r12d, DIR_NEW
    je .dir
    cmp r12d, FILE_NEW
    je .file
    cmp r12d, COPY
    je .source_type
    lea rdi, [rsp+LINKS]
    lea rsi, [rbx+Rec.before+LINKS]
    mov ecx, 20                      ; enlaces, permisos, usuario y grupo
    repe cmpsb
    jne .block
.source_type:
    mov edx, [rbx+Rec.before+MODE]
    and edx, S_IFMT
    cmp eax, edx
    jne .block
    cmp eax, S_IFDIR
    je .mtime
    mov rdx, [rsp+SIZE]
    cmp rdx, [rbx+Rec.before+SIZE]
    jne .block
    cmp eax, S_IFLNK
    je .sign
.mtime:
    mov rax, [rsp+MTIME]
    cmp rax, [rbx+Rec.before+MTIME]
    jne .block
    mov rax, [rsp+MTIME+8]
    cmp rax, [rbx+Rec.before+MTIME+8]
    jne .block
    jmp .sign
.file:
    cmp eax, S_IFREG
    jne .block
    cmp qword [rsp+SIZE], 0
    jne .block
    cmp qword [rsp+LINKS], 1
    jne .block
    jmp .sign
.dir:
    cmp eax, S_IFDIR
    jne .block
.sign:
    cmp r12d, FILE_NEW
    jbe .new
    cmp dword [rbx+Rec.sealed], 0
    je .block
    ; renameat2 cambia el ctime de la raíz. No modifica los metadatos de
    ; los hijos. Solo actualizar ese campo tras verificar objeto y padres.
    lea rdi, [rbx+Rec.now]
    call parent_ok
    test eax, eax
    jz .block
    lea rdi, [rbx+Rec.now]
    mov esi, [rbx+Rec.objfd]
    call leaf_ok
    test eax, eax
    jz .block
    movdqu xmm0, [rsp+CTIME]
    movdqu [rbx+Rec.current+Sig.change], xmm0
    jmp .insert
.new:
    lea rdi, [rbx+Rec.now]
    mov esi, [rbx+Rec.objfd]
    lea rdx, [rbx+Rec.current]
    call signature
    test eax, eax
    jz .block
    cmp r12d, DIR_NEW
    jne .insert
    cmp eax, 1                       ; no enviar a la papelera una carpeta usada
    jne .block
    jmp .insert
.block:
    mov rdi, rbx
    call release
    call new_entry
    mov rbx, rax
    mov [rbx+Rec.op], r12d
.insert:
    mov rdi, rbx
    call push_entry
    add rsp, 144
    finish

func unchanged
    sub rsp, Sig_size
    mov rbx, rdx
    mov rdx, rsp
    call signature
    test eax, eax
    jz .end
    mov rdi, rsp
    mov rsi, rbx
    mov ecx, Sig_size/8
    repe cmpsq
    sete al
    movzx eax, al
.end:
    add rsp, Sig_size
    finish

func receipt_ok
    mov rbx, rdi
    call metadata_ok
    test eax, eax
    jz .end
    lea rdi, [rbx+Rec.info]
    mov esi, [rbx+Rec.infofd]
    lea rdx, [rbx+Rec.receipt]
    call unchanged
.end:
    finish

; Los renombrados y restauraciones de la propia aplicación cambian ctime.
; Permitir otra inversión encadenada SOLO si coincidían la ruta, la firma y
; el ctime del objeto antes del paso recién revertido. Una edición intermedia
; impide actualizar la referencia previa aunque se haya restituido su mtime.
func rechain
    sub rsp, 144
    mov rbx, rdi
    lea rdi, [rbx+Rec.old]
    mov esi, [rbx+Rec.objfd]
    call leaf_ok
    test eax, eax
    jz .end
    mov edi, [rbx+Rec.objfd]
    mov rsi, rsp
    mov eax, 5
    syscall
    test eax, eax
    js .end
    mov r12, rbx
.next:
    mov r12, [r12+Rec.next]
    test r12, r12
    jz .end
    cmp dword [r12+Rec.ready], 0
    je .next
    mov rdi, [r12+Rec.now+Route.full]
    mov rsi, [rbx+Rec.old+Route.full]
    ccall strcmp
    test eax, eax
    jnz .next
    lea rdi, [r12+Rec.current+Sig.tree]
    lea rsi, [rbx+Rec.current+Sig.tree]
    mov ecx, 4
    repe cmpsq
    jne .end
    lea rdi, [r12+Rec.current+Sig.change]
    lea rsi, [rbx+Rec.before+CTIME]
    mov ecx, 2
    repe cmpsq
    jne .end
    movdqu xmm0, [rsp+CTIME]
    movdqu [r12+Rec.current+Sig.change], xmm0
.end:
    add rsp, 144
    finish

; La UI protege las acciones con action_busy. La comprobación de árboles y
; las operaciones de E/S se ejecutan en un GTask, nunca durante el repintado.
func undo_request
    cmp dword [action_busy], 0
    jne .busy
    call undo_begin                ; una operación fallida no quedó publicada
    cmp qword [history], 0
    je .empty
    mov dword [action_busy], 1
    mov dword [stop], 0
    mov dword [changed], 0
    mov dword [discard], 0
    mov dword [receipt_left], 0
    ccall g_cancellable_new
    mov [token], rax
    mov rsi, rax
    xor edi, edi
    lea rdx, [undo_finished]
    xor ecx, ecx
    ccall g_task_new
    mov rbx, rax
    mov rdi, rax
    xor esi, esi                   ; cancelar tarde no oculta un éxito
    ccall g_task_set_check_cancellable
    mov rdi, rbx
    lea rsi, [undo_worker]
    ccall g_task_run_in_thread
    mov rdi, rbx
    ccall g_object_unref
    lea rdi, [working_msg]
    xor esi, esi
    jmp .notify
.empty:
    lea rdi, [empty_msg]
    xor esi, esi
    jmp .notify
.busy:
    lea rdi, [busy_msg]
    mov esi, 1
.notify:
    call notify_user wrt ..plt
    call queue_update wrt ..plt
    finish

func undo_cancel
    xor eax, eax
    mov rdi, [token]
    test rdi, rdi
    jz .end
    mov dword [stop], 1
    ccall g_cancellable_cancel
    lea rdi, [stop_msg]
    xor esi, esi
    call notify_user wrt ..plt
    call queue_update wrt ..plt
    mov eax, 1
.end:
    finish

func undo_worker
    mov r12, rdi
    mov rbx, [history]
    mov r13d, [rbx+Rec.op]
    cmp dword [rbx+Rec.ready], 1
    jne .blocked
    cmp r13d, TRASH
    jne .current
    mov rdi, rbx
    call receipt_ok
    test eax, eax
    jz .stale
.current:
    lea rdi, [rbx+Rec.now]
    mov esi, [rbx+Rec.objfd]
    lea rdx, [rbx+Rec.current]
    call unchanged
    test eax, eax
    jz .stale
    cmp r13d, FILE_NEW
    jbe .remove
    cmp r13d, COPY
    je .remove
    lea rdi, [rbx+Rec.old]
    call parent_ok
    test eax, eax
    jz .stale
    cmp dword [stop], 0
    jne .cancelled
    ; Enlace final sin resolver y padres fijados. Incluso si el nombre
    ; original reaparece en este instante, el núcleo no lo reemplazará.
    mov edi, [rbx+Rec.now+Route.dirfd]
    mov rsi, [rbx+Rec.now+Route.name]
    mov edx, [rbx+Rec.old+Route.dirfd]
    mov r10, [rbx+Rec.old+Route.name]
    mov r8d, 1                     ; RENAME_NOREPLACE
    mov eax, 316                   ; renameat2
    syscall
    cmp eax, -17
    je .occupied
    cmp eax, -39
    je .occupied
    test eax, eax
    js .failed
    mov dword [changed], 1
    cmp r13d, TRASH
    jne .chain
    ; Retirar exclusivamente el recibo del elemento ya recuperado.
    mov dword [receipt_left], 1
    mov rdi, rbx
    call receipt_ok
    test eax, eax
    jz .chain
    mov edi, [rbx+Rec.info+Route.dirfd]
    mov rsi, [rbx+Rec.info+Route.name]
    xor edx, edx
    mov eax, 263                   ; unlinkat del .trashinfo
    syscall
    test eax, eax
    js .chain
    mov dword [receipt_left], 0
.chain:
    mov rdi, rbx
    call rechain
    jmp .success
.remove:
    cmp dword [stop], 0
    jne .cancelled
    mov edi, TRASH
    mov rsi, [rbx+Rec.now+Route.full]
    xor edx, edx
    mov rcx, [token]
    call faro_fs_action wrt ..plt
    test rax, rax
    jnz .result
.success:
    mov dword [changed], 1
    mov dword [discard], 1
    xor eax, eax
    jmp .result
.blocked:
    lea rdi, [lost_msg]
    cmp r13d, TRASH
    jne .skip
    lea rdi, [trash_msg]
    jmp .skip
.stale:
    lea rdi, [stale_msg]
.skip:
    cmp dword [stop], 0
    jne .cancelled
    mov dword [discard], 1
    jmp .error
.occupied:
    lea rdi, [taken_msg]          ; conservar la entrada para reintentar
    jmp .error
.failed:
    lea rdi, [failed_msg]
    jmp .error
.cancelled:
    lea rdi, [stopped_msg]
.error:
    call translate                ; notify_user no reconoce la copia
    ccall g_strdup
.result:
    mov rdi, r12
    mov rsi, rax
    xor edx, edx
    ccall g_task_return_pointer
    finish

; Incluye descendientes para que una búsqueda recursiva se recargue
; al restaurar un resultado. El límite de componente distingue /a de /abc.
func under_view
    mov rbx, rdi
    test rbx, rbx
    jz .no
    mov rdi, [fm_path]
    ccall strlen
    mov r12, rax
    mov rdi, rbx
    mov rsi, [fm_path]
    mov rdx, rax
    ccall strncmp
    test eax, eax
    jnz .no
    cmp r12, 1
    je .yes
    cmp byte [rbx+r12], 0
    je .yes
    cmp byte [rbx+r12], '/'
    jne .no
.yes:
    mov eax, 1
    jmp .end
.no:
    xor eax, eax
.end:
    finish

func undo_finished
    mov rdi, rsi
    xor esi, esi
    ccall g_task_propagate_pointer
    mov r12, rax
    mov rbx, [history]
    xor edi, edi
    xchg rdi, [token]
    ccall g_object_unref
    cmp dword [changed], 0
    je .error
    ; Si se navegó a otra ubicación durante la tarea, conservar su selección.
    mov rdi, [fm_path]
    test rdi, rdi
    jz .message
    mov rdi, [rbx+Rec.now+Route.full]
    call under_view
    test eax, eax
    jnz .refresh
    cmp dword [rbx+Rec.op], COPY
    je .message
    mov rdi, [rbx+Rec.old+Route.full]
    call under_view
    test eax, eax
    jz .message
.refresh:
    call refresh_view wrt ..plt
.message:
    cmp dword [receipt_left], 0
    je .choose
    lea rdi, [info_msg]
    call translate
    ccall g_strdup
    mov r12, rax
    jmp .error
.choose:
    mov eax, [rbx+Rec.op]
    cmp eax, FILE_NEW
    jbe .sent
    cmp eax, COPY
    je .sent
    mov rdi, [rbx+Rec.old+Route.full]
    lea r13, [restored_msg]
    jmp .format
.sent:
    mov rdi, [rbx+Rec.now+Route.full]
    lea r13, [sent_msg]
.format:
    ccall g_filename_display_basename
    mov r14, rax
    mov rsi, rax
    mov rdi, r13
    call translate
    xor eax, eax
    ccall g_strdup_printf
    mov r12, rax
    mov rdi, r14
    ccall g_free
    xor esi, esi
    jmp .report
.error:
    mov esi, 1
.report:
    mov rdi, r12
    call notify_user wrt ..plt
    mov rdi, r12
    ccall g_free
    cmp dword [discard], 0
    je .end
    call pop_entry
.end:
    mov dword [stop], 0
    mov dword [action_busy], 0
    call queue_update wrt ..plt
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
