; Faro · Portapapeles de archivos compartido con otras aplicaciones.
; ABI SysV AMD64. Todas las entradas SDL se invocan desde el hilo de vídeo.
; No se interpreta texto libre como un archivo. Una lista inválida nunca se
; pega parcialmente y la lectura no realiza stat, realpath ni abre los datos.
bits 64
default rel
%include "abi.inc"

global clipboard_publish, clipboard_read, clipboard_clear_own, clipboard_close
global clipboard_parse_uris
extern g_free, g_str_equal, g_str_hash

%define CLIP_COPY    4
%define CLIP_CUT     5
%define MAX_BYTES    4194304
%define MAX_ENTRIES  65536
%define MAX_PATH     4095
%define PTR_LEN      8             ; GPtrArray.len

; GString ya almacena el puntero y el tamaño sin NUL que espera SDL.
struc Offer
    .uris:  resq 1
    .gnome: resq 1
    .text:  resq 1
    .op:    resd 1
    .pad:   resd 1
endstruc

section .rodata
mime_uri:     db 'text/uri-list',0
mime_gnome:   db 'x-special/gnome-copied-files',0
mime_cut:     db 'application/x-kde-cutselection',0
mime_utf8:    db 'text/plain;charset=utf-8',0
mime_text:    db 'text/plain',0
mime_x11:     db 'UTF8_STRING',0
mime_kde:     db 'application/x-kde4-urilist',0
prefix_local: db 'file:///',0
prefix_host:  db 'file://localhost/',0
bad_escape:   db '/',0
gnome_copy:   db 'copy',0
gnome_cut:    db 'cut',0
lf:           db 10,0
crlf:         db 13,10,0
kde_copy:     db '0',0
kde_cut:      db '1',0

section .data.rel.ro
mime_table:   dq mime_uri,mime_gnome,mime_cut,mime_utf8,mime_text,mime_x11
n_offered     equ ($-mime_table)/8

section .bss
alignb 8
; Dos ranuras permiten preparar la nueva oferta sin invalidar la anterior
; hasta que SDL notifique su sustitución por medio del callback de limpieza.
owned:        resq 1
slots:        resb Offer_size * 2

section .text

; int clipboard_publish(GPtrArray *borrowed, int op). Se materializan las
; representaciones antes de publicar; SDL no retiene referencias al modelo.
func clipboard_publish
    test rdi, rdi
    jz .failed
    cmp esi, CLIP_COPY
    je .valid
    cmp esi, CLIP_CUT
    jne .failed
.valid:
    mov eax, [rdi+PTR_LEN]
    dec eax
    cmp eax, MAX_ENTRIES
    jae .failed
    mov r12, rdi
    lea rbx, [slots]
    cmp rbx, [owned]
    jne .slot
    add rbx, Offer_size
.slot:
    mov [rbx+Offer.op], esi
    xor edi, edi
    ccall g_string_new
    mov [rbx+Offer.uris], rax
    lea rdi, [gnome_copy]
    cmp dword [rbx+Offer.op], CLIP_COPY
    je .title
    lea rdi, [gnome_cut]
.title:
    ccall g_string_new
    mov [rbx+Offer.gnome], rax
    xor edi, edi
    ccall g_string_new
    mov [rbx+Offer.text], rax
    call path_set
    mov [rsp], rax
    xor r13d, r13d
.loop:
    mov rax, [r12]
    mov r14, [rax+r13*8]
    mov rdi, r14
    mov rsi, [rsp]
    call add_unique
    test eax, eax
    jz .discard
    mov rdi, r14
    xor esi, esi
    xor edx, edx
    ccall g_filename_to_uri
    test rax, rax
    jz .discard
    mov r15, rax
    mov rdi, [rbx+Offer.uris]
    mov rsi, r15
    ccall g_string_append
    mov rdi, rax
    lea rsi, [crlf]
    ccall g_string_append
    mov rdi, [rbx+Offer.gnome]
    lea rsi, [lf]
    ccall g_string_append
    mov rdi, rax
    mov rsi, r15
    ccall g_string_append
    test r13d, r13d
    jz .text
    mov rdi, [rbx+Offer.text]
    lea rsi, [lf]
    ccall g_string_append
