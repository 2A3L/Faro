; Modelo GTK4 para Linux x86-64, ABI System V. Todas las llamadas se hacen
; desde el hilo del contexto GTK. El modelo conserva la referencia de selección.
bits 64
default rel

global fm_directory, fm_selection
global model_init, model_load, model_filter, model_hidden, model_sort
global model_first, model_count, model_paths

extern gtk_directory_list_new, gtk_directory_list_set_monitored
extern gtk_directory_list_get_file, gtk_directory_list_set_file, gtk_directory_list_is_loading
extern g_file_monitor_directory, g_file_monitor_cancel, g_timeout_add, g_source_remove
extern g_hash_table_new_full, g_hash_table_insert, g_hash_table_lookup, g_hash_table_unref
extern g_str_hash, g_str_equal, gtk_bitset_new_empty, gtk_bitset_add
extern g_list_model_get_n_items, gtk_selection_model_set_selection
extern gtk_custom_filter_new, gtk_filter_list_model_new, gtk_filter_changed
extern gtk_filter_list_model_set_model, g_signal_connect_data, queue_update
extern gtk_custom_sorter_new, gtk_sort_list_model_new, gtk_sorter_changed
extern gtk_multi_selection_new, gtk_selection_model_get_selection
extern gtk_bitset_get_minimum, gtk_bitset_get_size, gtk_bitset_unref
extern gtk_bitset_iter_init_first, gtk_bitset_iter_next
extern g_list_model_get_item, g_object_unref
extern g_quark_from_static_string, g_object_get_qdata, g_object_set_qdata_full
extern g_file_info_get_is_hidden, g_file_info_get_file_type
extern g_file_info_get_name, g_file_info_get_display_name, g_file_info_get_size
extern g_file_info_get_attribute_uint64, g_file_info_get_attribute_uint32
extern g_file_info_get_attribute_object, g_file_get_path
extern g_utf8_casefold, g_utf8_normalize, g_utf8_collate_key_for_filename
extern g_malloc0, g_free, g_ptr_array_new_with_free_func, g_ptr_array_add
extern strcmp, strstr

%define G_FILE_TYPE_DIRECTORY 2
%define G_NORMALIZE_NFC 1
%define GTK_INVALID_LIST_POSITION -1

; Los metadatos derivados viven exactamente lo que vive cada GFileInfo.
struc NameCache
    .folded: resq 1
    .key:    resq 1
    .folder: resd 1
endstruc

section .rodata
attributes:
    db "standard::name,standard::display-name,standard::type,standard::is-symlink,standard::symlink-target,"
    db "standard::is-hidden,standard::size,standard::content-type,standard::fast-content-type,"
    db "time::modified,time::modified-usec,unix::mode,unix::device,unix::inode",0
modified:       db "time::modified",0
modified_usec:  db "time::modified-usec",0
file_attribute: db "standard::file",0
cache_name:     db "fm-model-name-cache-v1",0
sig_loading:    db "notify::loading",0
sig_error:      db "notify::error",0
sig_changed:    db "changed",0
attr_device:    db "unix::device",0
attr_inode:     db "unix::inode",0

section .bss
align 8
fm_selection: resq 1
fm_directory: resq 1
filtered:     resq 1
monitor:      resq 1
pending:      resq 1
filter_obj:   resq 1
sorter_obj:   resq 1
query:        resq 1
cache_quark:  resd 1
show_hidden:  resd 1
sort_key:     resd 1
reload_source: resd 1

section .text
model_init:
    cmp qword [fm_selection], 0
    jne .ready
    push rbx
    lea rdi, [cache_name]
    call g_quark_from_static_string wrt ..plt
    mov [cache_quark], eax

    call new_directory
    mov [fm_directory], rax

    ; Cada constructor toma las referencias de sus argumentos. Los punteros
    ; al directorio, filtro y ordenador se prestan desde el modelo resultante.
    lea rdi, [matches]
    xor esi, esi
    xor edx, edx
    call gtk_custom_filter_new wrt ..plt
    mov [filter_obj], rax
    mov rsi, rax
    mov rdi, [fm_directory]
    call gtk_filter_list_model_new wrt ..plt
    mov [filtered], rax
    mov rbx, rax
    lea rdi, [compare]
    xor esi, esi
    xor edx, edx
    call gtk_custom_sorter_new wrt ..plt
    mov [sorter_obj], rax
    mov rsi, rax
    mov rdi, rbx
    call gtk_sort_list_model_new wrt ..plt
    mov rdi, rax
    call gtk_multi_selection_new wrt ..plt
    mov [fm_selection], rax
    pop rbx
