; Faro · Explorador de archivos para Linux x86-64
; El ELF contiene el programa, los pictogramas, el estilo y la descripción GTK.
bits 64
default rel
%include "abi.inc"
global queue_update, main, fm_path, fm_window, navigate, refresh_view, item_menu, notify_user
extern fm_selection, fm_directory, action_busy
extern model_init, model_load, model_hidden, model_filter, model_sort, model_count, model_first
extern views_init, do_action, inspector_init, inspector_update, storage_init, storage_update
extern g_free

section .rodata
align 16
resources: incbin "build/faro.gresource"
resources_len equ $ - resources
app_id:             db "io.github.faroasm.Faro",0
app_name:           db "Faro",0
ui_path:            db "/faro/window.ui",0
css_path:           db "/faro/faro.css",0
logo_path:          db "/faro/icons/logo.svg",0
theme_setting:      db "gtk-icon-theme-name",0
theme_name:         db "Adwaita",0
dark_setting:       db "gtk-interface-color-scheme",0
legacy_dark:        db "gtk-application-prefer-dark-theme",0
sig_activate:       db "activate",0
sig_clicked:        db "clicked",0
sig_keys:           db "key-pressed",0
sig_changed:        db "changed",0
sig_changed_items:  db "items-changed",0
sig_selected:       db "selection-changed",0
sig_close:          db "close-request",0
sig_response:       db "response",0
sig_pressed:        db "pressed",0
css_active:         db "active",0
css_error:          db "error",0
file_key:           db "standard::file",0
root_path:          db "/",0
blank:              db 0
home_name:          db "Inicio",0
fs_name:            db "Sistema de archivos",0
title_fmt:          db "%s — Faro",0
missing:            db "No se puede abrir esa carpeta. Comprueba la ruta y los permisos.",0
operation_active:   db "Hay una operación en curso. Pulsa Esc para cancelarla antes de salir.",0
sig_size:           db "notify::default-width",0
css_compact:        db "compact",0

section .bss
alignb 8
app:            resq 1
builder:        resq 1
fm_path:        resq 1                 ; char* propio. Sin conversión de bytes.
startup:        resq 1
past:           resq 1
future:         resq 1
places:         resq 8
notice_timer:   resd 1
update_timer:   resd 1
list_mode:      resd 1
hidden:         resd 1
editing:        resd 1
searching:      resd 1
inspecting:     resd 1
side_hidden:    resd 1
quitting:       resd 1

%include "widgets.inc"
section .text
func main
    mov r12d, edi
    mov rbx, rsi
    lea rdi, [app_name]
    ccall g_set_application_name
    cmp r12d, 2
    jb .home
    mov rdi, [rbx+8]
    ccall g_file_new_for_commandline_arg
    mov r13, rax
    mov rdi, rax
    ccall g_file_get_path
    mov [startup], rax
    mov rdi, r13
    ccall g_object_unref
.home:
    lea rdi, [resources]
    mov esi, resources_len
    ccall g_bytes_new_static
    mov r12, rax
    mov rdi, rax
    xor esi, esi
    ccall g_resource_new_from_data
    mov r13, rax
    mov rdi, rax
    ccall g_resources_register
    mov rdi, r13
    ccall g_resource_unref
    mov rdi, r12
    ccall g_bytes_unref
    lea rdi, [app_id]
    mov esi, 32                       ; G_APPLICATION_NON_UNIQUE
    ccall gtk_application_new
    mov [app], rax
    connect rax, activate, activate_app
    mov rdi, [app]
    mov esi, 1
    mov rdx, rbx
    ccall g_application_run
    mov r12d, eax
    mov rdi, [app]
    ccall g_object_unref
    mov eax, r12d
    finish

func activate_app
    cmp qword [fm_window], 0
    jne .present
    ccall gtk_get_minor_version
    mov r14d, eax
    ccall gtk_settings_get_default
    mov rdi, rax
    lea rsi, [theme_setting]
    lea rdx, [theme_name]
    lea rcx, [legacy_dark]
    mov r8d, 1
    cmp r14d, 20
    jb .theme
    lea rcx, [dark_setting]
    mov r8d, 2
