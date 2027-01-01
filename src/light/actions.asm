; Faro · acciones de archivo, confirmaciones y trabajo fuera del hilo gráfico.
; NASM para Linux x86-64, ABI System V. Interfaz SDL 3.
;
; Los índices de la vista dejan de ser válidos al filtrar o recibir cambios en
; la carpeta. La selección se convierte en una instantánea de rutas BRUTAS con
; identidad del enlace en sí. Nunca se usa un nombre de pantalla como origen.
; Durante un trabajo, la interfaz no puede mutar la instantánea ni el destino.
; El bucle SDL drena el contexto GLib predeterminado en el hilo principal.
; GTask devuelve el resultado a ese hilo incluso si se pidió cancelar.

%include "light.inc"
global do_action, action_reply, action_busy, action_import, action_import_into
extern selection_count, fm_path, model_paths, notify_user, faro_fs_action_at, refresh_view
extern model_directory_valid
extern g_malloc, g_free, g_strdup, g_strdup_printf, g_ptr_array_unref
extern g_filename_display_basename, g_filename_display_name, g_path_get_basename
extern g_path_get_dirname, g_build_filename, g_strdelimit
extern g_str_hash, g_str_equal, g_hash_table_new, g_hash_table_add, g_hash_table_unref
extern g_utf8_validate, g_string_new, g_string_append, g_string_free
extern g_strcmp0
extern g_object_unref
extern g_cancellable_new, g_cancellable_cancel, g_cancellable_is_cancelled
extern g_cancellable_connect, g_cancellable_disconnect
extern g_task_new, g_task_set_check_cancellable, g_task_run_in_thread
extern g_task_return_pointer, g_task_propagate_pointer
extern show_dialog, queue_update, SDL_SetClipboardText
extern clipboard_publish, clipboard_read, clipboard_clear_own
extern transfer_begin, transfer_item, transfer_conflict, transfer_end
extern undo_begin, undo_before, undo_after, undo_cancel, undo_receipt, undo_interrupt

%define DIR_NEW  1
%define FILE_NEW 2
%define RENAME   3
%define COPY     4
%define MOVE     5
%define TRASH    6
%define PASTE    7
%define COPY_PATH 8
%define CANCEL   9

%define STAMP_SIZE 32
%define PATHS_LEN 8                  ; GPtrArray.len
%define MAX_NAMES 10000

section .rodata
msg new_dir, 'Nueva carpeta'
msg new_file, 'Nuevo archivo'
msg rename_title, 'Cambiar nombre'
msg trash_title, 'Mover a la papelera'
msg name_dir, 'Nombre de la carpeta'
msg name_file, 'Nombre del archivo'
msg name_new, 'Nuevo nombre'
msg trash_one, '¿Mover «%s» a la papelera?'
msg trash_many, '¿Mover los %u elementos seleccionados a la papelera?'
msg bad_name, 'Usa un nombre de 1 a 255 bytes, sin / y distinto de . y ..'
msg need_one, 'Selecciona un solo elemento para cambiar su nombre.'
msg need_paths, 'Selecciona uno o más elementos.'
msg empty_clip, 'El portapapeles no contiene archivos locales para pegar.'
msg bad_import, 'Usa rutas locales absolutas, sin repeticiones ni componentes relativos.'
msg rename_here, 'Nuevo nombre en «%s»'
controls:     db 9,10,13,0
msg expired, 'El origen cambió o ya no está disponible. Vuelve a seleccionarlo.'
msg dir_changed, 'La carpeta cambió o ya no está disponible. Revisa la ubicación e inténtalo otra vez.'
fd_path:      db '/proc/self/fd/%d',0
msg clip_error, 'No se pudo copiar al portapapeles del sistema.'
msg no_utf8, 'La ruta contiene bytes que no se pueden copiar como texto.'
msg copy_text_ok, 'Ruta copiada al portapapeles.'
msg copy_clip, 'Selección lista para copiar. Pega con Ctrl+V en otra carpeta.'
msg move_clip, 'Selección lista para mover. Pega con Ctrl+V en otra carpeta.'
msg copy_local, 'Copia disponible solo en esta ventana de Faro.'
msg move_local, 'Corte disponible solo en esta ventana de Faro.'
msg in_progress, 'Hay una operación de archivos en curso.'
msg copying, 'Copiando…'
msg moving, 'Moviendo…'
msg trashing, 'Moviendo a la papelera…'
msg cancel_sent, 'Cancelando la operación…'
msg cancelled, 'Operación cancelada.'
msg done_dir, 'Carpeta creada.'
msg done_file, 'Archivo creado.'
msg done_name, 'Nombre cambiado.'
msg done_copy, 'Copia completada.'
msg done_move, 'Traslado completado.'
msg done_trash, 'Selección enviada a la papelera.'
msg partial, 'Completados %u de %u. %s'
msg skipped, 'Completados %u  ·  Omitidos %u'
; Los duplicados llevan el sufijo del idioma activo, como en otros exploradores.
msg name_suffix, ' (copia)'
msg number_suffix, ' (copia %u)'
name_format:  db '%.*s%s%s',0
msg names_used, 'No se encontró un nombre disponible. Cambia el nombre de origen.'
line_feed:    db 10,0

section .data.rel.ro
titles:   dq 0, new_dir, new_file, rename_title, 0, 0, trash_title
prompts:  dq 0, name_dir, name_file, name_new
success:  dq 0, done_dir, done_file, done_name, done_copy, done_move, done_trash
progress: dq 0, 0, 0, 0, copying, moving, trashing

section .data
job_dirfd:      dd -1              ; referencia estable a la carpeta, incluso si se mueve

