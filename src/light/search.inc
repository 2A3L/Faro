; Búsqueda por subcarpetas, incluida desde model.asm. El índice es privado
; de cada petición. Las pulsaciones posteriores sólo filtran la instantánea.
%define MAX_TREE_ROWS    100000
%define MAX_TREE_DEPTH   32
%if MAX_TREE_DEPTH != GALLERY_ALL
    %error "GALLERY_ALL debe coincidir con MAX_TREE_DEPTH"
%endif
%define MAX_TREE_FOLDERS 8192
%define MAX_TREE_BYTES   (48 * 1024 * 1024)
%define OPEN_SUBDIR      0xb0000     ; O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
%define OPEN_REFERENCE   0x2b0000    ; O_PATH | OPEN_SUBDIR
%define OPEN_ROOT        0x290000    ; O_PATH | O_DIRECTORY | O_CLOEXEC

section .rodata
tree_limit_message: db "Resultados parciales. Se alcanzó el límite de búsqueda. Prueba en una subcarpeta.",0
tree_skip_message:  db "Resultados parciales. No se pudo leer alguna subcarpeta.",0
tree_watch_message: db "Algunas subcarpetas no se actualizarán automáticamente. Pulsa F5 para revisar los cambios.",0
descriptor_path:    db "/proc/self/fd/%d",0

section .text
func model_recursive
    test edi, edi
    setnz al
    movzx eax, al
    cmp [recursive_mode], eax
    je .done
    mov [recursive_mode], eax
    test eax, eax
    jnz .load
    call stop_tree_watch
.load:
    call model_refresh
    call rebuild
.done:
    finish

; edi = 0 sale de la galería; si no, esi = niveles, MAX_TREE_DEPTH para todos.
func model_gallery
    mov [gallery_depth], esi
    test edi, edi
    setnz al
    movzx eax, al
    mov [gallery_mode], eax
    ; Hasta publicar la lectura, el nivel más hondo es desconocido y se
    ; supone que quedan carpetas por debajo del tope.
    mov dword [gallery_deepest], -1
    mov dword [gallery_trimmed], 1
    test eax, eax
    jnz .load
    cmp dword [recursive_mode], 0
    jne .load
    call stop_tree_watch
.load:
    call model_refresh
    call rebuild
    finish

; Verificar el descriptor ya abierto para no atravesar una sustitución entre
; la enumeración del padre y la apertura de un descendiente.
func same_subdirectory
    mov rbx, rdi
    mov edx, esi
    xor esi, esi
    mov rdi, rsp
    call read_directory_id
    xor eax, eax
    cmp dword [rsp + DirectoryId.valid], 0
    je .done
    mov rcx, [rsp + DirectoryId.device]
    cmp rcx, [rbx + Entry.device]
    jne .done
    mov rcx, [rsp + DirectoryId.inode]
    cmp rcx, [rbx + Entry.inode]
    jne .done
    mov rcx, [rsp + DirectoryId.birth_sec]
    cmp rcx, [rbx + Entry.birth_sec]
    jne .done
    mov ecx, [rsp + DirectoryId.birth_ns]
    cmp ecx, [rbx + Entry.birth_ns]
    sete al
.done:
    finish

; Reconstruir la cadena de directorios desde la raíz de la búsqueda. Cada
; salto opera sobre un único nombre sin barras y rechaza enlaces simbólicos.
; El llamador recibe un descriptor propio o -1.
func open_search_parent
    mov rbx, rdi
    test rdi, rdi
    jnz .child
    mov rdi, [current_path]
    mov esi, OPEN_ROOT
    xor eax, eax
    ccall open
    test eax, eax
    js .done
    mov r12d, eax
    mov rdi, rsp
    xor esi, esi
    mov edx, eax
    call read_directory_id
    mov rdi, rsp
    lea rsi, [published_id]
    mov edx, DirectoryId_size
    ccall memcmp
    test eax, eax
    jnz .invalid
    jmp .ok
.child:
    mov rdi, [rbx + Entry.parent]
    call open_search_parent
    test eax, eax
    js .done
    mov r13d, eax
    mov edi, eax
    mov esi, [rbx + Entry.basename]
    add rsi, [rbx + Item.name]
    mov edx, OPEN_REFERENCE
    xor eax, eax
    ccall openat
    mov r12d, eax
    mov edi, r13d
    ccall close
    test r12d, r12d
    js .fail
    mov rdi, rbx
    mov esi, r12d
    call same_subdirectory
    test eax, eax
    jz .invalid
