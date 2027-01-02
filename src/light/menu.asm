; Faro · menús y ayuda. La misma tabla define orden, dibujo y activación.
; Evita conservar punteros al modelo cuando una notificación cambia la carpeta.
%include "light.inc"
global menu_kind, popup_menu, menu_draw, menu_close, menu_key, menu_click, menu_motion
global language_menu
extern win_w, win_h, sort_kind, descending, hidden, inspecting, side_w
extern favorite_active, selection_count, rect, icon, text, dispatch, queue_update
extern items, item_count, cursor_index, split_active, tab_count
extern viewer_mode, gallery_mode, text_width

%define PAD 7
%define ROW_H 36
%define MENU_W 326
%define HELP_W 690
%define HELP_H 458
%define GUIDE_W 84

struc Row
    .cmd:    resd 1
    .line:   resd 1
    .name:   resq 1
    .keys:   resq 1
    .pic:    resq 1
endstruc

struc Page
    .name:     resq 1
    .left:     resq 1
    .right:    resq 1
    .hints:    resq 1
    .pic:      resq 1
    .line1:    resq 1
    .line2:    resq 1
endstruc

section .rodata
check_pic:   db "ui-check",0
close_pic:   db "ui-close",0
msg unfavorite, "Quitar de favoritos"
msg last_tab, "Cerrar ventana"
msg new_panel, "Abrir segundo panel"
msg leave_gallery, "Salir de la galería"
msg help_title, "Atajos"
msg help_close, "Esc"

; Nombre y atajo se traducen al dibujar; el pictograma es una clave fija.
%macro row 4-5 0
[section tr_strings progbits alloc noexec nowrite align=1]
%%name: db %2,0
%ifnidn %3,""
%%keys: db %3,0
%endif
section .rodata
%ifidn %3,""
%%keys: db 0
%endif
%%pic:  db %4,0
section .data.rel.ro
    dd %1, %5
    dq %%name, %%keys, %%pic
%endmacro

; Cada idioma aparece con su propio nombre, que no se traduce, y a la
; derecha con el nombre que recibe en el idioma activo.
%macro language 3
section .rodata
%%name: db %2,0
%%none: db 0
[section tr_strings progbits alloc noexec nowrite align=1]
%%keys: db %3,0
section .data.rel.ro
    dd LANG_BASE+%1, 0
    dq %%name, %%keys, %%none
%endmacro

section .data.rel.ro
align 8
new_rows:
    row 1, "Nueva carpeta", "Ctrl+Mayús+N", "ui-folder"
    row 2, "Nuevo archivo", "Ctrl+N", "ui-file"
    row NEW_TAB, "Nueva pestaña", "Ctrl+T", "ui-tab"
    row 7, "Pegar", "Ctrl+V", "ui-paste", 1
    row CODE_HERE, "Abrir con Code", "", "ui-code", 1
    row TERM_HERE, "Abrir terminal aquí", "", "ui-terminal"
    row GALLERY_HERE, "Ver imágenes", "Ctrl+G", "ui-pictures"
    row SHOW_HIDDEN, "Mostrar ocultos", "Ctrl+H", "ui-eye", 1
    row REFRESH, "Actualizar", "F5", "ui-refresh"
new_n equ ($-new_rows)/Row_size
sort_rows:
    row SORT_NAME, "Nombre", "", ""
    row SORT_DATE, "Fecha de modificación", "", ""
    row SORT_SIZE, "Tamaño", "", ""
    row SORT_ZA, "Descendente", "", "", 1
sort_n equ ($-sort_rows)/Row_size
more_rows:
    row NEW_TAB, "Nueva pestaña", "Ctrl+T", "ui-tab"
    row CLOSE_TAB, "Cerrar pestaña", "Ctrl+W", "ui-tab-close"
    row SPLIT, "Vista dividida", "F3", "ui-split", 1
    row OTHER_PANE, "Cambiar de panel", "F6", "ui-other"
    row RECURSIVE, "Buscar en subcarpetas", "Ctrl+Mayús+F", "ui-recursive", 1
    row UNDO, "Deshacer", "Ctrl+Z", "ui-undo"
    row REFRESH, "Actualizar", "F5", "ui-refresh"
    row FAVORITE, "Añadir a favoritos", "Ctrl+D", "ui-star"
    row SHOW_HIDDEN, "Mostrar ocultos", "Ctrl+H", "ui-eye", 1
    row SIDEBAR, "Panel lateral", "F9", "ui-panel"
    row INSPECT, "Detalles", "F4", "ui-inspect"
    row APPEARANCE, "Apariencia", "Ctrl+,", "ui-appearance"
    row LANG_MENU, "Idioma", "", "ui-language"
    row HELP, "Atajos y gestos", "F1", "ui-info", 1
    row QUIT, "Salir", "Ctrl+Q", "ui-close"
