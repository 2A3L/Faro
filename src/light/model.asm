; Faro · modelo local, Linux x86-64. El hilo de interfaz posee las filas
; publicadas. Cada GTask sólo manipula su copia privada hasta su entrega.
%include "light.inc"

global items, item_count, loading, model_slot_set, recursive_mode, model_recursive
global model_load, model_refresh, model_filter, model_sort, model_hidden
global model_item_path, model_paths, model_shutdown, model_directory_valid
global gallery_mode, gallery_depth, gallery_deepest, gallery_trimmed, gallery_list, model_gallery
extern g_str_hash, g_str_equal, g_free

; Prefijo compartido con la vista. Los bytes de name se guardan al final de
; la misma asignación. label y folded pueden apuntar a esa cadena sin copiarla.
struc Entry
    .header:     resb Item_size
    .device:     resq 1
    .inode:      resq 1
    .birth_sec:  resq 1
    .birth_ns:   resd 1
    .mtime_ns:   resd 1
    .folded:     resq 1
    .key:        resq 1
    .parent:     resq 1           ; prestado de la misma instantánea
    .basename:   resd 1           ; desplazamiento dentro de .name
    .hidden:     resd 1
endstruc

struc DirectoryId
    .device:     resq 1
    .inode:      resq 1
    .birth_sec:  resq 1
    .birth_ns:   resd 1
    .valid:      resd 1
endstruc

struc Scan
    .path:       resq 1
    .records:    resq 1
    .order:      resd 1
    .error:      resd 1
    .identity:   resb DirectoryId_size
    .unstable:   resd 1
    .recursive:  resd 1
    .budget:     resq 1
    .hidden:     resd 1
    .folders:    resd 1
    .limited:    resd 1
    .skipped:    resd 1
    .stop:       resd 1
    .watch_plus: resd 1           ; fd + 1, 0 si no está abierto
    .watch_error:resd 1
    .depth:      resd 1           ; niveles bajo la raíz que se recorren
    .deepest:    resd 1           ; nivel más hondo con alguna imagen
    .trimmed:    resd 1           ; el tope elegido dejó carpetas sin abrir
    .gallery:    resd 1
endstruc

; ABI Linux statx, independiente de las opciones de compilación de libc.
%define SX_BYTES      256
%define SX_MASK       0
%define SX_MODE       28
%define SX_INO        32
%define SX_SIZE       40
%define SX_BTIME      80
%define SX_MTIME      112
%define SX_DEVICE     136
%define SX_REQUEST    0xfff        ; STATX_BASIC_STATS | STATX_BTIME
%define SX_NOFOLLOW   0x900        ; AT_SYMLINK_NOFOLLOW | AT_NO_AUTOMOUNT
%define SX_HAS_BIRTH  0x800
%define DIRENT_NAME   19           ; offsetof(struct dirent, d_name) en AMD64
%define DESCENDING    4
%define PATH_ORDER    8                ; la galería ordena por la ruta, nivel a nivel

section .rodata
changed_signal: db "changed",0
empty_path:     db 0
unstable_error: db "La carpeta cambió durante la lectura. Pulsa F5 para actualizar.",0
line_breaks:    db 9,10,13,0
stale_message:  db "La selección cambió en el disco. Vuelve a seleccionar los archivos.",0
read_error:     db "No se pudo leer la carpeta completa. %s",0
visit_error:    db "No se pudo registrar la visita. Revisa el almacenamiento local.",0
missing_error:  db "La carpeta ya no existe.",0
access_error:   db "No tienes permiso para leer todo el contenido de esta carpeta.",0
type_error:     db "La ruta no corresponde a una carpeta.",0
loop_error:     db "La ruta contiene un bucle de enlaces simbólicos.",0

section .bss
alignb 8
global visit_pending
model_state:
callback_id:    resq 1
items:          resq 1             ; Item **, vista ordenada y filtrada
records:        resq 1             ; GPtrArray de todos los Entry, propietario
current_path:   resq 1
query:          resq 1
active_task:    resq 1             ; prestado hasta su callback en este contexto
directory_watch:resq 1
parent_watch:   resq 1
watched_file:   resq 1
published_id:   resb DirectoryId_size
watched_id:     resb DirectoryId_size
watch_dirty:    resd 1
retry_count:    resd 1
reload_id:      resd 1
item_count:     resd 1
loading:        resd 1
show_hidden:    resd 1
ordering:       resd 1             ; clave 0/1/2 y bit DESCENDING

recursive_mode: resd 1
path_query:     resd 1
tree_watch_plus:resd 1
tree_source:    resd 1
visit_pending:  resd 1
; Galería: sólo imágenes, con un tope de niveles. MAX_TREE_DEPTH es «todos».
gallery_mode:   resd 1
gallery_depth:  resd 1
gallery_deepest:resd 1             ; de la última lectura publicada
gallery_trimmed:resd 1
gallery_list:   resd 1             ; vista de la pestaña antes de la galería

; El bucle principal de GLib es el único propietario de este bloque.
; Los trabajadores conservan sólo sus copias privadas de Scan. Al guardar una
; pestaña no se copian los archivos ni se repintan las vistas.
alignb 8
model_state_end:
model_bytes equ model_state_end - model_state
saved_models:   resb model_bytes * 16
current_slot:   resd 1
ui_slot:        resd 1
pending_dirty:  resd 1

section .text
model_slot_set:
    cmp edi, 15
    ja switch_slot.done
    mov [ui_slot], edi
switch_slot:
    cmp edi, [current_slot]
    je .done
    mov edx, edi
    lea r8, [saved_models]
    mov eax, [current_slot]
    imul eax, model_bytes
    lea rdi, [r8 + rax]
    lea rsi, [model_state]
    mov ecx, model_bytes / 8
    rep movsq
    imul eax, edx, model_bytes
    lea rsi, [r8 + rax]
    lea rdi, [model_state]
    mov ecx, model_bytes / 8
    rep movsq
    mov [current_slot], edx
.done:
    ret

