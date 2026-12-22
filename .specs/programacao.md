# Aba Programação

Gatilho: ao alterar configuração de terminal, perfil do PowerShell ou VS Code.

## Terminal
1. Configurar: fonte (Nerd Font), tema do prompt, aliases, autocomplete, histórico, shell e terminal padrão.
2. Instalar outros terminais pela categoria `Terminal` do `apps.json`. Não criar segunda lista.
3. Preferências do usuário ficam em `%APPDATA%\pc-config\terminal.json`, fora do repo. O `profile.ps1` as lê; sem o arquivo, o comportamento é o atual.
4. Nome de alias é validado. O comando do alias é código do próprio usuário: mostrar antes de salvar.
5. O `profile.ps1` não muda de nome nem de lugar.
6. Antes de gravar `settings.json` de um terminal, fazer `.bak`.

## VS Code
1. Ver e instalar extensões de `vscode/extensions.txt`; aplicar e exportar `settings.json` e `keybindings.json`.
2. Reusar o `vscode.ps1`. Aplicar sempre faz `.bak`.
3. Exportar mostra o diff antes, porque o repo é público e settings podem ter token.

Fora daqui: git, SSH e WSL (`git.ps1`, `wsl.ps1`) até o dono pedir.

Veja também: `docs/architecture.md`