more_n equ ($-more_rows)/Row_size
item_rows:
    row OPEN, "Abrir", "Intro", "ui-right"
    row TAB_ITEM, "Abrir en otra pestaña", "Clic central", "ui-tab"
    row REVEAL_ITEM, "Abrir ubicación", "", "ui-folder"
    row ADD_SHORTCUT, "Agregar a accesos directos", "", "ui-shortcut"
    row CODE_ITEM, "Abrir con Code", "", "ui-code", 1
    row TERM_ITEM, "Abrir terminal aquí", "", "ui-terminal"
    row GALLERY_ITEM, "Ver imágenes", "", "ui-pictures"
    row OPEN_EXTERNAL, "Abrir con otra aplicación", "", "ui-forward"
    row 4, "Copiar", "Ctrl+C", "ui-copy", 1
    row 5, "Cortar", "Ctrl+X", "ui-cut"
    row 7, "Pegar", "Ctrl+V", "ui-paste"
    row 8, "Copiar ruta", "Ctrl+Mayús+C", "ui-clipboard"
    row 3, "Cambiar nombre", "F2", "ui-rename", 1
    row INSPECT, "Detalles", "F4", "ui-inspect"
    row 6, "Mover a la papelera", "Supr", "ui-trash", 1
item_n equ ($-item_rows)/Row_size
disk_mount_rows:
    row DISK_MOUNT, "Montar", "", "ui-drive"
    row DISK_REPAIR, "Reparar", "", "ui-undo"
disk_mount_n equ ($-disk_mount_rows)/Row_size
disk_unmount_rows:
    row DISK_UNMOUNT, "Desmontar", "", "ui-drive"
    row DISK_REPAIR, "Reparar", "", "ui-undo"
disk_unmount_n equ ($-disk_unmount_rows)/Row_size
; Mismo orden que los códigos de i18n.asm.
language_rows:
    language 0, "English", "Inglés"
    language 1, "中文", "Chino"
    language 2, "हिन्दी", "Hindi"
    language 3, "Español", "Español"
    language 4, "العربية", "Árabe"
    language 5, "Français", "Francés"
    language 6, "বাংলা", "Bengalí"
    language 7, "Português", "Portugués"
    language 8, "Русский", "Ruso"
    language 9, "Bahasa Indonesia", "Indonesio"
language_n equ ($-language_rows)/Row_size
%if language_n != LANGUAGES
    %error "El menú Idioma debe tener una fila por idioma."
%endif
; Primero los menús de archivos, después las dos variantes de disco.
tables:
    dq new_rows, new_n, sort_rows, sort_n, more_rows, more_n, item_rows, item_n
    dq disk_mount_rows, disk_mount_n, disk_unmount_rows, disk_unmount_n

; Un tercer argumento da contexto a una tecla cuyo nombre coincide con otro
; texto, como Inicio, que también es la carpeta personal (ver tr).
%macro hint 2-3
[section tr_strings progbits alloc noexec nowrite align=1]
%%name: db %1,0
%if %0 == 3
%%keys: db %2,0,4,%3,0
%else
%%keys: db %2,0
%endif
section .data.rel.ro
    dq %%name, %%keys
%endmacro

; Los dos grupos de una página tienen el mismo número de filas, con un
; consejo al pie para los gestos que no se explican mediante una tecla.
navigation:
    hint "Abrir", "Intro"
    hint "Editar ruta", "Ctrl+L"
    hint "Filtrar esta carpeta", "Ctrl+F"
    hint "Buscar en subcarpetas", "Ctrl+Mayús+F"
    hint "Ir a los resultados", "Tab o ↓"
    hint "Atrás y adelante", "Alt+← / →"
    hint "Subir un nivel", "Alt+↑"
    hint "Ir al inicio", "Alt+Inicio"
    hint "Actualizar", "F5"

    hint "Nueva pestaña", "Ctrl+T"
    hint "Cerrar pestaña", "Ctrl+W"
    hint "Pestaña siguiente", "Ctrl+Tab"
    hint "Pestaña anterior", "Ctrl+Mayús+Tab"
    hint "Abrir en otra pestaña", "Clic central"
    hint "Vista dividida", "F3"
    hint "Cambiar de panel", "F6"
    hint "Alternar favorito", "Ctrl+D"
    hint "Salir de Faro", "Ctrl+Q"