.ready:
    ret

; Las altas de temporales ya renombrados atascan la cola interna del
; GtkDirectoryList de GTK 4.24.1. Usamos su enumeración asíncrona y un
; GFileMonitor independiente, sin consultas pendientes sobre cada entrada.
new_directory:
    sub rsp, 8
    lea rdi, [attributes]
    xor esi, esi
    call gtk_directory_list_new wrt ..plt
    mov [rsp], rax
    mov rdi, rax
    xor esi, esi
    call gtk_directory_list_set_monitored wrt ..plt
    pop rax
    ret

; Conexiones sin datos propios ni funciones de destrucción.
watch_signal:
    xor ecx, ecx
    xor r8d, r8d
    xor r9d, r9d
    jmp g_signal_connect_data wrt ..plt

; El filtro conserva su referencia. Actualizar primero el puntero prestado
; porque set_model() puede emitir items-changed de forma síncrona.
install_directory:
    mov [fm_directory], rdi
    mov rsi, rdi
    mov rdi, [filtered]
    jmp gtk_filter_list_model_set_model wrt ..plt

; model_load(GFile *file), referencia prestada. Cancelar también cualquier
; enumeración del directorio anterior que aún no se haya publicado.
model_load:
    push rbx
    push r12
    sub rsp, 8
    mov rbx, rdi
    mov edi, [reload_source]
    test edi, edi
    jz .monitor
    mov dword [reload_source], 0
    call g_source_remove wrt ..plt
.monitor:
    xor edi, edi
    xchg rdi, [monitor]
    test rdi, rdi
    jz .pending
    mov r12, rdi
    call g_file_monitor_cancel wrt ..plt
    mov rdi, r12
    call g_object_unref wrt ..plt
.pending:
    xor edi, edi
    xchg rdi, [pending]
    test rdi, rdi
    jz .begin
    call g_object_unref wrt ..plt
.begin:
    test rbx, rbx
    jz .enumerate
    mov rdi, rbx
    mov esi, 8                        ; G_FILE_MONITOR_WATCH_MOVES
    xor edx, edx
    xor ecx, ecx
    call g_file_monitor_directory wrt ..plt
    test rax, rax
    jz .enumerate
    mov [monitor], rax
    mov rdi, rax
    lea rsi, [sig_changed]
    lea rdx, [directory_changed]
    call watch_signal
.enumerate:
    call new_directory
    mov r12, rax
    mov rdi, rax
    lea rsi, [sig_loading]
    lea rdx, [queue_update]
    call watch_signal
    mov rdi, r12
    lea rsi, [sig_error]
    lea rdx, [queue_update]
    call watch_signal
    mov rdi, r12
    mov rsi, rbx
    call gtk_directory_list_set_file wrt ..plt
    mov rdi, r12
    call install_directory
    mov rdi, r12
    call g_object_unref wrt ..plt
    add rsp, 8
    pop r12
    pop rbx
    ret

; Agrupar ráfagas sin aplazar la actualización indefinidamente. El emisor
; puede ser el monitor de una navegación anterior con eventos ya encolados.
directory_changed:
    cmp rdi, [monitor]
    jne .done
    cmp dword [reload_source], 0
    jne .done
    sub rsp, 8
    mov edi, 90
    lea rsi, [reload_changed]
    xor edx, edx
    call g_timeout_add wrt ..plt
    mov [reload_source], eax
    add rsp, 8
.done:
    ret

; Mantener las filas visibles durante la enumeración. Si hay otra en marcha,
; un evento posterior se procesa en el siguiente intervalo del temporizador.
reload_changed:
    push rbx
    cmp qword [pending], 0
    jne .wait
    mov rdi, [fm_directory]
    call gtk_directory_list_is_loading wrt ..plt
    test eax, eax
    jnz .wait
    mov dword [reload_source], 0
    mov rdi, [fm_directory]
    call gtk_directory_list_get_file wrt ..plt
    test rax, rax
    jz .done
    mov rbx, rax
    call new_directory
    mov [pending], rax
    mov rdi, rax
    lea rsi, [sig_loading]
    lea rdx, [reload_ready]
    call watch_signal
    mov rdi, [pending]
    mov rsi, rbx
    call gtk_directory_list_set_file wrt ..plt
