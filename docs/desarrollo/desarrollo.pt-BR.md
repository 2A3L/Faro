[English](desarrollo.en.md) · [中文](desarrollo.zh-CN.md) · [हिन्दी](desarrollo.hi.md) · [Español](desarrollo.md) · [العربية](desarrollo.ar.md) · [Français](desarrollo.fr.md) · [বাংলা](desarrollo.bn.md) · **Português** · [Русский](desarrollo.ru.md) · [Bahasa Indonesia](desarrollo.id.md)

# Desenvolvimento

A interface GTK anterior, a integração com o KDE, os testes, as medições e um mapa do código. Para compilar e instalar o Faro, consulte o [README](../readme/README.pt-BR.md#compilar-e-instalar).

## Compatibilidade

O cliente leve desenha seus próprios controles. Permite usar teclado, texto UTF-8, seleção por arrasto e área de transferência de texto. Não fornece a árvore de acessibilidade AT-SPI dos widgets GTK. Para usuários de leitores de tela e para comparar as duas versões, a interface anterior é mantida como opção separada. Ela compartilha os favoritos e o motor de operações. O alvo normal de compilação e instalação só precisa das bibliotecas do cliente leve.

```sh
make gtk
./build/faro-gtk .
```

A variante anterior requer GTK 4.12 ou superior e `glib-compile-resources`. Em alguns diretórios grandes, sua grade pode começar no meio da listagem. A tecla Home a devolve ao começo. No cliente leve, a primeira linha é verificada antes de enviar essa tecla.

## Integração do Faro com o ambiente KDE

Os dois serviços são opcionais. Requerem Python 3, PyGObject e, para o seletor, GTK 3. A ponte abre pastas locais com o Faro. O seletor de arquivos é uma janela GTK independente com a paleta do Faro, compatível com o portal da área de trabalho. Não reutiliza a interface SDL do gerenciador.

### Instalação por usuário

1. Copiar `integration/filemanager1/faro-filemanager.py` e `portal/faro_chooser.py` para `~/.local/lib/faro/`, com permissão de execução.
2. Criar `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service` com `[D-BUS Service]`, `Name=org.freedesktop.FileManager1` e `Exec=` seguido do caminho absoluto para o primeiro script.
3. Criar outro arquivo `org.freedesktop.impl.portal.desktop.faro.service` com `Name=org.freedesktop.impl.portal.desktop.faro` e o caminho absoluto para o segundo script. Copiar `portal/faro.portal` para `~/.local/share/xdg-desktop-portal/portals/`.
4. Em `~/.config/xdg-desktop-portal/kde-portals.conf`, manter as preferências do arquivo de sistema e adicionar sob `[preferred]` `org.freedesktop.impl.portal.FileChooser=faro;kde;`.
5. Recarregar a configuração do D-Bus com `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig`, parar `plasma-dolphin.service` se ele detiver FileManager1 e reiniciar `xdg-desktop-portal.service`.

Para voltar ao comportamento do KDE, remover os dois arquivos de ativação de usuário e a linha FileChooser, encerrar os processos associados aos dois scripts, recarregar o D-Bus e reiniciar o portal. Manter os demais ajustes do usuário.

A ponte ShowItems abre a pasta que contém o item sem selecionar o item específico. ShowItemProperties e os caminhos remotos não estão implementados. O seletor ainda não se ancora à janela pai do Wayland.

### Teste isolado

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```

## Testes

`make test` valida o ELF, sua linkedição sem GTK nem Qt, o lançador e os testes do cliente leve. Requer Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`) e as dependências de compilação. As operações usam perfis e arquivos temporários. `make test-gtk` testa a interface anterior com suas dependências adicionais, incluindo PyGObject.