; La notificación de una pestaña de fondo se entrega después de restaurar
; las globales del panel visible. El modelo inactivo no toca su caché gráfica.
extern model_changed, other_model_changed, preview_reset, notify_user
signal_changed:
    mov edi, [current_slot]
    cmp edi, [ui_slot]
    je model_changed wrt ..plt
    bts dword [pending_dirty], edi
    ret
reset_preview:
    mov eax, [current_slot]
    cmp eax, [ui_slot]
    je preview_reset wrt ..plt
    ret
model_notice:
    mov eax, [current_slot]
    cmp eax, [ui_slot]
    je notify_user wrt ..plt
    bts dword [pending_dirty], eax
    ret

; Los cuatro bits inferiores de la ficha indican la ranura. El resto cambia
; al navegar, cerrar o reutilizarla. Ningún callback mantiene un puntero a
; memoria de una pestaña que ya podría haberse cerrado.
%macro route_callback 3
func %1
    mov [rsp], rdi
    mov [rsp + 8], rsi
    mov [rsp + 16], rdx
    mov [rsp + 24], rcx
    mov r12, %2
    mov ebx, [current_slot]
    mov r13d, r12d
    and r13d, 15
    mov edi, r13d
    call switch_slot
    xor r14d, r14d
    cmp [callback_id], r12
    jne .restore
    mov rdi, [rsp]
    mov rsi, [rsp + 8]
    mov rdx, [rsp + 16]
    mov rcx, [rsp + 24]
    call %3
    mov r14d, eax
.restore:
    mov edi, ebx
    call switch_slot
    btr dword [pending_dirty], r13d
    jnc .done
    mov edi, r13d
    call other_model_changed wrt ..plt
.done:
    mov eax, r14d
    finish
%endmacro

route_callback scan_done, rdx, accept_scan
route_callback directory_changed, r8, watch_event
route_callback reload_changed, rdi, reload_timer


%include "search.inc"

; Clave ya normalizada para el salto por inicial en la vista actual.
; En resultados recursivos se busca por el nombre, no por sus padres.
global fold_utf8, model_folded_label
func model_folded_label
    mov rax, [rdi + Entry.folded]
    cmp qword [rdi + Entry.parent], 0
    je .done
    mov rbx, rax
    mov rdi, rax
    mov esi, '/'
    ccall strrchr
    test rax, rax
    lea rax, [rax + 1]
    cmovz rax, rbx
.done:
    finish

; Normalizar Unicode a NFD y eliminar marcas sólo en la clave de búsqueda.
; No se modifica el rótulo ni el nombre crudo. La vía ASCII evita recorrer
; cada carácter a través de la API Unicode en carpetas grandes.
func fold_utf8
    mov rbx, rdi
    ccall g_str_is_ascii
    mov rdi, rbx
    mov rsi, -1
    test eax, eax
    jz .unicode
    ccall g_ascii_strdown
    jmp .done
.unicode:
    ccall g_utf8_casefold
    mov rbx, rax
    mov rdi, rax
    mov rsi, -1
    xor edx, edx                       ; G_NORMALIZE_NFD
    ccall g_utf8_normalize
    mov r12, rax
    mov rdi, rbx
    ccall g_free
    mov r13, r12
    mov r14, r12
.next:
    mov al, [r13]
    test al, al
    jz .end
    jns .ascii
    mov rdi, r13
    ccall g_utf8_get_char
    mov edi, eax
    ccall g_unichar_ismark
    mov edx, eax
.sequence:
    test edx, edx
    jnz .skip
    mov al, [r13]
    mov [r14], al
    inc r14
.skip:
    inc r13
    mov al, [r13]
    and al, 0xc0
    cmp al, 0x80
    je .sequence
    jmp .next
.ascii:
    mov [r14], al
    inc r13
    inc r14
    jmp .next
.end:
    mov byte [r14], 0
    mov rax, r12
.done:
    finish

func entry_free
    mov rbx, rdi
    mov rdi, [rbx + Entry.key]
    ccall g_free
    mov rdi, [rbx + Entry.folded]
    cmp rdi, [rbx + Item.label]
    je .label
    ccall g_free
.label:
    mov rdi, [rbx + Item.label]
    cmp rdi, [rbx + Item.name]
    je .entry
    ccall g_free
.entry:
    mov rdi, rbx
    ccall g_free
    finish

; entry_new(dirfd, nombre crudo, padre o NULL, recorrido recursivo).
; Sólo en la vista ordinaria se resuelve un enlace para ofrecer navegación.
func entry_new
    sub rsp, SX_BYTES + 16
    mov [rsp + SX_BYTES], rdx
    mov [rsp + SX_BYTES + 8], ecx
    mov r12d, edi
    mov r13, rsi
    mov edx, SX_NOFOLLOW
    mov ecx, SX_REQUEST
    mov r8, rsp
    ccall statx
    test eax, eax
    jnz .unavailable
    mov rdi, r13
    ccall strlen
    lea r14, [rax + 1]
    xor r15d, r15d
    mov rdi, [rsp + SX_BYTES]
    test rdi, rdi
    jz .allocate
    mov rdi, [rdi + Item.name]
    ccall strlen
    lea r15, [rax + 1]
.allocate:
    lea rdi, [r14 + r15 + Entry_size]
    ccall g_malloc0
    mov rbx, rax
    lea rdi, [rbx + Entry_size]
    mov [rbx + Item.name], rdi
    mov rsi, [rsp + SX_BYTES]
    mov [rbx + Entry.parent], rsi
    mov [rbx + Entry.basename], r15d
    test rsi, rsi
    jz .basename
    mov eax, [rsi + Entry.hidden]
    mov [rbx + Entry.hidden], eax
    mov rsi, [rsi + Item.name]
    mov rdx, r15
    ccall memcpy
    lea rdi, [rax + r15]
    mov byte [rdi - 1], '/'
.basename:
    cmp byte [r13], '.'
    jne .copy
    mov dword [rbx + Entry.hidden], 1
