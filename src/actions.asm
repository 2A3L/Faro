; Faro · acciones de archivo, confirmaciones y trabajo fuera del hilo gráfico.
; NASM para Linux x86-64, ABI System V. Solo do_action y action_busy son públicos.
;
; Los índices de la vista dejan de ser válidos al filtrar o recibir cambios en
; la carpeta. La selección se convierte en una instantánea de rutas BRUTAS con
; identidad del enlace en sí. Nunca se usa un nombre de pantalla como origen.
; Durante un trabajo, la interfaz no puede mutar la instantánea ni el destino.
; GTask devuelve el resultado al contexto GTK incluso si se pidió cancelar.

default rel
global do_action, action_busy
extern fm_window, fm_path, model_paths, notify_user, faro_fs_action, refresh_view
extern g_malloc, g_free, g_strdup, g_strdup_printf, g_ptr_array_unref
extern g_filename_display_basename, g_path_get_basename, g_build_filename
extern g_utf8_validate, g_string_new, g_string_append, g_string_free
extern strlen, strchr, strcmp
extern g_signal_connect_data, g_object_unref
extern g_cancellable_new, g_cancellable_cancel, g_cancellable_is_cancelled
extern g_task_new, g_task_set_check_cancellable, g_task_run_in_thread
extern g_task_return_pointer, g_task_propagate_pointer
extern gtk_dialog_new_with_buttons, gtk_dialog_add_button
extern gtk_dialog_get_content_area, gtk_dialog_set_default_response
extern gtk_window_present, gtk_window_destroy, gtk_window_set_resizable
extern gtk_window_set_default_size, gtk_widget_add_css_class
extern gtk_widget_set_margin_start, gtk_widget_set_margin_end
extern gtk_widget_set_margin_top, gtk_widget_set_margin_bottom
extern gtk_widget_grab_focus, gtk_widget_set_visible
extern gtk_widget_get_clipboard, gdk_clipboard_set_text
extern gtk_box_append, gtk_box_set_spacing
extern gtk_entry_new, gtk_entry_set_activates_default
extern gtk_entry_set_placeholder_text, gtk_editable_select_region
extern gtk_editable_set_text, gtk_editable_get_text
extern gtk_label_new, gtk_label_set_wrap, gtk_label_set_wrap_mode
extern gtk_label_set_max_width_chars, gtk_label_set_xalign, gtk_label_set_text
extern gtk_label_set_mnemonic_widget, gtk_label_set_ellipsize, gtk_label_set_lines

%define DIR_NEW  1
%define FILE_NEW 2
%define RENAME   3
%define COPY     4
%define MOVE     5
%define TRASH    6
%define PASTE    7
%define COPY_URI 8
%define CANCEL   9

%define GTK_RESPONSE_OK     -5
%define GTK_RESPONSE_CANCEL -6
%define STAMP_SIZE 32
%define PATHS_LEN 8                  ; GPtrArray.len

section .rodata
new_dir:      db 'Nueva carpeta',0
new_file:     db 'Nuevo archivo',0
rename_title: db 'Cambiar nombre',0
trash_title:  db 'Mover a la papelera',0
create_btn:   db '_Crear',0
rename_btn:   db '_Cambiar nombre',0
trash_btn:    db '_Mover a la papelera',0
cancel_btn:   db '_Cancelar',0
suggested:    db 'suggested-action',0
destructive:  db 'destructive-action',0
error_class:  db 'error',0
response:     db 'response',0
name_dir:     db 'Nombre de la carpeta',0
name_file:    db 'Nombre del archivo',0
name_new:     db 'Nuevo nombre',0
hint_dir:     db 'Ej. Fotos del viaje',0
hint_file:    db 'Ej. notas.txt',0
hint_new:     db 'Escribe el nombre completo',0
trash_one:    db '¿Mover «%s» a la papelera?',0
trash_many:   db '¿Mover los %u elementos seleccionados a la papelera?',0
bad_name:     db 'Usa un nombre de 1 a 255 bytes, sin / y distinto de . y ..',0
need_one:     db 'Selecciona un solo elemento para cambiar su nombre.',0
need_paths:   db 'Selecciona uno o más elementos.',0
empty_clip:   db 'Primero copia o corta elementos en esta ventana.',0
expired:      db 'El origen cambió o ya no está disponible. Vuelve a seleccionarlo.',0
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
hints:    dq 0, hint_dir, hint_file, hint_new
success:  dq 0, done_dir, done_file, done_name, done_copy, done_move, done_trash
progress: dq 0, 0, 0, 0, copying, moving, trashing