.text:
    ; Un nombre con saltos de línea o bytes no UTF-8 se exporta como URI
    ; también en la representación de texto para no inyectar nuevas líneas.
    mov rdi, r14
    mov rsi, -1
    xor edx, edx
    ccall g_utf8_validate
    test eax, eax
    jz .escaped
    mov rsi, r14
.scan:
    movzx eax, byte [rsi]
    test eax, eax
    jz .raw
    cmp eax, 32
    jb .escaped
    cmp eax, 127
    je .escaped
    inc rsi
    jmp .scan
.escaped:
    mov r14, r15
.raw:
    mov rdi, [rbx+Offer.text]
    mov rsi, r14
    ccall g_string_append
    mov rdi, r15
    ccall g_free
    mov rax, [rbx+Offer.uris]
    cmp qword [rax+8], MAX_BYTES
    ja .discard
    mov rax, [rbx+Offer.gnome]
    cmp qword [rax+8], MAX_BYTES
    ja .discard
    inc r13d
    cmp r13d, [r12+PTR_LEN]
    jb .loop
    mov rdi, [rsp]
    ccall g_hash_table_unref
    lea rdi, [provide]
    lea rsi, [dispose]
    mov rdx, rbx
    lea rcx, [mime_table]
    mov r8d, n_offered
    ccall SDL_SetClipboardData
    test al, al
    jz .lost
    cmp qword [rbx+Offer.uris], 0
    je .failed
    mov [owned], rbx
    mov eax, 1
    jmp .out
.discard:
    mov rdi, [rsp]
    ccall g_hash_table_unref
.lost:
    mov rdi, rbx
    call dispose
.failed:
    xor eax, eax
.out:
    finish

; SDL_ClipboardDataCallback. Las cadenas se mantienen vivas hasta dispose.
func provide
    test rdx, rdx
    jz .none
    mov r12, rdx
    mov qword [r12], 0
    test rsi, rsi
    jz .none
    mov rbx, rdi
    cmp qword [rbx+Offer.uris], 0
    je .none
    mov r13, rsi
    lea r14, [mime_table]
    xor r15d, r15d
.find:
    mov rdi, r13
    mov rsi, [r14+r15*8]
    ccall strcmp
    test eax, eax
    jz .known
    inc r15d
    cmp r15d, n_offered
    jb .find
.none:
    xor eax, eax
    jmp .out
.known:
    cmp r15d, 2
    je .flag
    jb .get
    mov r15d, 2
.get:
    mov rax, [rbx+r15*8]           ; uris, gnome o text
    mov rdx, [rax+8]
    mov [r12], rdx
    mov rax, [rax]
    jmp .out
.flag:
    mov qword [r12], 1
    lea rax, [kde_copy]
    cmp dword [rbx+Offer.op], CLIP_COPY
    je .out
    lea rax, [kde_cut]
.out:
    finish

func dispose
    mov rbx, rdi
    cmp [owned], rbx
    jne .release
    mov qword [owned], 0
.release:
    xor r12d, r12d
.next:
    xor edi, edi
    xchg [rbx+r12*8], rdi
    test rdi, rdi
    jz .skip
    mov esi, 1
    ccall g_string_free
.skip:
    inc r12d
    cmp r12d, 3
    jb .next
    finish

; SDL llama a dispose al perder la propiedad, incluso si la aplicación
; copia texto posteriormente. Nunca borrar la oferta de otro proceso.
clipboard_close:
clipboard_clear_own:
    push rbx
    cmp qword [owned], 0
    je .out
    ccall SDL_PumpEvents
    cmp qword [owned], 0
    je .out
    ccall SDL_ClearClipboardData