files:
    hint "Nueva carpeta", "Ctrl+Mayús+N"
    hint "Nuevo archivo", "Ctrl+N"
    hint "Cambiar nombre", "F2"
    hint "Mover a la papelera", "Supr"
    hint "Deshacer", "Ctrl+Z"
    hint "Cancelar operación", "Esc"
    hint "Seleccionar todo", "Ctrl+A"
    hint "Quitar selección", "Ctrl+Mayús+A"
    hint "Menú contextual", "Clic derecho"

    hint "Copiar", "Ctrl+C"
    hint "Cortar", "Ctrl+X"
    hint "Pegar", "Ctrl+V"
    hint "Copiar ruta", "Ctrl+Mayús+C"
    hint "Alternar selección", "Ctrl+clic"
    hint "Elegir un intervalo", "Mayús+clic"
    hint "Recorrer los archivos", "Flechas"
    hint "Primer elemento", "Inicio", "tecla"
    hint "Último elemento", "Fin", "tecla"
appearance:
    hint "Apariencia", "Ctrl+,"
    hint "Vista de iconos", "Ctrl+1"
    hint "Vista de lista", "Ctrl+2"
    hint "Vista de imágenes", "Ctrl+3"
    hint "Tamaño de iconos", "Ctrl + (+) / (−)"
    hint "Tamaño original", "Ctrl+0"
    hint "Mostrar ocultos", "Ctrl+H"
    hint "Panel lateral", "F9"
    hint "Detalles", "F4"

    hint "Control siguiente", "Tab"
    hint "Control anterior", "Mayús+Tab"
    hint "Activar un control", "Intro o espacio"
    hint "Página anterior", "Re Pág"
    hint "Página siguiente", "Av Pág"
    hint "Recorrer un menú", "↑ / ↓"
    hint "Abrir esta guía", "F1"
    hint "Cambiar de sección", "← / →"
    hint "Cerrar la guía", "Esc"
images:
    hint "Vista previa", "Espacio"
    hint "Abrir en el visor", "Intro"
    hint "Anterior o siguiente", "← / →"
    hint "Primera o última", "Inicio / Fin"
    hint "Ajustar o tamaño real", "0 / 1"
    hint "Acercar o alejar", "+ / −"
    hint "Girar", "R / Mayús+R"
    hint "Pantalla completa", "F o F11"
    hint "Volver a la carpeta", "Esc"

    hint "Abrir o cerrar la galería", "Ctrl+G"
    hint "Galería de una carpeta", "Clic derecho"
    hint "Menos subcarpetas", "Alt+−"
    hint "Más subcarpetas", "Alt++"
    hint "Filtrar por nombre o ruta", "Ctrl+F"
    hint "Miniaturas más grandes", "Ctrl+rueda"
    hint "Marcar sin vista previa", "Ctrl+Espacio"
    hint "Mover a la papelera", "Supr"
    hint "Salir de la galería", "Esc"

; Cada atajo ocupa dos punteros. Revisar los tamaños evita terminar una
; columna leyendo los atajos de la siguiente página.
HINT_COUNT equ (files-navigation)/(16*2)
%if (files-navigation) != (16*2*HINT_COUNT) || \
    (appearance-files) != (files-navigation) || (images-appearance) != (files-navigation) || \
    ($-images) != (files-navigation)
    %error "Las páginas de atajos requieren dos columnas del mismo tamaño."
%endif

%macro page 7
[section tr_strings progbits alloc noexec nowrite align=1]
%%name:  db %1,0
%%left:  db %2,0
%%right: db %3,0
%%line1: db %6,0
%%line2: db %7,0
section .rodata
%%pic:   db %5,0
section .data.rel.ro
    dq %%name, %%left, %%right, %4, %%pic, %%line1, %%line2
%endmacro
pages:
    page "Explorar", "CARPETAS Y BÚSQUEDA", "PESTAÑAS Y PANELES", navigation, "ui-recursive", \
        "Ctrl+F filtra la carpeta actual. Ctrl+Mayús+F también busca en sus subcarpetas.", \
        "Puedes omitir las tildes. Por ejemplo, «musica» encuentra «Música»."
    page "Archivos", "OPERACIONES", "PORTAPAPELES Y SELECCIÓN", files, "ui-transfer", \
        "Arrastra archivos al otro panel o desde otra aplicación para copiarlos.", \
        "Arrastra desde un hueco para seleccionar. Usa Ctrl para sumar elementos."
    page "Vista", "ASPECTO Y PANELES", "CONTROLES Y AYUDA", appearance, "ui-appearance", \
        "Elige color y densidad en Apariencia. Ajusta los iconos con Ctrl y la rueda.", \
        "Para ordenar la carpeta, pulsa Nombre, Fecha o Tamaño."
    page "Imágenes", "VISOR", "GALERÍA", images, "ui-pictures", \
        "El botón Imágenes, junto a Iconos y Lista, reúne también las subcarpetas.", \
        "El control Subcarpetas de la barra fija cuántos niveles se recorren."