section .bss
alignb 8
clipboard:      resq 1              ; propietario de una instantánea
job_source:     resq 1              ; prestada solo cuando coincide con clipboard
job_target:     resq 1              ; ruta de la carpeta empleada por fs.asm
job_name:       resq 1              ; nombre introducido para crear/renombrar
job_parent:     resq 1              ; ruta original visible de la carpeta
job_panel:      resq 1              ; raíz de la vista si el destino está debajo
job_cancel:     resq 1              ; GCancellable
interrupt_id:   resq 1              ; firma de deshacer vinculada sólo a este lote
clip_op:        resd 1
clip_private:   resd 1              ; publicación fallida: alternativa interna
job_op:         resd 1
job_completed:  resd 1
job_skipped:    resd 1
job_expired:    resd 1              ; origen sustituido entre captura y uso
pending_dialog: resd 1              ; 1 entre show_dialog y action_reply
action_busy:    resd 1

section .text

; Captura (dispositivo, inode, nacimiento si lo facilita el FS), sin seguir
; el último enlace. La comprobación detecta sustituciones entre selección y
; ejecución. No sustituye la publicación exclusiva del módulo de archivos.
; int stamp(const char *path, uint8_t out[32])
stamp:
    sub rsp, 256                     ; struct statx (UAPI Linux)
    mov r9, rsi
    mov rsi, rdi
    mov edi, -100                    ; AT_FDCWD
    mov edx, 0x100                   ; AT_SYMLINK_NOFOLLOW
    mov r10d, 0x900                  ; STATX_INO | STATX_BTIME
    mov r8, rsp
    mov eax, 332                     ; __NR_statx
    syscall
    test rax, rax
    jnz .failed
    test dword [rsp], 0x100
    jz .failed
    mov rax, [rsp+136]               ; stx_dev_major y minor
    mov [r9], rax
    mov rax, [rsp+32]                ; stx_ino
    mov [r9+8], rax
    pxor xmm0, xmm0
    test dword [rsp], 0x800
    jz .write_time
    movdqu xmm0, [rsp+80]            ; stx_btime
.write_time:
    movdqu [r9+16], xmm0
    mov eax, 1
    jmp .out
.failed:
    xor eax, eax
.out:
    add rsp, 256
    ret

; La instantánea contiene un GPtrArray* propio seguido de una huella por ruta.
; Recibe la propiedad del array incluso si falla.
snapshot_new:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov edi, [rbx+PATHS_LEN]
    shl rdi, 5
    add rdi, 8
    call g_malloc wrt ..plt
    mov r12, rax
    mov [r12], rbx
    xor r13d, r13d
.next:
    mov rax, [rbx]
    mov rdi, [rax+r13*8]
    mov rsi, r13
    shl rsi, 5
    lea rsi, [r12+rsi+8]
    call stamp
    test eax, eax
    jz .failed
    inc r13d
    cmp r13d, [rbx+PATHS_LEN]
    jb .next
    mov rax, r12
    jmp .out
.failed:
    mov rdi, r12
    call snapshot_free
    xor eax, eax
.out:
    pop r13
    pop r12
    pop rbx
    ret

snapshot_free:
    test rdi, rdi
    jz .none
    push rdi
    mov rdi, [rdi]
    call g_ptr_array_unref wrt ..plt
    pop rdi
    jmp g_free wrt ..plt
.none:
    ret

; Una URL externa puede contener normalizaciones ambiguas alrededor de un
; enlace. Se validan los componentes en bytes sin intentar corregir la ruta.
; La raíz tampoco es una entrada arrastrable.
valid_import:
    test rdi, rdi
    jz .bad
    cmp byte [rdi], '/'
    jne .bad
    mov r8, rdi
.component:
    inc rdi
    mov rsi, rdi
.byte:
    mov al, [rdi]
    test al, al
    jz .end
    cmp al, '/'
    je .end
    inc rdi
    jmp .byte
.end:
    mov rdx, rdi
    sub rdx, rsi
    jz .bad
    cmp rdx, 255
    ja .bad
    cmp rdx, 2
    ja .next
    cmp byte [rsi], '.'
    jne .next
    cmp edx, 1
    je .bad
    cmp byte [rsi+1], '.'
    je .bad
.next:
    test al, al
    jnz .component
    sub rdi, r8
    cmp rdi, 4095
    ja .bad
    mov eax, 1
    ret
.bad:
    xor eax, eax
    ret

; int action_import(GPtrArray *paths, int op). Transferencia completa incluso
; si se rechaza la solicitud. No se reemplaza la selección para Ctrl+V al
; soltar archivos, ni se consume un corte privado al acabar un lote externo.
action_import:
    xor edx, edx

; int action_import_into(GPtrArray *paths, int op, const char *destino).
; Si se soltó sobre una fila, fijar su carpeta ANTES de recorrer el lote.
; El destino prestado se copia y nunca se usa como almacenamiento propio.
action_import_into:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi
    mov r13d, esi
    test r12, r12
    jz .invalid
    cmp dword [action_busy], 0
    jne .busy
    cmp dword [pending_dialog], 0
    jne .busy
    cmp qword [fm_path], 0
    je .reject
    cmp dword [r12+PATHS_LEN], 0
    je .reject
    cmp r13d, COPY
    je .capture
    cmp r13d, MOVE
    jne .reject
    test rdx, rdx                  ; sobre una carpeta sólo se permite copiar
    jnz .reject
.capture:
    mov [job_op], r13d
    mov rdi, rdx
    call capture_directory_into
    test eax, eax
    jz .stale
    mov rdi, [rel g_str_hash wrt ..got]
    mov rsi, [rel g_str_equal wrt ..got]
    call g_hash_table_new wrt ..plt
    mov r14, rax
    xor ebx, ebx
