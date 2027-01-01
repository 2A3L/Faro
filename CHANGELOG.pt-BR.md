[English](CHANGELOG.en.md) · [中文](CHANGELOG.zh-CN.md) · [हिन्दी](CHANGELOG.hi.md) · [Español](CHANGELOG.md) · [العربية](CHANGELOG.ar.md) · [Français](CHANGELOG.fr.md) · [বাংলা](CHANGELOG.bn.md) · **Português** · [Русский](CHANGELOG.ru.md) · [Bahasa Indonesia](CHANGELOG.id.md)

# Mudanças

## 1.0.1 · 1 de janeiro de 2027

### Idiomas

- A interface está nos dez idiomas mais falados: inglês, chinês, híndi, espanhol, árabe, francês, bengali, português, russo e indonésio.
- O Faro inicia no idioma do sistema, segundo `LC_ALL`, `LC_MESSAGES`, `LANG` e `LANGUAGE`. Se esse idioma não estiver disponível, usa o inglês; com `C` ou `POSIX`, o espanhol.
- ☰ → **Idioma** troca o idioma na hora e salva a escolha em `~/.config/faro/language.v1`. Se você apagar esse arquivo, o Faro volta a seguir o sistema.
- O chinês é desenhado com as formas do chinês simplificado. O árabe é lido da direita para a esquerda dentro de cada linha; a disposição da janela não é invertida.
- A entrada no menu de aplicativos tem nome genérico, descrição e palavras-chave nos dez idiomas.
- O visualizador escreve os tamanhos com o separador decimal do sistema.

### Interface

- O título do guia de atalhos, o de Visitas, o cabeçalho de Aparência e a seta de ordenação das colunas são posicionados de acordo com a largura do texto, de modo que os textos mais longos não se sobrepõem.

### Documentação

- O README, o comparativo, as medições de desempenho e a comparação com o Dolphin estão nos dez idiomas, com uma barra para trocar de idioma no início de cada documento.

### Desenvolvimento

- Os textos traduzíveis estão em `i18n/*.po`. `make pot` regenera o modelo e a compilação converte os catálogos em tabelas dentro do executável.
- `tests/i18n.py` verifica os catálogos e `tests/language.py`, a troca de idioma e a detecção a partir do ambiente.

## 1.0 · 1 de janeiro de 2027

Primeira versão publicada. As [notas da versão](https://github.com/2A3L/Faro/releases/tag/v1.0) resumem o que ela traz.
