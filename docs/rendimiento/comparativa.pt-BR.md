[English](comparativa.en.md) · [中文](comparativa.zh-CN.md) · [हिन्दी](comparativa.hi.md) · [Español](comparativa.md) · [العربية](comparativa.ar.md) · [Français](comparativa.fr.md) · [বাংলা](comparativa.bn.md) · **Português** · [Русский](comparativa.ru.md) · [Bahasa Indonesia](comparativa.id.md)

# Faro 1.0 em comparação com outros gerenciadores de arquivos · 31 de dezembro de 2026

Dois testes no mesmo computador, com perfis novos e em um servidor X virtual (Xvfb) de 1440 × 960, sem compositor. As janelas medem 1170 × 744. Os números são medianas; entre colchetes, o mínimo e o máximo das rodadas.

![Abrir uma pasta com 10.000 arquivos](../infografias/apertura.gif)

- Computador: CachyOS x86-64, kernel 6.18 LTS, SDL 3.4.20, Cairo 1.18.6, GdkPixbuf 2.44.8 com glycin 2.2.6, FFmpeg 9.0.2 e bubblewrap 0.13.1.
- Faro 1.0 em desenvolvimento, sobre `8ee60c5` · SHA-256 `53e6e4b560ac96df74f49757b0259a9ee64a002c5d1a4a03967396e2116c45f2` · 4.891.392 bytes.
- PCManFM 1.4.0 (GTK 3, LXDE) · `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`.
- Thunar 4.20.10 (GTK 3, Xfce) com tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`.
- Dolphin 26.08.3 com kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`.

## Como é medido

- **Grupo próprio.** Cada gerenciador de arquivos roda em seu próprio grupo de controle (`systemd-run --user --scope`) com um barramento D-Bus privado dentro. A CPU e a memória incluem os processos que se separam da sua árvore, como os `kioworker` do Dolphin, que passam a ser filhos do init, e os serviços que o gerenciador de arquivos ativa: `tumblerd` e `xfconfd` no Thunar, e os leitores `glycin` do GdkPixbuf, isolados com `bwrap`, no PCManFM e no Thunar.
- **Serviços de sessão.** Antes do cronômetro, o barramento inicia o que um ambiente de trabalho já tem em execução: os portais e o barramento de acessibilidade. Sua inicialização e sua memória não são contadas; a CPU que gastarem depois atendendo ao gerenciador de arquivos, sim.
- **Memória.** PSS: a memória própria mais a parte que lhe cabe da memória compartilhada com outros programas. É a soma dos processos vivos do grupo.
- **Perfis.** Visualização em ícones e miniaturas de arquivos locais sem limite de tamanho. O PCManFM vem com um limite de 2 MiB, logo acima destas fotos, e o Thunar delega ao `tumbler`, do qual o limite também é removido. O tamanho de ícone é o padrão de fábrica de cada um. A configuração está em `tests/bench_apps.py`.

## Abrir uma pasta

Seis rodadas por linha com `tests/bench_dolphin.py`, alternando a ordem. São pastas de arquivos de texto vazios em tmpfs. **Visível** é o tempo até ver os dois primeiros nomes e o total de arquivos; **CPU** é a gasta até esse quadro. A RSS é a do processo da janela, com a memória compartilhada inteira.

| Arquivos | Gerenciador | Visível (ms) | CPU ao abrir (ms) | PSS do grupo (MiB) | RSS da janela (MiB) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro 1.0 | 54 [47–69] | 43 [41–53] | 16,0 | 37,1 |
| 100 | PCManFM | 139 [102–207] | 158 [143–162] | 38,5 | 51,7 |
| 100 | Thunar | 206 [194–211] | 239 [234–266] | 70,5 | 52,8 |
| 100 | Dolphin | 392 [236–644] | 238 [208–263] | 88,6 | 115,2 |
| 10.000 | Faro 1.0 | 73 [57–104] | 66 [61–70] | 19,0 | 40,0 |
| 10.000 | PCManFM | 322 [300–366] | 372 [362–393] | 46,5 | 59,7 |
| 10.000 | Thunar | 510 [493–675] | 652 [627–679] | 102,2 | 84,4 |
| 10.000 | Dolphin | 420 [310–883] | 597 [592–672] | 98,5 | 125,0 |