.next:
    mov rax, [r12]
    mov r15, [rax+rbx*8]
    mov rdi, r15
    call valid_import
    test eax, eax
    jz .bad_set
    mov rdi, r14
    mov rsi, r15
    call g_hash_table_add wrt ..plt
    test eax, eax
    jz .bad_set
    inc ebx
    cmp ebx, [r12+PATHS_LEN]
    jb .next
    mov rdi, r14
    call g_hash_table_unref wrt ..plt
    mov rdi, r12
    call snapshot_new
    test rax, rax
    jz .expired
    mov [job_source], rax
    call run_job
    mov eax, 1
    jmp .out
.bad_set:
    mov rdi, r14
    call g_hash_table_unref wrt ..plt
    call cleanup_job
.reject:
    mov rdi, r12
    call g_ptr_array_unref wrt ..plt
.invalid:
    lea rdi, [bad_import]
    jmp .error
.busy:
    mov rdi, r12
    call g_ptr_array_unref wrt ..plt
    lea rdi, [in_progress]
    jmp .error
.expired:
    call cleanup_job
    lea rdi, [expired]
    jmp .error
.stale:
    mov rdi, r12
    call g_ptr_array_unref wrt ..plt
    call cleanup_job
    lea rdi, [dir_changed]
.error:
    mov esi, 1
    call notify_user wrt ..plt
    xor eax, eax
.out:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

forget_clipboard:
    xor edi, edi
    xchg rdi, [clipboard]
    mov dword [clip_private], 0
    jmp snapshot_free

; La carpeta activa puede haberse abierto a través de un enlace. Para una
; fila de destino, la parte relativa posterior a ella debe resolverse debajo
; de su descriptor, sin cruzar enlaces ni siquiera en búsquedas recursivas.
pin_child:
    mov rsi, rdi
    mov rdi, [job_panel]
    cmp byte [rdi], '/'
    jne .bad
.prefix:
    mov al, [rdi]
    test al, al
    jz .boundary
    cmp al, [rsi]
    jne .bad
    inc rdi
    inc rsi
    jmp .prefix
.boundary:
    cmp byte [rdi-1], '/'          ; directorio raíz
    je .open
    cmp byte [rsi], '/'
    jne .bad
    inc rsi
.open:
    cmp byte [rsi], 0
    je .bad
    mov r8, rsi
    mov eax, 257                   ; openat
    mov edi, -100
    mov rsi, [job_panel]
    mov edx, 0x290000              ; O_PATH | O_CLOEXEC | O_DIRECTORY
    syscall
    test eax, eax
    js .bad
    mov edi, eax
    mov rsi, r8
    sub rsp, 24                    ; struct open_how
    mov qword [rsp], 0x2b0000      ; también O_NOFOLLOW
    mov qword [rsp+8], 0
    mov qword [rsp+16], 0x0c       ; RESOLVE_BENEATH | RESOLVE_NO_SYMLINKS
    mov eax, 437                   ; openat2
    mov rdx, rsp
    mov r10d, 24
    syscall
    add rsp, 24
    mov r8d, eax
    mov eax, 3                     ; close del descriptor de la raíz
    syscall
    mov eax, r8d
    ret
.bad:
    mov eax, -1
    ret

; Una carpeta elegida a través de un enlace se identifica por su destino.
; Abrir primero fija el inode. Después se coteja la ruta con la que enumeró
; el modelo y con el descriptor. El hilo gráfico conserva el fd hasta terminar.
capture_directory:
    xor edi, edi
capture_directory_into:
    push rbx
    test rdi, rdi
    jz .current
    mov rbx, rdi
    call valid_import
    test eax, eax
    jz .bad
    mov rdi, [fm_path]
    call g_strdup wrt ..plt
    mov [job_panel], rax
    mov rdi, rbx
    call pin_child
    test eax, eax
    js .bad
    mov [job_dirfd], eax
    mov rdi, rbx
    call g_strdup wrt ..plt
    mov [job_parent], rax
    jmp .validate
.current:
    mov rdi, [fm_path]
    call g_strdup wrt ..plt
    mov [job_parent], rax
    mov rsi, rax
    mov eax, 257                    ; openat
    mov edi, -100                   ; AT_FDCWD
    mov edx, 0x290000               ; O_PATH | O_CLOEXEC | O_DIRECTORY
    syscall
    test eax, eax
    js .bad
    mov [job_dirfd], eax
.validate:
    call model_directory_valid wrt ..plt
    test eax, eax
    jz .bad
    call same_directory
    test eax, eax
    jz .bad
    ; Para crear o mover, el último componente se resuelve siempre respecto
    ; al descriptor fijado. La copia necesita la ruta original para que
    ; fs.asm vuelva a cotejarla antes de publicar su directorio temporal.
    cmp dword [job_op], COPY
    je .visible
    cmp dword [job_op], TRASH
    je .ok
    lea rdi, [fd_path]
    mov esi, [job_dirfd]
    xor eax, eax
    call g_strdup_printf wrt ..plt
    jmp .save
.visible:
    mov rdi, [job_parent]
    call g_strdup wrt ..plt
.save:
    mov [job_target], rax
.ok:
    mov eax, 1
    pop rbx
    ret
.bad:
    xor eax, eax
    pop rbx
    ret

; Tanto el diálogo como el refresco final pertenecen a la vista en la que
; se eligió la entrada. Su raíz no siempre es el directorio que se modifica.
compare_panel:
    mov rdi, [fm_path]
    mov rsi, [job_panel]
    test rsi, rsi
    cmovz rsi, [job_parent]
    jmp g_strcmp0 wrt ..plt

