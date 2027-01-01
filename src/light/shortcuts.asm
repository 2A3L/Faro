; La carpeta usa enlaces locales. Sólo se sigue el destino al abrirlo.
%include "light.inc"
global shortcuts_init, shortcuts_open, shortcuts_add, shortcuts_path
extern notify_user, navigate, model_paths, fm_path
%define DIR_FLAGS 0xb0000         ; O_CLOEXEC | O_DIRECTORY | O_NOFOLLOW

section .rodata
app: db "faro",0
folder: db "Accesos directos",0
msg failure, "No se pudo abrir la carpeta de accesos directos."
msg added, "Accesos directos creados: %u"
msg present, "La selección ya está en Accesos directos."
msg partial, "Accesos creados: %u. No se pudo completar la selección."
numbered: db "%u · %s",0
long_name: db "Acceso %u",0
section .bss
shortcuts_path: resq 1
section .text

func shortcuts_init
    ccall g_get_user_data_dir
    mov rdi, rax
    lea rsi, [app]
    lea rdx, [folder]
    xor ecx, ecx
    xor eax, eax
    ccall g_build_filename
    mov [shortcuts_path], rax
    finish

; Crear cada componente privado bajo un descriptor estable sin seguir enlaces.
func child_dir
    mov ebx, edi
    mov r12, rsi
    mov edx, 0700o
    ccall mkdirat
    mov edi, ebx
    mov rsi, r12
    mov edx, DIR_FLAGS
    xor eax, eax
    ccall openat
    mov r13d, eax
    mov edi, ebx
    ccall close
    mov eax, r13d
    finish

func open_store
    ccall g_get_user_data_dir
    mov rbx, rax
    mov rdi, rax
    mov esi, 0700o
    ccall g_mkdir_with_parents
    test eax, eax
    jnz .error
    mov rdi, rbx
    mov esi, 0x90000
    xor eax, eax
    ccall open
    test eax, eax
    js .error
    mov edi, eax
    lea rsi, [app]
    call child_dir
    test eax, eax
    js .error
    mov edi, eax
    lea rsi, [folder]
    call child_dir
    test eax, eax
    jns .done
.error:
    lea rdi, [failure]
    mov esi, 1
    call notify_user wrt ..plt
    mov eax, -1
.done:
    finish

func shortcuts_open
    call open_store
    test eax, eax
    js .done
    mov edi, eax
    ccall close
    mov rdi, [shortcuts_path]
    call navigate wrt ..plt
.done:
    finish

; add_one(fd, ruta absoluta) -> 1 creado, 0 duplicado, -1 error.
; symlinkat no reemplaza ni siquiera un enlace roto. No ocultar los .archivos.
func add_one
    sub rsp, 4096
    mov ebx, edi
    mov r12, rsi
    mov rdi, rsi
    ccall g_path_get_basename
    mov r13, rax
    mov r14, rax
    xor r15d, r15d
    cmp byte [r13], '.'
    je .suffix
.try:
    mov rdi, r12
    mov esi, ebx
    mov rdx, r14
    ccall symlinkat
    test eax, eax
    jz .created
    ccall __errno_location
    cmp dword [rax], 17             ; EEXIST
    jne .error
    mov edi, ebx
    mov rsi, r14
    mov rdx, rsp
    mov ecx, 4096
    ccall readlinkat
    cmp rax, 4096
    jae .suffix
    mov byte [rsp+rax], 0
    mov rdi, rsp
    mov rsi, r12
    ccall strcmp
    test eax, eax
    jz .result
.suffix:
    inc r15d
    cmp r15d, 10000
    ja .error
    cmp r14, r13
    je .format
    mov rdi, r14
    ccall g_free
.format:
    mov rdi, r13
    ccall strlen
    lea rdi, [numbered]
    cmp rax, 245
    jbe .name
    lea rdi, [long_name]
.name:
    mov esi, r15d
    mov rdx, r13
    xor eax, eax
    ccall g_strdup_printf
    mov r14, rax
    jmp .try
.created:
    mov eax, 1
    jmp .result
.error:
    mov eax, -1
.result:
    mov ebx, eax
    cmp r14, r13
    je .free
    mov rdi, r14
    ccall g_free
.free:
    mov rdi, r13
    ccall g_free
    mov eax, ebx
    add rsp, 4096
    finish

func shortcuts_add
    mov rdi, [fm_path]
    mov rsi, [shortcuts_path]
    ccall g_strcmp0
    test eax, eax
    jz .present
    call model_paths wrt ..plt
    mov rbx, rax
    cmp dword [rbx+8], 0
    je .release
    call open_store
    test eax, eax
    js .release
    mov r12d, eax
    xor r13d, r13d
    xor r14d, r14d
.loop:
    mov rax, [rbx]
    mov rsi, [rax+r13*8]
    mov edi, r12d
    call add_one
    test eax, eax
    js .close
    add r14d, eax
    inc r13d
    cmp r13d, [rbx+8]
    jb .loop
.close:
    mov edi, r12d
    ccall close
    lea rdi, [partial]
    cmp r13d, [rbx+8]
    jb .report
    test r14d, r14d
    jnz .added
    mov rdi, rbx
    ccall g_ptr_array_unref
.present:
    lea rdi, [present]
    xor esi, esi
    call notify_user wrt ..plt
    jmp .done
.added:
    lea rdi, [added]
.report:
    call tr                         ; el formato se traduce antes de componerlo
    mov rdi, rax
    mov esi, r14d
    xor eax, eax
    ccall g_strdup_printf
    mov r15, rax
    mov rdi, rax
    xor esi, esi
    cmp r13d, [rbx+8]
    setb sil
    call notify_user wrt ..plt
    mov rdi, r15
    ccall g_free
.release:
    mov rdi, rbx
    ccall g_ptr_array_unref
.done:
    finish