PAGE_COUNT equ ($-pages)/Page_size

section .bss
alignb 8
rows:       resq 1
menu_kind:  resd 1
row_count:  resd 1
focus:      resd 1
help_page:  resd 1
origin_x:   resd 1
origin_y:   resd 1
box_x:      resd 1
box_y:      resd 1
box_w:      resd 1
box_h:      resd 1
row_h:      resd 1

section .text
; Recalcular para que el clic y el dibujo coincidan tras redimensionar.
; Conserva edi,esi.
geometry:
    mov eax,[win_w]
    sub eax,16
    mov ecx,[win_h]
    sub ecx,16
    cmp dword [menu_kind],HELP
    je .help
    mov edx,MENU_W
    cmp eax,edx
    cmovg eax,edx
    mov [box_w],eax
    mov r8d,[win_w]
    sub r8d,eax
    sub r8d,8
    cmp r8d,[origin_x]
    cmovg r8d,[origin_x]
    mov edx,8
    cmp r8d,edx
    cmovl r8d,edx
    mov [box_x],r8d
    ; En Más caben todas las acciones debajo de la barra incluso en
    ; 640 × 420. La altura de fila va de 24 a 32 píxeles lógicos.
    mov r9d,ROW_H
    cmp dword [menu_kind],MENU_MORE
    jne .rows
    mov r9d,32
    sub ecx,54
.rows:
    lea eax,[rcx-PAD*2]
    cdq
    idiv dword [row_count]
    cmp eax,r9d
    cmovg eax,r9d
    mov edx,1
    cmp eax,edx
    cmovl eax,edx
    mov [row_h],eax
    imul eax,[row_count]
    add eax,PAD*2
    mov [box_h],eax
    mov r8d,[win_h]
    sub r8d,eax
    sub r8d,8
    cmp r8d,[origin_y]
    cmovg r8d,[origin_y]
    mov edx,8
    cmp r8d,edx
    cmovl r8d,edx
    mov [box_y],r8d
    ret
.help:
    mov edx,HELP_W
    cmp eax,edx
    cmovg eax,edx
    mov [box_w],eax
    mov edx,[win_w]
    sub edx,eax
    sar edx,1
    mov [box_x],edx
    mov edx,HELP_H
    cmp ecx,edx
    cmovg ecx,edx
    mov [box_h],ecx
    mov edx,[win_h]
    sub edx,ecx
    sar edx,1
    mov [box_y],edx
    ret

; Índice en eax -> comando en eax, o 0 si no se puede activar.
command:
    cmp eax,[row_count]
    jae .no
    imul eax,Row_size
    add rax,[rows]
    mov eax,[rax+Row.cmd]
    cmp dword [menu_kind],MENU_ITEM
    je .item
    ; La galería solo muestra imágenes: crear allí no dejaría nada visible.
    cmp dword [gallery_mode],0
    je .ok
    cmp eax,1
    je .no
    cmp eax,2
    je .no
    jmp .ok
.item:
    ; Dentro del visor la imagen ya está abierta y Detalles quedaría debajo.
    cmp dword [viewer_mode],0
    je .browsing
    cmp eax,OPEN
    je .no
    cmp eax,INSPECT
    je .no
    cmp eax,REVEAL_ITEM
    je .no
.browsing:
    cmp eax,7
    je .ok
    cmp eax,REVEAL_ITEM
    je .located
    cmp eax,TERM_ITEM
    je .folder
    cmp eax,TAB_ITEM
    je .folder
    cmp eax,GALLERY_ITEM
    je .folder
    cmp eax,OPEN_EXTERNAL
    je .file
    cmp dword [selection_count],1
    je .ok
    jb .no
    cmp eax,OPEN
    je .no
    cmp eax,3
    jne .ok
    jmp .no
.folder:
    xor r9d,r9d
    jmp .single
.located:
    mov r9d,2
    jmp .single
.file:
    mov r9d,1
.single:
    ; El foco puede haberse movido con Ctrl sin cambiar la selección. En
    ; ese caso buscamos la selección real, sin retenerla entre fotogramas.
    cmp dword [selection_count],1
    jne .no
    mov rdx,[items]
    test rdx,rdx
    jz .no
    mov ecx,[cursor_index]
    cmp ecx,[item_count]
    jae .scan
    mov r8,[rdx+rcx*8]
    cmp dword [r8+Item.selected],0
    jne .type
.scan:
    xor ecx,ecx
.next:
    cmp ecx,[item_count]
    jae .no
    mov r8,[rdx+rcx*8]
    inc ecx
    cmp dword [r8+Item.selected],0
    je .next
.type:
    cmp r9d,2
    je .place
    cmp dword [r8+Item.dir],0
    je .plain
    test r9d,r9d                    ; 0: se pedía una carpeta
    jz .ok
    jmp .no