; Linux x86-64: dos struct stat de 144 bytes. Mientras el fd permanezca
; abierto no puede reaprovecharse su inode para una carpeta nueva. Se
; revalida también que un descendiente no atraviese enlaces añadidos.
same_directory:
    mov rdi, [job_parent]
    cmp qword [job_panel], 0
    je directory_matches
    sub rsp, 8
    call pin_child
    add rsp, 8
    test eax, eax
    js .bad
    mov r8d, eax
    jmp directory_matches.check
.bad:
    xor eax, eax
    ret
directory_matches:
    mov r8d, -1
.check:
    sub rsp, 288
    mov r9, rdi
    mov edi, [job_dirfd]
    mov rsi, rsp
    mov eax, 5                      ; fstat
    syscall
    test eax, eax
    jnz .bad
    mov rdi, r9
    lea rsi, [rsp+144]
    mov eax, 4                      ; stat, siguiendo también el último enlace
    test r8d, r8d
    js .lookup
    mov edi, r8d
    mov eax, 5                      ; fstat del descendiente reabierto
.lookup:
    syscall
    test eax, eax
    jnz .bad
    mov rax, [rsp]                  ; st_dev
    cmp rax, [rsp+144]
    jne .bad
    mov rax, [rsp+8]                ; st_ino
    cmp rax, [rsp+152]
    jne .bad
    mov eax, 1
    jmp .out
.bad:
    xor eax, eax
.out:
    add rsp, 288
    test r8d, r8d
    js .return
    mov r9d, eax
    mov edi, r8d
    mov eax, 3
    syscall
    mov eax, r9d
.return:
    ret

; void do_action(int op) en el hilo principal.
do_action:
    push rbx
    push r12
    push r13
    mov ebx, edi
    cmp ebx, CANCEL
    je .cancel
    cmp dword [action_busy], 0
    jne .busy
    cmp dword [pending_dialog], 0
    jne .out
    cmp qword [fm_path], 0
    je .out
    cmp ebx, DIR_NEW
    jb .out
    cmp ebx, COPY_PATH
    ja .out
    cmp ebx, FILE_NEW
    jbe .prompt
    cmp ebx, PASTE
    je .paste
    ; Un intento nuevo sustituye el portapapeles de archivos incluso si
    ; la identidad del lote nuevo deja de ser válida. Así un Ctrl+V posterior
    ; no puede ejecutar un corte que el usuario acaba de reemplazar.
    cmp ebx, COPY
    je .replace
    cmp ebx, MOVE
    jne .paths
.replace:
    call clipboard_clear_own wrt ..plt
    call forget_clipboard
.paths:
    mov r13d, [selection_count]
    call model_paths wrt ..plt
    mov r12, rax
    cmp dword [r12+PATHS_LEN], 0
    jne .valid
    test r13d, r13d
    jnz .discard                 ; conservar la advertencia de model_item_path
.valid:
    cmp ebx, COPY_PATH
    je .copy_path
    cmp dword [r12+PATHS_LEN], 0
    je .empty
    cmp ebx, RENAME
    jne .capture
    cmp dword [r12+PATHS_LEN], 1
    jne .multiple
.capture:
    mov rdi, r12
    call snapshot_new
    test rax, rax
    jz .expired
    mov r12, rax
    cmp ebx, RENAME
    je .own_snapshot
    cmp ebx, TRASH
    je .own_snapshot
    mov [clipboard], r12
    mov [clip_op], ebx
    mov rdi, [r12]
    mov esi, ebx
    call clipboard_publish wrt ..plt
    test eax, eax
    jz .private
    lea rdi, [copy_clip]
    cmp ebx, COPY
    je .info
    lea rdi, [move_clip]
    jmp .info
.private:
    mov dword [clip_private], 1
    lea rdi, [copy_local]
    cmp ebx, COPY
    je .info
    lea rdi, [move_local]
    jmp .info
.own_snapshot:
    mov [job_source], r12
.prompt:
    mov [job_op], ebx
    cmp ebx, RENAME
    jne .current
    ; F2 conserva el padre exacto del resultado, incluso si hay homónimos
    ; en otras subcarpetas o en la raíz de la búsqueda.
    mov rax, [r12]
    mov rax, [rax]
    mov rdi, [rax]
    call g_path_get_dirname wrt ..plt
    mov r13, rax
    mov rdi, rax
    mov rsi, [fm_path]
    call g_strcmp0 wrt ..plt
    xor edi, edi
    test eax, eax
    cmovnz rdi, r13
    call capture_directory_into
    mov ebx, eax
    mov rdi, r13
    call g_free wrt ..plt
    mov eax, ebx
    jmp .check
.current:
    call capture_directory
.check:
    test eax, eax
    jz .stale_dir
    call open_prompt
    jmp .out
.paste:
    ; -1 designa nuestra publicación. Se reutiliza la captura original en
    ; vez de aceptar silenciosamente un archivo que sustituyó al seleccionado.
    sub rsp, 16
    mov dword [rsp], COPY
    mov rdi, rsp
    call clipboard_read wrt ..plt
    mov r13d, [rsp]
    add rsp, 16
    cmp rax, -1
    je .ours
    test rax, rax
    jnz .external
    cmp dword [clip_private], 0
    jne .ours
    call forget_clipboard
    jmp .no_clip
.external:
    mov r12, rax
    call forget_clipboard
    mov rdi, r12
    mov esi, r13d
    call action_import
    jmp .out
.ours:
    mov rax, [clipboard]
    test rax, rax
    jz .no_clip
    mov [job_source], rax
    mov eax, [clip_op]
    mov [job_op], eax
    call capture_directory
    test eax, eax
    jz .stale_dir
    call run_job
    jmp .out
.stale_dir:
    call cleanup_job
    lea rdi, [dir_changed]
    jmp .error
.copy_path:
    mov rdi, r12
    call copy_as_text