.copy:
    mov rsi, r13
    mov rdx, r14
    ccall memcpy
    mov rax, [rsp + SX_DEVICE]
    mov [rbx + Entry.device], rax
    mov rax, [rsp + SX_INO]
    mov [rbx + Entry.inode], rax
    mov rax, [rsp + SX_SIZE]
    mov [rbx + Item.size], rax
    mov rax, [rsp + SX_MTIME]
    mov [rbx + Item.time], rax
    mov eax, [rsp + SX_MTIME + 8]
    mov [rbx + Entry.mtime_ns], eax
    test dword [rsp + SX_MASK], SX_HAS_BIRTH
    jz .type
    mov rax, [rsp + SX_BTIME]
    mov [rbx + Entry.birth_sec], rax
    mov eax, [rsp + SX_BTIME + 8]
    mov [rbx + Entry.birth_ns], eax
.type:
    movzx eax, word [rsp + SX_MODE]
    mov [rbx + Item.mode], eax
    and eax, 0xf000
    cmp eax, 0xa000
    jne .dir
    cmp dword [rsp + SX_BYTES + 8], 0
    jne .display
    mov edi, r12d
    mov rsi, r13
    mov edx, 0x800                  ; AT_NO_AUTOMOUNT
    mov ecx, 1                      ; STATX_TYPE
    mov r8, rsp
    ccall statx
    test eax, eax
    jnz .display                    ; enlace roto, sigue siendo seleccionable
    movzx eax, word [rsp + SX_MODE]
    and eax, 0xf000
.dir:
    cmp eax, 0x4000
    sete byte [rbx + Item.dir]
.display:
    mov r14, [rbx + Item.name]
    mov rdi, r14
    mov rsi, -1
    xor edx, edx
    ccall g_utf8_validate
    test eax, eax
    jz .convert
    mov rdi, r14
    lea rsi, [line_breaks]
    ccall strpbrk
    test rax, rax
    jz .label
.convert:
    mov rdi, r14
    ccall g_filename_display_name
    mov rdi, rax
    lea rsi, [line_breaks]
    mov edx, ' '
    ccall g_strdelimit
    mov r14, rax
.label:
    mov [rbx + Item.label], r14
    mov rdi, r14
    call fold_utf8
    mov r15, rax
    mov rdi, r14
    mov rsi, r15
    ccall strcmp
    test eax, eax
    jnz .key
    mov rdi, r15
    ccall g_free
    mov r15, r14
.key:
    mov [rbx + Entry.folded], r15
    mov rdi, r15
    cmp qword [rbx + Entry.parent], 0
    je .collation
    mov esi, '/'
    ccall strrchr
    mov rdi, r15
    test rax, rax
    jz .collation
    lea rdi, [rax + 1]
.collation:
    mov rsi, -1
    ccall g_utf8_collate_key_for_filename
    mov [rbx + Entry.key], rax
    mov rax, rbx
    jmp .done
.unavailable:
    xor eax, eax
.done:
    add rsp, SX_BYTES + 16
    finish

; GCompareDataFunc de g_ptr_array_sort_with_data. Nunca se invierte el
; grupo de las carpetas, y el desempate final siempre usa el nombre crudo.
func compare_entries
    mov rbx, [rdi]
    mov r12, [rsi]
    mov r13d, edx
    mov eax, [r12 + Item.dir]
    sub eax, [rbx + Item.dir]
    jnz .done
    and edx, 3
    jz .name
    cmp edx, 1
    jne .size
    mov rax, [rbx + Item.time]
    cmp rax, [r12 + Item.time]
    jne .number
    mov eax, [rbx + Entry.mtime_ns]
    cmp eax, [r12 + Entry.mtime_ns]
    jmp .number
.size:
    mov rax, [rbx + Item.size]
    cmp rax, [r12 + Item.size]
.number:
    jl .less
    jg .greater
    and r13d, PATH_ORDER            ; empate numérico: nombre o ruta, ascendente
.name:
    test r13d, PATH_ORDER
    jnz .path
    mov rdi, [rbx + Entry.key]
    mov rsi, [r12 + Entry.key]
    ccall strcmp
    test eax, eax
    jnz .direction
    mov rdi, [rbx + Item.name]
    mov rsi, [r12 + Item.name]
    ccall strcmp
    jmp .direction
.less:
    mov eax, -1
    jmp .direction
.greater:
    mov eax, 1
    jmp .direction
.path:
    ; La colación del idioma ignora «/», así que una clave de la ruta entera
    ; mezclaría carpetas: se comparan las claves de cada nivel desde la raíz.
    sub rsp, 544                    ; dos cadenas de hasta 33 entradas
    xor ecx, ecx
    mov rax, rbx
.up_a:
    mov [rsp + rcx*8], rax
    inc ecx
    mov rax, [rax + Entry.parent]
    test rax, rax
    jz .top_a
    cmp ecx, 33
    jb .up_a
.top_a:
    mov r14d, ecx
    xor ecx, ecx
    mov rax, r12
.up_b:
    mov [rsp + 272 + rcx*8], rax
    inc ecx
    mov rax, [rax + Entry.parent]
    test rax, rax
    jz .top_b
    cmp ecx, 33
    jb .up_b
.top_b:
    mov r15d, ecx
.level:
    dec r14d
    dec r15d
    mov rdi, [rsp + r14*8]
    mov rsi, [rsp + 272 + r15*8]
    cmp rdi, rsi
    je .same
    ; Las imágenes de una carpeta van antes que las de sus subcarpetas.
    mov eax, -1
    test r14d, r14d
    jnz .a_deeper
    test r15d, r15d
    jnz .ranked
    jmp .keys
.a_deeper:
    mov eax, 1
    test r15d, r15d
    jz .ranked
.keys:
    mov rdi, [rdi + Entry.key]
    mov rsi, [rsi + Entry.key]
    ccall strcmp
    test eax, eax
    jnz .ranked
    mov rdi, [rsp + r14*8]
    mov rsi, [rsp + 272 + r15*8]
    mov rdi, [rdi + Item.name]
    mov rsi, [rsi + Item.name]
    ccall strcmp
    test eax, eax
    jnz .ranked
