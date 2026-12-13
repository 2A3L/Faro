; Faro · acciones de archivo, confirmaciones y trabajo fuera del hilo gráfico.
; NASM para Linux x86-64, ABI System V. Interfaz SDL 3.
;
; Los índices de la vista dejan de ser válidos al filtrar o recibir cambios en
; la carpeta. La selección se convierte en una instantánea de rutas BRUTAS con
; identidad del enlace en sí. Nunca se usa un nombre de pantalla como origen.
; Durante un trabajo, la interfaz no puede mutar la instantánea ni el destino.
; El bucle SDL drena el contexto GLib predeterminado en el hilo principal.
; GTask devuelve el resultado a ese hilo incluso si se pidió cancelar.

bits 64
default rel
global do_action, action_reply, action_busy
extern selection_count, fm_path, model_paths, notify_user, faro_fs_action, refresh_view
extern model_directory_valid
extern g_malloc, g_free, g_strdup, g_strdup_printf, g_ptr_array_unref
extern g_filename_display_basename, g_path_get_basename, g_build_filename
extern g_utf8_validate, g_string_new, g_string_append, g_string_free
extern g_strcmp0
extern g_object_unref
extern g_cancellable_new, g_cancellable_cancel, g_cancellable_is_cancelled
extern g_task_new, g_task_set_check_cancellable, g_task_run_in_thread
extern g_task_return_pointer, g_task_propagate_pointer
extern show_dialog, queue_update, SDL_SetClipboardText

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

section .rodata
new_dir:      db 'Nueva carpeta',0
new_file:     db 'Nuevo archivo',0
rename_title: db 'Cambiar nombre',0
trash_title:  db 'Mover a la papelera',0
name_dir:     db 'Nombre de la carpeta',0
name_file:    db 'Nombre del archivo',0
name_new:     db 'Nuevo nombre',0
trash_one:    db '¿Mover «%s» a la papelera?',0
trash_many:   db '¿Mover los %u elementos seleccionados a la papelera?',0
bad_name:     db 'Usa un nombre de 1 a 255 bytes, sin / y distinto de . y ..',0
need_one:     db 'Selecciona un solo elemento para cambiar su nombre.',0
need_paths:   db 'Selecciona uno o más elementos.',0
empty_clip:   db 'Primero copia o corta elementos en esta ventana.',0
expired:      db 'El origen cambió o ya no está disponible. Vuelve a seleccionarlo.',0
dir_changed:  db 'La carpeta cambió o ya no está disponible. Revisa la ubicación e inténtalo otra vez.',0
fd_path:      db '/proc/self/fd/%d',0
clip_error:   db 'No se pudo copiar al portapapeles del sistema.',0
no_utf8:      db 'La ruta contiene bytes que no se pueden copiar como texto.',0
copy_text_ok: db 'Ruta copiada al portapapeles.',0
copy_clip:    db 'Selección lista para copiar. Pega con Ctrl+V en otra carpeta.',0
move_clip:    db 'Selección lista para mover. Pega con Ctrl+V en otra carpeta.',0
in_progress:  db 'Hay una operación de archivos en curso.',0
copying:      db 'Copiando…',0
moving:       db 'Moviendo…',0
trashing:     db 'Moviendo a la papelera…',0
cancel_sent:  db 'Cancelando la operación…',0
cancelled:    db 'Operación cancelada.',0
done_dir:     db 'Carpeta creada.',0
done_file:    db 'Archivo creado.',0
done_name:    db 'Nombre cambiado.',0
done_copy:    db 'Copia completada.',0
done_move:    db 'Traslado completado.',0
done_trash:   db 'Selección enviada a la papelera.',0
partial:      db '%u de %u completados. %s',0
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
job_source:     resq 1              ; prestada del portapapeles en COPY/MOVE
job_target:     resq 1              ; ruta de destino o carpeta de pegado propia
job_parent:     resq 1              ; ruta original visible de la carpeta
job_cancel:     resq 1              ; GCancellable
clip_op:        resd 1
job_op:         resd 1
job_completed:  resd 1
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

; Una carpeta elegida a través de un enlace se identifica por su destino.
; Abrir primero fija el inode. Después se coteja la ruta con la que enumeró
; el modelo y con el descriptor. El hilo gráfico conserva el fd hasta terminar.
capture_directory:
    sub rsp, 8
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
    add rsp, 8
    ret
.bad:
    xor eax, eax
    add rsp, 8
    ret

; Linux x86-64: dos struct stat de 144 bytes. Mientras el fd permanezca
; abierto no puede reaprovecharse su inode para una carpeta nueva.
same_directory:
    sub rsp, 288
    mov edi, [job_dirfd]
    mov rsi, rsp
    mov eax, 5                      ; fstat
    syscall
    test eax, eax
    jnz .bad
    mov rdi, [job_parent]
    lea rsi, [rsp+144]
    mov eax, 4                      ; stat, siguiendo también el último enlace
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
    xor edi, edi
    xchg rdi, [clipboard]
    call snapshot_free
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
    lea rdi, [copy_clip]
    cmp ebx, COPY
    je .info
    lea rdi, [move_clip]
    jmp .info
.own_snapshot:
    mov [job_source], r12
.prompt:
    mov [job_op], ebx
    call capture_directory
    test eax, eax
    jz .stale_dir
    call open_prompt
    jmp .out
