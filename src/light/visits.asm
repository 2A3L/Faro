; Faro · registro privado por usuario. El hilo principal es dueño de la
; conexión y de la instantánea. SQLite arbitra entre ventanas/procesos.
%include "light.inc"
global visits_record, visits_refresh, visits_set_paused, visits_set_cap
global visits_clear, visits_discard, visits_release
global visits_rows, visits_count, visits_total, visits_paused, visits_cap, visits_stored

%define ROW 100
%define DONE 101
%define DEFAULT_CAP 50000
%define MAX_CAP 1000000
%define MAX_PATH 4095
%define VISIT_SIZE 24

section .rodata
app: db 'faro',0
file: db 'visits.sqlite3',0
; La clave de aplicación distingue un perfil reciente de otra base SQLite.
check_sql:
    db 'SELECT application_id=1178686038 OR (application_id=0 AND NOT EXISTS'
    db '(SELECT 1 FROM sqlite_schema)) FROM pragma_application_id',0
journal_sql: db 'PRAGMA journal_mode=WAL',0
schema:
    db 'PRAGMA trusted_schema=OFF; PRAGMA synchronous=NORMAL;'
    db 'PRAGMA secure_delete=ON; PRAGMA cache_size=-1024; PRAGMA wal_autocheckpoint=256;'
    db 'BEGIN IMMEDIATE;'
    db 'CREATE TABLE IF NOT EXISTS prefs(id INTEGER PRIMARY KEY CHECK(id=1),'
    db 'paused INTEGER NOT NULL CHECK(paused IN (0,1)),'
    db 'cap INTEGER NOT NULL CHECK(cap BETWEEN 1 AND 1000000),'
    db 'n INTEGER NOT NULL CHECK(n>=0));'
    db 'INSERT OR IGNORE INTO prefs VALUES(1,0,50000,0);'
    db 'CREATE TABLE IF NOT EXISTS visits(id INTEGER PRIMARY KEY,'
    db "path BLOB NOT NULL CHECK(typeof(path)='blob' AND length(path) BETWEEN 1 AND 4095"
    db " AND substr(path,1,1)=X'2F' AND instr(path,X'00')=0),"
    db "at INTEGER NOT NULL CHECK(typeof(at)='integer'));"
    db 'CREATE INDEX IF NOT EXISTS visits_at ON visits(at);'
    ; Un contador y la primera clave del árbol bastan para expulsar la
    ; visita más antigua aunque haya huecos. No recorrer 50.000 filas.
    db 'CREATE TRIGGER IF NOT EXISTS visits_pop AFTER DELETE ON visits BEGIN '
    db 'UPDATE prefs SET n=n-1; END;'
    db 'CREATE TRIGGER IF NOT EXISTS visits_push AFTER INSERT ON visits BEGIN '
    db 'UPDATE prefs SET n=n+1;'
    db 'DELETE FROM visits WHERE id=CASE WHEN (SELECT n>cap FROM prefs)'
    db ' THEN (SELECT min(id) FROM visits) END; END;'
    db 'PRAGMA application_id=1178686038; COMMIT;',0
insert_sql: db "INSERT INTO visits(path,at) SELECT ?1,unixepoch() FROM prefs WHERE id=1 AND paused=0",0
prefs_sql: db 'SELECT paused,cap,n FROM prefs WHERE id=1',0
weekly:
    db 'SELECT path,count(*),max(at) FROM visits WHERE at>unixepoch()-604800 AND at<=unixepoch() '
    db 'GROUP BY path ORDER BY 2 DESC,3 DESC,1',0
overall: db 'SELECT path,count(*),max(at) FROM visits GROUP BY path ORDER BY 2 DESC,3 DESC,1',0
; Con un único max(), SQLite toma at de la fila con ese id, incluso si el reloj retrocede.
recent: db 'SELECT path,count(*),at FROM visits GROUP BY path ORDER BY max(id) DESC',0
history: db 'SELECT path,1,at FROM visits ORDER BY id DESC',0
pause_sql: db 'UPDATE prefs SET paused=?1 WHERE id=1',0
cap_sql: db 'UPDATE prefs SET cap=?1 WHERE id=1',0
trim_sql:
    db 'DELETE FROM visits WHERE id <= (SELECT id FROM visits ORDER BY id DESC'
    db ' LIMIT 1 OFFSET (SELECT cap FROM prefs))',0
