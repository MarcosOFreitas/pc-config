# shell.ps1 + profile.ps1

Gatilho: ao alterar `shell.ps1` ou `profile.ps1`.

## Objetivo
Deixar o PowerShell 7 como shell do dia a dia, com tema, autocomplete e aliases.

## Requisitos: shell.ps1
- Sem `-SoPerfil`: roda `install.ps1 -Categoria Terminal` (exige admin); se ele falhar, sai com erro sem configurar o perfil. Com `-SoPerfil` não precisa de admin.
- Perfil, Windows Terminal e terminal padrão usam as funções de `terminal.ps1`, as mesmas do app.
- `$PROFILE` do pwsh passa a conter só o carregamento de `<repo>\profile.ps1`, protegido por `Test-Path`: se o repo mudar de pasta, avisa em vez de dar erro. Perfil antigo vira `.bak`. Se já aponta para o repo, não mexe.
- Instala a Meslo Nerd Font (`oh-my-posh font install meslo`).
- Windows Terminal: perfil padrão = PowerShell 7 (`{574e775e-4f2a-5b96-ac1e-a2962a402336}`), fonte `MesloLGM Nerd Font` (só o nome da fonte muda; tamanho e peso ficam). Lido como UTF-8. `settings.json` antigo vira `.bak`.
- Windows Terminal vira o terminal padrão do Windows (`HKCU:\Console\%%Startup`).

## Requisitos: profile.ps1
- Preferências de `%APPDATA%\pc-config\terminal.json` (tema, sugestões, Tab, histórico, aliases), se houver. Aliases do app entram por último e vencem os do perfil.
- Tema Oh My Posh `amro`, cópia local em `themes/amro.omp.json` (funciona offline).
- PSReadLine: sugestões do histórico em lista, Tab = menu, setas buscam no histórico. Falha de predição em saída redirecionada é ignorada.
- Completions: `winget`, `gh`, `uv`. `zoxide` (`z`).
- Aliases do README. Cada um só é criado se a ferramenta existir.

## Decisões
- O PowerShell 5.1 não é removido: faz parte do Windows e o sistema depende dele.

## TODO
- Reescrever o `settings.json` do Windows Terminal perde comentários.

Veja também: `docs/architecture.md`
