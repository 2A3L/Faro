; Faro · Barra lateral SDL. Las rutas son bytes locales, los títulos son UTF-8.
; Todos los cambios de estado se publican en el contexto GLib del hilo de UI.
%include "light.inc"

global sidebar_reveal, sidebar_init, sidebar_update, sidebar_draw, sidebar_click, sidebar_context, sidebar_refresh, sidebar_scroll
extern fm_path, favorite_paths, side_w, win_h, mouse_x, mouse_y, menu_kind, edit_mode
extern navigate, favorites_remove, queue_update, bind_hit
extern rect, icon, text, push_clip, pop_clip
extern g_get_home_dir, g_get_user_special_dir, g_file_test, g_strcmp0
extern g_strdup, g_free, g_strdelimit, g_filename_display_basename
extern g_volume_monitor_get, g_volume_monitor_get_mounts, g_signal_connect_data
extern g_mount_is_shadowed, g_mount_get_root, g_mount_get_name, g_list_free_full
extern g_file_is_native, g_file_get_path, g_file_new_for_path, g_object_unref
extern g_object_ref
extern g_cancellable_new, g_cancellable_cancel, g_file_query_filesystem_info_async
extern g_file_query_filesystem_info_finish, g_file_info_get_attribute_uint64
extern g_file_info_has_attribute, g_format_size, g_strdup_printf

extern shortcuts_init, shortcuts_path, shortcuts_open
%define SHORTCUTS 8
extern dispatch, popup_menu
extern disk_select, disk_mount_result
%define VISITS 9
%define RECENT 10
%define TRASH 11
%define TOP             62
%define FOOTER          102
%define HEADING         44
%define STEP            40
%define BUTTON_H        37
%define REMOVE_W        32

section .rodata
xdg_ids:       db 0,2,1,4,3,7
root:          db '/',0
msg heading_places, 'LUGARES'
msg heading_favs, 'FAVORITOS'
msg heading_drives, 'EQUIPO'
msg title_visits, "Visitas"
ic_visits:     db "ui-visits",0
msg title_recent, "Recientes"
ic_recent:     db "ui-recent",0
msg title_trash, "Papelera"
ic_trash:      db "ui-trash",0
trash_folder:  db "Trash/files",0
msg trash_error, "No se pudo abrir la papelera local."
msg title_links, "Accesos directos"
ic_links:      db "ui-shortcut",0
msg title_home, 'Inicio'
msg title_desktop, 'Escritorio'
msg title_down, 'Descargas'
msg title_docs, 'Documentos'
msg title_pics, 'Imágenes'
msg title_music, 'Música'
msg title_video, 'Vídeos'
msg title_root, 'Sistema de archivos'
msg title_disk, 'Almacenamiento'
ic_home:       db 'ui-home',0
ic_desktop:    db 'ui-desktop',0
ic_down:       db 'ui-download',0
ic_docs:       db 'ui-documents',0
ic_pics:       db 'ui-pictures',0
ic_music:      db 'ui-music',0
ic_video:      db 'ui-videos',0
ic_disk:       db 'ui-drive',0
ic_fav:        db 'ui-star',0
ic_remove:     db 'ui-close',0
controls:      db 9,10,13,0
sig_added:     db 'mount-added',0
sig_removed:   db 'mount-removed',0
sig_changed:   db 'mount-changed',0
sig_volume_added: db 'volume-added',0
sig_volume_removed: db 'volume-removed',0
sig_volume_changed: db 'volume-changed',0
msg unmounted, 'No montado'
msg mount_failed, 'No se pudo montar el volumen.'
msg mount_busy_msg, 'Montando unidad…'
sig_ask_password: db 'ask-password',0
msg password_unsupported, 'El desbloqueo de unidades cifradas no está disponible en Faro.'
attrs:         db 'filesystem::size,filesystem::free',0
size_key:      db 'filesystem::size',0
free_key:      db 'filesystem::free',0
msg space_fmt, '%s libres de %s'
msg checking, 'Consultando espacio…'
msg unavailable, 'Espacio no disponible'

section .data.rel.ro
titles: dq title_home, title_desktop, title_down, title_docs, title_pics, title_music, title_video, title_root
icons:  dq ic_home, ic_desktop, ic_down, ic_docs, ic_pics, ic_music, ic_video, ic_disk, ic_links, ic_visits, ic_recent, ic_trash