.same:
    xor eax, eax
    test r14d, r14d
    jz .shorter
    test r15d, r15d
    jnz .level
    inc eax                         ; b termina antes y va primero
    jmp .ranked
.shorter:
    test r15d, r15d
    jz .ranked
    dec eax                         ; a termina antes y va primero
.ranked:
    add rsp, 544
.direction:
    test r13d, DESCENDING
    jz .done
    neg eax
.done:
    finish

; GTaskThreadFunc. Las filas y la clave de orden son privadas de la petición.
; El hilo no accede a los punteros de la interfaz ni al modelo publicado.
func scan_thread
    mov rbx, rdi
    mov r12, rdx
    mov r15, rcx
    mov rdi, r15
    ccall g_cancellable_is_cancelled
    test eax, eax
    jnz .complete
    ccall __errno_location
    mov [rsp], rax
    mov rdi, [r12 + Scan.path]
    ccall opendir
    test rax, rax
    jz .open_error
    mov r13, rax
    mov rdi, rax
    ccall dirfd
    mov r14d, eax
    lea rdi, [rsp + 8]
    xor esi, esi
    mov edx, r14d
    call read_directory_id
    lea rdi, [rsp + 8]
    lea rsi, [r12 + Scan.identity]
    mov edx, DirectoryId_size
    ccall memcmp
    test eax, eax
    jnz .unstable
    cmp dword [r12 + Scan.recursive], 0
    je .next
    mov edi, 0x80800                  ; IN_NONBLOCK | IN_CLOEXEC
    ccall inotify_init1
    inc eax
    mov [r12 + Scan.watch_plus], eax
    jnz .tree
    mov dword [r12 + Scan.watch_error], 1
.tree:
    mov rdi, r12
    mov rsi, r13
    mov rdx, r15
    xor ecx, ecx
    xor r8d, r8d
    call scan_tree
    mov rdi, r15
    ccall g_cancellable_is_cancelled
    test eax, eax
    jnz .cancel
    jmp .sort
.unstable:
    mov dword [r12 + Scan.unstable], 1
    jmp .cancel
.next:
    mov rdi, r15
    ccall g_cancellable_is_cancelled
    test eax, eax
    jnz .cancel
    mov rax, [rsp]
    mov dword [rax], 0
    mov rdi, r13
    ccall readdir
    test rax, rax
    jz .eof
    lea rsi, [rax + DIRENT_NAME]
    cmp byte [rsi], '.'
    jne .read
    cmp byte [rsi + 1], 0
    je .next
    cmp byte [rsi + 1], '.'
    jne .read
    cmp byte [rsi + 2], 0
    je .next
.read:
    mov edi, r14d
    xor edx, edx
    xor ecx, ecx
    call entry_new
    test rax, rax
    jz .skipped
    mov rdi, [r12 + Scan.records]
    mov rsi, rax
    ccall g_ptr_array_add
    jmp .next
.skipped:
    mov rax, [rsp]
    mov eax, [rax]
    cmp eax, 2                      ; ENOENT, desapareció durante la lectura
    je .next
    mov [r12 + Scan.error], eax
    jmp .next
.eof:
    mov rax, [rsp]
    mov eax, [rax]
    test eax, eax
    jz .sort
    mov [r12 + Scan.error], eax
.sort:
    mov rdi, r13
    ccall closedir
    mov rdi, [r12 + Scan.records]
    lea rsi, [compare_entries]
    mov edx, [r12 + Scan.order]
    mov eax, [r12 + Scan.gallery]
    shl eax, 3                        ; PATH_ORDER
    or edx, eax
    ccall g_ptr_array_sort_with_data
    jmp .complete
.cancel:
    mov rdi, r13
    ccall closedir
    jmp .complete
.open_error:
    mov rax, [rsp]
    mov eax, [rax]
    mov [r12 + Scan.error], eax
.complete:
    mov rdi, rbx
    mov esi, 1
    ccall g_task_return_boolean
    finish

func scan_free
    mov rbx, rdi
    mov edi, [rbx + Scan.watch_plus]
    test edi, edi
    jz .path
    dec edi
    ccall close
.path:
    mov rdi, [rbx + Scan.path]
    ccall g_free
    mov rdi, [rbx + Scan.records]
    test rdi, rdi
    jz .free
    ccall g_ptr_array_unref
.free:
    mov rdi, rbx
    ccall g_free
    finish

; Sólo las filas visibles pueden formar parte de una operación. La tabla
; presta claves y filas del modelo anterior hasta terminar la transferencia.
func transfer_selection
    mov r15, rdi
    mov r12, [items]
    mov r13d, [item_count]
    xor ebx, ebx
.save:
    test r13d, r13d
    jz .restore
    dec r13d
    mov r14, [r12 + r13*8]
    cmp dword [r14 + Item.selected], 0
    je .save
    test rbx, rbx
    jnz .insert
    mov rdi, [rel g_str_hash wrt ..got]
    mov rsi, [rel g_str_equal wrt ..got]
    ccall g_hash_table_new
    mov rbx, rax
.insert:
    mov rdi, rbx
    mov rsi, [r14 + Item.name]
    mov rdx, r14
    ccall g_hash_table_insert
    jmp .save
.restore:
    test rbx, rbx
    jz .done
    mov r12, [r15]
    mov r13d, [r15 + 8]
.next:
    test r13d, r13d
    jz .end
    dec r13d
    mov r14, [r12 + r13*8]
    mov rdi, rbx
    mov rsi, [r14 + Item.name]
    ccall g_hash_table_lookup
    test rax, rax
    jz .next
    ; Una ruta anidada puede conservar el inodo final mediante un enlace
    ; duro aun cuando se hayan reemplazado las carpetas del recorrido.
    mov rdx, r14