section .bss
alignb 8
clipboard:      resq 1              ; propietario de una instantánea
pending_dialog: resq 1
name_entry:     resq 1
hint_label:     resq 1
job_source:     resq 1              ; prestada del portapapeles en COPY/MOVE
job_target:     resq 1              ; ruta de destino o carpeta de pegado propia
job_parent:     resq 1              ; carpeta original al introducir un nombre
job_cancel:     resq 1              ; GCancellable
clip_op:        resd 1
job_op:         resd 1
job_completed:  resd 1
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

; void do_action(int op) en el hilo GTK.
do_action:
    push rbx
    push r12
    push r13
    mov ebx, edi
    cmp ebx, CANCEL
    je .cancel
    cmp dword [action_busy], 0
    jne .busy
    cmp qword [pending_dialog], 0
    jne .out
    cmp qword [fm_path], 0
    je .out
    cmp ebx, DIR_NEW
    jb .out
    cmp ebx, COPY_URI
    ja .out
    cmp ebx, FILE_NEW
    jbe .prompt
    cmp ebx, PASTE
    je .paste
    call model_paths wrt ..plt
    mov r12, rax
    cmp ebx, COPY_URI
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
    mov rdi, [clipboard]
    call snapshot_free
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
    mov rdi, [fm_path]
    call g_strdup wrt ..plt
    mov [job_target], rax
    call open_prompt
    jmp .out
.paste:
    mov rax, [clipboard]
    test rax, rax
    jz .no_clip
    mov [job_source], rax
    mov eax, [clip_op]
    mov [job_op], eax
    mov rdi, [fm_path]
    call g_strdup wrt ..plt
    mov [job_target], rax
    call run_job
    jmp .out
.copy_path:
    mov rdi, r12
    call copy_as_text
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
    mov rdi, [fm_window]
    call gtk_widget_get_clipboard wrt ..plt
    mov rdi, rax
    mov rsi, [r12]
    call gdk_clipboard_set_text wrt ..plt
    lea rdi, [copy_text_ok]
    xor esi, esi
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

; GtkDialog genera una señal response. Escape siempre cancela y en la
; papelera el botón predeterminado también cancela.
open_prompt:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov ebx, [job_op]
    lea rax, [titles]
    mov rdi, [rax+rbx*8]
    mov rsi, [fm_window]
    mov edx, 3                       ; MODAL | DESTROY_WITH_PARENT
    xor ecx, ecx
    xor eax, eax
    call gtk_dialog_new_with_buttons wrt ..plt
    mov r12, rax
    mov [pending_dialog], rax
    mov rdi, r12
    mov esi, 400
    mov edx, -1
    call gtk_window_set_default_size wrt ..plt
    mov rdi, r12
    xor esi, esi
    call gtk_window_set_resizable wrt ..plt
    mov rdi, r12
    call gtk_dialog_get_content_area wrt ..plt
    mov r13, rax
%macro margin 2
    mov rdi, r13
    mov esi, %2
    call gtk_widget_set_margin_%1 wrt ..plt