section .bss
alignb 8
; Lugares prestados de GLib. Cada favorito y volumen conserva una copia propia
; para no invalidar las zonas de clic al cambiar un vector entre dos pintados.
paths:         resq ROW_LIMIT
volumes:       resq ROW_LIMIT
mounts:        resq ROW_LIMIT
mount_busy:    resd 1
password_needed: resd 1
alignb 8
labels:        resq ROW_LIMIT
monitor:       resq 1
pending:       resq 1
space_label:   resq 1
space_total:   resq 1
space_used:    resq 1
n_places:      resd 1
n_favs:        resd 1
n_mounts:      resd 1
mount_dirty:   resd 1
offset_y:      resd 1
max_scroll:    resd 1
bottom:        resd 1
row_y:         resd 1
row_top:       resd ROW_LIMIT

section .text

func sidebar_init
    cmp qword [monitor], 0
    jne .done
    lea r12, [paths]
    lea r13, [labels]
    lea r14, [titles]
    call g_get_home_dir wrt ..plt
    mov [r12], rax
    lea rax, [root]
    mov [r12+7*8], rax
    call shortcuts_init wrt ..plt
    mov rax, [shortcuts_path]
    mov [r12+8*SHORTCUTS], rax
    lea rax, [title_links]
    mov [r13+8*SHORTCUTS], rax
    lea rax, [title_visits]
    mov [r13+8*VISITS], rax
    lea rax, [title_recent]
    mov [r13+8*RECENT], rax
    lea rax, [title_trash]
    mov [r13+8*TRASH], rax
    ccall g_get_user_data_dir
    mov rdi, rax
    lea rsi, [trash_folder]
    xor edx, edx
    xor eax, eax
    ccall g_build_filename
    mov [r12+8*TRASH], rax
    mov dword [n_places], 5
    xor ebx, ebx
.place:
    mov rax, [r14+rbx*8]
    mov [r13+rbx*8], rax
    test ebx, ebx
    jz .next
    cmp ebx, 7
    je .watch
    lea rax, [xdg_ids]
    movzx edi, byte [rax+rbx-1]
    call g_get_user_special_dir wrt ..plt
    test rax, rax
    jz .next
    mov r15, rax
    mov rdi, rax
    mov esi, 4                      ; G_FILE_TEST_IS_DIR
    call g_file_test wrt ..plt
    test eax, eax
    jz .next
    mov rdi, r15
    mov esi, 8
    call known_path
    test eax, eax
    jnz .next
    mov [r12+rbx*8], r15
    inc dword [n_places]
.next:
    inc ebx
    jmp .place
.watch:
    call g_volume_monitor_get wrt ..plt
    mov [monitor], rax
    mov rbx, rax
    connect rbx, added, mount_event
    connect rbx, removed, mount_event
    connect rbx, changed, mount_event
    connect rbx, volume_added, mount_event
    connect rbx, volume_removed, mount_event
    connect rbx, volume_changed, mount_event
    mov dword [mount_dirty], 1
.done:
    finish

; ¿Ya aparece la ruta en Lugares o como otro volumen? Se permiten favoritos
; de cualquiera de esas rutas, pues tienen su propia acción para quitarlos.
func known_path
    mov r12, rdi
    mov r13d, esi
    lea r14, [paths]
    xor ebx, ebx
.loop:
    cmp ebx, r13d
    jae .no
    cmp ebx, FAVORITES_START
    jne .compare
    mov ebx, VOLUMES_START
    jmp .loop
.compare:
    mov rsi, [r14+rbx*8]
    test rsi, rsi
    jz .next
    mov rdi, r12
    call g_strcmp0 wrt ..plt
    test eax, eax
    jz .yes
.next:
    inc ebx
    jmp .loop
.yes:
    mov eax, 1
    jmp .done
.no:
    xor eax, eax
.done:
    finish

mount_event:
sidebar_refresh:
    mov dword [mount_dirty], 1
    jmp queue_update wrt ..plt

; Solo se reconstruye la lista tras una notificación, nunca en cada fotograma.
func refresh_mounts
    mov dword [mount_dirty], 0
    mov ebx, VOLUMES_START
    lea r12, [paths]
    lea r13, [labels]
    mov rdi, [monitor]
    call g_volume_monitor_get_mounts wrt ..plt
    mov r14, rax
    mov [rsp], rax