.chain:
    mov rcx, [rdx + Entry.device]
    cmp rcx, [rax + Entry.device]
    jne .next
    mov rcx, [rdx + Entry.inode]
    cmp rcx, [rax + Entry.inode]
    jne .next
    mov rcx, [rdx + Entry.birth_sec]
    cmp rcx, [rax + Entry.birth_sec]
    jne .next
    mov ecx, [rdx + Entry.birth_ns]
    cmp ecx, [rax + Entry.birth_ns]
    jne .next
    mov rdx, [rdx + Entry.parent]
    mov rax, [rax + Entry.parent]
    test rdx, rdx
    jz .last
    test rax, rax
    jnz .chain
    jmp .next
.last:
    test rax, rax
    jnz .next
    mov dword [r14 + Item.selected], 1
    jmp .next
.end:
    mov rdi, rbx
    ccall g_hash_table_unref
.done:
    finish

; Reconstruir el vector de punteros sin crear objetos para las filas.
func rebuild
    mov dword [item_count], 0
    mov rbx, [records]
    test rbx, rbx
    jz .changed
    mov r13d, [rbx + 8]
    mov r12, [rbx]
    mov rdi, [items]
    mov esi, r13d
    mov edx, 8
    ccall g_realloc_n
    mov [items], rax
    mov r14, rax
    xor r15d, r15d
.loop:
    test r13d, r13d
    jz .count
    mov rbx, [r12]
    add r12, 8
    dec r13d
    cmp dword [show_hidden], 0
    jne .match
    cmp dword [rbx + Entry.hidden], 0
    jne .skip
.match:
    cmp dword [gallery_mode], 0
    je .plain
    ; La galería muestra todos los niveles leídos, sólo con imágenes.
    mov rdi, rbx
    ccall fv_viewable
    test eax, eax
    jz .skip
    mov rsi, [query]
    jmp .top                           ; se filtra por la ruta que se ve
.plain:
    mov rsi, [query]
    cmp qword [rbx + Entry.parent], 0
    je .top
    cmp dword [recursive_mode], 0
    je .skip
    test rsi, rsi
    jz .skip                           ; sin consulta mostrar sólo la raíz
.nested:
    cmp dword [path_query], 0
    jne .top
    mov rdi, [rbx + Entry.folded]
    mov esi, '/'
    ccall strrchr
    mov rsi, [query]
    test rax, rax
    jz .top
    lea rdi, [rax + 1]
    jmp .find
.top:
    test rsi, rsi
    jz .append
    mov rdi, [rbx + Entry.folded]
.find:
    ccall strstr
    test rax, rax
    jz .skip
.append:
    mov [r14 + r15*8], rbx
    inc r15d
    jmp .loop
.skip:
    mov dword [rbx + Item.selected], 0
    jmp .loop
.count:
    mov [item_count], r15d
.changed:
    call signal_changed
    finish

func sort_records
    mov rdi, [records]
    test rdi, rdi
    jz .done
    lea rsi, [compare_entries]
    mov edx, [ordering]
    cmp dword [gallery_mode], 0
    je .sort
    or edx, PATH_ORDER
.sort:
    ccall g_ptr_array_sort_with_data
.done:
    finish

func accept_scan
    ; La identidad del GTask equivale a la generación. Un callback tardío no
    ; puede reemplazar la carpeta actual ni apagar su indicador de carga.
    cmp rsi, [active_task]
    jne .done
    mov qword [active_task], 0
    mov dword [loading], 0
    mov rbx, rsi
    mov rdi, rsi
    xor esi, esi
    ccall g_task_propagate_boolean
    test eax, eax
    jz .done
    mov rdi, rbx
    ccall g_task_get_task_data
    mov r12, rax
    cmp dword [r12 + Scan.unstable], 0
    jne .changed
    mov rdi, rsp
    mov rsi, [current_path]
    call read_directory_id
    mov rdi, rsp
    lea rsi, [r12 + Scan.identity]
    mov edx, DirectoryId_size
    ccall memcmp
    test eax, eax
    jnz .changed
    mov dword [retry_count], 0
    lea rdi, [published_id]
    mov rsi, rsp
    mov edx, DirectoryId_size
    ccall memcmp
    test eax, eax
    jnz .identity
    mov rdi, [r12 + Scan.records]
    call transfer_selection
.identity:
    lea rdi, [published_id]
    mov rsi, rsp
    mov edx, DirectoryId_size
    ccall memcpy
    mov rdi, [records]
    mov rax, [r12 + Scan.records]
    mov [records], rax
    mov qword [r12 + Scan.records], 0
    test rdi, rdi
    jz .order
    ccall g_ptr_array_unref
.order:
    mov eax, [r12 + Scan.order]
    cmp eax, [ordering]
    je .publish
    call sort_records
.publish:
    mov eax, [r12 + Scan.deepest]
    mov [gallery_deepest], eax
    ; Una lectura cortada por los límites también deja niveles sin ver.
    mov eax, [r12 + Scan.trimmed]
    or eax, [r12 + Scan.limited]
    mov [gallery_trimmed], eax
    ; Si el tope elegido no dejó ninguna carpeta fuera, equivale a «Todas».
    cmp dword [gallery_mode], 0
    je .published
    test eax, eax
    jnz .published
    mov eax, [r12 + Scan.depth]
    cmp eax, [gallery_depth]
    jne .published
    mov dword [gallery_depth], MAX_TREE_DEPTH
.published:
    ; Otro archivo puede conservar tanto el tamaño como la fecha del anterior.
    ; Ordenar y filtrar no publican una enumeración ni invalidan la miniatura.
    mov rdi, r12
    call install_tree_watch
    call reset_preview
    call rebuild
    mov edi, [r12 + Scan.error]
    test edi, edi
    jnz .read_error
    ; Sólo se registra la primera publicación válida de la navegación.
    ; El modelo puede pertenecer a una pestaña en segundo plano.
    cmp dword [visit_pending], 0
    je .limits
    mov dword [visit_pending], 0
    mov rdi, [current_path]
    ccall visits_record
    test eax, eax
    jnz .limits
    lea rdi, [visit_error]
    mov esi, 1
    call model_notice
