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

## Limites

- Fotos sintéticas sem miniatura EXIF. Com fotos de câmera, outros gerenciadores de arquivos podem usar a miniatura incorporada.
- Caches do sistema quentes e arquivos em tmpfs: não se mede a leitura de um disco a frio.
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
```

Também há um perfil para o PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), ainda não testado. As capturas ficam em `faro-bench-listado` e `faro-bench-imagenes`, dentro do diretório temporário do sistema, ou onde `--capturas` indicar. Elas mostram os discos do computador na barra lateral: revise-as antes de compartilhá-las.

Os infográficos são gerados a partir de `tools/infografias/datos.json` com `make infografias`, que precisa de `rsvg-convert` e `ffmpeg`. Os números são copiados das medianas da bateria e as conclusões são escritas a partir deles. `generar.py` desenha os SVG e `animar.py` os anima: faz as barras crescerem, conta os números e deixa o último quadro igual ao SVG.