.loop:
    test r14, r14
    jz .done
    cmp ebx, ROW_LIMIT
    jae .done
    mov rdi, [r14]
    call g_mount_is_shadowed wrt ..plt
    test eax, eax
    jnz .next
    mov rdi, [r14]
    call g_mount_get_root wrt ..plt
    mov r15, rax
    mov rdi, rax
    call g_file_is_native wrt ..plt
    test eax, eax
    jz .remote
    mov rdi, r15
    call g_file_get_path wrt ..plt
    mov rdi, r15
    mov r15, rax
    call g_object_unref wrt ..plt
    test r15, r15
    jz .next
    mov rdi, r15
    mov esi, ebx
    call known_path
    test eax, eax
    jnz .duplicate
    mov edi, ebx
    call drop_row
    mov [r12+rbx*8], r15
    mov rdi, [r14]
    call g_object_ref wrt ..plt
    lea rdx, [mounts]
    mov [rdx+rbx*8], rax
    mov rdi, [r14]
    call g_mount_get_name wrt ..plt
    mov rdi, rax
    call single_line
    mov [r13+rbx*8], rax
    inc ebx
    jmp .next
.remote:
    mov rdi, r15
    call g_object_unref wrt ..plt
    jmp .next
.duplicate:
    mov rdi, r15
    call g_free wrt ..plt
.next:
    mov r14, [r14+8]                ; GList.next
    jmp .loop
.done:
    mov rdi, [rsp]
    mov rsi, [rel g_object_unref wrt ..got]
    call g_list_free_full wrt ..plt
    mov rdi, [monitor]
    ccall g_volume_monitor_get_volumes
    mov r14, rax
    mov [rsp], rax
.volume:
    test r14, r14
    jz .volumes_done
    cmp ebx, ROW_LIMIT
    jae .volumes_done
    mov rdi, [r14]
    ccall g_volume_get_mount
    test rax, rax
    jz .unmounted
    mov rdi, rax
    ccall g_object_unref
    jmp .volume_next
.unmounted:
    mov edi, ebx
    call drop_row
    mov rdi, [r14]
    ccall g_object_ref
    lea rdx, [volumes]
    mov [rdx+rbx*8], rax
    mov rdi, [r14]
    ccall g_volume_get_name
    mov rdi, rax
    call single_line
    mov [r13+rbx*8], rax
    inc ebx
.volume_next:
    mov r14, [r14+8]
    jmp .volume
.volumes_done:
    mov rdi, [rsp]
    mov rsi, [rel g_object_unref wrt ..got]
    ccall g_list_free_full
    mov r12d, [n_mounts]
    add r12d, VOLUMES_START
    lea eax, [rbx-VOLUMES_START]
    mov [n_mounts], eax
.clear:
    cmp ebx, r12d
    jae .out
    mov edi, ebx
    call drop_row
    inc ebx
    jmp .clear
.out:
    finish

; favorite_paths puede sustituirse por completo tras una escritura. No se
; conserva ningún puntero al vector y solo se convierten los nombres nuevos.
func sync_favorites
    mov r12, [favorite_paths]
    lea r13, [paths+FAVORITES_START*8]
    lea r14, [labels+FAVORITES_START*8]
    xor ebx, ebx
    test r12, r12
    jz .end
.loop:
    cmp ebx, 64
    jae .end
    mov r15, [r12+rbx*8]
    test r15, r15
    jz .end
    mov rdi, r15
    mov rsi, [r13+rbx*8]
    call g_strcmp0 wrt ..plt
    test eax, eax
    jz .next
    lea edi, [rbx+FAVORITES_START]
    call drop_row
    mov rdi, r15
    call g_strdup wrt ..plt
    mov [r13+rbx*8], rax
    mov rdi, r15
    call g_filename_display_basename wrt ..plt
    mov rdi, rax
    call single_line
    mov [r14+rbx*8], rax
.next:
    inc ebx
    jmp .loop
.end:
    mov r12d, [n_favs]
    mov [n_favs], ebx
.clear:
    cmp ebx, r12d
    jae .done
    lea edi, [rbx+FAVORITES_START]
    call drop_row
    inc ebx
    jmp .clear
.done:
    finish

single_line:
    lea rsi, [controls]
    mov edx, ' '
    jmp g_strdelimit wrt ..plt

func drop_row
    mov ebx, edi
    lea r12, [volumes]
    mov rdi, [r12+rbx*8]
    mov qword [r12+rbx*8], 0
    test rdi, rdi
    jz .no_volume
    ccall g_object_unref