| Teste | O que observa |
| --- | --- |
| `tests/fs.py` | Colisões, árvores, links, arquivos esparsos, cancelamento, erros de `fsync`, limite de descritores e recuperação da lixeira. Os erros de disco são simulados com `strace`; sem ele esses casos são omitidos. |
| `tests/light_preview.py` | Pixels, proporções, rotação EXIF, UTF-8, invalidação, cache, fila de miniaturas e formatos sem leitor externo. |
| `tests/light_ui.py` | Janelas reais no Xvfb, primeiro item de 10.000, seleção, mudanças externas, histórico, favoritos, operações e filtros. |
| `tests/workspaces.py` | Abas, painéis, arrasto, colisões, foco de edição, busca simultânea e abertura de homônimos. |
| `tests/visits.py` e `tests/activity.py` | Persistência, capacidade, pausa, limpeza, acessos simultâneos e visitas reais em comparação com recargas. |
| `tests/typeahead.py` | Inicial, prefixos, teclado espanhol, edição, rolagem e separação de painéis. |
| `tests/shortcuts.py` | Links depois de reiniciar, duplo clique e clique do meio, colisões, nomes especiais, mudanças de pasta e preservação dos originais. |
| `tests/marquee.py` | Borda visível ao arrastar, conjunto copiado, cancelamento, roda e isolamento de painéis. |
| `tests/undo.py` | Identidades, recibos, substituições, mudanças em descendentes, novas tentativas e limites de histórico. |
| `tests/clipboard.py` e `tests/foreign_actions.py` | MIME de ambiente de trabalho, 9.000 caminhos, conteúdo alheio e transferência entre dois processos. |
| `tests/appearance.py` | Temas, densidade, zoom, configuração corrompida, reinício e cancelamento. |
| `tests/i18n.py` | O modelo coincide com os textos do executável; cada idioma traduz todos, com os mesmos marcadores de formato e nomes de teclas, e passa no `msgfmt --check`. Arquivo .desktop nos dez idiomas. |
| `tests/language.py` | Troca de idioma pelo menu, perfil salvo e reinício, retorno exato ao espanhol, recusa de links e conteúdos desconhecidos, e escolha por `LANG` e `LANGUAGE`. |
| `tests/context.py` | Code e Konsole pelo menu de um item e do fundo, caminhos literais, seleção múltipla e Lixeira local sem iniciar outros aplicativos. |
| `tests/volumes.py` | Menu de discos, permissões de montagem, desmontagem, verificação e confirmação do reparo com dispositivos simulados. |
| `tests/gallery.py` | Menu de pasta, filtro de imagens, limite de níveis, visualizador e lixeira em subpastas, Esc, Ctrl+G, término ao navegar e **Abrir local** a partir da galeria, da busca e de um link. |
| `tests/viewer.py` e `make test-visor` | Orientação EXIF, zoom em direção ao ponteiro, navegação, GIF animado, formatos isolados, links, lixeira, renomeação, tela cheia e pré-visualização. |
| `tests/open.py` | Associação de teste em uma sessão privada, caminhos exatos e conteúdo por SHA-256, incluindo espaços e sinais de porcentagem literais. |

### Medir o consumo e a resposta

