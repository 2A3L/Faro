[English](rendimiento.en.md) · [中文](rendimiento.zh-CN.md) · [हिन्दी](rendimiento.hi.md) · [Español](rendimiento.md) · [العربية](rendimiento.ar.md) · [Français](rendimiento.fr.md) · [বাংলা](rendimiento.bn.md) · **Português** · [Русский](rendimiento.ru.md) · [Bahasa Indonesia](rendimiento.id.md)

# Desempenho do Faro · 12 de dezembro de 2026

Medições do Faro 0.2.1 em comparação com suas próprias variantes. Os números do Faro 1.0 e a comparação com outros gerenciadores de arquivos estão em [comparativa.pt-BR.md](comparativa.pt-BR.md).

## Faro 0.2.1 com abas e painel duplo

Com 10.000 arquivos, o Faro 0.2.1 usou **18,91 MiB de memória proporcional (PSS)**. As funções novas acrescentaram 0,28 MiB em relação à versão leve anterior nesse teste. A variação entre rodadas de ambos os clientes SDL3 se sobrepõe. Os tempos não permitem garantir que um seja mais rápido que o outro. Ambas as variantes de GTK demoraram mais e ocuparam mais memória nas oito rodadas com 10.000 arquivos.

Medianas de 64 execuções no Xvfb, oito por linha. Alternamos a ordem dos quatro clientes em cada tamanho de pasta. Inicialização e entrada incluem o contador exato de arquivos na tela. Os tempos estão em milissegundos e a memória em MiB.

| Arquivos | Variante | Inicialização | Entrar | Filtrar | RSS | PSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.1 | 58,03 | 8,18 | 4,31 | 34,41 | 15,96 |
| 100 | SDL3 `b6679d8` | 56,45 | 10,58 | 4,30 | 34,25 | 15,86 |
| 100 | GTK 4 com Cairo | 207,51 | 34,61 | 14,57 | 177,70 | 130,44 |
| 100 | GTK 4 sem GL nem Vulkan | 138,46 | 35,17 | 21,33 | 59,78 | 35,14 |
| 10.000 | Faro 0.2.1 | 54,27 | 24,30 | 4,40 | 37,35 | 18,91 |
| 10.000 | SDL3 `b6679d8` | 58,98 | 26,40 | 4,36 | 37,03 | 18,63 |
| 10.000 | GTK 4 com Cairo | 287,25 | 105,76 | 40,61 | 197,27 | 149,95 |
| 10.000 | GTK 4 sem GL nem Vulkan | 226,19 | 111,69 | 40,20 | 78,79 | 54,34 |

Foi medido o processo principal em uma janela de 1170 × 744 com arquivos vazios em tmpfs e caches do sistema quentes. Compare linhas da mesma bateria. A carga do computador e a distribuição das páginas compartilhadas mudam entre testes. O SHA-256 do Faro 0.2.1 foi `df5e72db6f6e49999698ff71ec7b4e7067b830d6d927aa87275d8d3277313f8b`.

### Duas pastas com 10.000 arquivos

Em cinco ciclos dentro do mesmo processo, os dois painéis visíveis usaram uma mediana de **26,46 MiB PSS** e 44,59 MiB RSS. Em cinco intervalos de repouso de dois segundos não foram registrados ticks de CPU. Ao fechar as visualizações, os monitores de pastas voltaram de seis para quatro e os descritores se mantiveram em treze. A memória proporcional se estabilizou em torno de 26,5 MiB nos últimos três ciclos e ficou acima dos 16,15 MiB da aba de controle no início. Ao sair, o processo foi liberado.

### Troca de arquivos

Foi verificada a cópia pela área de transferência em ambas as direções com o Dolphin 26.08.3 em um KWin virtual. O arrastar em ambas as direções foi testado no Sway sobre Wayland e no X11. Estes testes verificam a interoperabilidade. Não medem o desempenho do Dolphin nem o da sessão pessoal do KDE.

---

## Primeira migração para SDL3, revisão `b6679d8`