.paste:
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
    jz .out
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
; seleccionado, se copia la carpeta abierta. No altera el portapapeles interno.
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
    lea rdi, [trash_one]
    mov rsi, rax
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov r12, rax
    mov rdi, r13
    call g_free wrt ..plt
    jmp .question
.plural:
    lea rdi, [trash_many]
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov r12, rax
.question:
    mov rdx, r12
    xor ecx, ecx
.present:
    mov dword [pending_dialog], 1
    lea rax, [titles]
    mov rsi, [rax+rbx*8]
    mov edi, ebx
    call show_dialog wrt ..plt
    mov rdi, r12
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
    mov rdi, [fm_path]
    mov rsi, [job_parent]
    call g_strcmp0 wrt ..plt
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
    mov rdi, [job_target]
    mov rsi, rbx
    xor edx, edx
    xor eax, eax
    call g_build_filename wrt ..plt
    mov rdi, [job_target]
    mov [job_target], rax
    call g_free wrt ..plt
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
    mov rsi, rax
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

; Primera colisión o fallo detiene el lote. Lo ya publicado se conserva.
; No se invoca SDL desde aquí. La cadena de error pasa al callback final.
job_worker:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, STAMP_SIZE
    mov r12, rdi                    ; GTask
    xor ebx, ebx
    mov r13, [job_source]
.next:
    mov rdi, [job_cancel]
    call g_cancellable_is_cancelled wrt ..plt
    test eax, eax
    jnz .cancel
    call same_directory
    test eax, eax
    jz .stale_dir
    xor r14d, r14d                  ; src
    mov r15, [job_target]           ; dst
    test r13, r13
    jz .execute
    mov rax, [r13]
    mov rax, [rax]
    mov r14, [rax+rbx*8]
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
    cmp dword [job_op], TRASH
    je .trash
    cmp dword [job_op], RENAME
    je .execute
    mov rdi, r14
    call g_path_get_basename wrt ..plt
    mov r15, rax
    mov rdi, [job_target]
    mov rsi, rax
    xor edx, edx
    xor eax, eax
    call g_build_filename wrt ..plt
    mov rdi, r15
    mov r15, rax
    call g_free wrt ..plt
    jmp .execute
.trash:
    xor r15d, r15d
.execute:
    mov edi, [job_op]
    mov rsi, r14
    mov rdx, r15
    mov rcx, [job_cancel]
    call faro_fs_action wrt ..plt
    mov r14, rax
    cmp r15, [job_target]
    je .check
    mov rdi, r15                    ; destino temporal de copia o traslado
    call g_free wrt ..plt
.check:
    test r14, r14
    jnz .result
    inc ebx
    test r13, r13
    jz .result
    mov rax, [r13]
    cmp ebx, [rax+PATHS_LEN]
    jb .next
    jmp .result
.changed:
    lea rdi, [expired]
    jmp .error
.stale_dir:
    lea rdi, [dir_changed]
    jmp .error
.cancel:
    lea rdi, [cancelled]
.error:
    call g_strdup wrt ..plt
    mov r14, rax
.result:
    mov [job_completed], ebx
    mov rdi, r12
    mov rsi, r14
    xor edx, edx
    call g_task_return_pointer wrt ..plt
    add rsp, STAMP_SIZE
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

job_finished:
    push rbx
    mov rdi, rsi
    xor esi, esi
    call g_task_propagate_pointer wrt ..plt
    mov rbx, rax
    mov rdi, [job_cancel]
    mov qword [job_cancel], 0
    call g_object_unref wrt ..plt
    ; La actualización explícita también cubre publicaciones atómicas
    ; y cambios de nombre que el sistema de archivos no haya anunciado.
    ; Si el usuario ya navegó a otra carpeta, se respeta su selección allí.
    cmp dword [job_completed], 0
    je .report
    mov rdi, [fm_path]
    test rdi, rdi
    jz .report
    mov rsi, [job_parent]
    call g_strcmp0 wrt ..plt
    test eax, eax
    jnz .report
    call refresh_view wrt ..plt
.report:
    test rbx, rbx
    jnz .failure
    mov eax, [job_op]
    lea rdx, [success]
    mov rdi, [rdx+rax*8]
    xor esi, esi
    call notify_user wrt ..plt
    jmp .cleanup
.failure:
    mov rax, [job_source]
    test rax, rax
    jz .alert
    mov rax, [rax]
    mov edx, [rax+PATHS_LEN]
    cmp edx, 1
    jbe .alert
    lea rdi, [partial]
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
    call notify_user wrt ..plt
    mov rdi, rbx
    call g_free wrt ..plt
.cleanup:
    ; Cortar sin cambios puede reintentarse en otra carpeta. Tras cualquier
    ; traslado sí hay que soltar las rutas antiguas, incluso en un lote parcial.
    cmp dword [job_op], MOVE
    jne .release
    cmp dword [job_completed], 0
    je .release
    mov qword [clipboard], 0        ; cleanup_job libera la instantánea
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
    mov rdi, [job_parent]
    mov qword [job_parent], 0
    call g_free wrt ..plt
    mov rdi, [job_target]
    mov qword [job_target], 0
    call g_free wrt ..plt
    add rsp, 8
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
