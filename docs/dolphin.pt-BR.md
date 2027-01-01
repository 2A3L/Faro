[English](dolphin.en.md) · [中文](dolphin.zh-CN.md) · [हिन्दी](dolphin.hi.md) · [Español](dolphin.md) · [العربية](dolphin.ar.md) · [Français](dolphin.fr.md) · [বাংলা](dolphin.bn.md) · **Português** · [Русский](dolphin.ru.md) · [Bahasa Indonesia](dolphin.id.md)

# Faro e Dolphin no mesmo computador

## Faro 0.2.2 e Dolphin 26.08.3

Medianas de 12 de dezembro de 2026. Com 10.000 arquivos, o Faro 0.2.2 usou **59,22 MiB a menos de memória proporcional** que o Dolphin, uma redução de 78,6 %. A PSS do Faro oscilou entre 16,08 e 16,19 MiB e a do Dolphin entre 75,29 e 75,42 MiB.

| Arquivos | Aplicativo | PSS (MiB) | RSS (MiB) | CPU inicial (ms) | CPU em repouso | Visível (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.2 | 13,20 | 34,36 | 30 | 0 % | 46,02 |
| 100 | Dolphin | 65,47 | 116,88 | 170 | 0 % | 224,48 |
| 10.000 | Faro 0.2.2 | 16,14 | 37,36 | 40 | 0 % | 44,84 |
| 10.000 | Dolphin | 75,36 | 126,62 | 525 | 0 % | 294,17 |

O SHA-256 do Faro 0.2.2 foi `b720806d681dc800d9ac067109d27b0379764256486fb068a5485c7712dfa624`. Foi utilizado o mesmo executável do Dolphin em ambas as baterias.

## Antes das mudanças · Faro 0.2.1 e Dolphin 26.08.3

Medianas de 12 de dezembro de 2026. Com 10.000 arquivos, a diferença entre medianas foi de **58,19 MiB de PSS** a favor do Faro, 78,5 % a menos. Os quatro processos do Faro ocuparam entre 15,28 e 16,03 MiB de memória proporcional e os quatro do Dolphin entre 73,88 e 75,44 MiB.

| Arquivos | Aplicativo | PSS (MiB) | RSS (MiB) | CPU inicial (ms) | CPU em repouso | Visível (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.1 | 13,05 | 34,36 | 30 | 0 % | 52,12 |
| 100 | Dolphin | 64,11 | 116,27 | 180 | 0 % | 241,75 |
| 10.000 | Faro 0.2.1 | 15,97 | 37,20 | 45 | 0 % | 49,69 |
| 10.000 | Dolphin | 74,16 | 126,37 | 525 | 0 % | 304,08 |

Hashes SHA-256 dos executáveis medidos

- Faro 0.2.1, revisão `d427749` · `df5e72db6f6e49999698ff71ec7b4e7067b830d6d927aa87275d8d3277313f8b`
- Dolphin 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`

## Método

Usamos CachyOS x86-64 e Dolphin 26.08.3. Cada bateria contém 16 processos novos, quatro por aplicativo e tamanho de pasta. As rodadas invertem tanto a ordem dos tamanhos como a dos aplicativos em cada tamanho. Há também quatro processos de calibração por bateria. Os perfis são temporários e a sessão D-Bus está isolada. As janelas de 1170 × 744 pixels iniciam em visualização de ícones sobre Xvfb de 1440 × 960, sem compositor. Ambos os aplicativos leem as mesmas pastas com 100 ou 10.000 arquivos de texto vazios em tmpfs, criados em ordem inversa. Os caches do sistema são mantidos quentes.

- **Visível** mede desde antes de iniciar o processo até que apareçam juntos os nomes ALFA.txt e BETA.txt e o contador total. A calibração localiza ou verifica os recortes com OCR fora do cronômetro. Durante as rodadas os pixels são comparados a cada 2 ms aproximadamente. São verificados posição e tamanho, PID dono da janela, SHA-256 de `/proc/PID/exe`, biblioteca gráfica e permanência do conteúdo.
- **CPU inicial** soma o tempo de usuário e de kernel de todas as threads do processo até esse mesmo quadro. Pode superar o tempo de relógio por causa do trabalho em paralelo. É medida em `/proc/PID/stat` com resolução de 10 ms por contador.
- **CPU em repouso** usa a diferença entre contadores depois de esperar 0,8 s e durante cerca de 1,5 s. 100 % equivale a um núcleo. Um zero indica que não foi observado incremento com essa resolução.
- **PSS** distribui a memória compartilhada entre processos. **RSS** a contabiliza inteira para cada processo. As duas vêm de três leituras de `/proc/PID/smaps_rollup` separadas por 0,5 s. Toma-se a mediana de cada processo e depois a mediana entre rodadas.

Os números abrangem o processo da janela. Ficam de fora os serviços auxiliares, a GPU, o KWin, a configuração pessoal, a leitura de discos a frio, as miniaturas reais e as operações de rede. As páginas compartilhadas e a carga de outros programas podem mudar os resultados. Compare os dois aplicativos dentro de cada bateria.

## Como repetir

São necessários Python 3, Pillow, Tesseract com espanhol, Xvfb, xauth, xdotool, dbus-run-session, um gerenciador de serviços de usuário do systemd e os aplicativos.

```sh
python3 -B tests/bench_dolphin.py build/faro --app Dolphin=/usr/bin/dolphin --rondas 4
```

Sem `--app` compara com o Dolphin. Aceita várias `--app Nombre=ruta`; há um perfil próprio para Dolphin, PCManFM-Qt, PCManFM e Thunar (`tests/bench_apps.py`). As capturas da calibração ficam em `faro-bench-listado`, dentro do diretório temporário do sistema.

O harness de medição atual não mede da mesma forma que as baterias acima, portanto seus números não podem ser comparados com os delas:

- Cada processo roda em seu próprio grupo de controle, com um barramento D-Bus privado dentro. A CPU é a de todo o grupo, com os serviços que o aplicativo ativa: os `kioworker` do Dolphin, `tumblerd` e `xfconfd` do Thunar, etc.
- Antes do cronômetro, esse barramento inicia o que um ambiente de trabalho já tem em execução: os portais (`xdg-desktop-portal`, o de documentos e o de permissões) e o barramento de acessibilidade. Sua inicialização e sua memória não são contadas; a CPU que gastarem depois atendendo ao aplicativo, sim.
- Além da PSS e da RSS do processo da janela, `pss_grupo_MiB` soma a PSS do restante do grupo. `comm` lista os processos medidos e `servicios_sesion` os serviços descontados.
- Os dois nomes e o total são localizados por OCR em qualquer ponto da janela, sem posições fixas por aplicativo.
