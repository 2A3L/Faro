[English](README.en.md) · [中文](README.zh-CN.md) · [हिन्दी](README.hi.md) · [Español](README.md) · [العربية](README.ar.md) · [Français](README.fr.md) · [বাংলা](README.bn.md) · **Português** · [Русский](README.ru.md) · [Bahasa Indonesia](README.id.md)

# Faro 1.0.1

Gerenciador de arquivos para Linux x86-64, escrito em assembly NASM, com um visualizador de imagens em Rust no mesmo executável. Abre uma pasta de 10.000 arquivos em cerca de 70 ms e ocupa cerca de 20 MiB de memória. Tem abas, painel duplo, galeria de imagens com subpastas, visualizador integrado, busca em subpastas e desfazer.

A interface, o «cliente leve», usa SDL3 para a janela e a entrada, Cairo para o desenho e Pango para o texto. Funciona em Wayland nativo, por meio de memória compartilhada, e em X11 com uma superfície de CPU. O GIO cuida das associações de arquivos, dos volumes e da lixeira.

![Faro em números: executável de 4,9 MB, abre 10.000 arquivos em 73 ms, lê mais de 20 formatos de imagem e carrega 55 bibliotecas, contra 84 do PCManFM, 91 do Thunar e 273 do Dolphin](docs/infografias/resumen.gif)