.discard:
    mov rdi, r12
    call g_ptr_array_unref wrt ..plt
    jmp .out
.cancel:
    mov rdi, [job_cancel]
    test rdi, rdi
    jnz .cancel_job
    cmp dword [action_busy], 0
    je .out
    call undo_cancel wrt ..plt
    jmp .out
.cancel_job:
    call g_cancellable_cancel wrt ..plt
    lea rdi, [cancel_sent]
    jmp .info
.empty:
    mov rdi, r12
    call g_ptr_array_unref wrt ..plt
    lea rdi, [need_paths]
    jmp .error
.multiple:
    mov rdi, r12
    call g_ptr_array_unref wrt ..plt
    lea rdi, [need_one]
    jmp .error
.expired:
    lea rdi, [expired]
    jmp .error
.no_clip:
    lea rdi, [empty_clip]
    jmp .error
.busy:
    lea rdi, [in_progress]
.error:
    mov esi, 1
    jmp .notify
.info:
    xor esi, esi
.notify:
    call notify_user wrt ..plt
.out:
    pop r13
    pop r12
    pop rbx
    ret

; Copia rutas locales exactas al portapapeles del escritorio. Si nada está
; seleccionado, se copia la carpeta abierta. Al publicar texto se retira la
; captura interna previa para evitar un movimiento involuntario al pegar.
copy_as_text:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    xor edi, edi
    call g_string_new wrt ..plt
    mov r12, rax
    xor r13d, r13d
    cmp dword [rbx+PATHS_LEN], 0
    jne .next
    mov rdi, r12
    mov rsi, [fm_path]
    call g_string_append wrt ..plt
    jmp .validate
.next:
    test r13d, r13d
    jz .append
    mov rdi, r12
    lea rsi, [line_feed]
    call g_string_append wrt ..plt
.append:
    mov rax, [rbx]
    mov rsi, [rax+r13*8]
    mov rdi, r12
    call g_string_append wrt ..plt
    inc r13d
    cmp r13d, [rbx+PATHS_LEN]
    jb .next
.validate:
    mov rdi, [r12]
    mov rsi, -1
    xor edx, edx
    call g_utf8_validate wrt ..plt
    test eax, eax
    jz .invalid
    mov rdi, [r12]
    call SDL_SetClipboardText wrt ..plt
    test al, al                     ; SDL 3 devuelve un bool de un byte
    jz .unavailable
    call forget_clipboard
    lea rdi, [copy_text_ok]
    xor esi, esi
    jmp .notify
.unavailable:
    lea rdi, [clip_error]
    mov esi, 1
    jmp .notify
.invalid:
    lea rdi, [no_utf8]
    mov esi, 1
.notify:
    call notify_user wrt ..plt
    mov rdi, r12
    mov esi, 1
    call g_string_free wrt ..plt
    pop r13
    pop r12
    pop rbx
    ret

; El editor copia el título, el texto y el valor inicial antes de volver.
; El trabajo conserva por separado las rutas de origen y el destino exactos.
open_prompt:
    push rbx
    push r12
    push r13
    mov ebx, [job_op]
    xor r12d, r12d                  ; cadena dinámica que liberamos al volver
    cmp ebx, TRASH
    je .trash
    cmp ebx, RENAME
    jne .name
    mov rdi, [job_source]
    mov rdi, [rdi]                  ; GPtrArray
    mov rdi, [rdi]                  ; pdata
    mov rdi, [rdi]                  ; ruta del único elemento
    call g_path_get_basename wrt ..plt
    mov r12, rax
    mov rdi, rax
    mov rsi, -1
    xor edx, edx
    call g_utf8_validate wrt ..plt
    test eax, eax
    jnz .name
    ; Nunca se propone un nombre con bytes sustituidos por una aproximación.
    mov rdi, r12
    call g_free wrt ..plt
    xor r12d, r12d
.name:
    xor r13d, r13d
    cmp qword [job_panel], 0
    je .simple
    mov rdi, [job_parent]
    mov rsi, [job_panel]
.relative:
    cmp byte [rsi], 0
    je .label
    inc rsi
    inc rdi
    jmp .relative
.label:
    cmp byte [rdi], '/'
    jne .display
    inc rdi
.display:
    call g_filename_display_name wrt ..plt
    mov r13, rax
    mov rdi, rax
    lea rsi, [controls]
    mov edx, ' '
    call g_strdelimit wrt ..plt
    ltr rdi, rename_here
    mov rsi, r13
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov rdi, r13
    mov r13, rax
    call g_free wrt ..plt
    mov rdx, r13
    mov rcx, r12
    jmp .present
.simple:
    mov rcx, r12
    lea rax, [prompts]
    mov rdx, [rax+rbx*8]
    jmp .present
.trash:
    mov rax, [job_source]
    mov rax, [rax]
    mov esi, [rax+PATHS_LEN]
    cmp esi, 1
    jne .plural
    mov rdi, [rax]
    mov rdi, [rdi]
    call g_filename_display_basename wrt ..plt
    mov r13, rax
    mov rsi, rax
    ltr rdi, trash_one
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov r12, rax
    mov rdi, r13
    call g_free wrt ..plt
    jmp .question
.plural:
    ltr rdi, trash_many
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov r12, rax
.question:
    xor r13d, r13d
    mov rdx, r12
    xor ecx, ecx
.present:
    mov dword [pending_dialog], 1
    ; El editor copia los textos: se traducen antes de entregarlos.
    mov rdi, rdx
    call tr wrt ..plt
    mov rdx, rax
    lea rax, [titles]
    mov rdi, [rax+rbx*8]
    call tr wrt ..plt
    mov rsi, rax
    mov edi, ebx
    call show_dialog wrt ..plt
    mov rdi, r12
    call g_free wrt ..plt
    mov rdi, r13
    call g_free wrt ..plt
    pop r13
    pop r12
    pop rbx
    ret

