[English](README.en.md) · [中文](README.zh-CN.md) · [हिन्दी](README.hi.md) · [Español](../../README.md) · [العربية](README.ar.md) · [Français](README.fr.md) · [বাংলা](README.bn.md) · **Português** · [Русский](README.ru.md) · [Bahasa Indonesia](README.id.md)

# Faro 1.1.1

Gerenciador de arquivos para Linux x86-64, escrito em assembly NASM, com gerenciamento de discos em C e um visualizador de imagens em Rust no mesmo executável. Abre uma pasta de 10.000 arquivos em cerca de 60 ms e ocupa cerca de 20 MiB de memória. Tem abas, painel duplo, galeria de imagens com subpastas, visualizador integrado, busca em subpastas e desfazer.

A interface, o «cliente leve», usa SDL3 para a janela e a entrada, Cairo para o desenho e Pango para o texto. Funciona em Wayland nativo, por meio de memória compartilhada, e em X11 com uma superfície de CPU. O GIO cuida das associações de arquivos, dos volumes e da lixeira.

![Faro em números: executável de 4,3 MB, abre 10.000 arquivos em 59 ms, lê mais de 20 formatos de imagem e carrega 55 bibliotecas, contra 64 do rustyfiles, 84 do PCManFM, 91 do Thunar e 273 do Dolphin](../infografias/resumen.gif)