.plain:
    test r9d,r9d
    jnz .ok
    jmp .no
.place:
    ; Cualquier imagen de la galería, que así se ve en su carpeta; un
    ; resultado de búsqueda, cuyo nombre lleva la subcarpeta, o un enlace.
    cmp dword [gallery_mode],0
    jne .ok
    mov ecx,[r8+Item.mode]
    and ecx,0xf000
    cmp ecx,0xa000
    je .ok
    mov rcx,[r8+Item.name]
.slash:
    mov dl,[rcx]
    test dl,dl
    jz .no
    inc rcx
    cmp dl,'/'
    jne .slash
    jmp .ok
.no:
    xor eax,eax
.ok:
    ret

; Busca la fila disponible más cercana, con retorno al extremo opuesto.
; edi = dirección 1/-1. Una selección vacía no puede bloquear la navegación.
func advance
    mov ebx,[focus]
    mov r12d,[row_count]
.next:
    add ebx,edi
    cmp ebx,[row_count]
    jb .check
    xor ebx,ebx
    test edi,edi
    jns .check
    mov ebx,[row_count]
    dec ebx
.check:
    mov eax,ebx
    call command
    test eax,eax
    jnz .accept
    dec r12d
    jnz .next
    mov ebx,-1
.accept:
    mov [focus],ebx
    call queue_update
    finish

popup_menu:
    cmp edi,HELP
    je .help
    cmp edi,MENU_LANG
    je .language
    mov eax,edi
    sub eax,MENU_NEW
    cmp eax,MENU_ITEM-MENU_NEW
    jbe .table
    lea eax,[rdi-MENU_DISK_MOUNT]
    cmp eax,MENU_DISK_MOUNTED-MENU_DISK_MOUNT
    ja menu_close
    add eax,MENU_ITEM-MENU_NEW+1
.table:
    mov [menu_kind],edi
    mov [origin_x],esi
    mov [origin_y],edx
    lea rcx,[tables]
    shl eax,4
    mov rdx,[rcx+rax]
    mov [rows],rdx
    mov edx,[rcx+rax+8]
    mov [row_count],edx
    mov dword [focus],-1
    cmp edi,MENU_SORT
    jne .first
    mov edx,[sort_kind]
    cmp edx,2
    ja .first
    dec edx
    mov [focus],edx
.first:
    mov edi,1
    jmp advance
.help:
    mov [menu_kind],edi
    mov dword [help_page],0
    mov dword [focus],-1
    mov dword [row_count],0
    jmp queue_update
.language:
    ; El foco empieza en el idioma activo.
    mov [menu_kind],edi
    mov [origin_x],esi
    mov [origin_y],edx
    lea rax,[language_rows]
    mov [rows],rax
    mov dword [row_count],language_n
    mov eax,[i18n_index]
    dec eax
    mov [focus],eax
    jmp .first

; Se abre desde la fila Idioma del menú Más, en el mismo sitio.
language_menu:
    mov edi,MENU_LANG
    mov esi,[origin_x]
    mov edx,[origin_y]
    jmp popup_menu

menu_close:
    mov dword [menu_kind],0
    mov dword [row_count],0
    mov dword [focus],-1
    jmp queue_update

func activate
    call command
    call shortcut
    finish

; También se usa al activar un atajo sin dejar un menú sobre la nueva vista.
func shortcut
    mov ebx,eax
    call menu_close
    test ebx,ebx
    jz .done
    mov edi,ebx
    call dispatch
.done:
    finish

menu_key:
    cmp dword [menu_kind],0
    je .ignore
    cmp edi,27                     ; Esc
    je menu_close
    cmp edi,0x4000003a             ; F1
    je .help
    test esi,MOD_CTRL
    jnz .ctrl
    cmp edi,13                     ; Intro
    je .choose
    cmp edi,0x40000058             ; Intro numérico
    je .choose
    cmp edi,32
    je .choose
    cmp dword [menu_kind],HELP
    je .guide
    mov eax,SPLIT
    cmp edi,0x4000003c             ; F3
    je shortcut
    mov eax,OTHER_PANE
    cmp edi,0x4000003f             ; F6
    je shortcut
    cmp edi,0x4000004a             ; Inicio
    je .home
    cmp edi,0x4000004d             ; Fin
    je .end
    cmp edi,0x40000052             ; Arriba
    je .prev
    cmp edi,0x40000051             ; Abajo
    je .next
    cmp edi,9                      ; Tab / Mayús+Tab
    jne .ignore
    test esi,MOD_SHIFT
    jnz .prev
.next:
    mov edi,1
    jmp advance
.prev:
    mov edi,-1
    jmp advance