; int action_reply(int aceptar, const char *nombre)
; Aceptación explícita = 1. Escape y cualquier otro valor cancelan.
; Devuelve 0 únicamente si el nombre requiere corrección en el mismo editor.
action_reply:
    push rbx
    cmp dword [pending_dialog], 0
    je .close
    cmp edi, 1
    jne .cancel
    mov rbx, rsi
    call compare_panel
    test eax, eax
    jnz .stale_dir
    call model_directory_valid wrt ..plt
    test eax, eax
    jz .stale_dir
    call same_directory
    test eax, eax
    jz .stale_dir
    cmp dword [job_op], TRASH
    je .execute
    test rbx, rbx
    jz .invalid
    ; Un solo componente de ruta. El límite es en bytes, no en glifos.
    xor esi, esi
.byte:
    mov al, [rbx+rsi]
    test al, al
    jz .end_name
    cmp al, '/'
    je .invalid
    cmp esi, 255
    jae .invalid
    inc esi
    jmp .byte
.end_name:
    test esi, esi
    jz .invalid
    cmp esi, 2
    ja .utf8
    cmp byte [rbx], '.'
    jne .utf8
    cmp esi, 1
    je .invalid
    cmp byte [rbx+1], '.'
    je .invalid
.utf8:
    mov rdi, rbx
    xor edx, edx
    call g_utf8_validate wrt ..plt
    test eax, eax
    jz .invalid
    mov rdi, rbx
    call g_strdup wrt ..plt
    mov [job_name], rax
.execute:
    mov dword [pending_dialog], 0
    call run_job
    jmp .close
.stale_dir:
    lea rdi, [dir_changed]
    mov esi, 1
    call notify_user wrt ..plt
.cancel:
    mov dword [pending_dialog], 0
    call cleanup_job
.close:
    mov eax, 1
    pop rbx
    ret
.invalid:
    lea rdi, [bad_name]
    mov esi, 1
    call notify_user wrt ..plt
    xor eax, eax
    pop rbx
    ret

; Solo hay un trabajo a la vez. El hilo gráfico conserva la propiedad de
; todos los datos hasta que reciba job_finished en su propio GMainContext.
run_job:
    push rbx
    mov dword [action_busy], 1
    mov dword [job_completed], 0
    mov dword [job_skipped], 0
    mov dword [job_expired], 0
    mov eax, [job_op]
    lea rdx, [progress]
    mov rdi, [rdx+rax*8]
    test rdi, rdi
    jz .begin
    xor esi, esi
    call notify_user wrt ..plt
.begin:
    call g_cancellable_new wrt ..plt
    mov [job_cancel], rax
    ; Tanto el panel de progreso como do_action(9) cancelan el mismo token.
    ; También se detiene una comprobación de árbol de Deshacer en curso.
    mov rdi, rax
    mov rsi, [undo_interrupt wrt ..got]
    xor edx, edx
    xor ecx, ecx
    call g_cancellable_connect wrt ..plt
    mov [interrupt_id], rax
    mov rsi, [job_cancel]
    xor edi, edi
    lea rdx, [job_finished]
    xor ecx, ecx
    call g_task_new wrt ..plt
    mov rbx, rax
    ; Evita que una cancelación posterior a la publicación oculte un éxito.
    mov rdi, rbx
    xor esi, esi
    call g_task_set_check_cancellable wrt ..plt
    mov rdi, rbx
    lea rsi, [job_worker]
    call g_task_run_in_thread wrt ..plt
    mov rdi, rbx
    call g_object_unref wrt ..plt
    call queue_update wrt ..plt
    pop rbx
    ret

; char *copy_name(const char *nombre, unsigned intento, const char *origen).
; En archivos se mantiene la extensión corta final. Un punto inicial o en
; el nombre de una carpeta se considera parte del nombre. Al recortar el
; prefijo para NAME_MAX no se parte una secuencia UTF-8 por la mitad.
copy_name:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 144
    mov rbx, rdi
    mov r12d, esi
    mov rdi, rdx
    mov rsi, rsp
    mov eax, 6                       ; lstat
    syscall
    xor r13d, r13d                   ; longitud del prefijo
    xor r14d, r14d                   ; índice del último punto
.scan:
    mov dl, [rbx+r13]
    test dl, dl
    jz .split
    cmp dl, '.'
    cmove r14, r13
    inc r13
    jmp .scan
.split:
    mov r15, r13                     ; longitud completa
    test eax, eax
    jnz .whole
    mov eax, [rsp+24]
    and eax, 0xf000
    cmp eax, 0x4000                  ; S_IFDIR
    je .whole
    test r14, r14
    jz .whole
    mov rax, r13
    sub rax, r14
    cmp eax, 1
    jbe .whole
    cmp eax, 64
    ja .whole
    mov r13, r14
.whole:
    lea r14, [rbx+r13]               ; extensión, o NUL final
    sub r15, r13                     ; longitud de la extensión
    lea rdi, [name_suffix]
    cmp r12d, 1
    je .suffix
    lea rdi, [number_suffix]
.suffix:
    call tr
    mov rdi, rax
    mov esi, r12d
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov r12, rax
.size:
    cmp byte [rax], 0
    je .limit
    inc r15
    inc rax
    jmp .size
.limit:
    mov eax, 255
    sub eax, r15d
    cmp r13d, eax
    jbe .format
    mov r13d, eax
.boundary:
    mov al, [rbx+r13]
    and al, 0xc0
    cmp al, 0x80
    jne .format
    dec r13
    jnz .boundary