.out:
    pop rbx
    ret

; GPtrArray *clipboard_read(int *op). -1 significa que sigue vigente nuestra
; oferta y el llamador debe conservar la instantánea original de inodos.
func clipboard_read
    test rdi, rdi
    jz .none
    mov r12, rdi
    mov dword [r12], 0
    ccall SDL_PumpEvents
    mov rax, [owned]
    test rax, rax
    jz .external
    mov eax, [rax+Offer.op]
    mov [r12], eax
    mov rax, -1
    jmp .out
.external:
    ; Descubrir formatos sin llamar a HasClipboardData, que en X11 puede
    ; solicitar al propietario la transferencia completa dos veces.
    mov qword [rsp], 0
    mov rdi, rsp
    ccall SDL_GetClipboardMimeTypes
    test rax, rax
    jz .none
    mov r13, rax
    xor ebx, ebx
    xor r14d, r14d
    cmp qword [rsp], 1024
    ja .free_types
.type:
    cmp r14, [rsp]
    jae .free_types
    mov r15, [r13+r14*8]
    test r15, r15
    jz .free_types
%macro recognize 2
    mov rdi, r15
    lea rsi, [%1]
    ccall strcmp
    test eax, eax
    jnz %%skip
    or ebx, %2
    jmp .next
%%skip:
%endmacro
    recognize mime_uri,   1
    recognize mime_gnome, 2
    recognize mime_cut,   4
    recognize mime_kde,   8
.next:
    inc r14
    jmp .type
.free_types:
    mov rdi, r13
    ccall SDL_free
    test ebx, 11
    jz .none
    mov r15d, CLIP_COPY
    xor r13d, r13d
    test ebx, 2
    jz .uri
    lea rdi, [mime_gnome]
    lea rsi, [rsp+8]
    call read_paths
    test rax, rax
    jz .none
    mov r13, rax
    mov r15d, [rsp+8]
.uri:
    ; KDE puede comunicar una ruta virtual (desktop:/...) junto a su
    ; equivalente local. Preferimos siempre el MIME local text/uri-list.
    test ebx, 1
    jnz .standard
    test ebx, 8
    jz .flag
    lea rdi, [mime_kde]
    jmp .fetch
.standard:
    lea rdi, [mime_uri]
.fetch:
    xor esi, esi
    call read_paths
    test rax, rax
    jz .reject
    test r13, r13
    jnz .compare
    mov r13, rax
    jmp .flag
.compare:
    mov rdi, r13
    mov rsi, rax
    call same_paths
    test eax, eax
    jz .reject
.flag:
    test ebx, 4
    jz .success
    lea rdi, [mime_cut]
    mov rsi, rsp
    ccall SDL_GetClipboardData
    test rax, rax
    jz .reject
    mov r14d, -1
    cmp qword [rsp], 1
    jne .bad_flag
    movzx r14d, byte [rax]
    sub r14d, '0'
.bad_flag:
    mov rdi, rax
    ccall SDL_free
    cmp r14d, 1
    ja .reject
    add r14d, CLIP_COPY
    test ebx, 2
    jz .kde
    cmp r15d, r14d                 ; dos órdenes contradictorias
    jne .reject
.kde:
    mov r15d, r14d
    cmp r14d, CLIP_CUT
    jne .success
    ; En KDE el marcador de corte llega en una petición separada.
    ; Verificar la lista otra vez antes de aceptar un traslado externo.
    test ebx, 9
    jz .success
    lea rdi, [mime_uri]
    test ebx, 1
    jnz .verify
    lea rdi, [mime_kde]
.verify:
    xor esi, esi
    call read_paths
    test rax, rax
    jz .reject
    mov rdi, r13
    mov rsi, rax
    call same_paths
    test eax, eax
    jz .reject