.ok:
    mov eax, r12d
    jmp .done
.invalid:
    mov edi, r12d
    ccall close
.fail:
    mov eax, -1
.done:
    finish

; Un único descriptor de inotify por árbol. Las altas se hacen desde la
; referencia que ya se abrió y validó. La lectura de archivos no genera
; eventos que puedan disparar un ciclo de recargas.
func watch_subdirectory
    mov rbx, rdi
    cmp dword [rbx + Scan.watch_error], 0
    jne .done
    mov ecx, esi
    mov rdi, rsp
    mov esi, 40
    lea rdx, [descriptor_path]
    xor eax, eax
    ccall snprintf
    mov edi, [rbx + Scan.watch_plus]
    dec edi
    mov rsi, rsp
    mov edx, 0x1000fce                ; ONLYDIR, escritura, atributos y nombres
    ; La galería dura más que una búsqueda: un archivo que crece sin parar no
    ; debe releer el árbol en cada escritura. Basta con su cierre.
    cmp dword [rbx + Scan.gallery], 0
    je .add
    mov edx, 0x1000fcc
.add:
    ccall inotify_add_watch
    test eax, eax
    jns .done
    mov dword [rbx + Scan.watch_error], 1
.done:
    finish

; scan_tree(Scan*, DIR*, GCancellable*, Entry* padre, unsigned profundidad)
; Sólo el hilo de trabajo usa estos descriptores. La profundidad acotada
; también limita el número de directorios abiertos simultáneamente.
func scan_tree
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    mov r14, rcx
    mov [rsp], r8d
    mov rdi, r12
    ccall dirfd
    mov r15d, eax
    ccall __errno_location
    mov [rsp + 8], rax
.next:
    mov rdi, r13
    ccall g_cancellable_is_cancelled
    test eax, eax
    jnz .end
    cmp dword [rbx + Scan.stop], 0
    jne .end
    mov rax, [rsp + 8]
    mov dword [rax], 0
    mov rdi, r12
    ccall readdir
    test rax, rax
    jz .eof
    lea rsi, [rax + DIRENT_NAME]
    cmp byte [rsi], '.'
    jne .read
    cmp dword [rbx + Scan.hidden], 0
    je .next
    cmp byte [rsi + 1], 0
    je .next
    cmp byte [rsi + 1], '.'
    jne .read
    cmp byte [rsi + 2], 0
    je .next
.read:
    mov rax, [rbx + Scan.records]
    cmp dword [rax + 8], MAX_TREE_ROWS
    jae .limit
    cmp qword [rbx + Scan.budget], MAX_TREE_BYTES
    jae .limit
    mov edi, r15d
    mov rdx, r14
    mov ecx, 1                        ; no resolver enlaces en el recorrido
    call entry_new
    test rax, rax
    jz .skip
    mov [rsp + 16], rax
    mov rdi, [rax + Item.name]
    ccall strlen
    cmp rax, 4095
    ja .long
    ; Presupuesto conservador de rutas, claves de orden y metadatos.
    lea rax, [rax * 4 + Entry_size + 64]
    add [rbx + Scan.budget], rax
    mov rdi, [rbx + Scan.records]
    mov rsi, [rsp + 16]
    ccall g_ptr_array_add
    mov rdi, [rsp + 16]
    ccall fv_viewable
    test eax, eax
    jz .level
    mov ecx, [rsp]
    cmp ecx, [rbx + Scan.deepest]
    jbe .level
    mov [rbx + Scan.deepest], ecx