.no_volume:
    lea r12, [mounts]
    mov rdi, [r12+rbx*8]
    mov qword [r12+rbx*8], 0
    test rdi, rdi
    jz .no_mount
    ccall g_object_unref
.no_mount:
    lea r12, [paths]
    mov rdi, [r12+rbx*8]
    mov qword [r12+rbx*8], 0
    call g_free wrt ..plt
    lea r12, [labels]
    mov rdi, [r12+rbx*8]
    mov qword [r12+rbx*8], 0
    call g_free wrt ..plt
    finish

; La identidad del GCancellable distingue resultados fuera de orden. Cada
; callback conserva una referencia propia incluso si llega después de cancelar.
func sidebar_update
    xor edi, edi
    xchg rdi, [pending]
    test rdi, rdi
    jz .reset
    call g_cancellable_cancel wrt ..plt
.reset:
    mov rdi, [space_label]
    mov qword [space_label], 0
    mov qword [space_total], 0
    call g_free wrt ..plt
    mov rdi, [fm_path]
    test rdi, rdi
    jz .redraw
    cmp byte [rdi], 0
    je .redraw
    call g_file_new_for_path wrt ..plt
    mov rbx, rax
    call g_cancellable_new wrt ..plt
    mov [pending], rax
    mov rdi, rbx
    lea rsi, [attrs]
    xor edx, edx
    mov rcx, rax
    lea r8, [space_ready]
    mov r9, rax
    call g_file_query_filesystem_info_async wrt ..plt
    mov rdi, rbx
    call g_object_unref wrt ..plt
.redraw:
    call queue_update wrt ..plt
    finish

func space_ready
    mov r12, rdx
    xor edx, edx
    call g_file_query_filesystem_info_finish wrt ..plt
    mov rbx, rax
    cmp r12, [pending]
    jne .done
    mov qword [pending], 0
    test rbx, rbx
    jz .redraw
    mov rdi, rbx
    lea rsi, [free_key]
    call g_file_info_has_attribute wrt ..plt
    test eax, eax
    jz .redraw
    mov rdi, rbx
    lea rsi, [size_key]
    call g_file_info_get_attribute_uint64 wrt ..plt
    test rax, rax
    jz .redraw
    mov r13, rax
    mov rdi, rbx
    lea rsi, [free_key]
    call g_file_info_get_attribute_uint64 wrt ..plt
    cmp rax, r13
    ja .redraw
    mov [space_total], r13
    sub r13, rax
    mov [space_used], r13
    mov rdi, rax
    call g_format_size wrt ..plt
    mov r14, rax
    mov rdi, [space_total]
    call g_format_size wrt ..plt
    mov r15, rax
    ltr rdi, space_fmt
    mov rsi, r14
    mov rdx, r15
    xor eax, eax
    call g_strdup_printf wrt ..plt
    mov [space_label], rax
    mov rdi, r14
    call g_free wrt ..plt
    mov rdi, r15
    call g_free wrt ..plt
.redraw:
    call queue_update wrt ..plt
.done:
    test rbx, rbx
    jz .release
    mov rdi, rbx
    call g_object_unref wrt ..plt
.release:
    mov rdi, r12
    call g_object_unref wrt ..plt
    finish

; Rechazar la solicitud si el volumen requiere desbloqueo interactivo.
func mount_ask_password
    mov dword [password_needed], 1
    mov rbx, rdi
    lea rdi, [password_unsupported]
    mov esi, 1
    ccall notify_user
    mov rdi, rbx
    mov esi, 1                      ; G_MOUNT_OPERATION_ABORTED
    ccall g_mount_operation_reply
    finish

; GIO conserva el volumen hasta el callback, aun si se desconecta.
func mount_finished
    mov rbx, rdi
    mov qword [rsp], 0
    lea rdx, [rsp]
    ccall g_volume_mount_finish
    mov dword [mount_busy], 0
    test eax, eax
    jz .failed
    mov rdi, rbx
    ccall g_volume_get_mount
    test rax, rax
    jz .refresh
    mov r12, rax
    mov rdi, rbx
    mov rsi, r12
    xor edx, edx
    call disk_mount_result wrt ..plt
    test eax, eax
    jnz .success_consumed
    mov rdi, r12
    ccall g_mount_get_root
    mov r13, rax
    mov rdi, r12
    ccall g_object_unref
    mov rdi, r13
    ccall g_file_get_path
    mov r12, rax
    mov rdi, r13
    ccall g_object_unref
    test r12, r12
    jz .refresh
    mov rdi, r12
    call navigate wrt ..plt
    mov rdi, r12
    ccall g_free
    jmp .refresh
