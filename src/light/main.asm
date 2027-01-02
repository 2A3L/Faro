; Faro, cliente nativo. NASM para Linux x86-64, ABI System V.
; SDL entrega una superficie de CPU al compositor. Cairo pinta directamente
; en esa memoria. Ni una textura ni un árbol de widgets por cada archivo.
%include "light.inc"

global main, fm_window, fm_path, cr, win_w, win_h, mouse_x, mouse_y
global side_w, inspector_w, view_x, view_y, view_w, view_h
global list_mode, inspecting, hidden, sort_kind, descending
global queue_update, notify_user, dispatch, model_changed, refresh_view
global open_index, navigate, submit_filter, submit_address, bind_hit, hit_test

extern shortcuts_add, shortcuts_path
extern model_item_path, wl_needs_controls, inspector_scroll, inspector_reset, views_target, previews_active
extern wl_init, wl_acquire, wl_present, wl_shutdown
extern rect, icon, text, text_width, paint_finish, icon_surface, push_clip, pop_clip
extern model_load, model_refresh, model_hidden, model_sort, model_shutdown, model_paths
extern items, item_count, loading, selection_count, cursor_index
extern edit_in_view, typeahead_reset, views_typeahead
extern marquee_press, marquee_update, marquee_release, marquee_cancel, marquee_tick, marquee_state
extern views_click, views_draw, views_reset, views_scroll, views_drag, views_release
extern views_key, views_select, inspector_draw, preview_reset, preview_shutdown
extern sidebar_reveal, sidebar_init, sidebar_draw, sidebar_update, sidebar_click, sidebar_context, sidebar_scroll
extern favorites_init, favorites_update, favorites_toggle, favorite_active
extern menu_draw, popup_menu, menu_click, menu_motion, menu_close, menu_key, menu_kind
extern edit_drag, edit_release
extern edit_mode, edit_text, edit_draw, edit_start, edit_end, edit_key, edit_click, edit_insert
extern do_action, action_busy, g_free
extern i18n_init, i18n_select, language_menu
extern appearance_init, appearance_open, appearance_draw, appearance_key, appearance_click
extern appearance_zoom, appearance_active, appearance_target
extern transfer_tick, transfer_draw, transfer_click, transfer_key, conflict_active, progress_shown
extern undo_clear, undo_request, clipboard_close, action_import
extern drag_x_start, drag_x_close, drag_x_tick
extern drag_wl_init, drag_wl_start, drag_wl_close, drag_wl_tick
extern disk_active, disk_cancel, disk_draw, disk_key, disk_click, disk_action

section .rodata
app_name: db "Faro",0
app_id: db "io.github.faroasm.Faro",0
version: db "1.0.1",0
key_decor: db "SDL_VIDEO_WAYLAND_ALLOW_LIBDECOR",0
wl_name: db "wayland",0
key_fb: db "SDL_FRAMEBUFFER_ACCELERATION",0
key_scr: db "SDL_VIDEO_ALLOW_SCREENSAVER",0
key_app: db "SDL_APP_ID",0
key_wm: db "SDL_VIDEO_X11_NET_WM_BYPASS_COMPOSITOR",0
key_click: db "SDL_MOUSE_FOCUS_CLICKTHROUGH",0
key_zero: db "0",0
key_one: db "1",0
msg err_sdl, "Faro no pudo abrir la ventana o su superficie. %s",10
key_logo: db "logo",0
empty: db 0
root_dir: db "/",0
msg wait_op, "Hay una operación en curso. Pulsa Esc para cancelarla antes de salir."
wheel_scale: dd -66.0

section .bss
alignb 16
event: resb 128               ; SDL_Event, comprobado con SDL3/SDL_events.h
fm_window: resq 1
fm_path: resq 1
cr: resq 1
surface: resq 1
startup_path: resq 1
notice: resq 1
expires: resq 1
hand_cursor: resq 1
arrow_cursor: resq 1
win_w: resd 1
win_h: resd 1
mouse_x: resd 1
mouse_y: resd 1
side_w: resd 1
inspector_w: resd 1
view_x: resd 1
view_y: resd 1
view_w: resd 1
view_h: resd 1
list_mode: resd 1
inspecting: resd 1
hidden: resd 1
sort_kind: resd 1
descending: resd 1
side_hidden: resd 1
dirty: resd 1
quitting: resd 1
notice_error: resd 1
error_code: resd 1
wl_native: resd 1
dragging: resd 1
hand_active: resd 1
hard_reset: resd 1
focus_hit: resd 1
focus_slot: resd 1

section .text
func main
    mov ebx, edi
    mov r12, rsi
    mov edi, 6                     ; LC_ALL
    lea rsi, [empty]
    ccall setlocale
    lea rdi, [app_name]
    ccall g_set_application_name
    lea rdi, [app_id]
    ccall g_set_prgname
    call i18n_init                 ; antes de cualquier error de arranque
    lea rdi, [tr]                  ; el visor traduce sus palabras compuestas
    ccall fv_set_translator
    cmp ebx, 2
    jb .init
    mov rdi, [r12+8]
    ccall g_file_new_for_commandline_arg
    mov r12, rax
    mov rdi, rax
    ccall g_file_get_path
    mov [startup_path], rax
    mov rdi, r12
    ccall g_object_unref