A PSS quase não variou entre rodadas: menos de 0,5 MiB em cada linha. Com 10.000 arquivos, o Faro mostrou a pasta 4,4 vezes antes que o PCManFM, o seguinte, com 18 % da sua CPU e 41 % da sua memória. O PCManFM e o Thunar iniciam leitores `glycin` mesmo que a pasta só tenha texto: é assim que carregam seus ícones SVG.

**Em repouso**, durante 1,5 s após abrir, o Faro gastou 1 ms de CPU em 10 das 12 rodadas. O PCManFM e o Thunar gastaram 0 ms em todas, e o Dolphin 1 ms em duas. O Faro desperta periodicamente mesmo que não haja trabalho.

## Miniaturas de fotos

Cinco rodadas por gerenciador com `tests/bench_imagenes.py`, alternando a ordem, mais uma rodada de aquecimento que não é contada. A pasta tem 48 JPEG de 4000 × 3000 (92 MiB no total), com ruído para que pesem como fotos e sem miniatura EXIF. **Completo** é a última mudança da janela antes de dois segundos sem mudanças, com as miniaturas à vista. Não contam as mudanças de 600 pixels ou menos, como um cursor piscando.

![Miniaturas de 48 fotos](../infografias/miniaturas.gif)

| Gerenciador | Visíveis | Completo (ms) | CPU (ms) | CPU por miniatura | PSS do grupo (MiB) | Processos |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro 1.0 | 24 | 507 [506–548] | 675 [639–690] | 28 ms | 26,5 [25,5–28,9] | 1 |
| PCManFM | 48 | 5.946 [5.786–6.120] | 5.986 [5.875–6.241] | 125 ms | 39,8 [39,1–40,3] | 7 |
| Thunar | 48 | 1.195 [1.141–1.761] | 1.232 [1.176–1.742] | 26 ms | 74,3 [71,9–75,0] | 12 |
| Dolphin | 48 | 1.131 [1.111–1.402] | 1.403 [1.267–1.488] | 29 ms | 118,7 [113,2–122,8] | 8 |

Com seu tamanho de ícone de fábrica, os outros mostram o dobro de miniaturas que o Faro; no Thunar, a última linha fica cortada pela borda. Por isso se compara a CPU por miniatura. O Thunar gastou 2 ms a menos que o Faro e o Dolphin 1 ms a mais. O PCManFM, que decodifica cada foto inteira com `glycin`, gastou 4,4 vezes mais. O Faro ocupou a menor memória do grupo, em um único processo, mas com a metade das miniaturas à vista: essa comparação não é feita com o mesmo número de miniaturas. Apenas o processo principal do Thunar (25,2 MiB) ocupou um pouco menos que o Faro (26,5 MiB). Seus processos:

- PCManFM: `pcmanfm` e leitores `glycin` dentro de `bwrap`.
- Thunar: `thunar`, `tumblerd`, `xfconfd` e leitores `glycin` dentro de `bwrap`.
- Dolphin: `dolphin` e sete `kioworker`.

Com o método anterior, a versão do Faro anterior a estas mudanças (`8ee60c5`) gastava 90 ms por miniatura, porque entregava a foto inteira ao glycin.

**Segunda visita.** Ao reabrir com o mesmo perfil, o Dolphin e o Thunar leram as miniaturas do seu cache em disco: 351 e 373 ms de CPU. O PCManFM voltou a gastar 6.045 ms. O Faro não guarda miniaturas em disco e gastou 708 ms.

![Faro em números](../infografias/resumen.gif)

## Cópia, uso diário e rustyfiles · 2 de janeiro de 2027