.home:
    mov dword [focus],-1
    jmp .next
.end:
    mov dword [focus],0
    jmp .prev
.choose:
    mov eax,[focus]
    jmp activate
.help:
    cmp dword [menu_kind],HELP
    je menu_close
    mov edi,HELP
    jmp popup_menu
.guide:
    mov eax,[help_page]
    cmp edi,0x4000004f             ; Derecha
    je .forward
    cmp edi,0x40000050             ; Izquierda
    je .back
    cmp edi,9
    jne .ignore
    test esi,MOD_SHIFT
    jnz .back
.forward:
    inc eax
    cmp eax,PAGE_COUNT
    jb select_page
    xor eax,eax
    jmp select_page
.back:
    dec eax
    jns select_page
    mov eax,PAGE_COUNT-1
    jmp select_page
.ctrl:
    mov eax,QUIT
    cmp edi,'q'
    je shortcut
    mov eax,CLOSE_TAB
    cmp edi,'w'
    je shortcut
    mov eax,NEW_TAB
    cmp edi,'t'
    je shortcut
    cmp edi,9
    jne .commands
    mov eax,NEXT_TAB
    mov edx,PREV_TAB
    test esi,MOD_SHIFT
    cmovnz eax,edx
    jmp shortcut
.commands:
    cmp dword [menu_kind],HELP
    je .ignore
    mov eax,APPEARANCE
    cmp edi,','
    je shortcut
    mov eax,UNDO
    cmp edi,'z'
    je shortcut
    mov eax,RECURSIVE
    cmp edi,'f'
    jne .ignore
    test esi,MOD_SHIFT
    jnz shortcut
.ignore:
    ret

select_page:
    mov [help_page],eax
    mov dword [focus],-1
    jmp queue_update

; Devuelve índice, -1 fuera del menú o -2 sobre el cuerpo de la ayuda.
func hit_row
    call geometry
    sub edi,[box_x]
    sub esi,[box_y]
    cmp edi,[box_w]
    jae .outside
    cmp esi,[box_h]
    jae .outside
    cmp dword [menu_kind],HELP
    je .help
    sub edi,PAD
    mov edx,[box_w]
    sub edx,PAD*2
    cmp edi,edx
    jae .outside
    mov eax,esi
    sub eax,PAD
    js .outside
    xor edx,edx
    div dword [row_h]
    cmp eax,[row_count]
    jb .done
.outside:
    mov eax,-1
    jmp .done
.help:
    mov eax,-2
    sub esi,12
    cmp esi,36
    jae .done
    mov edx,[box_w]
    sub edx,82
    cmp edi,edx
    jl .page
    xor eax,eax
    jmp .done
.page:
    mov edx,[box_w]
    sub edx,GUIDE_W*PAGE_COUNT
    sar edx,1
    sub edi,edx
    cmp edi,GUIDE_W*PAGE_COUNT
    jae .done
    mov eax,edi
    xor edx,edx
    mov ecx,GUIDE_W
    div ecx
    inc eax                         ; Las secciones de la guía empiezan en 1.
.done:
    finish

func menu_click
    cmp dword [menu_kind],0
    je .done
    call hit_row
    cmp eax,-2
    je .done
    cmp dword [menu_kind],HELP
    jne .action
    test eax,eax
    jle .action
    dec eax
    call select_page
    jmp .done
.action:
    call activate                   ; el exterior no propaga el clic
.done:
    finish

func menu_motion
    cmp dword [menu_kind],0
    je .done
    call hit_row
    cmp dword [menu_kind],HELP
    je .change
    mov ebx,eax
    call command
    test eax,eax
    mov eax,-1
    cmovnz eax,ebx
.change:
    cmp [focus],eax
    je .done
    mov [focus],eax
    call queue_update
.done:
    finish

; Marca de verificación en ajustes activos, independiente del foco.
checked:
    lea edx,[rax-LANG_BASE]
    cmp edx,LANGUAGES
    jae .sort
    cmp edx,[i18n_index]
    sete al
    movzx eax,al
    ret
.sort:
    cmp eax,SORT_NAME
    jb .toggle
    cmp eax,SORT_SIZE
    ja .toggle
    sub eax,SORT_NAME
    cmp eax,[sort_kind]
    sete al
    movzx eax,al
    ret
.toggle:
    xor edx,edx
    cmp eax,SORT_ZA
    cmove edx,[descending]
    cmp eax,SHOW_HIDDEN
    cmove edx,[hidden]
    cmp eax,SIDEBAR
    cmove edx,[side_w]
    cmp eax,INSPECT
    cmove edx,[inspecting]
    cmp eax,FAVORITE
    cmove edx,[favorite_active]
    cmp eax,SPLIT
    cmove edx,[split_active]
    mov eax,edx
    ret