.init:
    lea rdi, [app_name]
    lea rsi, [version]
    lea rdx, [app_id]
    ccall SDL_SetAppMetadata
    lea rdi, [key_app]
    lea rsi, [app_id]
    ccall SDL_SetHint
    lea rdi, [key_decor]
    lea rsi, [key_zero]
    ccall SDL_SetHint
    lea rdi, [key_fb]
    lea rsi, [key_zero]
    ccall SDL_SetHint
    lea rdi, [key_wm]
    lea rsi, [key_zero]
    ccall SDL_SetHint
    lea rdi, [key_scr]
    lea rsi, [key_one]
    ccall SDL_SetHint
    lea rdi, [key_click]
    lea rsi, [key_one]
    ccall SDL_SetHint
    mov edi, 0x20                  ; SDL_INIT_VIDEO
    ccall SDL_Init
    test al, al
    jz .failed
    lea rdi, [app_name]
    mov esi, 1170
    mov edx, 744
    mov ecx, 0x2020                ; redimensionable y alta densidad
    ccall SDL_CreateWindow
    mov [fm_window], rax
    test rax, rax
    jz .failed
    mov rdi, rax
    mov esi, 640
    mov edx, 420
    ccall SDL_SetWindowMinimumSize
    ccall SDL_GetCurrentVideoDriver
    mov rdi, rax
    lea rsi, [wl_name]
    ccall g_strcmp0
    test eax, eax
    jnz .platform_ready
    call wl_init
    test eax, eax
    jz .failed
    mov dword [wl_native], 1
    call drag_wl_init
    cmp dword [wl_needs_controls], 0
    je .platform_ready
    mov rdi, [fm_window]
    lea rsi, [window_hit]
    xor edx, edx
    ccall SDL_SetWindowHitTest
.platform_ready:
    call window_icon
    ccall SDL_GetDefaultCursor
    mov [arrow_cursor], rax
    mov edi, 11                    ; SDL_SYSTEM_CURSOR_POINTER
    ccall SDL_CreateSystemCursor
    mov [hand_cursor], rax
    mov dword [mouse_x], -1
    mov dword [mouse_y], -1
    call appearance_init
    call init_navigation
    mov rdi, [fm_window]
    ccall SDL_StartTextInput
    call queue_update
.loop:
    ; Limitar la tanda de eventos para que un arrastre no impida dibujar.
    mov ebx, 128
.poll:
    lea rdi, [event]
    ccall SDL_PollEvent
    test al, al
    jz .glib
    call process_event
    dec ebx
    jnz .poll
.glib:
    ; Las tareas de GLib entregan sus resultados en este hilo.
    mov ebx, 32
.context:
    xor edi, edi
    xor esi, esi
    ccall g_main_context_iteration
    test eax, eax
    jz .check
    dec ebx
    jnz .context
.check:
    call transfer_tick
    call drag_tick
    cmp dword [marquee_state], 2
    jne .check_quit
    cmp dword [conflict_active], 0
    je .edge
    call marquee_cancel
    jmp .check_quit
.edge:
    call marquee_tick
.check_quit:
    cmp dword [quitting], 0
    jne .close
    cmp qword [notice], 0
    je .render
    ccall SDL_GetTicks
    cmp rax, [expires]
    jb .render
    call dismiss_notice
.render:
    call tick_tip
    cmp dword [dirty], 0
    je .wait
    mov dword [dirty], 0
    call present
    test eax, eax
    jz .surface_error
.wait:
    ; SDL despierta al recibir entrada. Mientras se enumera, se comprueba el
    ; contexto de GLib con mayor frecuencia para evitar latencia de entrega.
    mov esi, 100
    cmp dword [marquee_state], 2
    jne .idle
    mov esi, 16
.idle:
    cmp dword [dirty], 0
    je .jobs
    mov esi, 12
    jmp .sleep
.jobs:
    cmp dword [external_drag], 0
    jne .active
    cmp dword [loading], 0
    jne .active
    cmp dword [conflict_active], 0
    jne .sleep
    cmp dword [action_busy], 0
    jne .active
    cmp dword [previews_active], 0
    je .sleep
    mov esi, 10
    jmp .sleep
.active:
    mov esi, 4
.sleep:
    lea rdi, [event]
    ccall SDL_WaitEventTimeout
    test al, al
    jz .loop
    call process_event
    jmp .loop
.surface_error:
    mov dword [error_code], 1
    call print_failure
.close:
    ; Cancelar un cuadro puede devolver al filtro que lo originó.
.end_edit:
    call edit_end
    cmp dword [edit_mode], 0
    jne .end_edit
    call marquee_cancel
    call viewer_close
    ccall fv_shutdown
    call drop_shutdown
    call clipboard_close
    call undo_clear
    call workspaces_close
    ccall visits_release
    call preview_shutdown
    call dismiss_notice
    call paint_finish
    mov rdi, [hand_cursor]
    test rdi, rdi
    jz .destroy
    ccall SDL_DestroyCursor