.done:
    xor eax, eax
    pop rbx
    ret
.wait:
    mov eax, 1
    pop rbx
    ret

reload_ready:
    cmp rdi, [pending]
    jne .ignore
    push rbx
    push r12
    sub rsp, 8
    mov rbx, rdi
    call gtk_directory_list_is_loading wrt ..plt
    test eax, eax
    jnz .done
    mov qword [pending], 0
    call save_selected
    mov r12, rax
    mov rdi, rbx
    call install_directory
    mov rdi, rbx
    call g_object_unref wrt ..plt
    test r12, r12
    jz .update
    mov rdi, r12
    call restore_selected
    mov rdi, r12
    call g_hash_table_unref wrt ..plt
.update:
    call queue_update wrt ..plt
.done:
    add rsp, 8
    pop r12
    pop rbx
.ignore:
    ret

; La tabla posee una referencia a cada GFileInfo. La clave binaria la
; presta ese objeto y conserva incluso nombres que no son UTF-8 válidos.
save_selected:
    push rbx
    push r12
    push r13
    sub rsp, 96
    xor ebx, ebx
    mov rdi, [fm_selection]
    call gtk_selection_model_get_selection wrt ..plt
    mov r12, rax
    mov rdi, rsp
    mov rsi, r12
    lea rdx, [rsp + 80]
    call gtk_bitset_iter_init_first wrt ..plt
    test eax, eax
    jz .done
    mov rdi, [rel g_str_hash wrt ..got]
    mov rsi, [rel g_str_equal wrt ..got]
    xor edx, edx
    mov rcx, [rel g_object_unref wrt ..got]
    call g_hash_table_new_full wrt ..plt
    mov rbx, rax
.item:
    mov rdi, [fm_selection]
    mov esi, [rsp + 80]
    call g_list_model_get_item wrt ..plt
    mov r13, rax
    mov rdi, rax
    call g_file_info_get_name wrt ..plt
    mov rdi, rbx
    mov rsi, rax
    mov rdx, r13
    call g_hash_table_insert wrt ..plt
    mov rdi, rsp
    lea rsi, [rsp + 80]
    call gtk_bitset_iter_next wrt ..plt
    test eax, eax
    jnz .item
.done:
    mov rdi, r12
    call gtk_bitset_unref wrt ..plt
    mov rax, rbx
    add rsp, 96
    pop r13
    pop r12
    pop rbx
    ret

; No seleccionar un sustituto con el mismo nombre. Sólo se conserva la
; selección si coinciden nombre original, dispositivo e inodo del archivo.
restore_selected:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 16
    mov r12, rdi
    call gtk_bitset_new_empty wrt ..plt
    mov [rsp], rax
    mov rdi, [fm_selection]
    call g_list_model_get_n_items wrt ..plt
    mov [rsp + 8], eax
    xor ebx, ebx
.loop:
    cmp ebx, [rsp + 8]
    jae .apply
    mov rdi, [fm_selection]
    mov esi, ebx
    call g_list_model_get_item wrt ..plt
    mov r13, rax
    mov rdi, rax
    call g_file_info_get_name wrt ..plt
    mov rdi, r12
    mov rsi, rax
    call g_hash_table_lookup wrt ..plt
    test rax, rax
    jz .next
    mov r14, rax
    mov rdi, r14
    lea rsi, [attr_inode]
    call g_file_info_get_attribute_uint64 wrt ..plt
    mov r15, rax
    test rax, rax
    jz .next
    mov rdi, r13
    lea rsi, [attr_inode]
    call g_file_info_get_attribute_uint64 wrt ..plt
    cmp rax, r15
    jne .next
    mov rdi, r14
    lea rsi, [attr_device]
    call g_file_info_get_attribute_uint32 wrt ..plt
    mov r15d, eax
    test eax, eax
    jz .next
    mov rdi, r13
    lea rsi, [attr_device]
    call g_file_info_get_attribute_uint32 wrt ..plt
    cmp eax, r15d
    jne .next
    mov rdi, [rsp]
    mov esi, ebx
    call gtk_bitset_add wrt ..plt
.next:
    mov rdi, r13
    call g_object_unref wrt ..plt
    inc ebx
    jmp .loop