.success:
    test r13, r13
    jz .none
    mov [r12], r15d
    mov rax, r13
    jmp .out
.reject:
    test r13, r13
    jz .none
    mov rdi, r13
    ccall g_ptr_array_unref
.none:
    xor eax, eax
.out:
    finish

; Compara dos GPtrArray; consume la segunda referencia.
func same_paths
    mov rbx, rdi
    mov r12, rsi
    mov eax, [rbx+PTR_LEN]
    cmp eax, [r12+PTR_LEN]
    jne .different
    xor r13d, r13d
.loop:
    mov rdi, [rbx]
    mov rdi, [rdi+r13*8]
    mov rsi, [r12]
    mov rsi, [rsi+r13*8]
    ccall strcmp
    test eax, eax
    jnz .different
    inc r13d
    cmp r13d, [rbx+PTR_LEN]
    jb .loop
    mov ebx, 1
    jmp .done
.different:
    xor ebx, ebx
.done:
    mov rdi, r12
    ccall g_ptr_array_unref
    mov eax, ebx
    finish

; read_paths(mime, op_gnome_o_NULL).
func read_paths
    mov rbx, rsi
    mov rsi, rsp
    ccall SDL_GetClipboardData
    test rax, rax
    jz .out
    mov r12, rax
    mov rdi, rax
    mov rsi, [rsp]
    mov rdx, rbx
    call parse
    mov rbx, rax
    mov rdi, r12
    ccall SDL_free
    mov rax, rbx
.out:
    finish

; GPtrArray *clipboard_parse_uris(const void *data, size_t bytes).
; Devuelve cadenas propias g_free y el array se libera con g_ptr_array_unref.
; El contenido se separa ANTES de desescapar, por lo que %0A dentro de un
; nombre no se puede convertir en un elemento de archivo adicional.
clipboard_parse_uris:
    xor edx, edx
func parse
    test rdi, rdi
    jz .invalid
    lea rax, [rsi-1]
    cmp rax, MAX_BYTES
    jae .invalid
    mov rbx, rdi
    mov r12, rsi
    mov [rsp], rdx
    mov rdx, rsi
    xor esi, esi
    ccall memchr
    test rax, rax
    jnz .invalid
    mov rdi, rbx
    mov rsi, r12
    ccall g_strndup
    mov [rsp+8], rax
    mov rbx, rax
    mov rdi, [g_free wrt ..got]
    ccall g_ptr_array_new_with_free_func
    mov r12, rax
    call path_set
    mov r13, rax
.next:
    cmp byte [rbx], 0
    je .end
    mov rdi, rbx
    mov esi, 10
    ccall strchr
    test rax, rax
    jz .tail
    lea r14, [rax+1]
    cmp rax, rbx
    je .bad
    cmp byte [rax-1], 13
    jne .terminate
    dec rax
.terminate:
    mov byte [rax], 0
    jmp .line
.tail:
    xor r14d, r14d
.line:
    cmp byte [rbx], 0
    je .bad
    cmp qword [rsp], 0
    je .path
    mov rdi, rbx
    lea rsi, [gnome_cut]
    ccall strcmp
    test eax, eax
    mov eax, CLIP_CUT
    jz .op
    mov rdi, rbx
    lea rsi, [gnome_copy]
    ccall strcmp
    test eax, eax
    jnz .bad
    mov eax, CLIP_COPY
.op:
    mov rdx, [rsp]
    mov [rdx], eax
    mov qword [rsp], 0
    jmp .advance
.path:
    cmp byte [rbx], '#'
    je .advance                   ; comentario text/uri-list
    cmp dword [r12+PTR_LEN], MAX_ENTRIES
    jae .bad
    mov rdi, rbx
    call decode
    test rax, rax
    jz .bad
    mov r15, rax
    mov rdi, rax
    mov rsi, r13
    call add_unique
    test eax, eax
    jz .bad_entry
    mov rdi, r12
    mov rsi, r15
    ccall g_ptr_array_add