.destroy:
    cmp dword [wl_native], 0
    je .window
    call wl_shutdown
.window:
    mov rdi, [fm_window]
    ccall SDL_DestroyWindow
    jmp .quit
.failed:
    mov dword [error_code], 1
    call print_failure
.quit:
    ccall SDL_Quit
    mov eax, [error_code]
    finish

func print_failure
    ccall SDL_GetError
    mov rsi, rax
    ltr rdi, err_sdl
    xor eax, eax
    ccall g_printerr
    finish

func window_icon
    lea rdi, [key_logo]
    call icon_surface
    test rax, rax
    jz .done
    mov rdi, rax
    ccall cairo_image_surface_get_data
    mov rcx, rax
    mov edi, 96
    mov esi, 96
    mov edx, 0x16362004             ; SDL_PIXELFORMAT_ARGB8888
    mov r8d, 384
    ccall SDL_CreateSurfaceFrom
    test rax, rax
    jz .done
    mov rbx, rax
    mov rdi, [fm_window]
    mov rsi, rax
    ccall SDL_SetWindowIcon
    mov rdi, rbx
    ccall SDL_DestroySurface
.done:
    finish

; SDL_Surface de ventana. Se recupera cada vez porque puede cambiar durante
; el resize o tras publicar. Cairo no conserva ninguna referencia a sus bytes.
func present
    mov rdi, [fm_window]
    lea rsi, [win_w]
    lea rdx, [win_h]
    ccall SDL_GetWindowSize
    cmp dword [win_w], 1
    jl .skip
    cmp dword [win_h], 1
    jl .skip
    cmp dword [wl_native], 0
    je .sdl
    call wl_acquire
    cmp rax, -1
    jne .available
    call queue_update
    jmp .skip
.sdl:
    mov rdi, [fm_window]
    ccall SDL_GetWindowSurface
.available:
    test rax, rax
    jz .error
    mov rbx, rax
    mov eax, [rbx+4]
    cmp eax, 0x16161804            ; XRGB8888
    je .native
    cmp eax, 0x16362004            ; ARGB8888 opaco
    je .native
    ; Conversión por software para escritorios de otro formato o profundidad.
    mov edi, [rbx+8]
    mov esi, [rbx+12]
    mov edx, 0x16161804
    ccall SDL_CreateSurface
    mov r12, rax
    test rax, rax
    jz .error
    jmp .wrap
.native:
    mov r12, rbx
.wrap:
    mov rdi, [r12+24]
    mov esi, 1                    ; CAIRO_FORMAT_RGB24
    mov edx, [r12+8]
    mov ecx, [r12+12]
    mov r8d, [r12+16]
    ccall cairo_image_surface_create_for_data
    mov [surface], rax
    mov rdi, rax
    ccall cairo_create
    mov [cr], rax
    mov rdi, rax
    cvtsi2sd xmm0, dword [r12+8]
    cvtsi2sd xmm1, dword [r12+12]
    cvtsi2sd xmm2, dword [win_w]
    cvtsi2sd xmm3, dword [win_h]
    divsd xmm0, xmm2
    divsd xmm1, xmm3
    ccall cairo_scale
    call render_ui
    mov rdi, [cr]
    ccall cairo_status
    mov r13d, eax
    mov rdi, [cr]
    ccall cairo_destroy
    mov qword [cr], 0
    mov rdi, [surface]
    ccall cairo_surface_destroy
    cmp rbx, r12
    je .publish
    mov rdi, r12
    xor esi, esi
    mov rdx, rbx
    xor ecx, ecx
    ccall SDL_BlitSurface
    test al, al
    jnz .free
    mov r13d, 1
.free:
    mov rdi, r12
    ccall SDL_DestroySurface
.publish:
    test r13d, r13d
    jnz .error
    cmp dword [wl_native], 0
    je .update
    call wl_present
    finish
.update:
    mov rdi, [fm_window]
    ccall SDL_UpdateWindowSurface
    movzx eax, al
    finish
.skip:
    mov eax, 1
    finish
.error:
    xor eax, eax
    finish

queue_update:
    mov dword [dirty], 1
    ret

func dismiss_notice
    mov rdi, [notice]
    mov qword [notice], 0
    ccall g_free
    call queue_update
    finish

func notify_user
    mov [notice_error], esi
    call tr                        ; la copia ya no estaría en tr_strings
    mov rdi, rax
    ccall g_strdup
    mov rbx, rax
    call dismiss_notice
    mov [notice], rbx
    ccall SDL_GetTicks
    add rax, 3200
    cmp dword [notice_error], 0
    je .expires
    add rax, 2300
.expires:
    mov [expires], rax
    call queue_update
    finish

%include "nav_light.inc"
%include "commands.inc"
%include "chrome.inc"
%include "window.inc"
%include "pointer.inc"
%include "workspaces.inc"
%include "drop.inc"
%include "activity.inc"
%include "viewer.inc"
%include "gallery.inc"

section .note.GNU-stack noalloc noexec nowrite progbits