.apply:
    mov rdi, [fm_selection]
    mov rsi, [rsp]
    mov rdx, rsi
    call gtk_selection_model_set_selection wrt ..plt
    mov rdi, [rsp]
    call gtk_bitset_unref wrt ..plt
    add rsp, 16
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; El mismo plegado y composición Unicode se aplica al nombre y a la consulta.
fold_utf8:
    push rbx
    mov rsi, -1
    call g_utf8_casefold wrt ..plt
    mov rbx, rax
    mov rdi, rax
    mov rsi, -1
    mov edx, G_NORMALIZE_NFC
    call g_utf8_normalize wrt ..plt
    mov rdi, rbx
    mov rbx, rax
    call g_free wrt ..plt
    mov rax, rbx
    pop rbx
    ret

free_cache:
    push rbx
    mov rbx, rdi
    mov rdi, [rbx + NameCache.folded]
    call g_free wrt ..plt
    mov rdi, [rbx + NameCache.key]
    call g_free wrt ..plt
    mov rdi, rbx
    pop rbx
    jmp g_free wrt ..plt

; NameCache *get_cache(GFileInfo *info). La clave de orden natural se crea
; sólo una vez, independientemente del número de comparaciones de cada fila.
get_cache:
    push rbx
    mov rbx, rdi
    mov esi, [cache_quark]
    call g_object_get_qdata wrt ..plt
    test rax, rax
    jnz .done
    push r12
    sub rsp, 8
    mov edi, NameCache_size
    call g_malloc0 wrt ..plt
    mov r12, rax
    mov rdi, rbx
    call g_file_info_get_file_type wrt ..plt
    cmp eax, G_FILE_TYPE_DIRECTORY
    sete [r12 + NameCache.folder]
    mov rdi, rbx
    call g_file_info_get_display_name wrt ..plt
    mov rdi, rax
    call fold_utf8
    mov [r12 + NameCache.folded], rax
    mov rdi, rax
    mov rsi, -1
    call g_utf8_collate_key_for_filename wrt ..plt
    mov [r12 + NameCache.key], rax
    mov rdi, rbx
    mov esi, [cache_quark]
    mov rdx, r12
    lea rcx, [free_cache]
    call g_object_set_qdata_full wrt ..plt
    mov rax, r12
    add rsp, 8
    pop r12
.done:
    pop rbx
    ret

model_filter:
    push rbx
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
    call g_free wrt ..plt
    pop rbx
    jmp filter_changed

model_hidden:
    xor eax, eax
    test edi, edi
    setne al
    cmp [show_hidden], eax
    je .same
    mov [show_hidden], eax
    jmp filter_changed
.same:
    ret

filter_changed:
    mov rdi, [filter_obj]
    xor esi, esi                   ; GTK_FILTER_CHANGE_DIFFERENT
    jmp gtk_filter_changed wrt ..plt

matches:
    push rbx
    mov rbx, rdi
    cmp dword [show_hidden], 0
    jne .search
    call g_file_info_get_is_hidden wrt ..plt
    test eax, eax
    jnz .hidden
.search:
    mov eax, 1
    cmp qword [query], 0
    je .return
    mov rdi, rbx
    call get_cache
    mov rdi, [rax + NameCache.folded]
    mov rsi, [query]
    call strstr wrt ..plt
    test rax, rax
    setnz al
    movzx eax, al
    jmp .return
.hidden:
    xor eax, eax
.return:
    pop rbx
    ret

model_sort:
    cmp edi, 3
    ja .same
    cmp [sort_key], edi
    je .same
    mov [sort_key], edi
    mov rdi, [sorter_obj]
    xor esi, esi                   ; GTK_SORTER_CHANGE_DIFFERENT
    jmp gtk_sorter_changed wrt ..plt
.same:
    ret

; GCompareDataFunc. Primero directorios en todos los órdenes. En los empates
; se compara el nombre natural y, para nombres visualmente iguales, sus bytes.
compare:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi
    mov r13, rsi
    call get_cache
    mov r14, rax
    mov rdi, r13
    call get_cache
    mov r15, rax
    mov eax, [r15 + NameCache.folder]
    sub eax, [r14 + NameCache.folder]
    jnz .done
    cmp dword [sort_key], 1
    je .time
    cmp dword [sort_key], 2
    jne .name
    mov rdi, r12
    call g_file_info_get_size wrt ..plt
    mov rbx, rax
    mov rdi, r13
    call g_file_info_get_size wrt ..plt
    cmp rbx, rax
    jmp .numeric