**Conteúdo:** [Por que o Faro](#por-que-o-faro) · [O que você pode fazer](#o-que-você-pode-fazer) · [Formatos](#formatos) · [Consumo medido](#consumo-medido) · [Abrir](#abrir) · [Teclado e mouse](#teclado-e-mouse) · [Buscar e personalizar](#buscar-e-personalizar) · [Idiomas](#idiomas) · [Transferências e desfazer](#transferências-e-desfazer) · [Proteção dos dados](#proteção-dos-dados-e-limites) · [Compilar e instalar](#compilar-e-instalar) · [Testes](#testes) · [Documentação](#documentação) · [Código](#código)

## Por que o Faro

- **Abre as pastas rápido e gasta pouca memória.** Com 10.000 arquivos, mostrou o conteúdo em 73 ms, 4,4 vezes antes do PCManFM, o segundo dos quatro gerenciadores medidos, e ocupou 19 MiB, menos da metade do PCManFM. Os números estão [mais abaixo](#consumo-medido).
- **Faz miniaturas sem desperdício.** Cada miniatura de uma foto de 12 megapixels custa 28 ms de CPU, parecido com o Thunar (26 ms) e o Dolphin (29 ms); o PCManFM gasta 125 ms. Com suas 24 miniaturas à vista, o Faro ocupa 26,5 MiB em um único processo; os demais, com 48, de 40 a 119 MiB. Os JPEG são decodificados já reduzidos, sem passar pela foto inteira.
- **As imagens são vistas dentro do gerenciador.** Ele tem um visualizador e uma [galeria](#galeria-de-imagens) que reúne também as fotos das subpastas. Você pode apagar, copiar ou renomear sem sair deles. Lê mais de 20 formatos de imagem, inclusive RAW de câmera. Veja a [tabela de formatos](#formatos).
- **Isola os leitores dos formatos de maior risco.** PDF, vídeo, SVG, AVIF, HEIC, JPEG XL, PSD e JPEG 2000 são abertos com `ffmpeg` ou `pdftoppm` dentro do `bubblewrap`, um ambiente isolado do resto do sistema. Ali eles não têm rede, recebem apenas o arquivo e trabalham com limites de memória, CPU e tempo. O restante é lido por código Rust com limites de tamanho.
- **Não sobrescreve seus arquivos.** Uma cópia nunca substitui um arquivo que já existe. Desfazer verifica se o item continua sendo o mesmo antes de tocá-lo. A lixeira pede confirmação. Consulte [Proteção dos dados](#proteção-dos-dados-e-limites).
- **É um único executável de 4,9 MB** que não precisa de GTK, Qt nem das bibliotecas do KDE. Depois de aberto, tem 55 bibliotecas compartilhadas carregadas, contra 84 do PCManFM, 91 do Thunar e 273 do Dolphin.
- **Não sai do seu computador.** Não contém código de rede, telemetria nem contas. O histórico de [visitas](#visitas) é salvo na sua pasta pessoal e você pode pausá-lo ou apagá-lo.

**Limitações.** Só funciona em Linux x86-64. Não expõe seus controles aos leitores de tela (AT-SPI); para eles é mantida uma [interface GTK](#compatibilidade) separada. Não navega por recursos de rede (SMB, SFTP) nem dentro de arquivos compactados. Não salva miniaturas em disco. **Abrir terminal aqui** usa o Konsole.

## O que você pode fazer

- Navegar com abas (até oito) e dividir cada uma em dois painéis para copiar entre pastas. Consulte [Trabalhar com duas pastas](#trabalhar-com-duas-pastas).
- Ver as fotos no [visualizador](#ver-imagens), com zoom, rotação e tela cheia, ou todas juntas na [galeria](#galeria-de-imagens), com um limite de subpastas.
- Filtrar a pasta ou [buscar em subpastas](#buscar-e-personalizar) sem diferenciar maiúsculas nem acentos, e saltar para um arquivo digitando sua inicial.
- Copiar, mover, renomear e enviar para a lixeira, com progresso, cancelamento e [desfazer](#transferências-e-desfazer). Trocar arquivos com outros aplicativos por arrastar e soltar e pela área de transferência.
- Consultar onde você passa o tempo em [Visitas](#visitas) e [Recentes](#visitas), salvar [atalhos](#atalhos) e favoritos, e montar discos em **Computador**.
- Escolher tema claro ou escuro, quatro cores de destaque, três densidades e cinco tamanhos de ícones. Tudo também pode ser controlado pelo [teclado](#teclado-e-mouse).
- Usar o Faro em qualquer um dos dez [idiomas](#idiomas) mais falados do mundo. Ele inicia no idioma do sistema, que pode ser trocado pelo menu.

## Formatos

| Formato | No visualizador do Faro | Miniatura na pasta |
| --- | --- | --- |
| JPEG | Rust | Rust, decodificada já reduzida (de 1/2 a 1/8) |
| PNG, WebP | Rust, também WebP animado | GdkPixbuf, WebP somente estático |
| GIF animado, BMP, TIFF, ICO | Rust | FFmpeg isolado |
| QOI, DDS (DXT1, DXT3 e DXT5), HDR, OpenEXR | Rust. HDR e OpenEXR são recortados para a faixa visível, em sRGB | FFmpeg isolado |
| PNM: PBM, PGM, PPM e PAM | Rust | FFmpeg isolado; os `.pnm`, Rust |
| Targa | Rust | Rust |
| RAW de câmera: DNG, CR2, CR3, NEF, ARW, RAF, ORF, RW2, PEF e mais 17 extensões | A prévia JPEG que a câmera salva, lida em Rust. O Faro não revela o sensor | A menor prévia que preenche a célula, lida em Rust |
| SVG, SVGZ | librsvg em FFmpeg isolado, a 2048 px, com as fontes do sistema | Igual, a 256 px |
| AVIF, HEIC, HEIF, JPEG XL, PSD, JPEG 2000 | FFmpeg isolado | FFmpeg isolado |
| PDF | Aplicativo do sistema | Primeira página, com `pdftoppm` isolado |
| Vídeo: MP4, MOV, M4V, 3GP, MKV, WebM, AVI, OGV, MPEG, MTS, M2TS, FLV e WMV | Aplicativo do sistema | Primeiro quadro, com FFmpeg isolado |
| Texto | Aplicativo do sistema | Trecho de 12 linhas em **Detalhes** |

«Isolado» significa dentro do `bubblewrap`, sem rede e com limites de recursos. O visualizador aceita arquivos de até 256 MiB e 100 megapixels. As miniaturas, até 24 MiB e 36 megapixels; dos RAW são lidos apenas os primeiros 32 MiB. Fora desses limites, sem isolamento disponível ou sem o leitor instalado, é mostrado o ícone do tipo de arquivo. O visualizador não edita imagens.

## Consumo medido

![Abrir uma pasta de 10.000 arquivos: o Faro leva 73 ms, o PCManFM 322 ms, o Dolphin 420 ms e o Thunar 510 ms](docs/infografias/apertura.gif)

Faro 1.0, PCManFM 1.4.0, Thunar 4.20.10 e Dolphin 26.08.3 foram medidos no mesmo computador em 31 de dezembro de 2026, em um servidor X virtual (Xvfb), com perfis novos e uma janela de 1170 × 744. Os números são medianas de seis rodadas para abrir pastas e de cinco para as miniaturas. Cada gerenciador roda em seu próprio grupo de processos, e conta-se tudo o que é iniciado para ele, como os `kioworker` do Dolphin ou o `tumblerd` do Thunar. O método completo e o intervalo de cada rodada estão em [docs/comparativa.pt-BR.md](docs/comparativa.pt-BR.md).

**Abrir uma pasta.** Mede-se o tempo até ver os dois primeiros nomes e o total de arquivos, e a CPU gasta até esse momento. A memória é a PSS de todos os seus processos: a memória própria mais a parte que lhe cabe da compartilhada com outros programas.

| Arquivos | Medida | Faro | PCManFM | Thunar | Dolphin |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Visível | 54 ms | 139 ms | 206 ms | 392 ms |
| 100 | CPU ao abrir | 43 ms | 158 ms | 239 ms | 238 ms |
| 100 | Memória | 16,0 MiB | 38,5 MiB | 70,5 MiB | 88,6 MiB |
| 10.000 | Visível | 73 ms | 322 ms | 510 ms | 420 ms |
| 10.000 | CPU ao abrir | 66 ms | 372 ms | 652 ms | 597 ms |
| 10.000 | Memória | 19,0 MiB | 46,5 MiB | 102,2 MiB | 98,5 MiB |

Em repouso, o Faro gastou 1 ms de CPU a cada 1,5 s; os demais, quase sempre 0.

![Miniaturas de 48 fotos: o Faro gasta 28 ms de CPU por miniatura, com 24 à vista, 26,5 MiB e um processo; Thunar 26 ms com 74,3 MiB; Dolphin 29 ms com 118,7 MiB; PCManFM 125 ms com 39,8 MiB](docs/infografias/miniaturas.gif)

**Miniaturas de 48 fotos JPEG de 12 megapixels**, sem cache prévio. Cada gerenciador mostra as que cabem com seu tamanho de ícone de fábrica, por isso compara-se a CPU por miniatura. A memória não é comparada com o mesmo número de miniaturas: o Faro tinha 24 à vista e os demais, 48.

| Medida | Faro | PCManFM | Thunar | Dolphin |
| --- | ---: | ---: | ---: | ---: |
| Miniaturas à vista | 24 | 48 | 48 | 48 |
| CPU total | 0,68 s | 5,99 s | 1,23 s | 1,40 s |
| CPU por miniatura | 28 ms | 125 ms | 26 ms | 29 ms |
| Memória de todos os seus processos | 26,5 MiB | 39,8 MiB | 74,3 MiB | 118,7 MiB |
| Processos | 1 | 7 | 12 | 8 |

Dolphin e Thunar salvam as miniaturas em disco: ao voltar à pasta com o mesmo perfil, gastaram 0,35 e 0,37 s de CPU. O PCManFM voltou a gastar 6 s. O Faro não grava miniaturas em disco: ele as mantém na memória, com um limite de 8 MiB, enquanto continua aberto, e ao voltar gastou 0,71 s. Os números dependem do computador, da carga e das bibliotecas instaladas.

## Abrir

Procure **Faro** no menu de aplicativos. Abra uma pasta com um duplo clique ou selecione um item e pressione **Enter**. As imagens são abertas no [visualizador do Faro](#ver-imagens). Os demais arquivos são entregues ao aplicativo associado ao tipo deles no ambiente de trabalho. O botão direito sobre um item abre suas ações. Na galeria, nos resultados de uma busca em subpastas e sobre um link simbólico, **Abrir local** vai para a pasta que contém o arquivo, ou para a do destino dele se for um link, e o deixa selecionado. **Abrir com o Code** envia os arquivos e pastas selecionados para `code`. Para uma única pasta, **Abrir terminal aqui** inicia o Konsole nela. Ao pressionar o botão direito sobre o fundo, as duas opções usam a pasta atual do painel. Ali você também pode mostrar arquivos ocultos e atualizar a visualização.

Você também pode iniciar o Faro por um terminal. Sem argumentos, ele abre sua pasta pessoal. Se receber um arquivo, mostra a pasta que o contém.

```sh
faro
faro ~/Descargas
```

### Ver imagens

Selecione uma imagem e pressione **Espaço** para vê-la em um cartão sobre a pasta. **Enter** ou um duplo clique a abrem no visualizador, que ocupa a janela do Faro. As setas, PgUp e PgDn percorrem as imagens na ordem e com o filtro da pasta. Home e End vão para a primeira e para a última. **Esc** volta para a pasta com a imagem vista selecionada. No cartão, **Espaço** também o fecha. Abrir e fechar o cartão sem percorrer mantém a seleção que você tinha. Para marcar um arquivo sem abrir o cartão, use **Ctrl + Espaço**.

No visualizador, a roda amplia em direção ao ponteiro e arrastar desloca a imagem ampliada. **0** ajusta a imagem à janela, **1** a mostra em tamanho real e **+** e **−** mudam o zoom. **R** gira para a direita e **Shift + R** para a esquerda. A rotação afeta apenas a tela. **F** ou **F11** alternam a tela cheia e **Esc** sai dela antes de fechar. As áreas transparentes aparecem sobre um fundo quadriculado.

As ações de arquivo se aplicam à imagem visível, mesmo que você tivesse várias selecionadas. **Delete** pede confirmação e passa para a próxima. Se você mudar o nome, o visualizador continua mostrando a mesma foto. **Ctrl + C**, **Ctrl + X**, **F2** e **Ctrl + Z** funcionam da mesma forma que na pasta. O botão direito abre o menu do arquivo. **Abrir com outro aplicativo** a entrega ao aplicativo padrão do ambiente de trabalho.

O visualizador abre os formatos da [tabela](#formatos). Duas threads leem em segundo plano e preparam também a imagem anterior e a seguinte na escala da janela. Apenas a imagem atual mantém sua resolução completa. As já vistas são guardadas ajustadas à janela, com um limite de 128 MiB, e a memória é liberada ao fechar o visualizador. As leituras simultâneas compartilham um orçamento de 1 GiB. O limite é de 256 MiB por arquivo, 100 megapixels e 32.767 pixels por lado. As animações aceitam até 192 MiB e 4.096 quadros. O visualizador não segue links simbólicos. **Enter** sobre uma imagem vinculada usa o aplicativo do sistema.

### Galeria de imagens

Para ver juntas as imagens de uma pasta e de suas subpastas, pressione o botão direito sobre a pasta e escolha **Ver imagens**. O Faro entra nela e mostra apenas as imagens que o visualizador consegue abrir, em ícones e com o caminho relativo. As pastas, os demais arquivos e os links simbólicos ficam de fora. Para a pasta atual, use o botão **Imagens**, o terceiro dos botões de visualização no canto superior direito, ao lado de **Ícones** e **Lista**, ou então **Ctrl + 3**, **Ctrl + G** ou **Ver imagens** no menu do fundo. **Ctrl + G** também serve para sair. **Ícones** e **Lista** (**Ctrl + 1** e **Ctrl + 2**) saem da galeria. O rodapé indica quantas imagens há.

Cada galeria começa com **Todas** as subpastas. O controle **Subpastas** da barra define quantos níveis são percorridos: **Nenhuma** mostra apenas a pasta, **1 nível** acrescenta as subpastas diretas, e assim por diante. Use **−** e **+** ou **Alt + −** e **Alt + +**. A partir de **Todas**, **−** passa para o nível imediatamente superior ao da imagem mais profunda. Quando o limite já não deixa nenhuma pasta de fora, o controle volta para **Todas**. Um limite menor também reduz a leitura. Se faltar espaço, o controle mostra apenas o número, e na barra mais estreita dispensa o rótulo e o **×**.

Com a ordenação por **Nome**, a galeria vai pasta por pasta: primeiro as imagens da pasta e depois as de cada subpasta, em ordem alfabética. Cada imagem de uma subpasta mostra sua pasta em uma linha e o nome do arquivo embaixo. Se não couberem, a pasta mantém a parte final e o nome mantém o início e a extensão. **Espaço**, **Enter** e o visualizador percorrem as imagens da galeria em sua ordem, e as ações de arquivo funcionam como em uma pasta. **Ctrl + F** filtra pelo caminho exibido. **Ctrl + roda** aumenta as miniaturas. **Esc** primeiro remove o aviso ou a seleção e depois sai da galeria. **Ctrl + G** e o **×** do controle também saem. Ao sair, recupera-se a visualização anterior, em ícones ou em lista, que também é herdada pelas abas abertas a partir da galeria. Cada aba tem sua galeria, e mudar de pasta a encerra. A página **Imagens** do guia (**F1**) resume os atalhos do visualizador e da galeria.

Para criar pastas ou arquivos, saia antes da galeria: dentro dela eles só seriam vistos se fossem imagens. Já **Colar** funciona. A galeria se atualiza quando uma imagem é criada, movida, apagada ou termina de ser gravada. Vale o mesmo limite da busca em subpastas: ela não segue links, e cada leitura aceita até 100.000 entradas e 8.192 subpastas.

### Visitas

Pressione **Ctrl + J** ou escolha **Visitas** na barra lateral. Com as setas esquerda e direita ou **Tab** você alterna entre quatro visualizações.

- **Últimos 7 dias** agrupa por pasta as visitas das últimas 168 horas.
- **Por pasta** conta todas as visitas salvas, sem limite de antiguidade.
- **Histórico** mostra cada entrada com seu caminho e sua hora local, da mais recente à mais antiga.
- **Locais → Lixeira** abre dentro do Faro a pasta local `$XDG_DATA_HOME/Trash/files` (normalmente `~/.local/share/Trash/files`). Não reúne as lixeiras de outros discos nem restaura automaticamente para o local original.
- **Recentes** também é aberto por **Locais → Recentes**, abaixo de **Atalhos**. Mostra cada pasta uma vez, na ordem da última visita. Compartilha o limite, a pausa e a limpeza com Visitas.

Clique em uma linha ou selecione-a com as setas e pressione **Enter** para ir a essa pasta. Você também pode usar a roda, a barra de rolagem, Home, End, PgUp e PgDn. **F5** volta a ler o histórico. **Esc** fecha a caixa de diálogo.

O Faro conta uma visita ao terminar de abrir uma pasta, inclusive a inicial. Voltar ou avançar e abrir outra pasta em uma nova aba contam. Recarregar a visualização, mudar de aba, duplicar o painel, filtrar, ordenar e receber alterações do disco mantêm a contagem. Caminhos diferentes são contabilizados separadamente. O registro se limita às navegações do Faro e começa quando esta versão é usada.

O botão **Limite** ou **Ctrl + L** dentro de Visitas permite digitar um número de 1 a 1.000.000. O valor inicial é **50.000 registros**. Ao atingir o limite, cada nova visita substitui a mais antiga. Se reduzi-lo eliminar registros, é pedida confirmação. Aumentá-lo depois não recupera os descartados. Em históricos muito grandes, a consulta e o corte podem demorar.

**Pausar** ou **P** interrompe o registro e mantém as entradas anteriores. **Retomar** o ativa novamente. **Limpar histórico** ou **Delete** pede confirmação e mantém os ajustes. As janelas compartilham a configuração. A base SQLite local contém caminhos e datas, sem criptografia própria, em `$XDG_STATE_HOME/faro/visits.sqlite3` ou `~/.local/state/faro/visits.sqlite3`. Fechar ou desinstalar o Faro mantém esses dados.

### Selecionar ao digitar

Na visualização de arquivos, pressione uma inicial para selecionar a próxima correspondência, sem filtrar a lista. Por exemplo, se você já selecionou **Álbum**, pressione **A** para passar para **Arquivo**. Repita a letra para percorrer as correspondências de forma circular. Digite várias letras com menos de um segundo entre elas para buscar um prefixo. A comparação ignora maiúsculas e acentos. Sem correspondências, a seleção é mantida. Pressione **Enter** para abrir. Nos campos de texto você pode continuar digitando normalmente.

### Atalhos

Em **Locais → Atalhos** ficam reunidos os links criados no Faro. Selecione uma pasta ou vários itens, pressione o botão direito e escolha **Adicionar aos atalhos**. Para abrir uma pasta em outra aba, você também pode usar o clique do meio.

Os links são salvos em `$XDG_DATA_HOME/faro/Accesos directos`, normalmente `~/.local/share/faro/Accesos directos`. Não é preciso copiar os arquivos. Se dois nomes coincidirem, o Faro acrescenta um número ao novo link. **F2** muda o nome do atalho e **Delete** permite enviá-lo para a lixeira. O original é mantido. Se você mover o original, remova o atalho antigo e adicione-o novamente no novo local. **Abrir local** sobre um atalho mostra o original na pasta dele. A estrela de Favoritos continua fixando pastas individuais no painel lateral.

### Discos

Em **Computador**, os volumes disponíveis não montados aparecem com o estado **Não montado**. Clique em um para montá-lo e abri-lo. Se o sistema recusar a operação, o Faro mostra o erro.

### Seleção com o mouse

Arraste a partir do fundo ou do espaço livre entre itens para desenhar um retângulo. Na lista, você também pode começar à direita dos nomes. Mantenha **Ctrl** pressionado para adicionar à seleção ou começar sobre um ícone. Aproxime o ponteiro da borda superior ou inferior para rolar a visualização. **Esc** recupera a seleção anterior. Se quiser copiar arrastando, comece sobre o ícone ou o nome do arquivo.

### Trabalhar com duas pastas

Use **Nova aba** ao lado de **Novo** para duplicar o local ativo. Em janelas pequenas, o botão é abreviado para **Aba** ou para o ícone de aba com um sinal de mais.

1. Abra a pasta de origem e pressione **F3** para dividir a aba. No segundo painel, use **Ctrl + L** para ir ao destino.
2. Com **F6**, volte à origem. Selecione os arquivos e arraste-os para o outro painel. Você também pode usar **Ctrl + C**, **F6** e **Ctrl + V**.
3. Se um nome estiver ocupado, escolha **Cancelar**, **Ignorar** ou **Manter ambos**. A terceira opção cria um nome livre como `foto (cópia 2).jpg`. O arquivo que já estava no destino é mantido.
4. **Ctrl + Z** desfaz o último item concluído. **F3** fecha a divisão e deixa visível o painel com foco.

A linha colorida identifica o painel ativo. Cada aba mantém suas pastas, filtros, seleções, modo de visualização, histórico e rolagem. Você pode abrir até oito abas, cada uma com um ou dois painéis. O clique do meio sobre uma pasta a abre em outra aba. Sobre uma aba, fecha-a.

### Teclado e mouse

| Ação | Atalho |
| --- | --- |
| Duplicar o local em uma nova aba | Ctrl + T |
| Mudar de aba | Ctrl + Tab ou Ctrl + Shift + Tab |
| Fechar aba, ou a janela se for a última | Ctrl + W |
| Dividir ou unir a visualização | F3 |
| Ativar o outro painel | F6 ou clique no painel |
| Editar o caminho, inclusive caminhos relativos e `~/` | Ctrl + L |
| Percorrer os controles visíveis nos dois sentidos | Tab ou Shift + Tab |
| Mover a seleção pela pasta | Setas, Home, End, PgUp e PgDn |
| Passar do filtro para seus resultados | Tab ou ↓ |
| Ver contagens, histórico e configuração de visitas | Ctrl + J |
| Saltar para a próxima correspondência | Inicial ou prefixo |
| Filtrar por nome na pasta atual | Ctrl + F |
| Buscar também em subpastas | Ctrl + Shift + F |
| Abrir o único resultado do filtro | Enter |
| Voltar, avançar e subir um nível | Alt + ←, Alt + →, Alt + ↑ |
| Ir para a pasta pessoal | Alt + Home |
| Ícones, lista com tamanho e data, ou apenas imagens | Ctrl + 1, Ctrl + 2, Ctrl + 3 |
| Mostrar ou esconder arquivos ocultos | Ctrl + H |
| Salvar ou remover a pasta atual dos Favoritos | Ctrl + D |
| Ver detalhes e pré-visualização | F4 |
| Atualizar a pasta | F5 |
| Mostrar ou ocultar Locais | F9 |
| Criar uma pasta ou um arquivo vazio | Ctrl + Shift + N, Ctrl + N |
| Mudar o nome do item selecionado | F2 |
| Selecionar tudo ou limpar a seleção | Ctrl + A, Ctrl + Shift + A |
| Copiar, recortar e colar entre janelas e aplicativos | Ctrl + C, Ctrl + X, Ctrl + V |
| Desfazer a última operação de arquivo | Ctrl + Z |
| Abrir Aparência | Ctrl + vírgula |
| Ampliar, reduzir ou redefinir os ícones | Ctrl + roda, Ctrl + mais, Ctrl + menos ou Ctrl + 0 |
| Copiar caminhos como texto para a área de transferência do ambiente de trabalho | Ctrl + Shift + C |
| Pedir confirmação para mover para a lixeira | Delete |
| Pré-visualização de uma imagem ou abri-la no visualizador | Espaço, Enter |
| Abrir ou fechar a galeria de imagens da pasta | Ctrl + G |
| Mudar os níveis de subpastas da galeria | Alt + −, Alt + + |
| Marcar ou desmarcar o item com foco | Ctrl + Espaço |
| Sair da edição ou do filtro, cancelar a transferência, limpar a seleção ou sair da galeria | Esc |
| Ver atalhos de teclado | F1 |
| Fechar a janela inteira | Ctrl + Q |

A roda rola a área sob o ponteiro, inclusive Locais e Detalhes. Em uma janela pequena, F9 e F4 dão espaço ao painel solicitado. Os botões mostram seus atalhos ao parar o ponteiro sobre eles. O menu **Nome** permite ordenar por nome, data ou tamanho. As pastas aparecem primeiro. Ctrl e Shift permitem selecionar vários itens. A estrela salva o favorito em `$XDG_CONFIG_HOME/faro/favorites.v1`, normalmente `~/.config/faro/favorites.v1`. O × de um favorito apenas remove o acesso rápido a ele.

## Buscar e personalizar

**Ctrl + F** filtra a pasta visível. **Ctrl + Shift + F** percorre subpastas em segundo plano. Ambos ignoram maiúsculas e acentos. Por exemplo, `fotografia` encontra `Fotografía`. Uma consulta com `/` busca no caminho relativo. Os resultados mostram esse caminho para distinguir nomes repetidos. Pressione **Tab** ou **↓** para passar aos arquivos e **Esc** para sair da busca.

A busca recursiva evita seguir links e limita cada varredura a 100.000 entradas, 8.192 subpastas, 32 níveis e cerca de 48 MiB estimados de índice. Se a leitura ficar incompleta, é mostrado um aviso. O custo depende do tamanho de cada árvore aberta. **F5** atualiza os resultados.

Em **Mais opções → Aparência**, escolha tema claro ou escuro, destaque menta, azul, lilás ou coral, três densidades e cinco tamanhos de ícones. Use as setas para experimentá-los, **Enter** para salvar e **Esc** para cancelar. As preferências são salvas em `$XDG_CONFIG_HOME/faro/appearance.v1`, normalmente `~/.config/faro/appearance.v1`. Os ajustes rápidos de zoom são salvos na hora.

## Idiomas

O Faro fala inglês, chinês simplificado, híndi, espanhol, árabe, francês, bengali, português do Brasil, russo e indonésio, os dez idiomas mais falados segundo o Ethnologue (2025). A primeira inicialização usa o idioma do sistema: `LC_ALL`, `LC_MESSAGES` ou `LANG`, e a lista de preferências de `LANGUAGE`. Com o locale `C` ou `POSIX`, fica em espanhol, o idioma original. Se o sistema pedir um idioma que o Faro não tem, ele usa o inglês.

Para trocá-lo, abra **Mais opções → Idioma**. Cada idioma aparece com o próprio nome. A mudança se aplica na hora e é salva em `~/.config/faro/language.v1`. Esse arquivo prevalece sobre o ambiente nas inicializações seguintes; se você apagá-lo, o Faro volta a seguir o sistema.

- As traduções estão em [i18n/](i18n/), em formato PO. `make pot` extrai do executável os 517 textos da interface para `i18n/faro.pot`. Ao compilar, [catalogo.py](tools/i18n/catalogo.py) converte os `.po` em tabelas dentro do próprio executável: não há arquivos para instalar nem gettext em tempo de execução. Se faltar uma tradução, o texto é mostrado em espanhol.
- As datas, os tamanhos e as mensagens de erro do sistema seguem o locale do sistema, não o idioma escolhido no Faro.
- O árabe é lido da direita para a esquerda dentro de cada linha, mas a disposição da janela não é espelhada.
- A interface GTK anterior e os nomes dos atalhos salvos em disco continuam em espanhol.

## Transferências e desfazer

- Arrastar oferece cópia, tanto entre painéis quanto com outros aplicativos. Solte sobre o fundo do painel ou diretamente em uma pasta. Para mover, use **Ctrl + X** e **Ctrl + V**. O receptor externo decide quais opções apresenta.
- A área de transferência troca caminhos locais por meio de `text/uri-list`, do formato do GNOME e do marcador de recorte do KDE. Se o gerenciador da área de transferência perder esse marcador, recebe-se uma cópia. O texto simples nunca é interpretado como uma lista de arquivos. **Ctrl + Shift + C** copia os caminhos como texto.
- Em trabalhos longos, o Faro mostra o andamento e permite cancelar. Quando conhece o total de bytes, calcula a porcentagem, a velocidade e o tempo restante. Em árvores sem tamanho total conhecido, indica os itens e os bytes processados.
- Cada janela lembra até **24 itens** concluídos. Em um lote, eles são desfeitos um a um em ordem inversa. Desfazer uma cópia ou criação envia o resultado para a lixeira. Desfazer uma movimentação ou renomeação tenta recuperar o nome original sem substituir nada. Se ele estiver ocupado, libere o local e pressione **Ctrl + Z** novamente.
- O Faro verifica identidade e metadados antes de agir. Se o item mudou ou não há dados suficientes, não o retira. Em árvores com mais de 32.768 nós ou 128 níveis, essa reversão é desativada. O histórico mantém descritores que podem deixar uma unidade ocupada até a janela ser fechada. **Ctrl + Z** é ignorado enquanto você digita em um campo, e **Ctrl + Shift + Z** não executa outro desfazer.
- Para recuperar da lixeira local XDG, o Faro verifica o objeto retido e as informações de restauração. Em lixeiras de outros volumes e em casos ambíguos, use a lixeira do ambiente de trabalho.

## Proteção dos dados e limites

- A cópia é preparada no destino e publicada com `renameat2(RENAME_NOREPLACE)`. Se o nome já existir, o arquivo existente é mantido. A cópia de árvores respeita os links simbólicos, inclusive os quebrados. O limite é de 128 níveis de diretórios.
- As movimentações e renomeações se limitam ao mesmo sistema de arquivos. Entre volumes, você pode copiar e verificar o resultado antes de decidir o que fazer com o original.
- Um lote para no primeiro erro e mantém as operações que já terminaram. Esc solicita o cancelamento. Não interrompe uma publicação já concluída.
- A lixeira exige confirmação e deixa **Cancelar** como resposta padrão. Se não houver lixeira disponível, o Faro mantém o original e indica o erro.
- A cópia mantém os dados e as permissões básicas de arquivos comuns. Não replica ACL, atributos estendidos nem relações de hard links. Uma árvore em edição simultânea não constitui um instantâneo.
- As miniaturas são calculadas em segundo plano, com limites de 24 MiB por arquivo, 36 megapixels e 16.384 pixels por lado. De um RAW são lidos apenas os primeiros 32 MiB. O cache de miniaturas e trechos tem um orçamento de 8 MiB. Em grades muito grandes, a resolução das miniaturas é ajustada. A memória de decodificação transitória é contabilizada à parte. O trecho de texto se limita a 12 linhas e 1.024 bytes. O painel evita seguir links e abrir arquivos especiais.
- Ao abrir ou modificar uma entrada, o Faro confronta sua identidade em disco com a seleção visível. Ao criar, mover, copiar ou renomear, também verifica a pasta de destino. Se uma pasta for substituída durante um diálogo, a operação é cancelada. Uma cópia ou um recorte que falhe descarta a área de transferência interna anterior.

### Miniaturas e pré-visualização

Os JPEG são decodificados em Rust já reduzidos. Dos RAW de câmera é usada a menor prévia incorporada que ainda preenche a célula, orientada como a foto. Targa e PNM também são lidos pela biblioteca Rust do visualizador, sem processos auxiliares. PNG e WebP estático passam pelo GdkPixbuf. Os demais formatos da [tabela](#formatos) usam `ffmpeg` ou `pdftoppm` do Poppler dentro do `bubblewrap`, somente quando necessário. Os leitores recebem um descritor de arquivo, trabalham sem rede e têm limites de recursos. Se o sistema impedir o isolamento ou faltar um leitor, o ícone é mantido. Vídeos de mais de 64 GiB e PDF de mais de 64 MiB são ignorados.

## Compilar e instalar

No CachyOS e no Arch são necessários NASM, Make, GCC para a linkedição, Rust ≥ 1.85 com Cargo, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, libX11, Cairo, Pango, GLib/GIO ≥ 2.72, SQLite ≥ 3.38 e GdkPixbuf. O comando `rsvg-convert` do librsvg converte os ícones em PNG na compilação. O executável leva os recursos incorporados. A primeira compilação baixa as bibliotecas Rust fixadas em `visor/Cargo.lock`. O Python participa apenas dos testes. Para soltar em subpastas e operar sobre descendentes de uma busca é usado `openat2`. Se o kernel não permitir a resolução restrita, a operação é recusada.

```sh
make -j
./build/faro .
make install
```

Para as miniaturas e o visualizador dos formatos isolados são necessários `bubblewrap` e `ffmpeg` com librsvg; para os PDF, `pdftoppm` do Poppler. Sem eles, esses arquivos são mostrados com seu ícone e o visualizador avisa que não pode abri-los.

A instalação por usuário substitui o executável de `~/.local/bin/faro` e atualiza a entrada de menu e seu ícone. Não modifica o aplicativo padrão nem o arquivo de favoritos. Se havia janelas abertas, inicie outra para usar o novo executável. `make uninstall` remove os três arquivos instalados e mantém os favoritos.

### Compatibilidade

O cliente leve desenha seus próprios controles. Permite usar teclado, texto UTF-8, seleção por arrasto e área de transferência de texto. Não fornece a árvore de acessibilidade AT-SPI dos widgets GTK. Para usuários de leitores de tela e para comparar as duas versões, a interface anterior é mantida como opção separada. Ela compartilha os favoritos e o motor de operações. O alvo normal de compilação e instalação só precisa das bibliotecas do cliente leve.

```sh
make gtk
./build/faro-gtk .
```

A variante anterior requer GTK 4.12 ou superior e `glib-compile-resources`. Em alguns diretórios grandes, sua grade pode começar no meio da listagem. A tecla Home a devolve ao começo. No cliente leve, a primeira linha é verificada antes de enviar essa tecla.

## Testes

`make test` valida o ELF, sua linkedição sem GTK nem Qt, o lançador e os testes do cliente leve. Requer Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`) e as dependências de compilação. As operações usam perfis e arquivos temporários. `make test-gtk` testa a interface anterior com suas dependências adicionais, incluindo PyGObject.

| Teste | O que observa |
| --- | --- |
| `tests/fs.py` | Colisões, árvores, links, arquivos esparsos, cancelamento e recuperação da lixeira. |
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
| `tests/volumes.py` | Montagem a partir de **Computador** sem modificar dispositivos do computador. |
| `tests/gallery.py` | Menu de pasta, filtro de imagens, limite de níveis, visualizador e lixeira em subpastas, Esc, Ctrl+G, término ao navegar e **Abrir local** a partir da galeria, da busca e de um link. |
| `tests/viewer.py` e `make test-visor` | Orientação EXIF, zoom em direção ao ponteiro, navegação, GIF animado, formatos isolados, links, lixeira, renomeação, tela cheia e pré-visualização. |
| `tests/open.py` | Associação de teste em uma sessão privada, caminhos exatos e conteúdo por SHA-256, incluindo espaços e sinais de porcentagem literais. |

### Medir o consumo e a resposta

[Faro 1.0 em comparação com PCManFM, Thunar e Dolphin](docs/comparativa.pt-BR.md) · [Comparação do Faro 0.2.1 e 0.2.2 com o Dolphin](docs/dolphin.pt-BR.md) · [Medições do Faro 0.2.1 e da migração](docs/rendimiento.pt-BR.md).

É necessário o Tesseract com espanhol. `make bench` mede o cliente leve. Para comparar com o GTK e com sua variante sem GL/Vulkan, execute as duas compilações e alterne a ordem das seis rodadas.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

Para comparar com outros gerenciadores, `tests/bench_dolphin.py` mede a abertura de pastas e `tests/bench_imagenes.py` as miniaturas de 48 fotos, em comparação com o Dolphin ou com os gerenciadores que você indicar com `--app Nombre=ruta`. `make infografias` regenera os GIF de `docs/infografias` a partir dos números de `tools/infografias/datos.json`; precisa de `rsvg-convert` e `ffmpeg`.

Cada processo usa um perfil novo no Xvfb, a mesma janela de 1170 × 744 e pastas temporárias com 100 e 10.000 arquivos. O cronômetro distingue o primeiro nome visível do momento em que são vistos os dois primeiros nomes ordenados e o total exato. A calibração por OCR ocorre fora do intervalo. A memória RSS e a proporcional PSS vêm de `/proc/PID/smaps_rollup` do processo da janela. Em comparação com outros gerenciadores, também se somam os processos que cada um inicia, e os serviços que o ambiente de trabalho já teria em execução são iniciados antes do cronômetro ([método](docs/comparativa.pt-BR.md)). O teste deixa os caches do sistema intactos. Os resultados dependem das bibliotecas compartilhadas, do tamanho da janela e da carga do computador. O ambiente Wayland e o armazenamento a frio são avaliados separadamente.

## Documentação

- [Faro 1.0 em comparação com PCManFM, Thunar e Dolphin](docs/comparativa.pt-BR.md): versões, método, números com seu intervalo, limites da comparação e como repeti-la.
- [Faro e Dolphin no mesmo computador](docs/dolphin.pt-BR.md): a comparação do Faro 0.2.1 e 0.2.2 com o Dolphin e o harness de medição.
- [Desempenho do Faro](docs/rendimiento.pt-BR.md): Faro 0.2.1 em comparação com sua variante GTK e com a migração para o cliente leve.
- [Mudanças](CHANGELOG.pt-BR.md): o que cada versão traz.
- [Infográficos](docs/infografias/): os GIF deste documento. `make infografias` os regenera com [tools/infografias](tools/infografias/) a partir de `datos.json`.
- [Integração com o KDE](integration/README.md): a ponte `org.freedesktop.FileManager1` e o seletor de arquivos do portal, ambos opcionais.
- Dentro do Faro, **F1** abre o guia de atalhos, com uma página para o visualizador e a galeria.

## Código

- [visits.asm](src/light/visits.asm) armazena os eventos e gera as contagens de [Visitas](src/light/activity.inc).
- [typeahead.inc](src/light/typeahead.inc) salta para a próxima correspondência sobre os nomes já normalizados.
- [shortcuts.asm](src/light/shortcuts.asm) cria os links sem substituir arquivos existentes.
- [marquee.inc](src/light/marquee.inc) calcula e desenha a seleção retangular, com rolagem ao chegar às bordas e cancelamento com **Esc**.
- [workspaces.inc](src/light/workspaces.inc) coordena as abas e os painéis com o modelo e a visualização de cada local.
- [search.inc](src/light/search.inc) enumera subpastas e verifica a identidade de cada pai.
- [drop.inc](src/light/drop.inc), [drag_wl.asm](src/light/drag_wl.asm), [drag_x.asm](src/light/drag_x.asm) e [clipboard.asm](src/light/clipboard.asm) trocam arquivos com o ambiente de trabalho.
- [undo.asm](src/light/undo.asm) gerencia o histórico e [transfer.asm](src/light/transfer.asm) apresenta o progresso e os conflitos.
- [appearance.asm](src/light/appearance.asm) mantém os ajustes de aparência.
- [i18n.asm](src/light/i18n.asm) escolhe o idioma e traduz cada texto da interface com as tabelas que [tools/i18n](tools/i18n/) gera a partir de [i18n/](i18n/).
- [main.asm](src/light/main.asm), [wayland.asm](src/light/wayland.asm) e [window.inc](src/light/window.inc) gerenciam a janela, a troca de buffers e a entrega de eventos.
- [gallery.inc](src/light/gallery.inc) apresenta a galeria de imagens com seu limite de subpastas.
- [viewer.inc](src/light/viewer.inc) integra o visualizador à janela. [visor/](visor/src/) lê, redimensiona e desenha as imagens em Rust, e decodifica as miniaturas de JPEG, RAW, Targa e PNM.
- [paint.asm](src/light/paint.asm), [chrome.inc](src/light/chrome.inc), [pointer.inc](src/light/pointer.inc) e [views.asm](src/light/views.asm) desenham o gerenciador e gerenciam o foco.
- [model.asm](src/light/model.asm) enumera e vigia o diretório, processa os filtros Unicode e mantém a seleção por identidade.
- [nav_light.inc](src/light/nav_light.inc), [commands.inc](src/light/commands.inc), [editor.asm](src/light/editor.asm) e [menu.asm](src/light/menu.asm) implementam navegação, ações, edição e menus.
- [inspector.asm](src/light/inspector.asm) e [preview.asm](src/light/preview.asm) mostram os detalhes, o texto e as miniaturas.
- [actions.asm](src/light/actions.asm) prepara as operações executadas pelo [motor comum](src/fs.asm).
- [sidebar.asm](src/light/sidebar.asm) e [favorites.asm](src/light/favorites.asm) gerenciam os acessos rápidos, os discos e o espaço disponível.
- [assets/icons](assets/icons) e [assets/ui](assets/ui) contêm os ícones originais. A interface GTK anterior mantém sua [descrição](assets/window.ui) e [estilo](assets/faro.css).