; Panel con sombra, borde y relleno. Los componentes usan píxeles lógicos.
%macro layer 6
    lea edi,[r12+%1]
    lea esi,[r13+%2]
    lea edx,[r14+%3]
    mov ecx,[box_h]
    add ecx,%4
    mov r8d,%5
    mov r9d,%6
    call rect
%endmacro

func menu_draw
    cmp dword [menu_kind],0
    je .done
    call geometry
    mov r12d,[box_x]
    mov r13d,[box_y]
    mov r14d,[box_w]
    layer -2,3,4,3,0x0b1017,14
    layer 0,0,0,0,0x3d5166,12
    layer 1,1,-2,-2,PANEL,11
    cmp dword [menu_kind],HELP
    je .help
    mov rbx,[rows]
    add r13d,PAD
    xor r15d,r15d
.row:
    cmp dword [rbx+Row.line],0
    je .focus
    lea edi,[r12+16]
    mov esi,r13d
    lea edx,[r14-32]
    mov ecx,1
    mov r8d,LINE
    xor r9d,r9d
    call rect
.focus:
    cmp r15d,[focus]
    jne .label
    lea edi,[r12+PAD]
    lea esi,[r13+1]
    lea edx,[r14-PAD*2]
    mov ecx,[row_h]
    sub ecx,2
    mov r8d,SELECTED
    mov r9d,7
    call rect
    lea edi,[r12+PAD]
    lea esi,[r13+9]
    mov edx,3
    mov ecx,[row_h]
    sub ecx,18
    mov r8d,ACCENT
    mov r9d,1
    call rect
.label:
    mov eax,r15d
    call command
    mov r8d,0x8091a4
    mov rcx,[rbx+Row.pic]
    test eax,eax
    jz .icon
    mov r8d,INK
    cmp eax,6
    jne .check
    mov r8d,ALERT
.check:
    call checked
    test eax,eax
    jz .icon
    lea rcx,[check_pic]
    mov r8d,ACCENT
.icon:
    mov [rsp],r8d
    mov esi,[row_h]
    shr esi,1
    lea esi,[r13+rsi-9]
    mov [rsp+4],esi
    cmp byte [rcx],0
    je .name
    lea edi,[r12+18]
    mov edx,18
    call icon
.name:
    ; El nombre ocupa lo que deja el atajo, medido ya traducido.
    mov rdi,[rbx+Row.keys]
    mov esi,12
    call text_width
    mov ecx,150
    cmp eax,ecx
    cmova eax,ecx
    mov [rsp+8],eax
    lea edx,[r14-64]
    test eax,eax
    jz .normal
    sub edx,eax
    sub edx,14
.normal:
    lea edi,[r12+46]
    mov esi,[rsp+4]
    mov rcx,[rbx+Row.name]
    cmp dword [rbx+Row.cmd],OTHER_PANE
    jne .tab
    cmp dword [split_active],0
    jne .print
    lea rcx,[new_panel]
    jmp .print
.tab:
    cmp dword [rbx+Row.cmd],CLOSE_TAB
    jne .favorite
    cmp dword [tab_count],1
    ja .print
    lea rcx,[last_tab]
    jmp .print
.favorite:
    cmp dword [rbx+Row.cmd],FAVORITE
    jne .gallery
    cmp dword [favorite_active],0
    je .print
    lea rcx,[unfavorite]
    jmp .print
.gallery:
    cmp dword [rbx+Row.cmd],GALLERY_HERE
    jne .print
    cmp dword [gallery_mode],0
    je .print
    lea rcx,[leave_gallery]
.print:
    mov r8d,[rsp]
    mov r9d,14
    call text
    mov edx,[rsp+8]
    test edx,edx
    jz .advance
    lea edi,[r12+r14-18]
    sub edi,edx
    mov esi,[rsp+4]
    inc esi
    mov rcx,[rbx+Row.keys]
    mov r8d,MUTED
    mov r9d,12|RIGHT_ALIGN
    call text
.advance:
    add rbx,Row_size
    add r13d,[row_h]
    inc r15d
    cmp r15d,[row_count]
    jb .row
    jmp .done
.help:
    call draw_help
.done:
    finish

; Las secciones de la guía comparten la geometría y el foco. Se
; activan con el ratón, las flechas o Tab en ambas direcciones.
func draw_help_tabs
    mov eax,[box_w]
    sub eax,GUIDE_W*PAGE_COUNT
    sar eax,1
    add r12d,eax
    mov edi,r12d
    lea esi,[r13+12]
    mov edx,GUIDE_W*PAGE_COUNT
    mov ecx,36
    mov r8d,BG
    mov r9d,9
    call rect
    lea rbx,[pages]
    xor r15d,r15d