No teste com 10.000 arquivos, o cliente SDL3 utilizou **15,18 MiB de memória proporcional** contra 143,05 MiB do cliente GTK 4 com Cairo. O controle adicional de GTK com GL e Vulkan desativados usou 52,91 MiB. A diferença se manteve nas seis rodadas em relação a ambas as variantes.

## Resultados em X11 isolado

Medianas de seis processos novos por linha. Cada rodada mudou a ordem dos três clientes. Houve 36 execuções válidas, além das calibrações. Os tempos estão em milissegundos e as memórias em MiB.

| Arquivos | Variante | Inicialização | Entrar | Filtrar | RSS | PSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | SDL3 | 46,72 | 8,50 | 4,33 | 34,20 | 14,16 |
| 100 | GTK 4 com Cairo | 150,28 | 27,78 | 11,75 | 177,74 | 126,78 |
| 100 | GTK 4 sem GL nem Vulkan | 107,01 | 29,25 | 10,55 | 59,95 | 34,36 |
| 10.000 | SDL3 | 46,69 | 20,02 | 4,26 | 36,95 | 15,18 |
| 10.000 | GTK 4 com Cairo | 220,99 | 82,00 | 40,81 | 197,28 | 143,05 |
| 10.000 | GTK 4 sem GL nem Vulkan | 178,44 | 91,39 | 40,81 | 79,21 | 52,91 |

Com 10.000 entradas, as seis medições do cliente leve ficaram entre 43,02 e 51,50 ms de inicialização, 18,14 e 25,67 ms ao entrar, e 3,78 e 4,83 ms ao filtrar. Sua RSS oscilou entre 36,84 e 37,11 MiB e a PSS entre 15,12 e 18,75 MiB. A memória proporcional distribui as páginas compartilhadas entre processos e pode variar com outros aplicativos abertos.

## Como repetir a comparação

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

- CachyOS x86-64, SDL 3.4.20, GTK 4.24.1. Xvfb de 1440 × 960 a 24 bits e janela de 1170 × 744. Cada processo abriu um perfil temporário limpo. Os arquivos de teste estavam vazios em um tmpfs e os caches do sistema foram mantidos.
- Inicialização e entrada terminam quando se veem na tela os dois primeiros nomes ordenados e o total exato. A referência é calibrada por OCR fora do cronômetro. O filtro termina quando se vê um único resultado e seu contador. O script também informa quando o primeiro nome aparece.
- Cada dado de memória usa três amostras do processo principal tomadas em repouso. Os serviços auxiliares, o ambiente de trabalho completo, as bibliotecas de imagens reais e o armazenamento a frio ficam fora desta comparação.
- O teste funcional de 10.000 arquivos verifica além disso o primeiro rótulo visível antes de mover o foco, ao pressionar Home e ao voltar de outra pasta. Uma pasta de controle com um único arquivo fornece a referência.

## Wayland

Em um compositor wlroots isolado sobre Xvfb com Pixman, o cliente Wayland nativo abriu uma pasta, mudou de tamanho, navegou pelo teclado e fechou com o botão da janela a 100 % e a 150 %. Depois de navegar em uma pasta com um arquivo foram observados 14,25 e 21,39 MiB de PSS respectivamente. Os mapas do processo não continham GTK, Qt, libdecor, GL, LLVM nem Vulkan. Esta verificação não mede os tempos no KWin nem o consumo de uma galeria de imagens.

## Executáveis verificados

| Cliente | SHA-256 do executável |
| --- | --- |
| SDL3 da migração, revisão `b6679d8` | `102a9e68683f95de823699b6d6f9c0dc5ba516ff5ec34654fd58afd89e4cda67` |
| GTK anterior, revisão `dd30b9a` | `e2adbc5c5b6ca51d69c10a88d00babe744384544a2685694bad2c0836b2d7a85` |

Os hashes identificam os binários medidos. Uma compilação em outro caminho ou com outras ferramentas pode incluir símbolos de depuração diferentes.