**Conteúdo:** [Por que o Faro](#por-que-o-faro) · [O que você pode fazer](#o-que-você-pode-fazer) · [Formatos](#formatos) · [Consumo medido](#consumo-medido) · [Compilar e instalar](#compilar-e-instalar) · [Documentação](#documentação)

## Por que o Faro

- **Abre as pastas rápido e gasta pouca memória.** Com 10.000 arquivos, mostrou o conteúdo em 59 ms, 4,9 vezes antes do PCManFM, o segundo dos cinco gerenciadores medidos, e ocupou 21 MiB, menos da metade do PCManFM. Os números estão [mais abaixo](#consumo-medido).
- **Faz miniaturas com pouca memória.** Cada miniatura de uma foto de 12 megapixels custa 27 ms de CPU, um pouco mais que no Thunar (23 ms) e no Dolphin (25 ms); o PCManFM gasta 125 ms e o rustyfiles, sem GPU, 89 ms. Com suas 24 miniaturas à vista, o Faro ocupa 29 MiB em um único processo; os demais, com 16 ou 48, de 43 a 184 MiB. Os JPEG são decodificados já reduzidos, sem passar pela foto inteira.
- **As imagens são vistas dentro do gerenciador.** Ele tem um visualizador e uma [galeria](../guia/guia.pt-BR.md#galeria-de-imagens) que reúne também as fotos das subpastas. Você pode apagar, copiar ou renomear sem sair deles. Lê mais de 20 formatos de imagem, inclusive RAW de câmera. Veja a [tabela de formatos](#formatos).
- **Isola os leitores dos formatos de maior risco.** PDF, vídeo, SVG, AVIF, HEIC, JPEG XL, PSD e JPEG 2000 são abertos com `ffmpeg` ou `pdftoppm` dentro do `bubblewrap`, um ambiente isolado do resto do sistema. Ali eles não têm rede, recebem apenas o arquivo e trabalham com limites de memória, CPU e tempo. O restante é lido por código Rust com limites de tamanho.
- **Não sobrescreve seus arquivos.** Uma cópia nunca substitui um arquivo que já existe. Desfazer verifica se o item continua sendo o mesmo antes de tocá-lo. A lixeira pede confirmação. Consulte [Proteção dos dados](../guia/guia.pt-BR.md#proteção-dos-dados-e-limites).
- **É um único executável de 4,3 MB** que não precisa de GTK, Qt nem das bibliotecas do KDE. Depois de aberto, tem 55 bibliotecas compartilhadas carregadas, contra 64 do rustyfiles, 84 do PCManFM, 91 do Thunar e 273 do Dolphin.
- **Não sai do seu computador.** Não contém código de rede, telemetria nem contas. O histórico de [visitas](../guia/guia.pt-BR.md#visitas) é salvo na sua pasta pessoal e você pode pausá-lo ou apagá-lo.

**Limitações.** Só funciona em Linux x86-64. Não expõe seus controles aos leitores de tela (AT-SPI); para eles é mantida uma [interface GTK](../desarrollo/desarrollo.pt-BR.md#compatibilidade) separada. Não navega por recursos de rede (SMB, SFTP) nem dentro de arquivos compactados. Não salva miniaturas em disco. **Abrir terminal aqui** usa o Konsole.

## O que você pode fazer

- Navegar com abas (até oito) e dividir cada uma em dois painéis para copiar entre pastas. Consulte [Trabalhar com duas pastas](../guia/guia.pt-BR.md#trabalhar-com-duas-pastas).
- Ver as fotos no [visualizador](../guia/guia.pt-BR.md#ver-imagens), com zoom, rotação e tela cheia, ou todas juntas na [galeria](../guia/guia.pt-BR.md#galeria-de-imagens), com um limite de subpastas.
- Filtrar a pasta ou [buscar em subpastas](../guia/guia.pt-BR.md#buscar-e-personalizar) sem diferenciar maiúsculas nem acentos, e saltar para um arquivo digitando sua inicial.
- Copiar, mover, renomear e enviar para a lixeira, com progresso, cancelamento e [desfazer](../guia/guia.pt-BR.md#transferências-e-desfazer). Trocar arquivos com outros aplicativos por arrastar e soltar e pela área de transferência.
- Consultar onde você passa o tempo em [Visitas](../guia/guia.pt-BR.md#visitas) e [Recentes](../guia/guia.pt-BR.md#visitas), salvar [atalhos](../guia/guia.pt-BR.md#atalhos) e favoritos, e [montar, desmontar e reparar discos](../guia/guia.pt-BR.md#discos) em **Computador**.
- Escolher tema claro ou escuro, quatro cores de destaque, três densidades e cinco tamanhos de ícones. Tudo também pode ser controlado pelo [teclado](../guia/guia.pt-BR.md#teclado-e-mouse).
- Usar o Faro em qualquer um dos dez [idiomas](../guia/guia.pt-BR.md#idiomas) mais falados do mundo. Ele inicia no idioma do sistema, que pode ser trocado pelo menu.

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

«Isolado» significa dentro do `bubblewrap`, sem rede e com limites de recursos. Se um arquivo ultrapassar os limites de tamanho do [visualizador](../guia/guia.pt-BR.md#ver-imagens) ou das [miniaturas](../guia/guia.pt-BR.md#proteção-dos-dados-e-limites), não houver isolamento disponível ou faltar o leitor, é mostrado o ícone do tipo de arquivo. O visualizador não edita imagens.

## Consumo medido

![Abrir uma pasta de 10.000 arquivos: o Faro leva 59 ms, o PCManFM 291 ms, o Dolphin 299 ms, o rustyfiles 318 ms e o Thunar 488 ms](../infografias/apertura.gif)

Faro 1.1.1, PCManFM 1.4.0, Thunar 4.20.10, Dolphin 26.08.3 e rustyfiles 1.3.5 foram medidos no mesmo computador em 2 de janeiro de 2027, em uma única bateria, em um servidor X virtual (Xvfb) sem GPU, com perfis novos e uma janela de 1170 × 744. A falta de GPU prejudica o rustyfiles. Os números são medianas de seis rodadas para abrir pastas e de cinco para as miniaturas. Cada gerenciador roda em seu próprio grupo de processos, e conta-se tudo o que é iniciado para ele, como os `kioworker` do Dolphin ou o `tumblerd` do Thunar.

O Faro não ganha em tudo: **ao copiar a partir da janela teve a pior mediana dos cinco com arquivos grandes** e só superou o rustyfiles com 10.000 pequenos (o Faro garante cada arquivo no disco; PCManFM, Thunar e Dolphin não). São medianas de três rodadas com intervalos sobrepostos, também com o PCManFM nos arquivos grandes. O método, os intervalos e os demais testes estão em [docs/rendimiento/comparativa.pt-BR.md](../rendimiento/comparativa.pt-BR.md).

![Miniaturas de 48 fotos: CPU por miniatura, Thunar 23 ms, Dolphin 25 ms, Faro 27 ms, rustyfiles 89 ms e PCManFM 125 ms; o Faro ocupa 29,1 MiB em um processo](../infografias/miniaturas.gif)

## Compilar e instalar

No CachyOS e no Arch, são necessários NASM, Make, GCC, Rust ≥ 1.85 com Cargo, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, libX11, Cairo, Pango, GLib/GIO ≥ 2.72, SQLite ≥ 3.38 e GdkPixbuf. O comando `rsvg-convert` do librsvg converte os ícones para PNG durante a compilação. Os recursos ficam incorporados ao executável. A primeira compilação baixa as bibliotecas Rust fixadas em `visor/Cargo.lock`. Python gera os catálogos de idiomas e executa os testes. Para soltar arquivos em subpastas e operar sobre descendentes de uma busca, usa-se `openat2`. Se o kernel não permitir a resolução restrita, a operação será recusada.

```sh
make -j
./build/faro .
make install
```

O menu de discos usa o UDisks2 e o agente de autorização Polkit do ambiente de trabalho. A verificação e o reparo de NTFS exigem os utilitários `ntfs-3g`.
Para as miniaturas e o visualizador dos formatos isolados são necessários `bubblewrap` e `ffmpeg` com librsvg; para os PDF, `pdftoppm` do Poppler. Sem eles, esses arquivos são mostrados com seu ícone e o visualizador avisa que não pode abri-los.

A instalação por usuário substitui o executável de `~/.local/bin/faro` e atualiza a entrada de menu e seu ícone. Não modifica o aplicativo padrão nem o arquivo de favoritos. Se havia janelas abertas, inicie outra para usar o novo executável. `make uninstall` remove os três arquivos instalados e mantém os favoritos.

Para que outros aplicativos do KDE abram as pastas com o Faro e usem seu seletor de arquivos, consulte a [integração com o KDE](../desarrollo/desarrollo.pt-BR.md#integração-do-faro-com-o-ambiente-kde).

## Documentação

- [Guia de uso](../guia/guia.pt-BR.md): abrir, ver imagens, abas e painéis, atalhos de teclado, idiomas e proteção dos dados.
- [Desenvolvimento](../desarrollo/desarrollo.pt-BR.md): a interface GTK, a integração com o KDE, os testes, como medir e um mapa do código.
- [Faro em comparação com PCManFM, Thunar, Dolphin e rustyfiles](../rendimiento/comparativa.pt-BR.md): versões, método, números com seu intervalo, limites da comparação e como repeti-la.
- [Medições anteriores](../rendimiento/historial.pt-BR.md): Faro 0.2.x em comparação com o Dolphin, em comparação com a variante GTK do Faro e durante a migração para SDL3.
- [Mudanças](../changelog/CHANGELOG.pt-BR.md): o que cada versão traz.
- [Infográficos](../infografias/): os GIF deste documento. `make infografias` os regenera com [tools/infografias](../../tools/infografias/) a partir de `datos.json`.
- Dentro do Faro, **F1** abre o guia de atalhos, com uma página para o visualizador e a galeria.
