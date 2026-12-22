# Abas Terminal e VS Code

Gatilho: ao alterar configuração de terminal, perfil do PowerShell ou VS Code.

## Terminal
1. Configurar: fonte (Nerd Font) e tamanho, esquema de cores, tema do prompt, aliases, autocomplete, histórico, shell e terminal padrão. Fonte, shell e terminal padrão são gravados no Windows Terminal e no registro; o resto no `terminal.json`.
2. Instalar outros terminais pela categoria `Terminal` do `apps.json`, entradas com `"opcional": true`. Não criar segunda lista.
3. Preferências do usuário ficam em `%APPDATA%\pc-config\terminal.json`, fora do repo. O `profile.ps1` as lê por `terminal.ps1` (`Get-TerminalPrefs`); sem o arquivo, o comportamento é o de sempre.
4. Nome de alias é validado (começa com letra, número ou `_`: `.` e `..` atingiriam a raiz do drive `Alias:`). O comando do alias é código do próprio usuário: mostrar antes de salvar.
5. O `profile.ps1` não muda de nome nem de lugar.
6. Antes de gravar `settings.json` de um terminal, fazer `.bak`.
7. A prévia mostra esquema, fonte, tamanho e o prompt real (`oh-my-posh print primary`), antes de salvar. Os comandos de exemplo são fixos.
8. Esquemas: os do `settings.json` do usuário, mais os de `themes/schemes.json`. `builtin: true` é nome que o Windows Terminal já conhece; os outros são copiados para o `settings.json` quando escolhidos.
9. Prévia de Nerd Font antes de instalar: o motor baixa um `.ttf` da versão fixada em `terminal.ps1`, só para a fonte escolhida, confere o SHA-256 e guarda em `%LOCALAPPDATA%\pc-config\fonts`. Trocar a versão exige atualizar os hashes.
10. O tema do prompt é um `select` (mais um campo para outro nome): um `datalist` esconde as opções depois de escolher.

11. Alteração não salva aparece numa barra fixa, com Salvar e Descartar. A prévia fica presa no topo enquanto as escolhas rolam (janela de 640 px de altura ou mais).

## VS Code
1. Ver e instalar extensões de `vscode/extensions.txt`; aplicar e exportar `settings.json` e `keybindings.json`.
5. Listar as extensões mais baixadas do Marketplace (e buscar), com descrição e número de instalações. Qualquer id do formato `publisher.nome` pode ser instalado; a tela avisa que é código de terceiros. Preview da aparência do VS Code fica de fora.
2. Reusar o `vscode.ps1 -SoConfig`. Aplicar sempre faz `.bak`.
3. Aplicar e exportar só aparecem depois do diff (`git diff`), com destaque para linhas com cara de segredo, e-mail ou caminho de usuário: o repo é público.
4. O app não reescreve o `extensions.txt`: é uma lista curta, escolhida à mão.
7. Três seções, uma por vez: extensões do repositório, busca no Marketplace e arquivos de configuração.
6. Desinstalar extensão não pede confirmação (instalar de novo desfaz) e não mexe no `extensions.txt`.

Fora daqui: git, SSH e WSL (`git.ps1`, `wsl.ps1`) até o dono pedir.

Veja também: `docs/architecture.md`