.theme:
    xor r9d, r9d
    xor eax, eax
    ccall g_object_set
    ccall gtk_css_provider_new
    mov r12, rax
    mov rdi, rax
    lea rsi, [css_path]
    ccall gtk_css_provider_load_from_resource
    ccall gdk_display_get_default
    mov rdi, rax
    mov rsi, r12
    mov edx, 800
    ccall gtk_style_context_add_provider_for_display
    mov rdi, r12
    ccall g_object_unref
    lea rdi, [ui_path]
    ccall gtk_builder_new_from_resource
    mov [builder], rax
    lea rbx, [widgets]
.widget:
    mov rsi, [rbx]
    test rsi, rsi
    jz .built
    mov rdi, [builder]
    ccall gtk_builder_get_object
    mov rdx, [rbx+8]
    mov [rdx], rax
    cmp qword [rbx+16], 0
    je .next
    connect rax, clicked, clicked, [rbx+16]
.next:
    add rbx, 24
    jmp .widget
.built:
    mov rdi, [fm_window]
    mov rsi, [app]
    ccall gtk_window_set_application
    mov rdi, [fm_window]
    lea rsi, [app_id]
    ccall gtk_window_set_icon_name
    mov rdi, [w_logo]
    lea rsi, [logo_path]
    ccall gtk_image_set_from_resource
    mov rdi, [w_contextPop]
    mov rsi, [w_mainPane]
    ccall gtk_widget_set_parent
    mov rdi, [g_free wrt ..got]
    ccall g_ptr_array_new_with_free_func
    mov [past], rax
    mov rdi, [g_free wrt ..got]
    ccall g_ptr_array_new_with_free_func
    mov [future], rax
    call setup_places
    mov rdi, [w_favoriteList]
    mov rsi, [w_favorite]
    ccall favorites_init
    visible favorite, 1
    mov rdi, [w_mounts]
    mov rsi, [w_usage]
    mov rdx, [w_freeSpace]
    ccall storage_init
    ccall model_init
    mov rdi, [w_grid]
    mov rsi, [w_list]
    ccall views_init
    mov rdi, [w_grid]
    mov rsi, [fm_selection]
    ccall gtk_grid_view_set_model
    mov rdi, [w_inspector]
    ccall inspector_init

    connect [w_location], activate, on_address
    connect [w_filter], changed, on_filter
    connect [w_filter], activate, on_result
    connect [w_grid], activate, on_activate
    connect [w_list], activate, on_activate
    connect [fm_selection], changed_items, queue_update
    connect [fm_selection], selected, queue_update
    connect [fm_window], close, close_request
    connect [fm_window], size, fit_window
    ccall gtk_event_controller_key_new
    mov rbx, rax
    mov rdi, rax
    mov esi, 1                       ; GTK_PHASE_CAPTURE
    ccall gtk_event_controller_set_propagation_phase
    connect rbx, keys, key_pressed
    mov rdi, [fm_window]
    mov rsi, rbx
    ccall gtk_widget_add_controller
    call setup_pointer
    active sortName, 1

    mov rdi, [startup]
    test rdi, rdi
    jz .use_home
    mov esi, 4                       ; G_FILE_TEST_IS_DIR
    ccall g_file_test
    test eax, eax
    jnz .use_arg
    mov rdi, [startup]
    mov esi, 16                      ; G_FILE_TEST_EXISTS
    ccall g_file_test
    test eax, eax
    jz .bad_arg
    mov rdi, [startup]
    ccall g_path_get_dirname
    mov r12, rax
    mov rdi, rax
    call navigate
    mov rdi, r12
    ccall g_free
    jmp .present
.bad_arg:
    lea rdi, [missing]
    mov esi, 1
    call notify_user
.use_home:
    mov rdi, [places]
    jmp .go
.use_arg:
    mov rdi, [startup]
.go:
    call navigate
.present:
    mov rdi, [fm_window]
    ccall gtk_window_present
    call fit_window
    call focus_view
    finish

; Los workers conservan el proceso hasta cerrar su transacción.
func close_request
    cmp dword [action_busy], 0
    je .allow
    lea rdi, [operation_active]
    xor esi, esi
    call notify_user
    mov eax, 1
    jmp .end
.allow:
    mov dword [quitting], 1
    mov rdi, [w_contextPop]
    ccall gtk_widget_unparent
    xor eax, eax
.end:
    finish

func set_active
    test esi, esi
    lea rsi, [css_active]
    jz .off
    ccall gtk_widget_add_css_class
    jmp .done
.off:
    ccall gtk_widget_remove_css_class
.done:
    finish

%include "navigation.inc"
%include "presentation.inc"
%include "input.inc"
section .note.GNU-stack noalloc noexec nowrite progbits