Medido com o Faro 1.1.0 mais a cópia com `fsync` agrupados, ainda não publicada (SHA-256 `8dbfe752637f81632e7705e5a3da70a3eb0195b69164ba35a8bfb39bc9eca0ba`), no mesmo computador CachyOS. As cópias, a lixeira, o uso diário e a comparação com o rustyfiles usam ext4 em um SSD NVMe; as pastas de 1.000 e 100.000 arquivos estão em tmpfs, como no primeiro teste. O computador estava com uma carga alta e variável, por isso os tempos de cópia se dispersam muito: veja os intervalos. Os números são medianas de três rodadas, salvo quando indicado o contrário; entre colchetes, o mínimo e o máximo. Cada tabela é uma bateria diferente, com outra carga: não compare tempos de uma com os de outra.

### Cópia e lixeira

Antes de publicar uma cópia, o Faro garante cada arquivo no disco com `fsync`. Até a 1.1.0 fazia isso um de cada vez; agora deixa a escrita em andamento e os garante em grupos de 32. O `cp` não garante nada, então o comparável é `cp` seguido de `sync`.

| Caso, com o motor de cópia sem janela | Faro | `cp` | `cp` + `sync` |
| --- | ---: | ---: | ---: |
| 10.000 arquivos de 4 KiB em uma pasta | 1,6 s [1,6–1,8] | 0,15 s [0,14–0,22] | 0,21 s [0,18–0,24] |
| 150 arquivos de 22 MiB | 70,9 s [69,3–72,6] | 25,8 s [19,7–26,5] | 64,2 s [60,9–64,9] |
| Um arquivo de 4 GiB | 68,3 s [67,6–76,5] | 70,2 s [52,2–88,0] | 85,1 s [71,6–101,3] |
| 20 pastas de 1.000 arquivos para a lixeira | 0,05 s [0,03–0,06] | — | 0,06 s [0,05–0,07] com `gio trash` |

No arquivo de 4 GiB e na lixeira os intervalos se sobrepõem: não há diferença demonstrada. A melhora vale ao copiar **pastas**. Se você selecionar muitos arquivos soltos, cada um é publicado separadamente e espera seu próprio `fsync`.

### Faro e rustyfiles 1.3.5 para Linux