.format:
    lea rdi, [name_format]
    mov esi, r13d
    mov rdx, rbx
    mov rcx, r12
    mov r8, r14
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov rbx, rax
    mov rdi, r12
    call g_free wrt ..plt
    mov rax, rbx
    add rsp, 144
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; Sólo el trabajador espera decisiones de colisión. Tras una pregunta,
; incluso si se eligió conservar ambos, se comprueban de nuevo el origen
; y la carpeta. La comprobación de existencia decide si preguntar. La
; exclusión definitiva al publicar la impone fs.asm en el propio sistema.
%define RAW_NAME     rsp+32
%define LOGICAL_DST  rsp+40
%define NAME         rsp+48
%define ATTEMPT      rsp+56
%define ERROR_MSG    rsp+64
%define PINNED_SRC   rsp+72
job_worker:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 80
    mov r12, rdi                    ; GTask
    xor ebx, ebx
    mov r13, [job_source]
    mov edi, [job_op]
    xor esi, esi
    test r13, r13
    jz .begin
    mov rsi, [r13]
.begin:
    mov rdx, [job_cancel]
    call transfer_begin wrt ..plt
    call undo_begin wrt ..plt
.next:
    mov edi, ebx
    call transfer_item wrt ..plt
    mov qword [RAW_NAME], 0
    mov qword [LOGICAL_DST], 0
    mov dword [ATTEMPT], 0
    mov qword [ERROR_MSG], 0
    mov qword [PINNED_SRC], 0
    xor r14d, r14d                  ; origen prestado
    xor r15d, r15d                  ; destino para fs.asm
    test r13, r13
    jz .validate
    mov rax, [r13]
    mov rax, [rax]
    mov r14, [rax+rbx*8]
.validate:
    call .can_continue
    test rax, rax
    jnz .invalid
    test r13, r13
    jz .typed
    cmp dword [job_op], TRASH
    je .execute
    cmp dword [job_op], RENAME
    je .typed
    cmp dword [ATTEMPT], 0
    jne .candidate
    cmp dword [job_op], MOVE
    jne .original
    ; Pegar un corte en su carpeta, también a través de un enlace, no
    ; implica duplicar ni renombrar el archivo.
    mov rdi, r14
    call g_path_get_dirname wrt ..plt
    mov r15, rax
    mov rdi, rax
    call directory_matches
    mov [NAME], eax
    mov rdi, r15
    call g_free wrt ..plt
    xor r15d, r15d
    cmp dword [NAME], 0
    jne .skip
.original:
    mov rdi, r14
    call g_path_get_basename wrt ..plt
    mov [RAW_NAME], rax
    jmp .build
.typed:
    cmp dword [job_op], RENAME
    jne .input
    ; Ambos extremos de F2 se resuelven en el MISMO descriptor. El nombre
    ; de origen procede de la ruta nativa, no del texto que editó el usuario.
    mov rdi, r14
    call g_path_get_basename wrt ..plt
    mov [RAW_NAME], rax
    mov rdi, [job_target]
    mov rsi, rax
    xor edx, edx
    xor eax, eax
    call g_build_filename wrt ..plt
    mov [PINNED_SRC], rax
.input:
    mov rax, [job_name]
    jmp .build
.candidate:
    mov rdi, [RAW_NAME]
    mov esi, [ATTEMPT]
    mov rdx, r14
    call copy_name
.build:
    mov [NAME], rax
    mov rdi, [job_target]
    mov rsi, rax
    xor edx, edx
    xor eax, eax
    call g_build_filename wrt ..plt
    mov r15, rax
    mov rdi, [job_parent]
    mov rsi, [NAME]
    xor edx, edx
    xor eax, eax
    call g_build_filename wrt ..plt
    mov [LOGICAL_DST], rax          ; el historial no depende del fd del lote
    cmp dword [job_op], COPY
    jb .execute
    cmp dword [ATTEMPT], 0
    je .probe
    mov rdi, [NAME]
    call g_free wrt ..plt
.probe:
    mov rdi, r15
    mov rsi, rsp
    call stamp                      ; también detecta enlaces rotos
    test eax, eax
    jz .execute
    cmp dword [ATTEMPT], 0
    jne .retry
    mov rdi, [LOGICAL_DST]
    call transfer_conflict wrt ..plt
    cmp eax, 2
    je .skip
    cmp eax, 1
    jne .cancel
.retry:
    inc dword [ATTEMPT]
    cmp dword [ATTEMPT], MAX_NAMES
    ja .exhausted
    mov rdi, r15
    call g_free wrt ..plt
    xor r15d, r15d
    mov rdi, [LOGICAL_DST]
    call g_free wrt ..plt
    mov qword [LOGICAL_DST], 0
    jmp .validate
.execute:
    mov edi, [job_op]
    mov rsi, r14
    mov rdx, [LOGICAL_DST]
    call undo_before wrt ..plt
    ; La captura para Deshacer también puede tardar. Volver a cotejar el
    ; elemento y el directorio al terminarla y entregar el propio descriptor
    ; al backend para validar el padre que realmente abrirá.
    call .can_continue
    test rax, rax
    jnz .invalid
    mov edi, [job_op]
    mov rsi, [PINNED_SRC]
    test rsi, rsi
    cmovz rsi, r14
    mov rdx, r15
    mov rcx, [job_cancel]
    lea r8, [undo_receipt]
    mov r9d, [job_dirfd]
    cmp edi, TRASH
    jne .record
    mov r9d, -1
.record:
    call faro_fs_action_at wrt ..plt
    test rax, rax
    jnz .failed
    mov edi, [job_op]
    mov rsi, r14
    mov rdx, [LOGICAL_DST]
    call undo_after wrt ..plt
    inc dword [job_completed]
    jmp .finish_item