.time:
    mov rdi, r12
    lea rsi, [modified]
    call g_file_info_get_attribute_uint64 wrt ..plt
    mov rbx, rax
    mov rdi, r13
    lea rsi, [modified]
    call g_file_info_get_attribute_uint64 wrt ..plt
    cmp rbx, rax
    jne .numeric
    mov rdi, r12
    lea rsi, [modified_usec]
    call g_file_info_get_attribute_uint32 wrt ..plt
    mov ebx, eax
    mov rdi, r13
    lea rsi, [modified_usec]
    call g_file_info_get_attribute_uint32 wrt ..plt
    cmp ebx, eax
.numeric:
    ja .before
    jb .after
.name:
    mov rdi, [r14 + NameCache.key]
    mov rsi, [r15 + NameCache.key]
    call strcmp wrt ..plt
    test eax, eax
    jnz .direction
    mov rdi, r12
    call g_file_info_get_name wrt ..plt
    mov rbx, rax
    mov rdi, r13
    call g_file_info_get_name wrt ..plt
    mov rdi, rbx
    mov rsi, rax
    call strcmp wrt ..plt
.direction:
    cmp dword [sort_key], 3
    jne .normalize
    neg eax
.normalize:
    test eax, eax
    jz .done
    jg .after
.before:
    mov eax, -1
    jmp .done
.after:
    mov eax, 1
.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; La selección se consulta en el modelo ya filtrado y ordenado. No se
; conservan índices entre acciones, pues el monitor puede alterar las filas.
model_count:
    push rbx
    mov rdi, [fm_selection]
    call gtk_selection_model_get_selection wrt ..plt
    mov rbx, rax
    mov rdi, rax
    call gtk_bitset_get_size wrt ..plt
    mov rdi, rbx
    mov ebx, eax
    call gtk_bitset_unref wrt ..plt
    mov eax, ebx
    pop rbx
    ret

model_first:
    push rbx
    mov rdi, [fm_selection]
    call gtk_selection_model_get_selection wrt ..plt
    mov rbx, rax
    mov rdi, rax
    call gtk_bitset_get_minimum wrt ..plt
    mov rdi, rbx
    mov ebx, eax
    call gtk_bitset_unref wrt ..plt
    mov esi, ebx
    pop rbx
    cmp esi, GTK_INVALID_LIST_POSITION
    je .empty
    mov rdi, [fm_selection]
    jmp g_list_model_get_item wrt ..plt     ; referencia para el llamador
.empty:
    xor eax, eax
    ret

model_paths:
    push rbx
    push r12
    push r13
    sub rsp, 96                       ; GtkBitsetIter, 10 punteros y guint
    mov rdi, [rel g_free wrt ..got]
    call g_ptr_array_new_with_free_func wrt ..plt
    mov rbx, rax
    mov rdi, [fm_selection]
    call gtk_selection_model_get_selection wrt ..plt
    mov r12, rax
    mov rdi, rsp
    mov rsi, r12
    lea rdx, [rsp + 80]
    call gtk_bitset_iter_init_first wrt ..plt
.item:
    test eax, eax
    jz .end
    mov rdi, [fm_selection]
    mov esi, [rsp + 80]
    call g_list_model_get_item wrt ..plt
    test rax, rax
    jz .next
    mov r13, rax
    ; El nombre mostrado puede incluir conversiones de codificación.
    ; GtkDirectoryList proporciona el GFile original en standard::file.
    mov rdi, rax
    lea rsi, [file_attribute]
    call g_file_info_get_attribute_object wrt ..plt
    test rax, rax
    jz .release
    mov rdi, rax
    call g_file_get_path wrt ..plt
    test rax, rax
    jz .release                       ; archivo no local
    mov rdi, rbx
    mov rsi, rax
    call g_ptr_array_add wrt ..plt
.release:
    mov rdi, r13
    call g_object_unref wrt ..plt
.next:
    mov rdi, rsp
    lea rsi, [rsp + 80]
    call gtk_bitset_iter_next wrt ..plt
    jmp .item
.end:
    mov rdi, r12
    call gtk_bitset_unref wrt ..plt
    mov rax, rbx
    add rsp, 96
    pop r13
    pop r12
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