%endmacro
    margin start, 22
    margin end, 22
    margin top, 22
    margin bottom, 16
    mov rdi, r13
    mov esi, 10
    call gtk_box_set_spacing wrt ..plt

    cmp ebx, TRASH
    je .trash
    lea rax, [prompts]
    mov rdi, [rax+rbx*8]
    call append_label
    mov r14, rax
    call gtk_entry_new wrt ..plt
    mov [name_entry], rax
    mov rdi, r14
    mov rsi, rax
    call gtk_label_set_mnemonic_widget wrt ..plt
    mov rdi, [name_entry]
    lea rax, [hints]
    mov rsi, [rax+rbx*8]
    call gtk_entry_set_placeholder_text wrt ..plt
    mov rdi, [name_entry]
    mov esi, 1
    call gtk_entry_set_activates_default wrt ..plt
    mov rdi, r13
    mov rsi, [name_entry]
    call gtk_box_append wrt ..plt
    xor edi, edi
    call append_label
    mov [hint_label], rax
    mov rdi, rax
    lea rsi, [error_class]
    call gtk_widget_add_css_class wrt ..plt
    mov rdi, [hint_label]
    xor esi, esi
    call gtk_widget_set_visible wrt ..plt
    lea r14, [create_btn]
    cmp ebx, RENAME
    jne .buttons
    mov rdi, [job_source]
    mov rdi, [rdi]
    mov rdi, [rdi]
    mov rdi, [rdi]
    ; Un nombre ajeno a UTF-8 no se rellena con una aproximación. Solo
    ; se acepta cambiarlo si el usuario introduce un nombre explícito.
    call g_path_get_basename wrt ..plt
    mov r15, rax
    mov rdi, rax
    mov rsi, -1
    xor edx, edx
    call g_utf8_validate wrt ..plt
    test eax, eax
    jz .release_name
    mov rdi, [name_entry]
    mov rsi, r15
    call gtk_editable_set_text wrt ..plt
.release_name:
    mov rdi, r15
    call g_free wrt ..plt
    lea r14, [rename_btn]
    jmp .buttons
.trash:
    mov rax, [job_source]
    mov rax, [rax]
    mov esi, [rax+PATHS_LEN]
    cmp esi, 1
    jne .plural
    mov rdi, [rax]
    mov rdi, [rdi]
    call g_filename_display_basename wrt ..plt
    mov r15, rax
    lea rdi, [trash_one]
    mov rsi, rax
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov r14, rax
    mov rdi, r15
    call g_free wrt ..plt
    jmp .message
.plural:
    lea rdi, [trash_many]
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov r14, rax
.message:
    mov rdi, r14
    call append_label
    ; Un nombre local puede contener cientos de saltos de línea.
    mov r15, rax
    mov rdi, r15
    mov esi, 2                       ; PANGO_ELLIPSIZE_MIDDLE
    call gtk_label_set_ellipsize wrt ..plt
    mov rdi, r15
    mov esi, 6
    call gtk_label_set_lines wrt ..plt
    mov rdi, r14
    call g_free wrt ..plt
    lea r14, [trash_btn]
.buttons:
    mov rdi, r12
    lea rsi, [cancel_btn]
    mov edx, GTK_RESPONSE_CANCEL
    call gtk_dialog_add_button wrt ..plt
    mov r15, rax
    mov rdi, r12
    mov rsi, r14
    mov edx, GTK_RESPONSE_OK
    call gtk_dialog_add_button wrt ..plt
    mov r14, rax
    mov rdi, rax
    lea rsi, [suggested]
    cmp ebx, TRASH
    jne .style
    lea rsi, [destructive]
.style:
    call gtk_widget_add_css_class wrt ..plt
    ; El contenedor de acciones puede ser una cabecera por ajustes de GTK.
    ; Por ello el margen se coloca sobre cada botón.
    mov rdi, r15
    mov esi, 16
    call gtk_widget_set_margin_bottom wrt ..plt
    mov rdi, r15
    mov esi, 8
    call gtk_widget_set_margin_end wrt ..plt
    mov rdi, r14
    mov esi, 16
    call gtk_widget_set_margin_bottom wrt ..plt
    mov rdi, r14
    mov esi, 22
    call gtk_widget_set_margin_end wrt ..plt
    mov rdi, r12
    mov esi, GTK_RESPONSE_OK
    cmp ebx, TRASH
    jne .default
    mov esi, GTK_RESPONSE_CANCEL
