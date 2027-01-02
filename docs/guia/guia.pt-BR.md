[English](guia.en.md) · [中文](guia.zh-CN.md) · [हिन्दी](guia.hi.md) · [Español](guia.md) · [العربية](guia.ar.md) · [Français](guia.fr.md) · [বাংলা](guia.bn.md) · **Português** · [Русский](guia.ru.md) · [Bahasa Indonesia](guia.id.md)

# Guia de uso

Como usar o Faro: abrir arquivos, ver imagens, trabalhar com abas e painéis, atalhos, idiomas e como ele protege seus dados. Para instalá-lo, consulte o [README](../readme/README.pt-BR.md).

**Conteúdo:** [Abrir](#abrir) · [Ver imagens](#ver-imagens) · [Galeria de imagens](#galeria-de-imagens) · [Visitas](#visitas) · [Selecionar ao digitar](#selecionar-ao-digitar) · [Atalhos](#atalhos) · [Discos](#discos) · [Seleção com o mouse](#seleção-com-o-mouse) · [Trabalhar com duas pastas](#trabalhar-com-duas-pastas) · [Teclado e mouse](#teclado-e-mouse) · [Buscar e personalizar](#buscar-e-personalizar) · [Idiomas](#idiomas) · [Transferências e desfazer](#transferências-e-desfazer) · [Proteção dos dados e limites](#proteção-dos-dados-e-limites)

## Abrir

Procure **Faro** no menu de aplicativos. Abra uma pasta com um duplo clique ou selecione um item e pressione **Enter**. As imagens são abertas no [visualizador do Faro](#ver-imagens). Os demais arquivos são entregues ao aplicativo associado ao tipo deles no ambiente de trabalho. O botão direito sobre um item abre suas ações. Na galeria, nos resultados de uma busca em subpastas e sobre um link simbólico, **Abrir local** vai para a pasta que contém o arquivo, ou para a do destino dele se for um link, e o deixa selecionado. **Abrir com o Code** envia os arquivos e pastas selecionados para `code`. Para uma única pasta, **Abrir terminal aqui** inicia o Konsole nela. Ao pressionar o botão direito sobre o fundo, as duas opções usam a pasta atual do painel. Ali você também pode mostrar arquivos ocultos e atualizar a visualização.

Você também pode iniciar o Faro por um terminal. Sem argumentos, ele abre sua pasta pessoal. Se receber um arquivo, mostra a pasta que o contém.

```sh
faro
faro ~/Descargas
```

## Ver imagens

Selecione uma imagem e pressione **Espaço** para vê-la em um cartão sobre a pasta. **Enter** ou um duplo clique a abrem no visualizador, que ocupa a janela do Faro. As setas, PgUp e PgDn percorrem as imagens na ordem e com o filtro da pasta. Home e End vão para a primeira e para a última. **Esc** volta para a pasta com a imagem vista selecionada. No cartão, **Espaço** também o fecha. Abrir e fechar o cartão sem percorrer mantém a seleção que você tinha. Para marcar um arquivo sem abrir o cartão, use **Ctrl + Espaço**.

No visualizador, a roda amplia em direção ao ponteiro e arrastar desloca a imagem ampliada. **0** ajusta a imagem à janela, **1** a mostra em tamanho real e **+** e **−** mudam o zoom. **R** gira para a direita e **Shift + R** para a esquerda. A rotação afeta apenas a tela. **F** ou **F11** alternam a tela cheia e **Esc** sai dela antes de fechar. As áreas transparentes aparecem sobre um fundo quadriculado.

As ações de arquivo se aplicam à imagem visível, mesmo que você tivesse várias selecionadas. **Delete** pede confirmação e passa para a próxima. Se você mudar o nome, o visualizador continua mostrando a mesma foto. **Ctrl + C**, **Ctrl + X**, **F2** e **Ctrl + Z** funcionam da mesma forma que na pasta. O botão direito abre o menu do arquivo. **Abrir com outro aplicativo** a entrega ao aplicativo padrão do ambiente de trabalho.

O visualizador abre os formatos da [tabela](../readme/README.pt-BR.md#formatos). Duas threads leem em segundo plano e preparam também a imagem anterior e a seguinte na escala da janela. Apenas a imagem atual mantém sua resolução completa. As já vistas são guardadas ajustadas à janela, com um limite de 128 MiB, e a memória é liberada ao fechar o visualizador. As leituras simultâneas compartilham um orçamento de 1 GiB. O limite é de 256 MiB por arquivo, 100 megapixels e 32.767 pixels por lado. As animações aceitam até 192 MiB e 4.096 quadros. O visualizador não segue links simbólicos. **Enter** sobre uma imagem vinculada usa o aplicativo do sistema.

## Galeria de imagens

Para ver juntas as imagens de uma pasta e de suas subpastas, pressione o botão direito sobre a pasta e escolha **Ver imagens**. O Faro entra nela e mostra apenas as imagens que o visualizador consegue abrir, em ícones e com o caminho relativo. As pastas, os demais arquivos e os links simbólicos ficam de fora. Para a pasta atual, use o botão **Imagens**, o terceiro dos botões de visualização no canto superior direito, ao lado de **Ícones** e **Lista**, ou então **Ctrl + 3**, **Ctrl + G** ou **Ver imagens** no menu do fundo. **Ctrl + G** também serve para sair. **Ícones** e **Lista** (**Ctrl + 1** e **Ctrl + 2**) saem da galeria. O rodapé indica quantas imagens há.

Cada galeria começa com **Todas** as subpastas. O controle **Subpastas** da barra define quantos níveis são percorridos: **Nenhuma** mostra apenas a pasta, **1 nível** acrescenta as subpastas diretas, e assim por diante. Use **−** e **+** ou **Alt + −** e **Alt + +**. A partir de **Todas**, **−** passa para o nível imediatamente superior ao da imagem mais profunda. Quando o limite já não deixa nenhuma pasta de fora, o controle volta para **Todas**. Um limite menor também reduz a leitura. Se faltar espaço, o controle mostra apenas o número, e na barra mais estreita dispensa o rótulo e o **×**.

Com a ordenação por **Nome**, a galeria vai pasta por pasta: primeiro as imagens da pasta e depois as de cada subpasta, em ordem alfabética. Cada imagem de uma subpasta mostra sua pasta em uma linha e o nome do arquivo embaixo. Se não couberem, a pasta mantém a parte final e o nome mantém o início e a extensão. **Espaço**, **Enter** e o visualizador percorrem as imagens da galeria em sua ordem, e as ações de arquivo funcionam como em uma pasta. **Ctrl + F** filtra pelo caminho exibido. **Ctrl + roda** aumenta as miniaturas. **Esc** primeiro remove o aviso ou a seleção e depois sai da galeria. **Ctrl + G** e o **×** do controle também saem. Ao sair, recupera-se a visualização anterior, em ícones ou em lista, que também é herdada pelas abas abertas a partir da galeria. Cada aba tem sua galeria, e mudar de pasta a encerra. A página **Imagens** do guia (**F1**) resume os atalhos do visualizador e da galeria.

Para criar pastas ou arquivos, saia antes da galeria: dentro dela eles só seriam vistos se fossem imagens. Já **Colar** funciona. A galeria se atualiza quando uma imagem é criada, movida, apagada ou termina de ser gravada. Vale o mesmo limite da busca em subpastas: ela não segue links, e cada leitura aceita até 100.000 entradas e 8.192 subpastas.

## Visitas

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

## Selecionar ao digitar

Na visualização de arquivos, pressione uma inicial para selecionar a próxima correspondência, sem filtrar a lista. Por exemplo, se você já selecionou **Álbum**, pressione **A** para passar para **Arquivo**. Repita a letra para percorrer as correspondências de forma circular. Digite várias letras com menos de um segundo entre elas para buscar um prefixo. A comparação ignora maiúsculas e acentos. Sem correspondências, a seleção é mantida. Pressione **Enter** para abrir. Nos campos de texto você pode continuar digitando normalmente.

## Atalhos

Em **Locais → Atalhos** ficam reunidos os links criados no Faro. Selecione uma pasta ou vários itens, pressione o botão direito e escolha **Adicionar aos atalhos**. Para abrir uma pasta em outra aba, você também pode usar o clique do meio.

Os links são salvos em `$XDG_DATA_HOME/faro/Accesos directos`, normalmente `~/.local/share/faro/Accesos directos`. Não é preciso copiar os arquivos. Se dois nomes coincidirem, o Faro acrescenta um número ao novo link. **F2** muda o nome do atalho e **Delete** permite enviá-lo para a lixeira. O original é mantido. Se você mover o original, remova o atalho antigo e adicione-o novamente no novo local. **Abrir local** sobre um atalho mostra o original na pasta dele. A estrela de Favoritos continua fixando pastas individuais no painel lateral.

## Discos

Em **Computador**, um clique monta e abre uma unidade disponível. Para escolher o tipo de acesso, clique com o botão direito no disco local ou selecione-o e pressione **Shift + F10**.

- **Montar** abre uma janela com **Leitura** marcada. Marque também **Escrita** para criar, modificar ou excluir arquivos. Clique em **Confirmar** e autorize a operação se o sistema solicitar.
- **Desmontar** pede confirmação. Feche antes os arquivos que estiver usando na unidade.
- **Reparar** verifica a unidade. Se ela estiver montada, você pode escolher **Desmontar e verificar**. Quando forem necessárias permissões, clique em **Verificar**. Se nenhum erro for encontrado, o Faro informa e não oferece o reparo.

Se a montagem com acesso de escrita falhar, o Faro abre **Reparar**. Você pode tentar **Somente leitura** para copiar arquivos, se disponível. O reparo nunca começa automaticamente. Faça uma cópia de segurança, confira se a unidade selecionada está correta, marque a caixa de risco e clique em **Reparar**.

As opções dependem do formato e das ferramentas instaladas. Para NTFS, o reparo básico no Linux pode reiniciar o diário. **No Windows** explica como fazer uma verificação completa com `chkdsk X: /f`, em que `X` é a letra dessa unidade no Windows.

## Seleção com o mouse

Arraste a partir do fundo ou do espaço livre entre itens para desenhar um retângulo. Na lista, você também pode começar à direita dos nomes. Mantenha **Ctrl** pressionado para adicionar à seleção ou começar sobre um ícone. Aproxime o ponteiro da borda superior ou inferior para rolar a visualização. **Esc** recupera a seleção anterior. Se quiser copiar arrastando, comece sobre o ícone ou o nome do arquivo.

## Trabalhar com duas pastas

Use **Nova aba** ao lado de **Novo** para duplicar o local ativo. Em janelas pequenas, o botão é abreviado para **Aba** ou para o ícone de aba com um sinal de mais.

1. Abra a pasta de origem e pressione **F3** para dividir a aba. No segundo painel, use **Ctrl + L** para ir ao destino.
2. Com **F6**, volte à origem. Selecione os arquivos e arraste-os para o outro painel. Você também pode usar **Ctrl + C**, **F6** e **Ctrl + V**.
3. Se um nome estiver ocupado, escolha **Cancelar**, **Ignorar** ou **Manter ambos**. A terceira opção cria um nome livre como `foto (cópia 2).jpg`. O arquivo que já estava no destino é mantido.
4. **Ctrl + Z** desfaz o último item concluído. **F3** fecha a divisão e deixa visível o painel com foco.

A linha colorida identifica o painel ativo. Cada aba mantém suas pastas, filtros, seleções, modo de visualização, histórico e rolagem. Você pode abrir até oito abas, cada uma com um ou dois painéis. O clique do meio sobre uma pasta a abre em outra aba. Sobre uma aba, fecha-a.

## Teclado e mouse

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

**Ctrl + F** filtra a pasta visível. **Ctrl + Shift + F** percorre subpastas em segundo plano, até 100.000 entradas; se houver mais, avisa que os resultados são parciais. Ambos ignoram maiúsculas e acentos. Por exemplo, `fotografia` encontra `Fotografía`. Uma consulta com `/` busca no caminho relativo. Os resultados mostram esse caminho para distinguir nomes repetidos. Pressione **Tab** ou **↓** para passar aos arquivos e **Esc** para sair da busca.

A busca recursiva evita seguir links e limita cada varredura a 100.000 entradas, 8.192 subpastas, 32 níveis e cerca de 48 MiB estimados de índice. Se a leitura ficar incompleta, é mostrado um aviso. O custo depende do tamanho de cada árvore aberta. **F5** atualiza os resultados.

Em **Mais opções → Aparência**, escolha tema claro ou escuro, destaque menta, azul, lilás ou coral, três densidades e cinco tamanhos de ícones. Use as setas para experimentá-los, **Enter** para salvar e **Esc** para cancelar. As preferências são salvas em `$XDG_CONFIG_HOME/faro/appearance.v1`, normalmente `~/.config/faro/appearance.v1`. Os ajustes rápidos de zoom são salvos na hora.

## Idiomas

O Faro fala inglês, chinês simplificado, híndi, espanhol, árabe, francês, bengali, português do Brasil, russo e indonésio, os dez idiomas mais falados segundo o Ethnologue (2025). A primeira inicialização usa o idioma do sistema: `LC_ALL`, `LC_MESSAGES` ou `LANG`, e a lista de preferências de `LANGUAGE`. Com o locale `C` ou `POSIX`, fica em espanhol, o idioma original. Se o sistema pedir um idioma que o Faro não tem, ele usa o inglês.

Para trocá-lo, abra **Mais opções → Idioma**. Cada idioma aparece com o próprio nome. A mudança se aplica na hora e é salva em `~/.config/faro/language.v1`. Esse arquivo prevalece sobre o ambiente nas inicializações seguintes; se você apagá-lo, o Faro volta a seguir o sistema.

- As traduções estão em [i18n/](../../i18n/), em formato PO. `make pot` extrai do executável os 517 textos da interface para `i18n/faro.pot`. Ao compilar, [catalogo.py](../../tools/i18n/catalogo.py) converte os `.po` em tabelas dentro do próprio executável: não há arquivos para instalar nem gettext em tempo de execução. Se faltar uma tradução, o texto é mostrado em espanhol.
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
- Uma cópia só aparece no seu destino quando todos os seus dados estão no disco. Ao copiar uma pasta, eles são garantidos no disco em grupos de 32 arquivos, e é possível cancelar entre um arquivo e outro; se um grupo falhar, nada é publicado. Se você copiar muitos arquivos soltos, cada um é garantido separadamente e leva mais tempo que copiar a pasta que os contém.
- As movimentações e renomeações se limitam ao mesmo sistema de arquivos. Entre volumes, você pode copiar e verificar o resultado antes de decidir o que fazer com o original.
- Um lote para no primeiro erro e mantém as operações que já terminaram. Esc solicita o cancelamento. Não interrompe uma publicação já concluída.
- A lixeira exige confirmação e deixa **Cancelar** como resposta padrão. Se não houver lixeira disponível, o Faro mantém o original e indica o erro.
- A cópia mantém os dados e as permissões básicas de arquivos comuns. Não replica ACL, atributos estendidos nem relações de hard links. Uma árvore em edição simultânea não constitui um instantâneo.
- As miniaturas são calculadas em segundo plano, com limites de 24 MiB por arquivo, 36 megapixels e 16.384 pixels por lado. De um RAW são lidos apenas os primeiros 32 MiB. O cache de miniaturas e trechos tem um orçamento de 8 MiB. Em grades muito grandes, a resolução das miniaturas é ajustada. A memória de decodificação transitória é contabilizada à parte. O trecho de texto se limita a 12 linhas e 1.024 bytes. O painel evita seguir links e abrir arquivos especiais.
- Ao abrir ou modificar uma entrada, o Faro confronta sua identidade em disco com a seleção visível. Ao criar, mover, copiar ou renomear, também verifica a pasta de destino. Se uma pasta for substituída durante um diálogo, a operação é cancelada. Uma cópia ou um recorte que falhe descarta a área de transferência interna anterior.

### Miniaturas e pré-visualização

Dos RAW de câmera é usada a prévia incorporada, orientada como a foto. Os leitores isolados são iniciados somente quando necessário, recebem um descritor de arquivo, trabalham sem rede e têm limites de recursos. Vídeos de mais de 64 GiB e PDF de mais de 64 MiB são ignorados. Qual leitor cada formato usa, e o que é mostrado fora dos limites, está na [tabela de formatos](../readme/README.pt-BR.md#formatos).