.limits:
    lea rax, [tree_limit_message]
    cmp dword [r12 + Scan.limited], 0
    jne .known
    lea rax, [tree_skip_message]
    cmp dword [r12 + Scan.skipped], 0
    jne .known
    lea rax, [tree_watch_message]
    cmp dword [r12 + Scan.watch_error], 0
    jne .known
    jmp .done
.read_error:
    mov dword [visit_pending], 0
    lea rax, [missing_error]
    cmp edi, 2                        ; ENOENT
    je .known
    lea rax, [access_error]
    cmp edi, 13                       ; EACCES
    je .known
    cmp edi, 1                        ; EPERM
    je .known
    lea rax, [type_error]
    cmp edi, 20                       ; ENOTDIR
    je .known
    lea rax, [loop_error]
    cmp edi, 40                       ; ELOOP
    je .known
    ccall g_strerror
    lea rdi, [read_error]
    mov rsi, rax
    xor eax, eax
    ccall g_strdup_printf
    mov rbx, rax
    mov rdi, rax
    mov esi, 1
    call model_notice
    mov rdi, rbx
    ccall g_free
    jmp .done
.changed:
    ; Una sola repetición sin intervención, nunca un bucle de lectura.
    mov dword [watch_dirty], 1
    cmp dword [retry_count], 0
    jne .unstable
    mov dword [retry_count], 1
    call model_refresh
    jmp .done
.unstable:
    mov dword [visit_pending], 0
    mov dword [retry_count], 0
    mov dword [published_id + DirectoryId.valid], 0
    call signal_changed
    lea rax, [unstable_error]
.known:
    mov rdi, rax
    mov esi, 1
    call model_notice
.done:
    finish

func cancel_scan
    mov edi, [reload_id]
    test edi, edi
    jz .task
    mov dword [reload_id], 0
    ccall g_source_remove
.task:
    mov rdi, [active_task]
    test rdi, rdi
    jz .done
    mov qword [active_task], 0
    ccall g_task_get_cancellable
    mov rdi, rax
    ccall g_cancellable_cancel
.done:
    finish

; read_directory_id(out, ruta, fd). Para una ruta se sigue el enlace
; final. Con ruta NULL se consulta el descriptor abierto por opendir.
func read_directory_id
    sub rsp, SX_BYTES
    mov rbx, rdi
    pxor xmm0, xmm0
    movdqu [rbx], xmm0
    movdqu [rbx+16], xmm0
    mov edi, -100                      ; AT_FDCWD
    test rsi, rsi
    jz .opened
    mov edx, 0x800                     ; AT_NO_AUTOMOUNT
    jmp .read
.opened:
    mov edi, edx
    lea rsi, [empty_path]
    mov edx, 0x1000                    ; AT_EMPTY_PATH
.read:
    mov ecx, SX_REQUEST
    mov r8, rsp
    ccall statx
    test eax, eax
    jnz .done
    movzx eax, word [rsp + SX_MODE]
    and eax, 0xf000
    cmp eax, 0x4000
    jne .done
    mov rax, [rsp + SX_DEVICE]
    mov [rbx + DirectoryId.device], rax
    mov rax, [rsp + SX_INO]
    mov [rbx + DirectoryId.inode], rax
    mov dword [rbx + DirectoryId.valid], 1
    test dword [rsp + SX_MASK], SX_HAS_BIRTH
    jz .done
    mov rax, [rsp + SX_BTIME]
    mov [rbx + DirectoryId.birth_sec], rax
    mov eax, [rsp + SX_BTIME + 8]
    mov [rbx + DirectoryId.birth_ns], eax
.done:
    add rsp, SX_BYTES
    finish

; Comprobar el directorio realmente publicado, no el de una lectura pendiente.
func model_directory_valid
    xor eax, eax
    mov rsi, [current_path]
    test rsi, rsi
    jz .done
    mov rdi, rsp
    call read_directory_id
    cmp dword [rsp + DirectoryId.valid], 0
    jne .compare
    ; Ya se publicó la ausencia de la ruta. Esperar al monitor del padre
    ; o a F5, sin programar otra lectura fallida por cada consulta de la UI.
    cmp dword [published_id + DirectoryId.valid], 0
    je .invalid
    jmp .stale
.compare:
    mov rdi, rsp
    lea rsi, [published_id]
    mov edx, DirectoryId_size
    ccall memcmp
    test eax, eax
    jnz .stale
    mov eax, 1
    jmp .done
.stale:
    cmp qword [active_task], 0
    jne .invalid
    call model_refresh
.invalid:
    xor eax, eax
.done:
    finish

func release_watch
    xor ebx, ebx
    xchg rbx, [rdi]
    test rbx, rbx
    jz .done
    mov rdi, rbx
    ccall g_file_monitor_cancel
    mov rdi, rbx
    ccall g_object_unref
.done:
    finish

func stop_watching
    lea rdi, [directory_watch]
    call release_watch
    lea rdi, [parent_watch]
    call release_watch
    xor edi, edi
    xchg rdi, [watched_file]
    test rdi, rdi
    jz .done
    ccall g_object_unref
.done:
    finish

func watch_path
    mov esi, 8                         ; G_FILE_MONITOR_WATCH_MOVES
    xor edx, edx
    xor ecx, ecx
    ccall g_file_monitor_directory
    mov rbx, rax
    test rax, rax
    jz .done
    mov rdi, rax
    lea rsi, [changed_signal]
    lea rdx, [directory_changed]
    mov rcx, [callback_id]
    xor r8d, r8d
    xor r9d, r9d
    ccall g_signal_connect_data
.done:
    mov rax, rbx
    finish

; Un monitor sobre la carpeta puede seguir al inodo renombrado. Vigilar
; también su nombre en la carpeta padre permite observar su reaparición.
func ensure_watch
    mov rbx, rdi
    cmp dword [watch_dirty], 0
    jne .replace
    cmp qword [directory_watch], 0
    je .replace
    lea rsi, [watched_id]
    mov edx, DirectoryId_size
    ccall memcmp
    test eax, eax
    jnz .replace
    mov rdi, [directory_watch]
    ccall g_file_monitor_is_cancelled
    test eax, eax
    jz .done
