# Aba Programação

Gatilho: ao alterar configuração de terminal, perfil do PowerShell ou VS Code.

## Terminal
1. Configurar: fonte (Nerd Font), tema do prompt, aliases, autocomplete, histórico, shell e terminal padrão. Fonte, shell e terminal padrão são gravados no Windows Terminal e no registro; o resto no `terminal.json`.
2. Instalar outros terminais pela categoria `Terminal` do `apps.json`, entradas com `"opcional": true`. Não criar segunda lista.
3. Preferências do usuário ficam em `%APPDATA%\pc-config\terminal.json`, fora do repo. O `profile.ps1` as lê por `terminal.ps1` (`Get-TerminalPrefs`); sem o arquivo, o comportamento é o de sempre.
4. Nome de alias é validado (começa com letra, número ou `_`: `.` e `..` atingiriam a raiz do drive `Alias:`). O comando do alias é código do próprio usuário: mostrar antes de salvar.
5. O `profile.ps1` não muda de nome nem de lugar.
6. Antes de gravar `settings.json` de um terminal, fazer `.bak`.

## VS Code
1. Ver e instalar extensões de `vscode/extensions.txt`; aplicar e exportar `settings.json` e `keybindings.json`.
2. Reusar o `vscode.ps1 -SoConfig`. Aplicar sempre faz `.bak`.
3. Aplicar e exportar só aparecem depois do diff (`git diff`), com destaque para linhas com cara de segredo, e-mail ou caminho de usuário: o repo é público.
4. O app não reescreve o `extensions.txt`: é uma lista curta, escolhida à mão.

Fora daqui: git, SSH e WSL (`git.ps1`, `wsl.ps1`) até o dono pedir.

Veja também: `docs/architecture.md`