.success_consumed:
    mov rdi, r12
    ccall g_object_unref
    jmp .refresh
.failed:
    cmp dword [password_needed], 0
    je .disk_error
    lea rdi, [password_unsupported]
    jmp .notice
.disk_error:
    mov rdi, rbx
    xor esi, esi
    mov rdx, [rsp]
    call disk_mount_result wrt ..plt
    test eax, eax
    jz .mount_error
    mov rdi, [rsp]
    test rdi, rdi
    jz .refresh
    ccall g_error_free
    jmp .refresh
.mount_error:
    lea rdi, [mount_failed]
    mov rax, [rsp]
    test rax, rax
    jz .notice
    mov rdi, [rax+8]
.notice:
    mov esi, 1
    ccall notify_user
    mov rdi, [rsp]
    test rdi, rdi
    jz .refresh
    ccall g_error_free
.refresh:
    mov dword [mount_dirty], 1
    ccall queue_update
    finish

; Los ID corresponden a posiciones estables, no al número de filas visibles.
; En particular, una carpeta XDG ausente no desplaza el resto de los destinos.
func sidebar_click
    cmp dword [side_w], 0
    jle .done
    sub edi, SIDE_BASE
    cmp edi, ROW_LIMIT+64
    jae .done
    mov ebx, edi
    lea r12, [paths]
    cmp ebx, ROW_LIMIT
    jae .remove
    cmp ebx, FAVORITES_START
    jb .open
    cmp ebx, VOLUMES_START
    jb .open
    cmp dword [mount_dirty], 0
    jne .done                      ; montaje cambiado antes del siguiente dibujo
.open:
    lea rax, [volumes]
    mov rdi, [rax+rbx*8]
    test rdi, rdi
    jz .not_volume
    cmp dword [mount_busy], 0
    jne .done
    mov dword [mount_busy], 1
    mov dword [password_needed], 0
    mov r13, rdi
    ccall g_mount_operation_new
    mov r14, rax
    mov rdi, r14
    lea rsi, [sig_ask_password]
    lea rdx, [mount_ask_password]
    xor ecx, ecx
    xor r8d, r8d
    xor r9d, r9d
    ccall g_signal_connect_data
    mov rdi, r13
    xor esi, esi
    mov rdx, r14
    xor ecx, ecx
    lea r8, [mount_finished]
    xor r9d, r9d
    ccall g_volume_mount
    mov rdi, r14
    ccall g_object_unref
    lea rdi, [mount_busy_msg]
    xor esi, esi
    ccall notify_user
    jmp .done
.not_volume:
    cmp ebx, TRASH
    jne .history
    mov rdi, [r12+8*TRASH]
    mov esi, 0700o
    ccall g_mkdir_with_parents
    test eax, eax
    jz .ordinary
    lea rdi, [trash_error]
    mov esi, 1
    ccall notify_user
    jmp .done
.history:
    mov edi, RECENT_FOLDERS
    cmp ebx, RECENT
    je .activity
    cmp ebx, VISITS
    jne .link
    mov edi, ACTIVITY
.activity:
    call dispatch wrt ..plt
    jmp .done
.link:
    cmp ebx, SHORTCUTS
    jne .ordinary
    call shortcuts_open wrt ..plt
    jmp .done
.ordinary:
    mov rdi, [r12+rbx*8]
    test rdi, rdi
    jz .done
    call navigate wrt ..plt
    jmp .done
.remove:
    sub ebx, ROW_LIMIT
    cmp ebx, [n_favs]
    jae .done
    mov r13, [favorite_paths]
    test r13, r13
    jz .done
    xor eax, eax
.check:
    cmp qword [r13+rax*8], 0
    je .done
    cmp eax, ebx
    je .compare
    inc eax
    jmp .check
.compare:
    mov rdi, [r13+rbx*8]
    mov rsi, [r12+rbx*8+FAVORITES_START*8]
    call g_strcmp0 wrt ..plt
    test eax, eax
    jnz .done                      ; la × no puede quitar el nuevo ocupante
    mov edi, ebx
    call favorites_remove wrt ..plt
    call queue_update wrt ..plt
.done:
    finish