.level:
    mov rax, [rsp + 16]
    cmp dword [rax + Item.dir], 0
    je .next
    mov ecx, [rsp]
    cmp ecx, [rbx + Scan.depth]
    jae .trim
    cmp ecx, MAX_TREE_DEPTH
    jae .cut_branch
    cmp dword [rbx + Scan.folders], MAX_TREE_FOLDERS
    jae .cut_branch
    inc dword [rbx + Scan.folders]
    mov edi, r15d
    mov esi, [rax + Entry.basename]
    add rsi, [rax + Item.name]
    mov edx, OPEN_SUBDIR
    xor eax, eax
    ccall openat
    test eax, eax
    js .skip
    mov [rsp + 24], eax
    mov rdi, [rsp + 16]
    mov esi, eax
    call same_subdirectory
    test eax, eax
    jz .close
    mov rdi, rbx
    mov esi, [rsp + 24]
    call watch_subdirectory
    mov edi, [rsp + 24]
    ccall fdopendir
    test rax, rax
    jz .close
    mov [rsp + 32], rax
    mov rdi, rbx
    mov rsi, rax
    mov rdx, r13
    mov rcx, [rsp + 16]
    mov r8d, [rsp]
    inc r8d
    call scan_tree
    mov rdi, [rsp + 32]
    ccall closedir
    jmp .next
.trim:
    mov dword [rbx + Scan.trimmed], 1
    jmp .next
.close:
    mov edi, [rsp + 24]
    ccall close
.skip:
    mov dword [rbx + Scan.skipped], 1
    jmp .next
.long:
    mov rdi, [rsp + 16]
    call entry_free
.cut_branch:
    mov dword [rbx + Scan.limited], 1
    jmp .next
.limit:
    mov dword [rbx + Scan.limited], 1
    mov dword [rbx + Scan.stop], 1
    jmp .end
.eof:
    mov rax, [rsp + 8]
    cmp dword [rax], 0
    jne .skip_error
    jmp .end
.skip_error:
    mov dword [rbx + Scan.skipped], 1
.end:
    finish

; Transferir la vigilancia sólo al publicar. Una tarea cancelada cierra
; su descriptor en scan_free sin modificar el que usa la vista.
func stop_tree_watch
    xor edi, edi
    xchg edi, [tree_source]
    test edi, edi
    jz .close
    ccall g_source_remove
.close:
    xor edi, edi
    xchg edi, [tree_watch_plus]
    test edi, edi
    jz .done
    dec edi
    ccall close
.done:
    finish

func install_tree_watch
    mov rbx, rdi
    call stop_tree_watch
    xor edi, edi
    xchg edi, [rbx + Scan.watch_plus]
    test edi, edi
    jz .done
    mov [tree_watch_plus], edi
    dec edi
    mov esi, 0x39                     ; IN | ERR | HUP | NVAL
    lea rdx, [tree_event]
    mov rcx, [callback_id]
    ccall g_unix_fd_add
    mov [tree_source], eax
.done:
    finish

route_callback tree_event, rdx, tree_changed

func tree_changed
    sub rsp, 4096
    mov ebx, edi
    lea eax, [rbx + 1]
    cmp eax, [tree_watch_plus]
    jne .remove
    test esi, 0x38
    jnz .failed
    mov r12d, 16                      ; repartir ráfagas entre turnos GLib
    ; La búsqueda relee ante cualquier cambio. La galería solo cuando cambia
    ; una imagen o una carpeta, para que un registro que crece no relea el árbol.
    xor r13d, r13d
    cmp dword [gallery_mode], 0
    jne .drain
    mov r13d, 1
.drain:
    mov edi, ebx
    mov rsi, rsp
    mov edx, 4096
    ccall read
    test rax, rax
    jle .request
    test r13d, r13d
    jnz .chunk
    mov r14, rsp
    lea r15, [rsp + rax]
.event:
    lea rax, [r14 + 16]               ; struct inotify_event sin el nombre
    cmp rax, r15
    ja .chunk
    ; IN_ISDIR, IN_Q_OVERFLOW, IN_IGNORED, IN_DELETE_SELF e IN_MOVE_SELF
    test dword [r14 + 4], 0x4000cc00
    jnz .relevant
    cmp dword [r14 + 12], 0
    je .following
    lea rdi, [r14 + 16]
    ccall fv_image_name
    test eax, eax
    jnz .relevant
.following:
    mov ecx, [r14 + 12]
    lea r14, [r14 + rcx + 16]
    jmp .event
.relevant:
    mov r13d, 1
.chunk:
    dec r12d
    jnz .drain
.request:
    test r13d, r13d
    jz .quiet
    call queue_reload
.quiet:
    mov eax, 1
    jmp .done
.failed:
    mov dword [tree_source], 0
    call stop_tree_watch
    call queue_reload
.remove:
    xor eax, eax
.done:
    add rsp, 4096
    finish