[Faro em comparação com PCManFM, Thunar, Dolphin e rustyfiles](../rendimiento/comparativa.pt-BR.md) · [Comparação do Faro 0.2.1 e 0.2.2 com o Dolphin](../rendimiento/historial.pt-BR.md#faro-e-dolphin-no-mesmo-computador) · [Medições do Faro 0.2.1 e da migração](../rendimiento/historial.pt-BR.md#desempenho-do-faro--12-de-dezembro-de-2026).

É necessário o Tesseract com espanhol. `make bench` mede o cliente leve. Para comparar com o GTK e com sua variante sem GL/Vulkan, execute as duas compilações e alterne a ordem das seis rodadas.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

Para comparar com outros gerenciadores, `tests/bench_dolphin.py` mede a abertura de pastas e `tests/bench_imagenes.py` as miniaturas de 48 fotos, em comparação com o Dolphin ou com os gerenciadores que você indicar com `--app Nombre=ruta`. `make infografias` regenera os GIF de `docs/infografias` a partir dos números de `tools/infografias/datos.json`; precisa de `rsvg-convert` e `ffmpeg`.

`tests/bench_copia_ventana.py` mede a cópia a partir da janela de cada gerenciador, `tests/bench_uso.py` a rolagem, as abas, a pré-visualização, a busca e uma pasta que muda, e `tests/bench_copia.py` a cópia e a lixeira em comparação com `cp` e `gio`. `tests/bench_rustyfiles.py` compara a abertura e a cópia somente com o rustyfiles. Os resultados e como repeti-los estão no [comparativo](../rendimiento/comparativa.pt-BR.md#como-repetir).

Cada processo usa um perfil novo no Xvfb, a mesma janela de 1170 × 744 e pastas temporárias com 100 e 10.000 arquivos. O cronômetro distingue o primeiro nome visível do momento em que são vistos os dois primeiros nomes ordenados e o total exato. A calibração por OCR ocorre fora do intervalo. A memória RSS e a proporcional PSS vêm de `/proc/PID/smaps_rollup` do processo da janela. Em comparação com outros gerenciadores, também se somam os processos que cada um inicia, e os serviços que o ambiente de trabalho já teria em execução são iniciados antes do cronômetro ([método](../rendimiento/comparativa.pt-BR.md)). O teste deixa os caches do sistema intactos. Os resultados dependem das bibliotecas compartilhadas, do tamanho da janela e da carga do computador. O ambiente Wayland e o armazenamento a frio são avaliados separadamente.

## Código

- [visits.asm](../../src/light/visits.asm) armazena os eventos e gera as contagens de [Visitas](../../src/light/activity.inc).
- [typeahead.inc](../../src/light/typeahead.inc) salta para a próxima correspondência sobre os nomes já normalizados.
- [shortcuts.asm](../../src/light/shortcuts.asm) cria os links sem substituir arquivos existentes.
- [marquee.inc](../../src/light/marquee.inc) calcula e desenha a seleção retangular, com rolagem ao chegar às bordas e cancelamento com **Esc**.
- [workspaces.inc](../../src/light/workspaces.inc) coordena as abas e os painéis com o modelo e a visualização de cada local.
- [search.inc](../../src/light/search.inc) enumera subpastas e verifica a identidade de cada pai.
- [drop.inc](../../src/light/drop.inc), [drag_wl.asm](../../src/light/drag_wl.asm), [drag_x.asm](../../src/light/drag_x.asm) e [clipboard.asm](../../src/light/clipboard.asm) trocam arquivos com o ambiente de trabalho.
- [undo.asm](../../src/light/undo.asm) gerencia o histórico e [transfer.asm](../../src/light/transfer.asm) apresenta o progresso e os conflitos.
- [appearance.asm](../../src/light/appearance.asm) mantém os ajustes de aparência.
- [i18n.asm](../../src/light/i18n.asm) escolhe o idioma e traduz cada texto da interface com as tabelas que [tools/i18n](../../tools/i18n/) gera a partir de [i18n/](../../i18n/).
- [main.asm](../../src/light/main.asm), [wayland.asm](../../src/light/wayland.asm) e [window.inc](../../src/light/window.inc) gerenciam a janela, a troca de buffers e a entrega de eventos.
- [gallery.inc](../../src/light/gallery.inc) apresenta a galeria de imagens com seu limite de subpastas.
- [viewer.inc](../../src/light/viewer.inc) integra o visualizador à janela. [visor/](../../visor/src/) lê, redimensiona e desenha as imagens em Rust, e decodifica as miniaturas de JPEG, RAW, Targa e PNM.
- [paint.asm](../../src/light/paint.asm), [chrome.inc](../../src/light/chrome.inc), [pointer.inc](../../src/light/pointer.inc) e [views.asm](../../src/light/views.asm) desenham o gerenciador e gerenciam o foco.
- [model.asm](../../src/light/model.asm) enumera e vigia o diretório, processa os filtros Unicode e mantém a seleção por identidade.
- [nav_light.inc](../../src/light/nav_light.inc), [commands.inc](../../src/light/commands.inc), [editor.asm](../../src/light/editor.asm) e [menu.asm](../../src/light/menu.asm) implementam navegação, ações, edição e menus.
- [inspector.asm](../../src/light/inspector.asm) e [preview.asm](../../src/light/preview.asm) mostram os detalhes, o texto e as miniaturas.
- [actions.asm](../../src/light/actions.asm) prepara as operações executadas pelo [motor comum](../../src/fs.asm).
- [sidebar.asm](../../src/light/sidebar.asm) e [favorites.asm](../../src/light/favorites.asm) gerenciam os acessos rápidos, os discos e o espaço disponível.
- [disks.c](../../src/light/disks.c) coordena a [janela](../../src/light/disk_dialog.c) e as [operações de disco](../../src/light/disk_ops.c). Um `GTask` consulta o UDisks2 e verifica a identidade do dispositivo e o modo de montagem. O Polkit gerencia a autorização.
- [assets/icons](../../assets/icons) e [assets/ui](../../assets/ui) contêm os ícones originais. A interface GTK anterior mantém sua [descrição](../../assets/window.ui) e [estilo](../../assets/faro.css).