; El menú guarda la selección en el backend antes de mostrar sus acciones.
func sidebar_context
    sub edi, SIDE_BASE
    cmp edi, VOLUMES_START
    jb .no
    mov ebx, edi
    mov eax, ebx
    sub eax, VOLUMES_START
    cmp eax, [n_mounts]
    jae .no
    cmp dword [mount_dirty], 0
    jne .no
    cmp dword [mount_busy], 0
    jne .no
    lea rax, [volumes]
    mov rdi, [rax+rbx*8]
    lea rax, [mounts]
    mov rsi, [rax+rbx*8]
    call disk_select wrt ..plt
    test eax, eax
    jz .no
    mov edi, MENU_DISK_MOUNT
    lea rax, [mounts]
    cmp qword [rax+rbx*8], 0
    je .popup
    mov edi, MENU_DISK_MOUNTED
.popup:
    mov esi, [mouse_x]
    mov edx, [mouse_y]
    lea rax, [row_top]
    mov r14d, [rax+rbx*4]
    sub r14d, [offset_y]
    test esi, esi
    js .keyboard_origin
    cmp esi, [side_w]
    jae .keyboard_origin
    cmp edx, r14d
    jl .keyboard_origin
    lea ecx, [r14d+BUTTON_H]
    cmp edx, ecx
    jb .show
.keyboard_origin:
    mov esi, 52
    mov edx, r14d
    add edx, BUTTON_H/2
.show:
    call popup_menu wrt ..plt
    mov eax, 1
    finish
.no:
    xor eax, eax
    finish

; El desplazamiento se expresa en píxeles lógicos. Se vuelve a limitar al
; pintar por si entre tanto se quitó un favorito o creció la ventana.
sidebar_scroll:
    movsxd rax, edi
    mov edx, [offset_y]
    add rax, rdx
    xor ecx, ecx
    test rax, rax
    cmovs rax, rcx
    mov ecx, [max_scroll]
    cmp rax, rcx
    cmova rax, rcx
    cmp eax, edx
    je .done
    mov [offset_y], eax
    jmp queue_update wrt ..plt
.done:
    ret

func sidebar_draw
    cmp dword [side_w], 96
    jl .done
    mov eax, [win_h]
    sub eax, FOOTER
    cmp eax, TOP
    jle .done
    mov [bottom], eax
    cmp dword [mount_dirty], 0
    je .favorites
    call refresh_mounts
.favorites:
    call sync_favorites
    mov eax, [n_places]
    add eax, [n_mounts]
    add eax, [n_favs]
    inc eax                        ; Sistema de archivos
    imul eax, STEP
    add eax, 2*HEADING+8
    cmp dword [n_favs], 0
    je .size
    add eax, HEADING
.size:
    mov ecx, [bottom]
    sub ecx, TOP
    sub eax, ecx
    xor edi, edi
    test eax, eax
    cmovs eax, edi
    mov [max_scroll], eax
    cmp eax, [offset_y]
    jae .clip
    mov [offset_y], eax
.clip:
    mov esi, TOP
    mov edx, [side_w]
    call push_clip wrt ..plt
    mov eax, TOP
    sub eax, [offset_y]
    mov [row_y], eax
    lea rdi, [heading_places]
    call heading
    xor edi, edi
    call draw_row
    mov edi, SHORTCUTS
    call draw_row
    mov edi, RECENT
    call draw_row
    mov edi, VISITS
    call draw_row
    mov edi, TRASH
    call draw_row
    mov ebx, 1
    lea r12, [paths]
.place:
    cmp qword [r12+rbx*8], 0
    je .next
    mov edi, ebx
    call draw_row
.next:
    inc ebx
    cmp ebx, 7
    jb .place
    cmp dword [n_favs], 0
    je .equipment
    lea rdi, [heading_favs]
    call heading
    xor ebx, ebx
.favorite:
    lea edi, [rbx+FAVORITES_START]
    call draw_row
    inc ebx
    cmp ebx, [n_favs]
    jb .favorite
.equipment:
    lea rdi, [heading_drives]
    call heading
    mov edi, 7
    call draw_row
    xor ebx, ebx
.volume:
    cmp ebx, [n_mounts]
    jae .scroll
    lea edi, [rbx+VOLUMES_START]
    call draw_row
    inc ebx
    jmp .volume