clear_sql: db 'DELETE FROM visits',0
checkpoint: db 'PRAGMA wal_checkpoint(TRUNCATE)',0
begin_sql: db 'BEGIN',0
write_sql: db 'BEGIN IMMEDIATE',0
abort_sql: db 'ROLLBACK',0
commit_sql: db 'COMMIT',0

section .data
visits_cap: dd DEFAULT_CAP
section .bss
alignb 8
db_handle: resq 1
insert_stmt: resq 1
prefs_stmt: resq 1
strings: resq 1
visits_rows: resq 1        ; struct { char *ruta; int64_t veces, ultima_utc; }
visits_count: resd 1       ; filas de la instantánea
visits_total: resd 1       ; visitas incluidas en ella
visits_stored: resd 1      ; entradas de la base
visits_paused: resd 1

section .text
; Abrir solo directorio propio 0700 y archivo normal privado sin enlaces
; adicionales. O_EXCL evita abrir ficheros especiales, FIFO o enlaces.
func private_path
    sub rsp, 144
    ccall g_get_user_state_dir
    mov rbx, rax
    cmp byte [rbx], '/'
    jne .fail
    mov rdi, rbx
    mov esi, 0700o
    ccall g_mkdir_with_parents
    test eax, eax
    jnz .fail
    mov rdi, rbx
    lea rsi, [app]
    xor edx, edx
    xor eax, eax
    ccall g_build_filename
    mov r12, rax
    mov rdi, rax
    mov esi, 0700o
    ccall mkdir
    mov rdi, r12
    mov rsi, rsp
    ccall lstat
    test eax, eax
    jnz .invalid
    ccall geteuid
    cmp [rsp+28], eax
    jne .invalid
    mov eax, [rsp+24]
    and eax, 0xf03f
    cmp eax, 0x4000
    jne .invalid
    mov rdi, r12
    lea rsi, [file]
    xor edx, edx
    xor eax, eax
    ccall g_build_filename
    mov rdi, r12
    mov r12, rax
    ccall g_free
    mov rdi, r12
    mov esi, 0xa00c2       ; RDWR | NOFOLLOW | CLOEXEC | CREAT | EXCL
    mov edx, 0600o
    xor eax, eax
    ccall open
    test eax, eax
    js .check
    mov edi, eax
    ccall close
.check:
    mov rdi, r12
    mov rsi, rsp
    ccall lstat
    test eax, eax
    jnz .invalid
    ccall geteuid
    cmp [rsp+28], eax
    jne .invalid
    cmp qword [rsp+16], 1
    jne .invalid
    mov eax, [rsp+24]
    and eax, 0xf03f
    cmp eax, 0x8000
    jne .invalid
    mov rax, r12
    jmp .out
.invalid:
    mov rdi, r12
    ccall g_free
.fail:
    xor eax, eax
.out:
    add rsp, 144
    finish

; exec_sql(sql) devuelve el código de SQLite. Nunca interpolar una ruta.
exec_sql:
    mov rsi, rdi
    mov rdi, [db_handle]
    xor edx, edx
    xor ecx, ecx
    xor r8d, r8d
    extern sqlite3_exec
    jmp sqlite3_exec wrt ..plt

func prepare
    mov rsi, rdi
    mov rdi, [db_handle]
    mov edx, -1
    mov rcx, rsp
    xor r8d, r8d
    ccall sqlite3_prepare_v2
    test eax, eax
    jnz .bad
    mov rax, [rsp]
    jmp .out
.bad:
    xor eax, eax
.out:
    finish

func close_db
    xor edi, edi
    xchg rdi, [insert_stmt]
    ccall sqlite3_finalize
    xor edi, edi
    xchg rdi, [prefs_stmt]
    ccall sqlite3_finalize
    xor edi, edi
    xchg rdi, [db_handle]
    ccall sqlite3_close
    finish

func ensure_db
    mov rdi, [db_handle]
    test rdi, rdi
    jz .open
    xor esi, esi
    mov edx, 20             ; SQLITE_FCNTL_HAS_MOVED
    mov rcx, rsp
    ccall sqlite3_file_control
    test eax, eax
    jnz .close
    cmp dword [rsp], 0
    je .ready
.close:
    call close_db