.replace:
    call stop_watching
    mov dword [watch_dirty], 0
    lea rdi, [watched_id]
    mov rsi, rbx
    mov edx, DirectoryId_size
    ccall memcpy
    mov rdi, [current_path]
    ccall g_file_new_for_path
    mov [watched_file], rax
    mov rdi, rax
    ccall g_file_get_parent
    test rax, rax
    jz .self
    mov r12, rax
    mov rdi, rax
    call watch_path
    mov [parent_watch], rax
    mov rdi, r12
    ccall g_object_unref
.self:
    cmp dword [rbx + DirectoryId.valid], 0
    je .done
    mov rdi, [watched_file]
    call watch_path
    mov [directory_watch], rax
.done:
    finish

func model_refresh
    cmp qword [current_path], 0
    je .done
    call cancel_scan
    mov edi, Scan_size
    ccall g_malloc0
    mov rbx, rax
    mov rdi, [current_path]
    ccall g_strdup
    mov [rbx + Scan.path], rax
    lea rdi, [rbx + Scan.identity]
    mov rsi, rax
    call read_directory_id
    lea rdi, [rbx + Scan.identity]
    call ensure_watch
    lea rdi, [entry_free]
    ccall g_ptr_array_new_with_free_func
    mov [rbx + Scan.records], rax
    mov eax, [ordering]
    mov [rbx + Scan.order], eax
    mov eax, [recursive_mode]
    or eax, [gallery_mode]
    mov [rbx + Scan.recursive], eax
    ; La búsqueda llega hasta el límite y avisa. La galería corta sin aviso.
    mov eax, MAX_TREE_DEPTH + 1
    cmp dword [gallery_mode], 0
    je .depth
    mov ecx, [gallery_depth]
    cmp ecx, MAX_TREE_DEPTH
    cmovb eax, ecx
.depth:
    mov [rbx + Scan.depth], eax
    mov eax, [gallery_mode]
    mov [rbx + Scan.gallery], eax
    mov eax, [show_hidden]
    mov [rbx + Scan.hidden], eax
    ccall g_cancellable_new
    mov r12, rax
    xor edi, edi
    mov rsi, rax
    lea rdx, [scan_done]
    mov rcx, [callback_id]
    ccall g_task_new
    mov r13, rax
    mov [active_task], rax
    mov dword [loading], 1
    mov rdi, r12
    ccall g_object_unref
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [scan_free]
    ccall g_task_set_task_data
    mov rdi, r13
    lea rsi, [scan_thread]
    ccall g_task_run_in_thread
    mov rdi, r13
    ccall g_object_unref
.done:
    finish

; Agrupar altas, bajas y publicaciones por rename. Si llega otro evento
; durante una lectura, hacer una lectura adicional después de su entrega.
func watch_event
    mov rbx, rdi
    mov r12, rdx
    cmp rdi, [directory_watch]
    jne .parent
    cmp dword [gallery_mode], 0
    je .match
    ; La galería relee todo el árbol. Los avisos frecuentes solo cuentan si
    ; afectan a una imagen o, al crear, a una carpeta. Bajas y movimientos sí.
    test ecx, ecx                      ; CHANGED: esperar al fin de la escritura
    jz .done
    cmp ecx, 1                         ; CHANGES_DONE_HINT
    je .named
    cmp ecx, 4                         ; ATTRIBUTE_CHANGED
    je .named
    cmp ecx, 3                         ; CREATED
    jne .match
.named:
    mov r13, rsi
    mov r14d, ecx
    cmp ecx, 4                         ; permisos de la propia carpeta
    jne .name
    mov rdi, [watched_file]
    ccall g_file_equal
    test eax, eax
    jnz .relevant
.name:
    mov rdi, r13
    ccall g_file_get_basename
    mov r15, rax
    mov rdi, rax
    ccall fv_image_name
    mov [rsp], eax
    mov rdi, r15
    ccall g_free
    cmp dword [rsp], 0
    jne .relevant
    cmp r14d, 3
    jne .done
    mov rdi, r13
    mov esi, 1                         ; G_FILE_QUERY_INFO_NOFOLLOW_SYMLINKS
    xor edx, edx
    ccall g_file_query_file_type
    cmp eax, 2                         ; G_FILE_TYPE_DIRECTORY
    jne .done
.relevant:
    mov rsi, r13
    jmp .match
.parent:
    cmp rdi, [parent_watch]
    jne .done
    cmp ecx, 2                         ; ignorar escritura y fin de cambios
    jb .done
.match:
    mov rdi, [watched_file]
    ccall g_file_equal
    test eax, eax
    jnz .rewatch
    cmp rbx, [directory_watch]
    je .request
    test r12, r12
    jz .done
    mov rdi, [watched_file]
    mov rsi, r12
    ccall g_file_equal
    test eax, eax
    jz .done
.rewatch:
    mov dword [watch_dirty], 1
.request:
    call queue_reload
.done:
    finish

func queue_reload
    cmp dword [reload_id], 0
    jne .done
    mov edi, 400                       ; la galería puede abarcar un árbol entero
    cmp dword [gallery_mode], 0
    jne .start
    mov edi, 90
    cmp dword [recursive_mode], 0
    je .start
    mov edi, 150
.start:
    lea rsi, [reload_changed]
    mov rdx, [callback_id]
    ccall g_timeout_add
    mov [reload_id], eax
.done:
    finish

func reload_timer
    mov eax, 1
    cmp qword [active_task], 0
    jne .done
    mov dword [reload_id], 0
    call model_refresh
    xor eax, eax
.done:
    finish