.skip:
    inc dword [job_skipped]
.finish_item:
    mov rdi, r15
    call g_free wrt ..plt
    mov rdi, [LOGICAL_DST]
    call g_free wrt ..plt
    mov rdi, [RAW_NAME]
    call g_free wrt ..plt
    mov rdi, [PINNED_SRC]
    call g_free wrt ..plt
    cmp qword [ERROR_MSG], 0
    jnz .result
    inc ebx
    test r13, r13
    jz .result
    mov rax, [r13]
    cmp ebx, [rax+PATHS_LEN]
    jb .next
    jmp .result
.exhausted:
    lea rdi, [names_used]
    jmp .error
.invalid:
    mov rdi, rax
    jmp .error
.cancel:
    lea rdi, [cancelled]
.error:
    call tr wrt ..plt               ; la copia ya no la reconoce notify_user
    mov rdi, rax
    call g_strdup wrt ..plt
.failed:
    mov [ERROR_MSG], rax
    jmp .finish_item
.result:
    mov rdi, r12
    mov rsi, [ERROR_MSG]
    xor edx, edx
    call g_task_return_pointer wrt ..plt
    add rsp, 80
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; Estado privado del trabajador: r13 = captura, r14 = origen, rbx = índice.
; Devuelve un aviso estático o NULL si se puede continuar.
.can_continue:
    sub rsp, STAMP_SIZE+8
    mov rdi, [job_cancel]
    call g_cancellable_is_cancelled wrt ..plt
    test eax, eax
    lea rax, [cancelled]
    jnz .return
    call same_directory
    test eax, eax
    lea rax, [dir_changed]
    jz .return
    test r13, r13
    jz .ok
    mov rdi, r14
    mov rsi, rsp
    call stamp
    test eax, eax
    jz .changed
    mov rax, rbx
    shl rax, 5
    lea rdi, [r13+rax+8]
    mov rsi, rsp
    mov ecx, STAMP_SIZE / 8
    repe cmpsq
    jne .changed
.ok:
    xor eax, eax
    jmp .return
.changed:
    mov dword [job_expired], 1
    lea rax, [expired]
.return:
    add rsp, STAMP_SIZE+8
    ret

job_finished:
    push rbx
    mov rdi, rsi
    xor esi, esi
    call g_task_propagate_pointer wrt ..plt
    mov rbx, rax
    call transfer_end wrt ..plt
    mov rdi, [job_cancel]
    xor esi, esi
    xchg rsi, [interrupt_id]
    call g_cancellable_disconnect wrt ..plt
    mov rdi, [job_cancel]
    mov qword [job_cancel], 0
    call g_object_unref wrt ..plt
    ; La actualización explícita también cubre publicaciones atómicas
    ; y cambios de nombre que el sistema de archivos no haya anunciado.
    ; Si el usuario ya navegó a otra carpeta, se respeta su selección allí.
    cmp dword [job_completed], 0
    je .report
    call compare_panel
    test eax, eax
    jnz .report
    call refresh_view wrt ..plt
.report:
    test rbx, rbx
    jnz .failure
    mov edx, [job_skipped]
    test edx, edx
    jnz .omitted
    mov eax, [job_op]
    lea rdx, [success]
    mov rdi, [rdx+rax*8]
    xor esi, esi
    call notify_user wrt ..plt
    jmp .cleanup
.omitted:
    ltr rdi, skipped
    mov esi, [job_completed]
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov rbx, rax
    mov rdi, rax
    xor esi, esi
    jmp .show
.failure:
    mov rax, [job_source]
    test rax, rax
    jz .alert
    mov rax, [rax]
    mov edx, [rax+PATHS_LEN]
    cmp edx, 1
    jbe .alert
    ltr rdi, partial
    mov esi, [job_completed]
    mov rcx, rbx
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov rdi, rbx
    mov rbx, rax
    call g_free wrt ..plt
.alert:
    mov rdi, rbx
    mov esi, 1
.show:
    call notify_user wrt ..plt
    mov rdi, rbx
    call g_free wrt ..plt
.cleanup:
    ; Cortar sin cambios puede reintentarse en otra carpeta. Tras cualquier
    ; traslado sí hay que soltar las rutas antiguas, incluso en un lote parcial.
    ; Una oferta que ahora identifica otros objetos también se retira.
    mov rax, [job_source]
    test rax, rax
    jz .release
    cmp rax, [clipboard]
    jne .release
    cmp dword [job_expired], 0
    jne .clear
    cmp dword [job_op], MOVE
    jne .release
    cmp dword [job_completed], 0
    je .release
.clear:
    call clipboard_clear_own wrt ..plt
    mov qword [clipboard], 0        ; cleanup_job libera la instantánea
    mov dword [clip_private], 0
.release:
    call cleanup_job
    mov dword [action_busy], 0
    call queue_update wrt ..plt
    pop rbx
    ret

cleanup_job:
    sub rsp, 8
    mov edi, [job_dirfd]
    test edi, edi
    js .source
    mov dword [job_dirfd], -1
    mov eax, 3                      ; close
    syscall
.source:
    mov rdi, [job_source]
    mov qword [job_source], 0
    cmp rdi, [clipboard]
    je .target
    call snapshot_free
.target:
    mov rdi, [job_panel]
    mov qword [job_panel], 0
    call g_free wrt ..plt
    mov rdi, [job_name]
    mov qword [job_name], 0
    call g_free wrt ..plt
    mov rdi, [job_parent]
    mov qword [job_parent], 0
    call g_free wrt ..plt
    mov rdi, [job_target]
    mov qword [job_target], 0
    call g_free wrt ..plt
    add rsp, 8
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