.tab:
    mov r14d,MUTED
    mov r8d,HOVER
    lea eax,[r15+1]
    cmp r15d,[help_page]
    jne .over
    mov r8d,SELECTED
    mov r14d,ACCENT
    jmp .mark
.over:
    cmp eax,[focus]
    jne .title
    mov r14d,INK
.mark:
    lea edi,[r12+3]
    lea esi,[r13+15]
    mov edx,GUIDE_W-6
    mov ecx,30
    mov r9d,7
    call rect
.title:
    mov edi,r12d
    lea esi,[r13+21]
    mov edx,GUIDE_W
    mov rcx,[rbx+Page.name]
    mov r8d,r14d
    mov r9d,13|BOLD|CENTER
    call text
    add r12d,GUIDE_W
    add rbx,Page_size
    inc r15d
    cmp r15d,PAGE_COUNT
    jb .tab
    finish

; r12, r13, r14 contienen x, y y ancho. La misma geometría se usa para
; todos los grupos. En el mínimo de ventana cada atajo dispone de 27 px.
func draw_help
    ; El título ocupa el hueco hasta las pestañas centradas.
    lea edx,[r14-GUIDE_W*PAGE_COUNT]
    sar edx,1
    sub edx,36
    mov eax,106
    cmp edx,eax
    cmovl edx,eax
    lea edi,[r12+24]
    lea esi,[r13+16]
    lea rcx,[help_title]
    mov r8d,INK
    mov r9d,21|BOLD
    call text
    call draw_help_tabs
    lea edi,[r12+r14-82]
    lea esi,[r13+13]
    mov edx,66
    mov ecx,32
    mov r8d,BG
    cmp dword [focus],0
    jne .bg
    mov r8d,SELECTED
.bg:
    mov r9d,8
    call rect
    lea edi,[r12+r14-72]
    lea esi,[r13+21]
    mov edx,28
    lea rcx,[help_close]
    mov r8d,INK
    mov r9d,13
    call text
    lea edi,[r12+r14-42]
    lea esi,[r13+20]
    mov edx,18
    lea rcx,[close_pic]
    call icon

    ; Pie común. Dos líneas breves explican dónde usar las acciones.
    imul ebx,[help_page],Page_size
    lea rax,[pages]
    add rbx,rax
    add r13d,[box_h]
    lea edi,[r12+24]
    lea esi,[r13-67]
    lea edx,[r14-48]
    mov ecx,1
    mov r8d,LINE
    xor r9d,r9d
    call rect
    lea edi,[r12+24]
    lea esi,[r13-46]
    mov edx,22
    mov rcx,[rbx+Page.pic]
    call icon
    lea edi,[r12+58]
    lea esi,[r13-54]
    lea edx,[r14-80]
    mov rcx,[rbx+Page.line1]
    mov r8d,INK
    mov r9d,13
    call text
    lea edi,[r12+58]
    lea esi,[r13-33]
    lea edx,[r14-80]
    mov rcx,[rbx+Page.line2]
    mov r8d,MUTED
    mov r9d,13
    call text

    shr r14d,1
    lea edi,[r12+r14]
    mov esi,[box_y]
    add esi,64
    mov edx,1
    mov ecx,[box_h]
    sub ecx,147
    mov r8d,LINE
    xor r9d,r9d
    call rect
    mov eax,[box_h]
    sub eax,161
    mov edx,HINT_COUNT
    cmp eax,edx
    cmovl eax,edx
    xor edx,edx
    mov ecx,HINT_COUNT
    div ecx
    mov [rsp],eax
    mov rcx,[rbx+Page.hints]
    lea rax,[rbx+Page.left]
    mov [rsp+16],rax
    mov dword [rsp+24],2
    mov rbx,rcx
.column:
    lea edi,[r12+24]
    mov esi,[box_y]
    add esi,64
    lea edx,[r14-46]
    mov rax,[rsp+16]
    mov rcx,[rax]
    mov r8d,ACCENT
    mov r9d,12|BOLD
    call text
    mov r13d,[box_y]
    add r13d,91
    mov r15d,HINT_COUNT
.hint:
    lea edi,[r12+24]
    mov esi,r13d
    lea edx,[r14-155]
    mov rcx,[rbx]
    mov r8d,INK
    mov r9d,14
    call text
    lea edi,[r12+r14-130]
    lea esi,[r13+1]
    mov edx,106
    mov rcx,[rbx+8]
    mov r8d,MUTED
    mov r9d,12|BOLD|RIGHT_ALIGN
    call text
    add rbx,16
    add r13d,[rsp]
    dec r15d
    jnz .hint
    add r12d,r14d
    add qword [rsp+16],8
    dec dword [rsp+24]
    jnz .column
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