.open:
    call private_path
    test rax, rax
    jz .fail
    mov rbx, rax
    mov rdi, rax
    lea rsi, [db_handle]
    mov edx, 0x01000002     ; SQLITE_OPEN_NOFOLLOW | READWRITE
    xor ecx, ecx
    ccall sqlite3_open_v2
    mov r12d, eax
    mov rdi, rbx
    ccall g_free
    test r12d, r12d
    jnz .error
    mov rdi, [db_handle]
    mov esi, 150
    ccall sqlite3_busy_timeout
    lea rdi, [check_sql]
    call prepare
    test rax, rax
    jz .error
    mov rbx, rax
    mov rdi, rax
    ccall sqlite3_step
    xor r12d, r12d
    cmp eax, ROW
    jne .checked
    mov rdi, rbx
    xor esi, esi
    ccall sqlite3_column_int
    mov r12d, eax
.checked:
    mov rdi, rbx
    ccall sqlite3_finalize
    test r12d, r12d
    jz .error
    ; Al estrenar un perfil dos conexiones pueden intentar cambiar a
    ; WAL juntas. SQLite rechaza esa promoción de bloqueo con SQLITE_BUSY
    ; inmediato para evitar interbloqueo, incluso con busy_timeout.
    mov r13d, 4
.journal:
    lea rdi, [journal_sql]
    call exec_sql
    test eax, eax
    jz .setup
    cmp eax, 5
    jne .error
    dec r13d
    jz .error
    mov edi, 5000
    ccall usleep
    jmp .journal
.setup:
    lea rdi, [schema]
    call exec_sql
    test eax, eax
    jnz .error
    lea rdi, [insert_sql]
    call prepare
    mov [insert_stmt], rax
    test rax, rax
    jz .error
    lea rdi, [prefs_sql]
    call prepare
    mov [prefs_stmt], rax
    test rax, rax
    jz .error
.ready:
    mov eax, 1
    jmp .out
.error:
    call close_db
.fail:
    xor eax, eax
.out:
    finish

func read_prefs
    mov rbx, [prefs_stmt]
    mov rdi, rbx
    ccall sqlite3_step
    xor r12d, r12d
    cmp eax, ROW
    jne .reset
    mov rdi, rbx
    xor esi, esi
    ccall sqlite3_column_int
    mov [visits_paused], eax
    mov rdi, rbx
    mov esi, 1
    ccall sqlite3_column_int
    mov [visits_cap], eax
    dec eax
    cmp eax, MAX_CAP
    jae .reset
    mov rdi, rbx
    mov esi, 2
    ccall sqlite3_column_int
    cmp eax, [visits_cap]
    ja .reset
    mov [visits_stored], eax
    inc r12d
.reset:
    mov rdi, rbx
    ccall sqlite3_reset
    mov eax, r12d
    finish

; La decisión de pausa y la escritura constituyen una sola sentencia.
func visits_record
    mov rbx, rdi
    test rdi, rdi
    jz .fail
    cmp byte [rdi], '/'
    jne .fail
    ccall strlen
    cmp rax, MAX_PATH
    ja .fail
    mov r12d, eax
    call ensure_db
    test eax, eax
    jz .fail
    mov rdi, [insert_stmt]
    mov esi, 1
    mov rdx, rbx
    mov ecx, r12d
    xor r8d, r8d            ; SQLITE_STATIC hasta clear_bindings
    ccall sqlite3_bind_blob
    test eax, eax
    jnz .fail
    mov rdi, [insert_stmt]
    ccall sqlite3_step
    mov ebx, eax
    mov rdi, [insert_stmt]
    ccall sqlite3_reset
    mov rdi, [insert_stmt]
    ccall sqlite3_clear_bindings
    cmp ebx, DONE
    jne .fail
    call read_prefs
    jmp .out
.fail:
    xor eax, eax
.out:
    finish

visits_set_paused:
    cmp edi, 1
    ja invalid_arg
    lea rsi, [pause_sql]
    jmp change
visits_set_cap:
    lea eax, [rdi-1]
    cmp eax, MAX_CAP
    jae invalid_arg
    lea rsi, [cap_sql]
    jmp change
invalid_arg:
    xor eax, eax
    ret
visits_clear:
    xor esi, esi

; La reducción de capacidad y la poda se confirman de forma indivisible.
func change
    mov ebx, edi
    mov r12, rsi
    call ensure_db
    test eax, eax
    jz .fail
    lea rdi, [write_sql]
    call exec_sql
    test eax, eax
    jnz .fail
    lea rdi, [clear_sql]
    test r12, r12
    jz .modify
    mov rdi, r12
    call prepare
    test rax, rax
    jz .abort
    mov r13, rax
    mov rdi, rax
    mov esi, 1
    mov edx, ebx
    ccall sqlite3_bind_int
    test eax, eax
    jnz .final
    mov rdi, r13
    ccall sqlite3_step