.scroll:
    mov ecx, [max_scroll]
    test ecx, ecx
    jz .footer
    mov ebx, [bottom]
    sub ebx, TOP
    cmp ebx, 32
    jl .footer
    ; Tamaño proporcional del indicador con un mínimo de 24 píxeles.
    mov eax, ebx
    mul ebx
    add ecx, ebx
    div ecx
    mov ecx, 24
    cmp eax, ecx
    cmovb eax, ecx
    mov ecx, eax
    sub ebx, ecx
    mov eax, [offset_y]
    mul ebx
    div dword [max_scroll]
    lea esi, [rax+TOP]
    mov edi, [side_w]
    sub edi, 6
    mov edx, 3
    mov r8d, 0x526579
    mov r9d, 1
    call rect wrt ..plt
.footer:
    call pop_clip wrt ..plt
    call draw_footer
.done:
    finish

func heading
    mov rcx, rdi
    mov esi, [row_y]
    add dword [row_y], HEADING
    cmp esi, [bottom]
    jge .done
    cmp esi, TOP-HEADING
    jle .done
    add esi, 17
    mov edi, 23
    mov edx, [side_w]
    sub edx, 40
    mov r8d, MUTED
    mov r9d, 11|BOLD
    call text wrt ..plt
.done:
    finish

; Solo se registran las partes visibles de cada fila. El botón de quitar y
; el enlace tienen rectángulos disjuntos incluso si la fila está recortada.
; Recorrer el panel con Tab también alcanza las filas fuera del recorte.
; Sus zonas inactivas tienen área cero hasta hacerlas visibles.
sidebar_reveal:
    cmp edi, FAV_REMOVE
    jb .normal
    sub edi, FAV_REMOVE-FAVORITES_START-SIDE_BASE
.normal:
    sub edi, SIDE_BASE
    cmp edi, ROW_LIMIT
    jae .done
    lea rax, [row_top]
    mov edi, [rax+rdi*4]
    sub edi, [offset_y]
    cmp edi, TOP+4
    jl .above
    sub edi, [bottom]
    add edi, BUTTON_H+4
    test edi, edi
    jg sidebar_scroll
.done:
    ret
.above:
    sub edi, TOP+4
    jmp sidebar_scroll

func draw_row
    mov ebx, edi
    mov r12d, [row_y]
    add dword [row_y], STEP
    lea rax, [row_top]
    mov ecx, [offset_y]
    add ecx, r12d
    mov [rax+rbx*4], ecx
    cmp r12d, [bottom]
    jge .offscreen
    lea eax, [r12+BUTTON_H]
    cmp eax, TOP
    jg .inside
.offscreen:
    lea edi, [rbx+SIDE_BASE]
    call invisible_hit
    cmp ebx, FAVORITES_START
    jb .done
    cmp ebx, VOLUMES_START
    jae .done
    lea edi, [rbx+FAV_REMOVE-FAVORITES_START]
    call invisible_hit
    jmp .done
.inside:
    cmp eax, [bottom]
    cmovg eax, [bottom]
    mov edx, TOP
    cmp r12d, edx
    cmovg edx, r12d
    sub eax, edx
    mov [rsp], edx                  ; Y y alto tras recortar contra el panel
    mov [rsp+4], eax
    mov r13d, [side_w]
    sub r13d, 24
    xor r14d, r14d                  ; 1 sobre fila, 2 sobre ×, 4 activa
    xor r15d, r15d                  ; 1 si hay botón de quitar
    cmp ebx, FAVORITES_START
    jb .hover
    cmp ebx, VOLUMES_START
    jae .hover
    sub r13d, REMOVE_W
    inc r15d
.hover:
    cmp dword [menu_kind], 0
    jne .bind
    mov ecx, [edit_mode]
    dec ecx
    cmp ecx, 5
    jbe .bind                       ; diálogo modal
    mov ecx, [mouse_y]
    sub ecx, edx
    cmp ecx, eax
    jae .bind
    mov ecx, [mouse_x]
    sub ecx, 12
    cmp ecx, r13d
    jb .hot
    test r15d, r15d
    jz .bind
    sub ecx, r13d
    cmp ecx, REMOVE_W
    jae .bind
    mov r14d, 2
    jmp .bind
.hot:
    mov r14d, 1