.default:
    call gtk_dialog_set_default_response wrt ..plt
    mov rdi, r12
    lea rsi, [response]
    lea rdx, [on_response]
    xor ecx, ecx
    xor r8d, r8d
    xor r9d, r9d
    call g_signal_connect_data wrt ..plt
    mov rdi, r12
    call gtk_window_present wrt ..plt
    cmp ebx, TRASH
    je .focus_cancel
    mov rdi, [name_entry]
    call gtk_widget_grab_focus wrt ..plt
    mov rdi, [name_entry]
    xor esi, esi
    mov edx, -1
    call gtk_editable_select_region wrt ..plt
    jmp .out
.focus_cancel:
    mov rdi, r15
    call gtk_widget_grab_focus wrt ..plt
.out:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; Entrada rdi=texto o NULL, r13=GtkBox de open_prompt.
append_label:
    push rbx
    call gtk_label_new wrt ..plt
    mov rbx, rax
    mov rdi, rbx
    mov esi, 1
    call gtk_label_set_wrap wrt ..plt
    mov rdi, rbx
    mov esi, 2                      ; PANGO_WRAP_WORD_CHAR
    call gtk_label_set_wrap_mode wrt ..plt
    mov rdi, rbx
    mov esi, 42
    call gtk_label_set_max_width_chars wrt ..plt
    mov rdi, rbx
    pxor xmm0, xmm0
    call gtk_label_set_xalign wrt ..plt
    mov rdi, r13
    mov rsi, rbx
    call gtk_box_append wrt ..plt
    mov rax, rbx
    pop rbx
    ret

on_response:
    push rbx
    push r12
    push r13
    cmp [pending_dialog], rdi
    jne .out
    mov r12, rdi
    mov ebx, esi
    cmp ebx, GTK_RESPONSE_OK
    jne .close
    cmp dword [job_op], TRASH
    je .close
    mov rdi, [name_entry]
    call gtk_editable_get_text wrt ..plt
    mov r13, rax
    mov rdi, rax
    call strlen wrt ..plt
    test rax, rax
    jz .invalid
    cmp rax, 255
    ja .invalid
    cmp byte [r13], '.'
    jne .slash
    cmp byte [r13+1], 0
    je .invalid
    cmp byte [r13+1], '.'
    jne .slash
    cmp byte [r13+2], 0
    je .invalid
.slash:
    mov rdi, r13
    mov esi, '/'
    call strchr wrt ..plt
    test rax, rax
    jnz .invalid
    mov rdi, [job_target]
    mov rsi, r13
    xor edx, edx
    xor eax, eax
    call g_build_filename wrt ..plt
    mov rdi, [job_target]
    mov [job_parent], rdi
    mov [job_target], rax
.close:
    mov qword [pending_dialog], 0
    mov rdi, r12
    call gtk_window_destroy wrt ..plt
    cmp ebx, GTK_RESPONSE_OK
    jne .cancel
    call run_job
    jmp .out
.cancel:
    call cleanup_job
    jmp .out
.invalid:
    mov rdi, [hint_label]
    lea rsi, [bad_name]
    call gtk_label_set_text wrt ..plt
    mov rdi, [hint_label]
    mov esi, 1
    call gtk_widget_set_visible wrt ..plt
    mov rdi, [name_entry]
    call gtk_widget_grab_focus wrt ..plt
.out:
    pop r13
    pop r12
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
    pop rbx
    ret

; Primera colisión o fallo detiene el lote. Lo ya publicado se conserva.
; No se invoca GTK desde aquí. La cadena de error pasa al callback final.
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
    push r12
    push r13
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
    test rsi, rsi
    cmovz rsi, [job_target]
    call strcmp wrt ..plt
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
    pop r13
    pop r12
    pop rbx
    ret

cleanup_job:
    sub rsp, 8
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
