; Convención System V AMD64. En cada llamada externa RSP queda alineado a
; 16 bytes. Se reservan 40 bytes para temporales o argumentos en la pila.
%macro func 1
%1:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 40
%endmacro

%macro finish 0
    add rsp, 40
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret
%endmacro

; Texto visible: msg etiqueta, "texto". Todos quedan juntos en tr_strings y
; el cliente ligero los traduce por su dirección al dibujarlos (i18n.asm).
%macro msg 2+
[section tr_strings progbits alloc noexec nowrite align=1]
%1: db %2,0
__SECT__
%endmacro

%macro ccall 1
    extern %1
    call %1 wrt ..plt
%endmacro

; (instancia, nombre de señal, callback, dato opcional)
%macro connect 3-4 0
    mov rdi, %1
    lea rsi, [sig_%2]
    lea rdx, [%3]
    mov rcx, %4
    xor r8d, r8d
    xor r9d, r9d
    ccall g_signal_connect_data
%endmacro

%macro visible 2
    mov rdi, [w_%1]
    mov esi, %2
    ccall gtk_widget_set_visible
%endmacro

%macro sensitive 2
    mov rdi, [w_%1]
    mov esi, %2
    ccall gtk_widget_set_sensitive
%endmacro

%macro caption 2
    mov rdi, [w_%1]
    lea rsi, [%2]
    ccall gtk_label_set_text
%endmacro

%macro active 2
    mov rdi, [w_%1]
    mov esi, %2
    call set_active
%endmacro

; 1–9 son operaciones del módulo actions.asm.
%define OPEN        10
%define BACK        11
%define FORWARD     12
%define UP          13
%define ADDRESS     14
%define FILTER      15
%define SHOW_HIDDEN 16
%define REFRESH     17
%define SIDEBAR     18
%define INSPECT     19
%define GRID        20
%define LIST        21
%define UNSELECT    22
%define DISMISS     23
%define HELP        24
%define QUIT        25
%define SORT_NAME   26
%define SORT_DATE   27
%define SORT_SIZE   28
%define SORT_ZA     29
%define HOME        30
%define DESKTOP     31
%define DOWNLOADS   32
%define DOCUMENTS   33
%define PICTURES    34
%define MUSIC       35
%define VIDEOS      36
%define ROOT        37

; Una única lista de ID GtkBuilder genera nombres, punteros y enlaces.
; Las etiquetas w_* son referencias prestadas del builder.
%macro widget 1-2 0
    %defstr %%name %1
    section .rodata
    id_%1: db %%name,0
    section .bss
    alignb 8
    w_%1: resq 1
    section .data.rel.ro
    dq id_%1, w_%1, %2
%endmacro
%define FAVORITE    38
