[English](comparativa.en.md) · [中文](comparativa.zh-CN.md) · [हिन्दी](comparativa.hi.md) · [Español](comparativa.md) · [العربية](comparativa.ar.md) · [Français](comparativa.fr.md) · [বাংলা](comparativa.bn.md) · **Português** · [Русский](comparativa.ru.md) · [Bahasa Indonesia](comparativa.id.md)

# Faro 1.1.1 em comparação com PCManFM, Thunar, Dolphin e rustyfiles · 2 de janeiro de 2027

Os cinco gerenciadores de arquivos, no mesmo computador, no mesmo dia e com o mesmo método (cada teste indica suas baterias): perfis novos e um servidor X virtual (Xvfb) de 1440 × 960, sem compositor nem GPU, com janelas de 1170 × 744. Os números são medianas; entre colchetes, o mínimo e o máximo das rodadas.

![Abrir uma pasta com 10.000 arquivos](../infografias/apertura.gif)

- Computador: CachyOS x86-64, 20 threads, kernel 6.18 LTS, SDL 3.4.20, Cairo 1.18.6, GdkPixbuf 2.44.8 com glycin 2.2.6, FFmpeg 9.0.2 e bubblewrap 0.13.1. Discos: um SSD NVMe com ext4 e tmpfs.
- Faro 1.1.1 · SHA-256 `b0e1b8702aff18ca63ca9046d75778b4537c5d594480e5a55e4cf70e6d0e2f7a` · 5.348.496 bytes. É a compilação local do `make`, com símbolos de depuração; o publicado é compilado do mesmo código-fonte e vai sem símbolos (`strip`): cerca de 4,3 MB.
- PCManFM 1.4.0 (GTK 3, LXDE) · `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`.
- Thunar 4.20.10 (GTK 3, Xfce) com tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`.
- Dolphin 26.08.3 com kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`.
- [rustyfiles](https://github.com/gelenmedya/rustyfiles) 1.3.5 para Linux x86-64 · AppImage `fd18258de50565f97e1404b0da839b9158c31ed64d4e78282a43f6ff250cd618` · executável de dentro `a5cfbad26b84cf33f56e0c11a903888db4f16d08ac8c184e2a3d8e521849a7ed`.

## Onde o Faro não ganha

- **Copiar a partir da janela.** Nas medianas de três rodadas, com intervalos muito sobrepostos, o Faro foi o mais lento dos cinco com 150 arquivos de 22 MiB até estar em disco (40,7 s), e com 10.000 arquivos pequenos só superou o rustyfiles. O Faro garante cada arquivo com `fsync`; PCManFM, Thunar e Dolphin não.
- **CPU por miniatura.** O Thunar (23 ms) e o Dolphin (25 ms) gastaram menos que o Faro (27 ms).
- **Segunda visita às fotos.** O Faro não guarda miniaturas em disco: 640 ms de CPU, contra 222 do Dolphin, 264 do Thunar e 341 do rustyfiles.
- **Buscar em subpastas.** Este teste não distingue o Faro do rustyfiles (230 e 232 ms, com intervalos que se sobrepõem): cerca de 207 ms são a espera e as teclas, e o Faro já percorre a árvore durante essa espera. Em outra bateria do mesmo dia o rustyfiles ficou à frente (231 contra 249 ms). Além disso, o Faro corta a busca nas 100.000 entradas.
- **Pasta que muda.** O rustyfiles e o Dolphin gastaram menos CPU durante as renomeações, embora o Dolphin ainda não mostrasse os nomes novos. O PCManFM e o Thunar mostraram antes um arquivo novo.
- **PgDn.** O Dolphin respondeu antes que o Faro (5,9 contra 8,5 ms de mediana, com intervalos que se sobrepõem).

## Como é medido

- **Grupo próprio.** Cada gerenciador de arquivos roda em seu próprio grupo de controle (`systemd-run --user --scope`) com um barramento D-Bus privado dentro. A CPU e a memória incluem os processos que se separam da sua árvore, como os `kioworker` do Dolphin, e os serviços que ele ativa: `tumblerd` e `xfconfd` no Thunar, e os leitores `glycin` no PCManFM e no Thunar.
- **rustyfiles** é um binário baixado: só foi executado dentro do `bubblewrap`, sem rede e sem barramento D-Bus ao seu alcance. Lá dentro vê `/usr` e `/etc` somente para leitura, seu AppImage extraído, a pasta temporária do teste e o socket do Xvfb. Seus números de memória incluem os dois processos do `bubblewrap`. Sem GPU, desenha com llvmpipe, que lhe custa tempo, CPU e memória: **seus números não valem para um ambiente de trabalho com GPU**.
- **Serviços de sessão.** Antes do cronômetro, o barramento inicia o que um ambiente de trabalho já tem em execução: os portais e o barramento de acessibilidade. Sua inicialização e sua memória não são contadas; a CPU que gastarem depois atendendo ao gerenciador de arquivos, sim.
- **Memória.** PSS: a memória própria mais a parte que lhe cabe da compartilhada. É a soma dos processos vivos do grupo.
- **Perfis.** Visualização em ícones e miniaturas de arquivos locais sem limite de tamanho; o tamanho de ícone é o de fábrica. Para o uso diário foi desativada no perfil do Dolphin a tela de boas-vindas do Plasma, que se abria por cima da busca; nos outros testes não apareceu. A configuração está em `tests/bench_apps.py`.

## Abrir uma pasta

Seis rodadas por célula com `tests/bench_dolphin.py`, alternando a ordem. São pastas de arquivos de texto vazios em tmpfs. **Visível** é o tempo até ver os dois primeiros nomes e o total de arquivos; **CPU** é a gasta até esse quadro. A RSS é a do processo da janela.

| Arquivos | Gerenciador | Visível (ms) | CPU ao abrir (ms) | PSS do grupo (MiB) | RSS da janela (MiB) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro | 49 [46–54] | 43 [39–46] | 18,4 | 37,3 |
| 100 | PCManFM | 107 [93–282] | 144 [122–161] | 41,0 | 51,5 |
| 100 | Thunar | 192 [170–295] | 221 [190–243] | 74,2 | 52,6 |
| 100 | Dolphin | 251 [214–612] | 222 [189–248] | 97,7 | 115,3 |
| 100 | rustyfiles | 326 [309–1.363] | 436 [400–541] | 194,0 | 242,8 |
| 1.000 | Faro | 52 [49–161] | 47 [44–62] | 18,2 | 37,6 |
| 1.000 | PCManFM | 113 [99–1.077] | 158 [142–179] | 41,7 | 52,5 |
| 1.000 | Thunar | 208 [175–380] | 260 [223–295] | 76,2 | 55,7 |
| 1.000 | Dolphin | 253 [226–712] | 252 [230–262] | 98,6 | 116,3 |
| 1.000 | rustyfiles | 363 [308–5.048] | 457 [404–473] | 191,4 | 241,2 |
| 10.000 | Faro | 59 [48–410] | 60 [53–74] | 20,8 | 40,3 |
| 10.000 | PCManFM | 291 [284–329] | 343 [334–372] | 48,1 | 59,5 |
| 10.000 | Thunar | 488 [468–1.107] | 609 [579–630] | 105,4 | 84,3 |
| 10.000 | Dolphin | 299 [287–3.375] | 562 [554–594] | 108,2 | 125,3 |
| 10.000 | rustyfiles | 318 [305–1.392] | 430 [414–516] | 195,1 | 245,1 |
| 100.000 | Faro | 134 [125–248] | 155 [142–169] | 47,0 | 66,2 |
| 100.000 | PCManFM | 2.197 [2.116–2.470] | 2.226 [2.170–2.355] | 121,6 | 132,7 |
| 100.000 | Thunar | 3.777 [3.640–4.486] | 4.196 [4.150–4.322] | 384,6 | 363,4 |
| 100.000 | Dolphin | 928 [881–3.928] | 3.756 [3.691–3.818] | 197,1 | 214,6 |
| 100.000 | rustyfiles | 331 [309–1.114] | 542 [502–704] | 214,5 | 264,7 |

Os máximos isolados de **Visível** são rodadas soltas muito lentas; a mediana as deixa de fora. Com 10.000 arquivos, o Faro mostrou a pasta 4,9 vezes antes que o PCManFM, o seguinte, com 17 % da sua CPU e 43 % da sua memória.

**Em repouso**, durante 1,5 s após abrir, o Faro gastou no máximo 1 ms de CPU. O PCManFM e o Dolphin, 0 ou 1 ms; o Thunar, 0 ms salvo uma rodada de 33 ms; o rustyfiles, de 1 a 4 ms em todas.

## Miniaturas de fotos

Cinco rodadas por gerenciador com `tests/bench_imagenes.py`, alternando a ordem, mais uma de aquecimento que não é contada. A pasta tem 48 JPEG de 4000 × 3000 (92 MiB), com ruído para que pesem como fotos e sem miniatura EXIF. **Completo** é a última mudança da janela antes de dois segundos sem mudanças. A CPU é a de toda a sessão até então, inicialização incluída.

![Miniaturas de 48 fotos](../infografias/miniaturas.gif)

| Gerenciador | À vista | Completo (ms) | CPU (ms) | CPU por miniatura | PSS do grupo (MiB) | Processos | CPU na segunda visita (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro | 24 | 507 [506–507] | 654 [615–817] | 27 ms | 29,1 [26,8–33,1] | 1 | 640 |
| PCManFM | 48 | 5.818 [5.367–5.957] | 5.979 [5.473–6.132] | 125 ms | 42,8 [41,3–43,1] | 7 | 5.547 |
| Thunar | 48 | 1.024 [1.007–1.074] | 1.092 [1.060–1.176] | 23 ms | 78,9 [78,5–79,0] | 12 | 264 |
| Dolphin | 48 | 611 [606–664] | 1.190 [1.132–1.416] | 25 ms | 132,3 [131,7–132,7] | 8 | 222 |
| rustyfiles | 16 | 572 [552–586] | 1.417 [1.363–1.481] | 89 ms | 184,2 [183,6–198,6] | 4 | 341 |

Cada um mostra um número diferente de miniaturas com seu ícone de fábrica, portanto **nem o tempo nem a memória são com o mesmo trabalho**; por isso se compara a CPU por miniatura. No rustyfiles esse número ainda carrega sua inicialização sem GPU dividida entre apenas 16 fotos. A segunda visita reabre o mesmo perfil e é uma única rodada.

## Copiar a partir da janela

Três rodadas com `tests/bench_copia_ventana.py`, alternando a ordem. Em ext4, sobre o NVMe, com a origem no cache do sistema. Em cada gerenciador copia-se uma pasta com **Ctrl + A**, **Ctrl + C**, **Ctrl + L** até o destino e **Ctrl + V**. **Visível** é até que estejam todos os arquivos com seu nome e tamanho finais. **Em disco** é até que, além disso, um `sync` retorne. O Faro faz `fsync` de cada arquivo antes de publicá-lo; PCManFM, Thunar e Dolphin não, portanto seu número visível deixa dados apenas na memória: **compare a coluna «Em disco»**. O rustyfiles faz um `fsync` por arquivo segundo seu código (`crates/rf-linux/src/ops.rs`).

| Gerenciador | 10.000 × 4 KiB: visível (s) | 10.000 × 4 KiB: em disco (s) | 150 × 22 MiB: visível (s) | 150 × 22 MiB: em disco (s) |
| --- | ---: | ---: | ---: | ---: |
| Faro | 3,8 [1,4–23,5] | 3,9 [1,4–23,5] | 36,2 [30,8–42,2] | 40,7 [31,4–70,0] |
| PCManFM | 0,3 [0,3–0,4] | 0,3 [0,3–0,4] | 0,7 [0,7–17,5] | 21,1 [16,9–38,9] |
| Thunar | 1,0 [1,0–1,3] | 1,1 [1,0–2,7] | 7,0 [2,0–9,8] | 30,7 [25,0–36,9] |
| Dolphin | 1,4 [1,4–1,7] | 1,4 [1,4–1,8] | 16,0 [15,3–18,7] | 32,7 [32,0–42,7] |
| rustyfiles | 6,7 [6,6–26,5] | 6,8 [6,6–26,5] | 36,2 [17,2–43,5] | 39,0 [17,2–51,2] |

São medianas de apenas três rodadas e os intervalos são muito largos. Com os arquivos grandes, o do Faro em disco se sobrepõe aos dos outros quatro, PCManFM incluído; com os pequenos, aos do Thunar, Dolphin e rustyfiles. Não bastam para fixar uma ordem. O computador tinha uma carga de 2,6 a 7,7. Foram verificados os nomes e os tamanhos de todos os arquivos, e o conteúdo de três por cópia.

### O motor de cópia em comparação com o `cp`

Bateria anterior, sem janela, com `tests/bench_copia.py` e o Faro 1.1.0 mais a cópia com `fsync` agrupados que a 1.1.1 publica (SHA-256 `8dbfe752637f81632e7705e5a3da70a3eb0195b69164ba35a8bfb39bc9eca0ba`). Medianas de três rodadas. Não compare seus tempos com os da tabela anterior.

Antes de publicar uma cópia, o Faro garante cada arquivo no disco com `fsync`. Até a 1.1.0 fazia isso um de cada vez; agora deixa a escrita em andamento e os garante em grupos de 32. O `cp` não garante nada, então o comparável é `cp` seguido de `sync`.

| Caso, com o motor de cópia sem janela | Faro | `cp` | `cp` + `sync` |
| --- | ---: | ---: | ---: |
| 10.000 arquivos de 4 KiB em uma pasta | 1,6 s [1,6–1,8] | 0,15 s [0,14–0,22] | 0,21 s [0,18–0,24] |
| 150 arquivos de 22 MiB | 70,9 s [69,3–72,6] | 25,8 s [19,7–26,5] | 64,2 s [60,9–64,9] |
| Um arquivo de 4 GiB | 68,3 s [67,6–76,5] | 70,2 s [52,2–88,0] | 85,1 s [71,6–101,3] |
| 20 pastas de 1.000 arquivos para a lixeira | 0,05 s [0,03–0,06] | — | 0,06 s [0,05–0,07] com `gio trash` |

No arquivo de 4 GiB e na lixeira os intervalos se sobrepõem: não há diferença demonstrada. A melhora vale ao copiar **pastas**. Se você selecionar muitos arquivos soltos, cada um é publicado separadamente e espera seu próprio `fsync`.

## Uso diário

Cinco rodadas com `tests/bench_uso.py`, em ext4, em três baterias do mesmo dia: rolagem, abas e pré-visualização em uma; a busca em outra, e a pasta que muda em outra. Cada tempo vai da tecla, enviada sem a pausa que o xdotool acrescenta por padrão, até a mudança na tela. Na busca, todos esperam 0,2 s entre o atalho e o texto, e essa espera está incluída. Na busca e no arquivo novo, até o primeiro quadro em que o OCR lê o nome. Não se mede a duração de cada quadro.

| Teste | Faro | PCManFM | Thunar | Dolphin | rustyfiles |
| --- | ---: | ---: | ---: | ---: | ---: |
| **PgDn** em 10.000 arquivos (ms) | 8,5 [4,7–12,1] | 14,3 [4,2–28,5] | 13,9 [8,2–56,5] | 5,9 [4,2–9,9] | 21,0 [7,6–28,4] |
| Nova aba sobre 10.000 arquivos (ms) | 27 [22–38] | 184 [173–242] | 321 [307–407] | 130 [117–177] | 132 [96–150] ¹ |
| Memória com 1 aba (MiB) | 22,1 [20,9–22,3] | 49,7 [49,5–49,8] | 106,0 [106,0–106,5] | 113,6 [112,1–113,9] | 174,9 [158,5–196,3] |
| Memória com 6 abas (MiB) | 36,7 [35,6–36,9] | 67,9 [67,7–68,0] | 119,8 [119,3–119,8] | 131,4 [130,1–131,9] | 175,4 [158,8–197,0] ¹ |
| Pré-visualização de um JPEG de 12 MP com **Espaço** (ms) | 78 [78–85] | não tem ² | não tem ² | não tem ² | 280 [276–285] |
| Buscar em subpastas entre 100.000 arquivos (ms) | 230 [218–235] ³ | 803 [753–1.030] ⁴ | 483 [463–516] | 1.745 [1.486–42.649] ⁶ | 232 [230–240] |
| 5 s com 1.000 renomeações por segundo: CPU (ms) | 602 [589–696] | 4.887 [4.870–4.917] ⁵ | 1.910 [1.513–2.234] | 518 [444–617] ⁵ | 273 [202–310] |
| Ver um arquivo novo um segundo depois (ms) | 170 [162–224] | 25 [23–40] | 37 [35–46] | 746 [738–769] | 166 [162–170] |

1. O rustyfiles abre **Início** na nova aba, não a pasta atual: nem seu tempo nem sua memória com seis abas são comparáveis.
2. No PCManFM e no Thunar, **Espaço** abre o arquivo com o aplicativo padrão; no Dolphin ativa o modo de seleção.
3. **O Faro para a busca nas 100.000 entradas** e avisa que os resultados são parciais. A árvore tem 100.000 arquivos em 100 pastas, e o buscado apareceu antes do limite. Os demais não avisaram de nenhum limite.
4. O PCManFM não tem barra de busca: foi escrito o endereço `search://` da libfm na barra de caminho, e seu tempo inclui escrevê-lo.
5. Um segundo depois das renomeações, o PCManFM e o Dolphin continuavam mostrando os nomes anteriores. Em uma rodada do Thunar só deu tempo para 4.326 renomeações.
6. O Dolphin demorou mais de 40 s em uma rodada de cada uma das duas baterias de busca. Na outra bateria, cujas medianas não estão na tabela, o Faro demorou 6,6 s e o PCManFM 7,1 s em uma rodada. A tabela usa a bateria dedicada somente à busca. A carga ao terminar as rodadas lentas era de 8,8 e 11,2.

## Bibliotecas e tamanho em disco

Bibliotecas compartilhadas carregadas no processo da janela com as 48 fotos abertas; não contam as de seus auxiliares. Nos três gerenciadores do sistema, o tamanho instalado é o que o `pacman` declara para os pacotes indicados, convertido para MB e **sem suas dependências** (GTK, Qt, KDE), portanto não mede o que custa instalar cada um do zero.

| Gerenciador | Bibliotecas | Executável | Instalado |
| --- | ---: | ---: | --- |
| Faro | 55 | 4,3 MB | 4,3 MB: o executável com `strip` |
| PCManFM | 84 | 0,27 MB | 6,3 MB: `pcmanfm`, `libfm` e `libfm-gtk3` |
| Thunar | 91 | 1,0 MB | 11,1 MB: `thunar` e `tumbler` |
| Dolphin | 273 | 1,5 MB | 25,4 MB: `dolphin` e `kio-extras` |
| rustyfiles | 64 | 103,9 MB | 37,5 MB o AppImage (37.497.336 bytes); 104 MB extraído |

![Faro em números](../infografias/resumen.gif)

## Windows

Não há números do Faro no Windows porque o Faro não funciona no Windows: é escrito para Linux x86-64 e chama diretamente o seu núcleo. No WSL2 seria medido o Linux dentro de uma máquina virtual, que não é comparável com os gerenciadores de arquivos do Windows. O rustyfiles publica seus números no Windows 11, que usa outro motor de cópia; aqui só foi medida sua versão de Linux.

## Limites

- Fotos sintéticas sem miniatura EXIF. Com fotos de câmera, outros gerenciadores de arquivos podem usar a miniatura incorporada.
- Caches do sistema quentes. Não se mede a leitura de um disco a frio.
- «Em disco» usa `sync`, que esvazia tudo o que está pendente no computador, não só a cópia: carrega a escrita de outros programas. Em uma rodada, o Faro terminou de copiar aos 42,2 s e o `sync` não retornou até os 70,0 s.
- Xvfb sem GPU nem compositor. Em um ambiente de trabalho Wayland intervêm o KWin ou outro compositor.
- Durante a bateria havia outros processos ativos no computador. As rodadas alternam a ordem; os tempos absolutos podem variar de uma bateria para outra.
- O PCManFM-Qt não foi medido: sua biblioteca `libfm-qt` não pôde ser baixada sem atualizar todo o sistema.
- O Faro decodifica em seu próprio processo os JPEG sequenciais de até quatro varreduras, em RGB ou em tons de cinza. Os progressivos, os CMYK e os incompletos continuam com o glycin, isolado.

## Como repetir

São necessários Python 3, Pillow, Tesseract com espanhol, Xvfb, xauth, xdotool, dbus-run-session, `gdbus`, `bubblewrap`, um gerenciador de serviços de usuário do systemd e os gerenciadores de arquivos.

```sh
make
# «--appimage-extract» executa o AppImage baixado: faça-o dentro do bubblewrap e sem rede.
# rf-in contém apenas o AppImage. Assim foi extraído para esta medição.
mkdir -p rf-out
bwrap --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib /lib64 --symlink usr/bin /bin \
  --ro-bind "$PWD/rf-in" /in --bind "$PWD/rf-out" /out --chdir /out \
  --unshare-all --die-with-parent --proc /proc --dev /dev \
  /in/rustyfiles-linux-x86_64.AppImage --appimage-extract
apps="--app PCManFM=/usr/bin/pcmanfm --app Thunar=/usr/bin/thunar --app Dolphin=/usr/bin/dolphin \
  --app rustyfiles=$PWD/rf-out/squashfs-root/usr/bin/rustyfiles"
python3 -B tests/bench_dolphin.py build/faro $apps --tamanos 100,1000,10000,100000 --rondas 6
python3 -B tests/bench_imagenes.py build/faro $apps --rondas 5
python3 -B tests/bench_copia_ventana.py build/faro $apps --rondas 3
python3 -B tests/bench_uso.py build/faro $apps --rondas 5
python3 -B tests/bench_copia.py build/fs.o
```

`bench_copia_ventana.py`, `bench_uso.py` e `bench_copia.py` escrevem em `~/.cache` e precisam de uns 10 GiB livres.

Também há um perfil para o PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), ainda não testado. As capturas mostram os discos do computador na barra lateral: revise-as antes de compartilhá-las.

Os infográficos são gerados a partir de `tools/infografias/datos.json` com `make infografias`, que precisa de `rsvg-convert` e `ffmpeg`. Os números são copiados das medianas da bateria e as conclusões são escritas a partir deles. `generar.py` desenha os SVG e `animar.py` os anima: faz as barras crescerem, conta os números e deixa o último quadro igual ao SVG.
