; Faro · idiomas de la interfaz. Los textos visibles se declaran con msg y
; quedan juntos en la sección tr_strings. tr reconoce esas direcciones y
; devuelve la traducción del idioma activo; un nombre de archivo o cualquier
; otro texto vuelve sin cambios. catalog.asm se genera desde i18n/*.po.
%define I18N_MODULE 1
%include "light.inc"
global tr, i18n_init, i18n_select, i18n_index
extern __start_tr_strings, __stop_tr_strings
extern i18n_base, i18n_count, i18n_keys, i18n_tables
extern notify_user

section .rodata
; Códigos ISO 639-1 en el orden del menú Idioma y de las tablas del catálogo.
codes:         db "enzhhiesarfrbnptruid"
folder:        db "faro",0
filename:      db "language.v1",0
filename_at:   db "/proc/self/fd/%d/language.v1",0
profile:       db "# Faro language v1",10,"language="
code_at:       db "es",10
profile_size   equ $-profile
var_all:       db "LC_ALL",0
var_messages:  db "LC_MESSAGES",0
var_lang:      db "LANG",0
var_language:  db "LANGUAGE",0
posix:         db "POSIX",0
msg load_error, "No se pudo leer el idioma guardado. Se conserva el archivo original."
msg save_error, "No se guardó el idioma. Revisa el archivo y los permisos de Faro."

section .data
align 4
i18n_index:    dd SPANISH

section .bss
alignb 8
table:         resq 1                ; desplazamientos del idioma activo, 0 en español

section .text
; rax = traducción de rdi. Solo cambia rax y las banderas. Lo que no está en
; tr_strings, como los nombres de archivo, se devuelve tal cual. Bisección
; sobre las claves ordenadas por bytes. Un texto ambiguo lleva su contexto
; tras el 0 final, precedido del byte 4: «Inicio»,0,4,«tecla»,0. La clave
; del catálogo es «Inicio»,4,«tecla», y lo visible sigue siendo «Inicio».
tr:
    mov rax,rdi
    cmp qword [table],0
    je .done
    push rcx
    lea rcx,[__start_tr_strings]
    cmp rdi,rcx
    jb .outside
    lea rcx,[__stop_tr_strings]
    cmp rdi,rcx
    jae .outside
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11
    push rbx
    mov rbx,[table]                  ; una sola lectura: otro hilo puede cambiar de idioma
    test rbx,rbx
    jz .miss
    lea r10,[i18n_base]
    lea r11,[i18n_keys]
    xor r8d,r8d                      ; primer candidato
    mov r9d,[i18n_count]             ; uno después del último
.search:
    cmp r8d,r9d
    jae .miss
    lea ecx,[r8+r9]
    shr ecx,1
    mov esi,[r11+rcx*4]
    add rsi,r10
    mov rdx,rdi
.compare:
    movzx eax,byte [rdx]
    test eax,eax
    jnz .byte
    lea rax,[__stop_tr_strings]
    dec rax
    cmp rdx,rax
    jae .end
    cmp byte [rdx+1],4
    jne .end
    inc rdx                          ; el contexto forma parte de la clave
    mov eax,4
    jmp .byte
.end:
    xor eax,eax
.byte:
    cmp al,[rsi]
    jne .differ
    test eax,eax
    jz .found
    inc rdx
    inc rsi
    jmp .compare
.differ:
    jb .lower
    lea r8d,[rcx+1]
    jmp .search
.lower:
    mov r9d,ecx
    jmp .search
.found:
    mov eax,[rbx+rcx*4]
    test eax,eax
    jz .miss
    add rax,r10
    jmp .restore
.miss:
    mov rax,rdi
.restore:
    pop rbx
    pop r11
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
.outside:
    pop rcx
.done:
    ret

; edi = índice. Cambia la tabla activa sin guardar nada.
activate:
    mov [i18n_index],edi
    mov eax,edi
    lea rcx,[i18n_tables]
    mov eax,[rcx+rax*4]
    test eax,eax
    jz .source
    lea rcx,[i18n_base]
    add rax,rcx
.source:
    mov [table],rax
    ret

; eax = índice del idioma cuyo código ISO 639-1 abre el texto de rdi, o -1.
; Solo cuenta si le sigue el final, un territorio, una codificación o una variante.
code_index:
    mov eax,-1
    test rdi,rdi
    jz .done
    cmp byte [rdi],0
    je .done
    cmp byte [rdi+1],0
    je .done
    movzx ecx,byte [rdi+2]
    test ecx,ecx
    jz .code
    cmp ecx,'_'
    je .code
    cmp ecx,'.'
    je .code
    cmp ecx,'@'
    je .code
    cmp ecx,':'
    je .code
    cmp ecx,'-'
    jne .done
.code:
    movzx ecx,word [rdi]
    or ecx,0x2020                    ; minúsculas
    lea rdx,[codes]
    xor r8d,r8d
.next:
    cmp cx,[rdx+r8*2]
    je .found
    inc r8d
    cmp r8d,LANGUAGES
    jb .next
    ret
.found:
    mov eax,r8d
.done:
    ret

; rax = valor de la variable de entorno rdi, o 0 si falta o está vacía.
func variable
    ccall getenv
    test rax,rax
    jz .done
    cmp byte [rax],0
    jne .done
    xor eax,eax
.done:
    finish

; Idioma del entorno con las reglas de gettext. LC_ALL, LC_MESSAGES y LANG
; fijan el locale; con C o POSIX no hay preferencia y Faro sigue en español.
; LANGUAGE ordena las preferencias. Un idioma sin traducción usa el inglés.
func from_environment
    lea rdi,[var_all]
    call variable
    test rax,rax
    jnz .locale
    lea rdi,[var_messages]
    call variable
    test rax,rax
    jnz .locale
    lea rdi,[var_lang]
    call variable
    test rax,rax
    jz .source
.locale:
    mov rbx,rax
    cmp byte [rbx],'C'
    jne .posix
    movzx eax,byte [rbx+1]
    test eax,eax
    jz .source
    cmp eax,'.'
    je .source
.posix:
    mov rdi,rbx
    lea rsi,[posix]
    ccall strcmp
    test eax,eax
    jz .source
    lea rdi,[var_language]
    call variable
    test rax,rax
    jz .own
    mov r12,rax
.entry:
    mov rdi,r12
    call code_index
    test eax,eax
    jns .done
.skip:
    movzx eax,byte [r12]
    inc r12
    test eax,eax
    jz .own
    cmp eax,':'
    jne .skip
    jmp .entry
.own:
    mov rdi,rbx
    call code_index
    test eax,eax
    jns .done
    mov eax,ENGLISH
    jmp .done
.source:
    mov eax,SPANISH
.done:
    finish

; eax = índice guardado, -1 sin elección o -2 si el archivo no es válido.
; Se rechazan enlaces, FIFO, dueños ajenos y contenidos desconocidos.
func load_choice
    sub rsp,208
    mov r13d,-1
    ccall g_get_user_config_dir
    mov rdi,rax
    lea rsi,[folder]
    xor edx,edx
    xor eax,eax
    ccall g_build_filename
    mov r12,rax
    mov rdi,rax
    mov esi,0xb0000                  ; DIRECTORY | CLOEXEC | NOFOLLOW
    xor eax,eax
    ccall open
    mov ebx,eax
    test eax,eax
    jns .folder
    call missing
    mov r13d,eax
    jmp .free
.folder:
    mov edi,ebx
    lea rsi,[filename]
    mov edx,0xa0800                  ; CLOEXEC | NOFOLLOW | NONBLOCK
    xor eax,eax
    ccall openat
    mov r14d,eax
    test eax,eax
    jns .opened
    call missing
    mov r13d,eax
    jmp .close_folder
.opened:
    mov r13d,-2
    mov edi,r14d
    mov rsi,rsp                      ; struct stat, Linux x86-64
    ccall fstat
    test eax,eax
    jnz .close_file
    mov eax,[rsp+24]
    and eax,0xf000
    cmp eax,0x8000
    jne .close_file
    cmp qword [rsp+48],profile_size
    jne .close_file
    ccall getuid
    cmp eax,[rsp+28]
    jne .close_file
    mov edi,r14d
    lea rsi,[rsp+144]
    mov edx,profile_size+1
    ccall read
    cmp rax,profile_size
    jne .close_file
    lea rdi,[rsp+144]
    lea rsi,[profile]
    mov edx,code_at-profile
    ccall memcmp
    test eax,eax
    jnz .close_file
    cmp byte [rsp+144+profile_size-1],10
    jne .close_file
    mov byte [rsp+144+profile_size-1],0
    lea rdi,[rsp+144+code_at-profile]
    call code_index
    test eax,eax
    js .close_file
    mov r13d,eax
.close_file:
    mov edi,r14d
    ccall close
.close_folder:
    mov edi,ebx
    ccall close
.free:
    mov rdi,r12
    ccall g_free
    mov eax,r13d
    add rsp,208
    finish

; eax = -1 si el último error fue ENOENT, o -2.
func missing
    ccall __errno_location
    cmp dword [rax],2
    mov eax,-1
    je .done
    mov eax,-2
.done:
    finish

; int save_choice(int índice): 1 si quedó escrito. El bloqueo del directorio
; y la sustitución atómica protegen a otra ventana que guarde a la vez.
func save_choice
    sub rsp,48
    mov r15d,edi
    xor r14d,r14d
    ccall g_get_user_config_dir
    mov rdi,rax
    lea rsi,[folder]
    xor edx,edx
    xor eax,eax
    ccall g_build_filename
    mov r12,rax
    mov rdi,rax
    mov esi,0o700
    ccall g_mkdir_with_parents
    test eax,eax
    jnz .free
    mov rdi,r12
    mov esi,0xb0000
    xor eax,eax
    ccall open
    test eax,eax
    js .free
    mov r13d,eax
    mov ebx,20                       ; como mucho unos 100 ms si otra ventana guarda
.lock:
    mov edi,r13d
    mov esi,6                        ; LOCK_EX | LOCK_NB: el hilo de interfaz no espera sin límite
    ccall flock
    test eax,eax
    jz .locked
    dec ebx
    jz .close
    mov edi,5000
    ccall g_usleep
    jmp .lock
.locked:
    mov rdi,rsp
    lea rsi,[profile]
    mov ecx,profile_size
    rep movsb
    lea rax,[codes]
    movzx ecx,word [rax+r15*2]
    mov [rsp+code_at-profile],cx
    lea rdi,[filename_at]
    mov esi,r13d
    xor eax,eax
    ccall g_strdup_printf
    mov rbx,rax
    mov rdi,rax
    mov rsi,rsp
    mov edx,profile_size
    mov ecx,1                        ; G_FILE_SET_CONTENTS_CONSISTENT
    mov r8d,0o600
    xor r9d,r9d
    ccall g_file_set_contents_full
    mov r14d,eax
    mov rdi,rbx
    ccall g_free
.close:
    mov edi,r13d
    ccall close
.free:
    mov rdi,r12
    ccall g_free
    mov eax,r14d
    add rsp,48
    finish

; Antes de la primera ventana: la elección guardada o la del entorno.
func i18n_init
    call load_choice
    mov ebx,eax
    mov edi,eax
    test eax,eax
    jns .apply
    call from_environment
    mov edi,eax
.apply:
    call activate
    cmp ebx,-2
    jne .done
    lea rdi,[load_error]
    mov esi,1
    call notify_user
.done:
    finish

; edi = índice elegido en el menú Idioma. Se aplica ya y queda guardado.
func i18n_select
    cmp edi,LANGUAGES
    jae .done
    mov ebx,edi
    call activate
    mov edi,ebx
    call save_choice
    test eax,eax
    jnz .done
    lea rdi,[save_error]
    mov esi,1
    call notify_user
.done:
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