.advance:
    mov rbx, r14
    test rbx, rbx
    jnz .next
.end:
    cmp dword [r12+PTR_LEN], 0
    jne .free
    jmp .bad
.bad_entry:
    mov rdi, r15
    ccall g_free
.bad:
    mov rdi, r12
    ccall g_ptr_array_unref
    xor r12d, r12d
.free:
    mov rdi, r13
    ccall g_hash_table_unref
    mov rdi, [rsp+8]
    ccall g_free
    mov rax, r12
    jmp .out
.invalid:
    xor eax, eax
.out:
    finish

; Exclusivamente archivos locales. Las autoridades remotas, parámetros,
; fragmentos y caracteres de control crudos nunca se descartan en silencio.
func decode
    mov rbx, rdi
    lea rsi, [prefix_local]
    mov edx, 8
    ccall g_ascii_strncasecmp
    test eax, eax
    jnz .host
    add rbx, 7
    jmp .start
.host:
    mov rdi, rbx
    lea rsi, [prefix_host]
    mov edx, 17
    ccall g_ascii_strncasecmp
    test eax, eax
    jnz .bad
    add rbx, 16
.start:
    xor ecx, ecx
.scan:
    movzx eax, byte [rbx+rcx]
    test al, al
    jz .decode
    cmp al, 32
    jbe .bad
    cmp al, 127
    je .bad
    cmp al, '?'
    je .bad
    cmp al, '#'
    je .bad
    cmp al, 92
    je .bad
    inc ecx
    cmp ecx, MAX_PATH*3+1
    ja .bad
    jmp .scan
.decode:
    ; Se aceptan URI y nombres internacionales UTF-8. Los bytes nativos
    ; fuera de UTF-8 se tienen que representar con escapes %XX.
    mov rdi, rbx
    mov rsi, rcx
    xor edx, edx
    ccall g_utf8_validate
    test eax, eax
    jz .bad
    mov rdi, rbx
    lea rsi, [bad_escape]          ; prohíbe %2F, %00 y escapes mal formados
    ccall g_uri_unescape_string
    test rax, rax
    jz .out
    mov rbx, rax
    mov rdi, rax
    ccall strlen
    cmp rax, 1
    jbe .return
    cmp byte [rbx+rax-1], '/'
    jne .return
    mov byte [rbx+rax-1], 0        ; slash final opcional en carpetas
.return:
    mov rax, rbx
    jmp .out
.bad:
    xor eax, eax
.out:
    finish

path_set:
    mov rdi, [g_str_hash wrt ..got]
    mov rsi, [g_str_equal wrt ..got]
    extern g_hash_table_new
    jmp g_hash_table_new wrt ..plt

; La tabla toma claves prestadas. No se normalizan '..' ni componentes
; vacíos y nunca se sigue un enlace para decidir si una URI es aceptable.
add_unique:
    test rdi, rdi
    jz .bad
    cmp byte [rdi], '/'
    jne .bad
    lea rdx, [rdi+1]
    mov rcx, rdx
.scan:
    movzx eax, byte [rcx]
    test al, al
    jz .component
    cmp al, '/'
    je .component
    inc rcx
    mov rax, rcx
    sub rax, rdi
    cmp rax, MAX_PATH
    ja .bad
    jmp .scan
.component:
    mov r8, rcx
    sub r8, rdx
    jz .bad
    cmp r8, 255
    ja .bad
    cmp r8, 2
    ja .ok
    cmp byte [rdx], '.'
    jne .ok
    cmp r8, 1
    je .bad
    cmp byte [rdx+1], '.'
    je .bad
.ok:
    test al, al
    jz .add
    inc rcx
    mov rdx, rcx
    jmp .scan
.add:
    xchg rdi, rsi
    extern g_hash_table_add
    jmp g_hash_table_add wrt ..plt
.bad:
    xor eax, eax
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