.bind:
    lea edi, [rbx+SIDE_BASE]
    mov esi, 12
    mov ecx, r13d
    mov r8d, [rsp+4]
    call bind_hit wrt ..plt
    test r15d, r15d
    jz .active
    lea edi, [rbx+FAV_REMOVE-FAVORITES_START]
    lea esi, [r13+12]
    mov edx, [rsp]
    mov ecx, REMOVE_W
    mov r8d, [rsp+4]
    call bind_hit wrt ..plt
.active:
    lea rax, [paths]
    mov rdi, [rax+rbx*8]
    mov rsi, [fm_path]
    call g_strcmp0 wrt ..plt
    test eax, eax
    jnz .background
    or r14d, 4
.background:
    test r14d, 5
    jz .icon
    mov edi, 12
    mov esi, r12d
    mov edx, [side_w]
    sub edx, 24
    mov ecx, BUTTON_H
    mov r8d, HOVER
    test r14d, 4
    jz .paint
    mov r8d, SELECTED
.paint:
    mov r9d, 8
    call rect wrt ..plt
.icon:
    lea rcx, [ic_disk]
    cmp ebx, VOLUMES_START
    jae .draw_icon
    lea rcx, [ic_fav]
    test r15d, r15d
    jnz .draw_icon
    lea rax, [icons]
    mov rcx, [rax+rbx*8]
.draw_icon:
    mov edi, 23
    lea esi, [r12+9]
    mov edx, 18
    call icon wrt ..plt
    lea rax, [labels]
    mov rcx, [rax+rbx*8]
    mov edi, 53
    lea esi, [r12+9]
    lea rax, [volumes]
    cmp qword [rax+rbx*8], 0
    je .name_positioned
    lea esi, [r12+2]
.name_positioned:
    lea edx, [r13-47]
    mov r8d, 0xcbd7e4
    mov r9d, 14
    test r14d, 4
    jz .title
    mov r8d, ACCENT
    or r9d, BOLD
.title:
    call text wrt ..plt
    lea rax, [volumes]
    cmp qword [rax+rbx*8], 0
    je .after_status
    mov edi, 53
    lea esi, [r12+19]
    lea edx, [r13-47]
    lea rcx, [unmounted]
    mov r8d, MUTED
    mov r9d, 11
    call text wrt ..plt
.after_status:
    test r15d, r15d
    jz .done
    test r14d, 2
    jz .close
    lea edi, [r13+14]
    lea esi, [r12+5]
    mov edx, 28
    mov ecx, 27
    mov r8d, HOVER
    mov r9d, 6
    call rect wrt ..plt
.close:
    lea edi, [r13+21]
    lea esi, [r12+11]
    mov edx, 14
    lea rcx, [ic_remove]
    call icon wrt ..plt
.done:
    finish

invisible_hit:
    xor esi, esi
    xor edx, edx
    xor ecx, ecx
    xor r8d, r8d
    jmp bind_hit wrt ..plt

func draw_footer
    mov ebx, [bottom]
    mov r12d, [side_w]
    sub r12d, 44
    xor edi, edi
    mov esi, ebx
    mov edx, [side_w]
    mov ecx, 1
    mov r8d, LINE
    xor r9d, r9d
    call rect wrt ..plt
    mov edi, 22
    lea esi, [rbx+19]
    mov edx, 17
    lea rcx, [ic_disk]
    call icon wrt ..plt
    mov edi, 48
    lea esi, [rbx+19]
    lea edx, [r12-26]
    lea rcx, [title_disk]
    mov r8d, INK
    mov r9d, 13|BOLD
    call text wrt ..plt
    mov edi, 22
    lea esi, [rbx+49]
    mov edx, r12d
    mov ecx, 6
    mov r8d, LINE
    mov r9d, 3
    call rect wrt ..plt
    mov rcx, [space_total]
    test rcx, rcx
    jz .caption
    ; Producto de 128 bits para volúmenes de gran capacidad.
    mov rax, [space_used]
    mul r12
    div rcx
    test eax, eax
    jz .caption
    mov edx, eax
    mov edi, 22
    lea esi, [rbx+49]
    mov ecx, 6
    mov r8d, ACCENT
    mov r9d, 3
    call rect wrt ..plt
.caption:
    mov rcx, [space_label]
    test rcx, rcx
    jnz .draw
    lea rcx, [unavailable]
    cmp qword [pending], 0
    je .draw
    lea rcx, [checking]
.draw:
    mov edi, 22
    lea esi, [rbx+66]
    mov edx, r12d
    mov r8d, MUTED
    mov r9d, 12
    call text wrt ..plt
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