func clear_directory
    mov eax, [current_slot]
    btr dword [pending_dirty], eax
    add qword [callback_id], 16
    or [callback_id], rax
    call cancel_scan
    mov dword [loading], 0
    call stop_watching
    call stop_tree_watch
    mov dword [published_id + DirectoryId.valid], 0
    mov dword [retry_count], 0
    xor edi, edi
    xchg rdi, [items]
    mov dword [item_count], 0
    ccall g_free
    xor edi, edi
    xchg rdi, [records]
    test rdi, rdi
    jz .path
    ccall g_ptr_array_unref
.path:
    xor edi, edi
    xchg rdi, [current_path]
    ccall g_free
    finish

func model_load
    test rdi, rdi
    jz .done
    cmp byte [rdi], '/'
    jne .relative
    ccall g_strdup
    jmp .replace
.relative:
    xor esi, esi
    ccall g_canonicalize_filename
.replace:
    mov rbx, rax
    call clear_directory
    mov [current_path], rbx
    mov dword [visit_pending], 1
    call model_refresh
    call signal_changed
.done:
    finish

func model_filter
    xor ebx, ebx
    test rdi, rdi
    jz .replace
    cmp byte [rdi], 0
    je .replace
    call fold_utf8
    mov rbx, rax
.replace:
    mov rdi, [query]
    mov [query], rbx
    ccall g_free
    mov dword [path_query], 0
    test rbx, rbx
    jz .update
    mov rdi, rbx
    mov esi, '/'
    ccall strchr
    test rax, rax
    setnz byte [path_query]
.update:
    call rebuild
    finish

func model_hidden
    test edi, edi
    setnz al
    movzx eax, al
    cmp [show_hidden], eax
    je .update
    mov [show_hidden], eax
    mov eax, [recursive_mode]
    or eax, [gallery_mode]
    jz .update
    call model_refresh
.update:
    call rebuild
    finish

func model_sort
    cmp edi, 2
    ja .done
    test esi, esi
    jz .assign
    or edi, DESCENDING
.assign:
    cmp edi, [ordering]
    je .rebuild
    mov [ordering], edi
    call sort_records
.rebuild:
    call rebuild
.done:
    finish

; char *model_item_path(Item *entry). No confundir una entrada en pantalla
; con su sustituta entre dos notificaciones del monitor. La ruta devuelta
; es una copia para g_free, incluso si la fila no está seleccionada.
func model_item_path
    mov rbx, rdi
    call model_directory_valid
    test eax, eax
    jz .stale
    mov rdi, rbx
    call checked_item_path
    jmp .done
.stale:
    mov dword [rbx + Item.selected], 0
    call signal_changed
    lea rdi, [stale_message]
    mov esi, 1
    call model_notice
    xor eax, eax
.done:
    finish

func checked_item_path
    sub rsp, SX_BYTES
    mov r14, rdi
    mov rdi, [current_path]
    mov rsi, [r14 + Item.name]
    xor edx, edx
    xor eax, eax
    ccall g_build_filename
    mov r15, rax
    mov rdi, [r14 + Entry.parent]
    test rdi, rdi
    jz .root
    call open_search_parent
    test eax, eax
    js .stale
    mov r12d, eax
    mov edi, eax
    mov esi, [r14 + Entry.basename]
    add rsi, [r14 + Item.name]
    mov edx, SX_NOFOLLOW
    mov ecx, SX_REQUEST
    mov r8, rsp
    ccall statx
    mov r13d, eax
    mov edi, r12d
    ccall close
    test r13d, r13d
    jnz .stale
    jmp .identity
.root:
    mov edi, -100                      ; AT_FDCWD
    mov rsi, r15
    mov edx, SX_NOFOLLOW
    mov ecx, SX_REQUEST
    mov r8, rsp
    ccall statx
    test eax, eax
    jnz .stale
.identity:
    mov rax, [rsp + SX_DEVICE]
    cmp rax, [r14 + Entry.device]
    jne .stale
    mov rax, [rsp + SX_INO]
    cmp rax, [r14 + Entry.inode]
    jne .stale
    test dword [rsp + SX_MASK], SX_HAS_BIRTH
    jz .no_birth
    mov rax, [rsp + SX_BTIME]
    cmp rax, [r14 + Entry.birth_sec]
    jne .stale
    mov eax, [rsp + SX_BTIME + 8]
    cmp eax, [r14 + Entry.birth_ns]
    jne .stale
    jmp .valid
.no_birth:
    cmp qword [r14 + Entry.birth_sec], 0
    jne .stale
    cmp dword [r14 + Entry.birth_ns], 0
    jne .stale
.valid:
    mov rax, r15
    jmp .done
.stale:
    mov rdi, r15
    ccall g_free
    mov dword [r14 + Item.selected], 0
    call model_refresh
    call signal_changed
    lea rdi, [stale_message]
    mov esi, 1
    call model_notice
    xor eax, eax
.done:
    add rsp, SX_BYTES
    finish

; Devuelve todas las rutas o ninguna. Una operación diferida debe validar
; nuevamente su propia captura justo antes de modificar el sistema de archivos.
func model_paths
    mov rdi, [rel g_free wrt ..got]
    ccall g_ptr_array_new_with_free_func
    mov rbx, rax
    call model_directory_valid
    test eax, eax
    jnz .ready
    lea rdi, [stale_message]
    mov esi, 1
    call model_notice
    jmp .done
.ready:
    mov r12, [items]
    mov r13d, [item_count]
.next:
    test r13d, r13d
    jz .done
    mov rdi, [r12]
    add r12, 8
    dec r13d
    cmp dword [rdi + Item.selected], 0
    je .next
    call checked_item_path
    test rax, rax
    jz .stale
    mov rdi, rbx
    mov rsi, rax
    ccall g_ptr_array_add
    jmp .next
.stale:
    mov rdi, rbx
    xor esi, esi
    ccall g_ptr_array_set_size
.done:
    mov rax, rbx
    finish

func model_shutdown
    call clear_directory
    xor edi, edi
    xchg rdi, [query]
    ccall g_free
    ; Conservar la generación invalidada. No heredar opciones al reutilizar.
    lea rdi, [model_state + 8]
    xor eax, eax
    mov ecx, model_bytes / 8 - 1
    rep stosq
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