.final:
    mov ebx, eax
    mov rdi, r13
    ccall sqlite3_finalize
    cmp ebx, DONE
    jne .abort
    lea rdi, [pause_sql]
    cmp r12, rdi
    je .commit
    lea rdi, [trim_sql]
.modify:
    call exec_sql
    test eax, eax
    jnz .abort
.commit:
    call read_prefs
    test eax, eax
    jz .abort
    lea rdi, [commit_sql]
    call exec_sql
    test eax, eax
    jnz .abort
    test r12, r12
    jnz .success
    lea rdi, [checkpoint]
    call exec_sql
.success:
    mov eax, 1
    jmp .out
.abort:
    lea rdi, [abort_sql]
    call exec_sql
.fail:
    xor eax, eax
.out:
    finish

func visits_discard
    mov dword [visits_count], 0
    mov dword [visits_total], 0
    xor edi, edi
    xchg rdi, [visits_rows]
    ccall g_free
    xor edi, edi
    xchg rdi, [strings]
    test rdi, rdi
    jz .out
    ccall g_string_chunk_free
.out:
    finish

func visits_release
    call visits_discard
    call close_db
    finish

; 0 frecuencias de los últimos siete días, 1 todas, 2 eventos, 3 recientes. Se lee
; en una sola instantánea incluso si otro proceso añade o quita entradas.
func visits_refresh
    mov ebx, edi
    call visits_discard
    cmp ebx, VISIT_RECENT
    ja .fail
    call ensure_db
    test eax, eax
    jz .fail
    lea rdi, [begin_sql]
    call exec_sql
    test eax, eax
    jnz .fail
    call read_prefs
    test eax, eax
    jz .abort
    mov edi, [visits_stored]
    test edi, edi
    jz .commit
    imul edi, VISIT_SIZE
    ccall g_try_malloc
    test rax, rax
    jz .abort
    mov [visits_rows], rax
    mov r12, rax
    mov edi, 4096
    ccall g_string_chunk_new
    mov [strings], rax
    lea rdi, [weekly]
    test ebx, ebx
    jz .prepare
    lea rdi, [overall]
    cmp ebx, 1
    je .prepare
    lea rdi, [recent]
    cmp ebx, VISIT_RECENT
    je .prepare
    lea rdi, [history]
.prepare:
    call prepare
    test rax, rax
    jz .abort
    mov rbx, rax
.next:
    mov rdi, rbx
    ccall sqlite3_step
    cmp eax, DONE
    je .final
    cmp eax, ROW
    jne .bad
    mov eax, [visits_count]
    cmp eax, [visits_stored]
    jae .bad
    mov rdi, rbx
    xor esi, esi
    ccall sqlite3_column_text
    mov r13, rax
    test rax, rax
    jz .bad
    cmp byte [rax], '/'
    jne .bad
    mov rdi, rbx
    xor esi, esi
    ccall sqlite3_column_bytes
    cmp eax, MAX_PATH
    ja .bad
    mov r14d, eax
    mov rdi, r13
    ccall strlen
    cmp rax, r14
    jne .bad
    ; Compartir la ruta de una misma carpeta entre todas sus visitas.
    mov rdi, [strings]
    mov rsi, r13
    ccall g_string_chunk_insert_const
    mov [r12], rax
    mov rdi, rbx
    mov esi, 1
    ccall sqlite3_column_int64
    mov [r12+8], rax
    add [visits_total], eax
    mov rdi, rbx
    mov esi, 2
    ccall sqlite3_column_int64
    mov [r12+16], rax
    add r12, VISIT_SIZE
    inc dword [visits_count]
    jmp .next
.final:
    mov rdi, rbx
    ccall sqlite3_finalize
    test eax, eax
    jnz .abort
.commit:
    lea rdi, [commit_sql]
    call exec_sql
    test eax, eax
    jnz .abort
    mov eax, 1
    jmp .out
.bad:
    mov rdi, rbx
    ccall sqlite3_finalize
.abort:
    lea rdi, [abort_sql]
    call exec_sql
.fail:
    call visits_discard
    xor eax, eax
.out:
    finish

section .note.GNU-stack noalloc noexec nowrite progbits