O [rustyfiles](https://github.com/gelenmedya/rustyfiles) publica seus números no Windows 11, que usa outro motor de cópia. Aqui foi medido seu AppImage de Linux x86-64 (SHA-256 `fd18258de50565f97e1404b0da839b9158c31ed64d4e78282a43f6ff250cd618`), isolado e sem rede. A tela é virtual e não tem GPU: o rustyfiles desenha com llvmpipe, o que lhe custa tempo e memória. **Os números de abertura não valem para um ambiente de trabalho com GPU.**

| Teste | Faro | rustyfiles |
| --- | ---: | ---: |
| Abrir 1.000 arquivos | 83 ms · 13,7 MiB | 294 ms · 155,8 MiB |
| Abrir 10.000 arquivos | 86 ms · 16,3 MiB | 305 ms · 158,1 MiB |
| Abrir 100.000 arquivos | 315 ms · 42,4 MiB | 396 ms · 170,2 MiB |
| Copiar 10.000 arquivos de 4 KiB | 1,9 s [1,5–22,5] | 35,7 s [25,6–56,9] |
| Copiar 150 arquivos de 22 MiB | 40,1 s [38,9–57,0] | 91,6 s [74,8–94,6] |

O tempo de abertura vai do lançamento do programa até a última mudança da janela. A cópia vai de **Ctrl + V** até que todos os arquivos estejam com seu nome final. Segundo seu código (`crates/rf-linux/src/ops.rs`), no Linux o rustyfiles faz um `fsync` por arquivo, um de cada vez.

### Abrir pastas de 1.000 e 100.000 arquivos

Mesmo método do [primeiro teste](#abrir-uma-pasta), com seis rodadas.

| Gerenciador | 1.000: visível (ms) | 1.000: PSS (MiB) | 100.000: visível (ms) | 100.000: PSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| Faro | 59 [57–312] | 16,8 | 156 [126–247] | 45,5 |
| PCManFM | 140 [125–154] | 39,9 | 2428 [2279–2494] | 120,5 |
| Thunar | 226 [198–253] | 73,5 | 4397 [3883–4897] | 380,9 |
| Dolphin | 304 [259–15936] | 79,5 | 1293 [988–4654] | 177,2 |

### Uso diário do Faro

Somente o Faro, portanto não diz se outro faz melhor. Cinco rodadas. Os tempos vão da tecla até a mudança na tela.

| Teste | Resultado |
| --- | ---: |
| **PgDn** em 10.000 arquivos, até a primeira mudança | 17 ms [16–23] |
| Nova aba sobre 10.000 arquivos | 35 ms [29–41] |
| Memória com 1 e com 6 abas de 10.000 arquivos | 18,4 e 33,0 MiB |
| Pré-visualização de um JPEG de 12 megapixels com **Espaço** | 78 ms [76–105] |
| Buscar em subpastas entre 100.000 arquivos, desde **Ctrl + Shift + F**, com o percurso incluído | 164 ms [150–172] |
| 5 s com 1.000 renomeações por segundo: CPU do Faro | 640 ms [580–690] |
| Ver um arquivo novo um segundo depois | 150 ms [138–205] |

**A busca em subpastas para nas 100.000 entradas** e avisa que os resultados são parciais. Não foi medida a duração de cada quadro.

### Windows

Não há números do Faro no Windows porque o Faro não funciona no Windows: é escrito para Linux x86-64 e chama diretamente o seu núcleo. No WSL2 seria medido o Linux dentro de uma máquina virtual, que não é comparável com os gerenciadores de arquivos do Windows.

## Limites

- Fotos sintéticas sem miniatura EXIF. Com fotos de câmera, outros gerenciadores de arquivos podem usar a miniatura incorporada.
- Caches do sistema quentes; os testes de abertura frente a outros exploradores e de miniaturas usam arquivos em tmpfs. Não se mede a leitura de um disco a frio.
- Xvfb sem GPU nem compositor. Em um ambiente de trabalho Wayland intervêm o KWin ou outro compositor.
- Durante a bateria de testes havia outros processos ativos no computador, de 20 threads. As rodadas alternam a ordem dos gerenciadores de arquivos; os tempos absolutos podem variar de uma bateria para outra, e os números só são comparáveis dentro da mesma bateria.
- O PCManFM-Qt não foi medido: sua biblioteca `libfm-qt` não pôde ser baixada sem atualizar todo o sistema.
- O Faro 1.0 decodifica em seu próprio processo os JPEG sequenciais de até quatro varreduras, em RGB ou em tons de cinza. Os progressivos, os CMYK e os incompletos continuam com o glycin, isolado.

## Como repetir

São necessários Python 3, Pillow, Tesseract com espanhol, Xvfb, xauth, xdotool, dbus-run-session, `gdbus`, um gerenciador de serviços de usuário do systemd e os gerenciadores de arquivos.

```sh
make
apps="--app Dolphin=/usr/bin/dolphin --app PCManFM=/usr/bin/pcmanfm --app Thunar=/usr/bin/thunar"
python3 -B tests/bench_dolphin.py build/faro $apps --rondas 6
python3 -B tests/bench_imagenes.py build/faro $apps --rondas 5
python3 -B tests/bench_dolphin.py build/faro $apps --tamanos 1000,100000 --rondas 6
python3 -B tests/bench_copia.py build/fs.o
python3 -B tests/bench_uso.py build/faro --rondas 5
# squashfs-root é o que «rustyfiles-linux-x86_64.AppImage --appimage-extract» deixa
python3 -B tests/bench_rustyfiles.py build/faro squashfs-root
```

`bench_copia.py` e `bench_rustyfiles.py` escrevem em `~/.cache` e precisam de uns 10 GiB livres. A última também precisa do `bubblewrap`.

Também há um perfil para o PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), ainda não testado. As capturas ficam em `faro-bench-listado` e `faro-bench-imagenes`, dentro do diretório temporário do sistema, ou onde `--capturas` indicar. Elas mostram os discos do computador na barra lateral: revise-as antes de compartilhá-las.

Os infográficos são gerados a partir de `tools/infografias/datos.json` com `make infografias`, que precisa de `rsvg-convert` e `ffmpeg`. Os números são copiados das medianas da bateria e as conclusões são escritas a partir deles. `generar.py` desenha os SVG e `animar.py` os anima: faz as barras crescerem, conta os números e deixa o último quadro igual ao SVG.
