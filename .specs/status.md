# Estado do projeto (leia isto primeiro ao retomar)

Gatilho: ao retomar o projeto e ao terminar um trabalho.

Última atualização: 2026-12-22. Repo público, branch `main`. O usuário faz o `git push`; o agente só commita.

## O que é
Scripts PowerShell que deixam um Windows 11 pronto: apps (winget com fallback choco, Python só via uv), debloat, preferências do Windows, PowerShell 7 + tema, VS Code, git/SSH, WSL e configuração de mods do Windhawk. Entrada para PC novo: `bootstrap.ps1` (uma linha, sem git instalado). Detalhes de cada script em `.specs/<script>.md`; uso em `README.md`; regras de trabalho em `AGENTS.md`.

## Matriz de testes (o que foi provado e onde)

| Script | Testado | Não testado |
|---|---|---|
| `tests.ps1` | PowerShell 5.1 e 7: sintaxe, regras do repo, restauração do Windhawk em chaves do HKCU | — |
| `install.ps1` | Sandbox limpo (rodada 3): 44 apps; fallback pro choco (Node, Git LFS, Docker); `-Exportar` na máquina do dono | Apps da Store (o Sandbox não tem Store: Wintoys, WhatsApp, Netflix, Disney+, Prime Video, Apple TV falham lá) |
| `vscode.ps1` | Sandbox limpo: 20 extensões e configs; máquina do dono; outra máquina real | — |
| `shell.ps1`, `profile.ps1` | Sandbox; máquina do dono (`-SoPerfil`); outra máquina real | Tema visual só conferido pelo dono |
| `debloat.ps1` | Sandbox sem erro (lá não há UCPD); outra máquina real (a 1ª versão deu erros do UCPD, depois corrigidos com `Set-Reg`) | A versão corrigida não rodou de novo numa máquina real |
| `bootstrap.ps1` | Sandbox (copia local, `-Passos`); seleção de passos | `irm \| iex` pela URL pública; `-Destino` num PC já configurado |
| `windhawk.ps1` | `-Exportar` e `-WhatIf` contra o Windhawk real; restauração dos 367 valores em chaves do HKCU (`tests.ps1`) | Windows limpo; escrita real em `HKLM` com admin não confirmada (o dono aplicou mudanças, mas não se sabe se pelo script ou pela interface do Windhawk) |
| `windows.ps1` | Só sintaxe, regras do `tests.ps1` e o trecho das variáveis do Python, rodado à mão | **Nunca executado por inteiro** em nenhuma máquina |
| `git.ps1` | Só sintaxe | **Nunca executado** (pede nome, e-mail e login no GitHub) |
| `wsl.ps1` | Só sintaxe | **Nunca executado** (o Sandbox não tem virtualização aninhada) |
| `sandbox.ps1` | Rodadas 1–3 completas | `-Categoria` e `-InstalarAntes`: só a geração do script foi validada, nenhuma rodada curta foi lançada |

## Decisões e o porquê
- **Ordem dos instaladores:** uv > winget > choco. O choco é só reserva (versões mais velhas). Sem winget (Sandbox, LTSC) tudo vai pelo choco.
- **Python só pelo uv:** `windows.ps1` define `PIP_REQUIRE_VIRTUALENV=1` (o pip recusa instalar fora de venv, até com `--break-system-packages`) e `UV_PYTHON_PREFERENCE=only-managed`. O Python do uv já vem com `EXTERNALLY-MANAGED`. Furo conhecido: `python -m venv` cria venv com pip; `uv venv` não.
- **Fora do `apps.json`:** jogos, runtimes (VCRedist, .NET, WindowsAppRuntime) e dependências que os apps puxam sozinhos. WireGuard saiu (o dono o usa para a empresa e não quer no repo); VPN pessoal é o Proton VPN. LocalSend cobre a transferência de arquivos na rede local.
- **Repo público:** nada de nome, e-mail, chave ou caminho de usuário. `git.ps1` pergunta na hora. `windhawk/mods.json` é público: revisar o diff antes de commitar.
- **Barra de tarefas:** o dono usa o `mac-island-dock` em modo `dock` com `hiding.autoHide=1`. O auto-ocultar é do mod; por isso o `windows.ps1` não grava `StuckRects3`.
- **Widgets:** removidos pelo pacote `MicrosoftWindows.Client.WebExperience` (o `TaskbarDa` é bloqueado pelo UCPD).
- **VS Code:** Python com Ruff, JS/TS com Prettier + ESLint, Rust com rust-analyzer + clippy; formata e corrige ao salvar; tema Dracula, ícones Material.

## Windhawk (18 mods hoje) — escolhas e cortes
Mods: ver `windhawk/mods.json`. Eixos: dock/ilha estilo macOS (`mac-island-dock`), Explorer (`gpu-accelerated-explorer-view`, `windows-11-file-explorer-styler` tema Matter, `file-operation-styler`, `file-hover-info`, `explorer-details-better-file-sizes`, `fix-explorer-white-flash`, `remove-context-menu-items`, `paste-clipboard-content-to-explorer`, `win-e-reuse-explorer`), sistema (`dark-menus`, `invisible-borders`, `modern-run-dialog-ui`, `modernize-folder-picker-dialog`, `overhaulded-alt-tab` com `Behavior.MonitorFilter=Cursor`, `macos-minimize-animation`, `smart-process-priority-ram-optimizer`, `taskbar-button-click`).

Cortados e por quê:
- `windows-11-taskbar-styler`, `taskbar-dock-animation-plus`, `taskbar-tray-system-icon-tweaks`: o `mac-island-dock` em modo dock avisa para não combinar com mods que mudam a barra; ampliação e bandeja já são do dock/ilha.
- `windows-11-notification-center-styler`, `dynamic-island-for-windows`, `recycle-bin-tray`, `taskbar-volume-control`: a ilha já tem central de notificações, ilha, lixeira e volume pela roda do mouse.
- `alt-tab-per-monitor`: o `overhaulded-alt-tab` faz o mesmo com `MonitorFilter=Cursor`. `drag-to-delete`, `mac-magnifying-cursor`: o dono não quis.
- `file-explorer-content-animation`: `duration=450`, `navigationDelay=140` e `firstOpenDelay=500` deixavam o Explorer visivelmente mais lento.
- O dono é sensível a lentidão: cada mod de Explorer é mais um gancho no `explorer.exe`. Instalar um de cada vez. Avaliado e **não** adotado: `translucent-windows` (opcional, pode pesar), `windows-animations` e `winui-context-menu-animation` (animações somam atraso).
- Se o Explorer ficar lento: `Ctrl+Alt+F9` alterna a lista do `gpu-accelerated-explorer-view` com a nativa.
- O `windhawk.ps1` **não instala nem desinstala** mods (o Windhawk não tem comando); só restaura configurações dos já instalados.

## Armadilhas aprendidas (cada uma tem teste ou nota no código)
1. **UCPD (Windows 11 24H2+):** bloqueia escrita em `TaskbarDa`, navegador padrão e associações de arquivo, até como admin. `Set-Reg` (em `lib.ps1`) vira aviso.
2. **PowerShell 5.1 + stderr redirecionado + `ErrorActionPreference='Stop'`** = aborto no primeiro texto do stderr (`uv` e `code` escrevem lá). `install`, `vscode`, `git` e `wsl` usam `Continue` e checam `$LASTEXITCODE`.
3. **Saída de programa nativo dentro de função vaza no retorno** e some do log: `| Out-Host` (feito em `install.ps1`).
4. **`Get-ItemProperty` lê DWord negativo como número sem sinal** (`-100` vira `4294967196`): usar `Get-RegValue`.
5. **No Windhawk, valor ausente não é string vazia:** a restauração precisa gravar vazios (eram 31 valores).
6. **Admin:** `IsInRole('Administrators')` falha em pt-BR (`Administradores`); usar `WindowsBuiltInRole`.
7. **winget:** pode faltar (Sandbox) ou falhar com código 1618 (MSI ocupado); o fallback pro choco cobre os dois casos.
8. **Sandbox:** sem Store, sem WSL/Docker, sem reinício. No tempo esgotado a VM continua viva (`vmmemWindowsSandbox`) e termina sozinha. `powershell -File` passa `a,b` como um texto só: use `-Command "& .\sandbox.ps1 -Passos a,b"`. `sed -i` falha em pasta mapeada.
9. **`hiding.hideWhen` do dock só vale com `hiding.autoHide=1`.**
10. **`uv python install --default` ainda exige `--preview`** (TODO no `install.ps1`).

## App desktop (decidido em 2026-12-22)
- Tauri 2 + Svelte 5 por cima dos scripts, abas Aplicativos, Otimização e Programação: `docs/roadmap.md` e `docs/adr/`.
- Fases 0 e 1 feitas: aba Aplicativos com busca, adicionar, instalar, atualizar, ícones e bandeja. Próximo passo: fase 2 (Otimização).
- O UniGetUI (já no `apps.json`) cobre boa parte da aba Aplicativos; o dono quer a própria.

Provado na fase 1 (2026-12-22, modo dev):
- Busca em winget, Store, choco, npm e PyPI; 28 ícones de 42 instalados (CLIs não têm ícone).
- Adicionar por comando grava uma linha no `apps.json` (testado e desfeito).
- Fila com apps já instalados; segunda fila recusada; fila continua com a janela fechada; "atualizar como admin" passou pelo UAC e reportou falha (não havia atualização).
- Não testado: instalação ou atualização que muda a máquina, instalar pelo resultado da busca, npm e uv na fila, botão que baixa o módulo WinGet, menu e tooltip da bandeja.
- Armadilha: `npm search --json` corrompe o JSON em pacotes com escopo; o motor usa a API do registry.

Provado em 2026-12-22 na máquina do dono, app em modo dev (`npm run tauri dev`):
- `Microsoft.WinGet.Client` 1.30.320 no 5.1 (instalado com `-Scope CurrentUser`): 163 pacotes em ~1 s; lista completa na tela em ~3,7 s.
- Elevação: UAC aceito e 5 passos com `admin: true` chegaram na tela. UAC recusado não foi testado.
- Bandeja: fechar destrói o WebView2 e mantém o processo (89 MB em build debug); segunda execução recria a janela no mesmo processo. Clique no ícone e menu (Abrir, Sair) não foram testados.
- Não testado: build de release, instalador, máquina limpa.
- Nessa sessão, winget não reconhecia lazygit, zoxide, eza, bat, fd, fzf e jq; o app mostra o que o winget responde.

Armadilhas do app:
- `uv python list --managed-python` falha se `UV_PYTHON_PREFERENCE` existe (tem teste).
- Processo filho do pwsh 7 herda `PSModulePath` e quebra o 5.1: o Rust remove a variável.
- Criar janela dentro de handler de evento trava no Windows: criar em outra thread.
- `svelte-check` com TypeScript 7 pede content mapper: TypeScript fica em `~6.0`.

## Pendências e próximos passos
- Rodar `windows.ps1` (cabe no Sandbox: `.\sandbox.ps1 -Passos windows`) e, depois, numa máquina real.
- Rodar `git.ps1` e `wsl.ps1` numa máquina real, separados, na primeira formatação.
- Testar os apps da Store e o `bootstrap.ps1` via `irm | iex` com a URL pública.
- Rodar uma rodada curta do Sandbox: `-Passos install,vscode -Categoria Midia -InstalarAntes Microsoft.VisualStudioCode`.
- TODOs no código (`git grep "# TODO"`): `debloat.ps1` sem script de desfazer; `--preview` do uv; Store pode exigir conta; o `shell.ps1` reescreve o `settings.json` do Windows Terminal e perde comentários; `vscode.ps1` não desinstala extensões removidas da lista; `windhawk.ps1` ignora subchaves aninhadas de `Settings`.
- Ideias: script de desfazer para `debloat`/`windows`; instalação automática dos mods do Windhawk (hoje impossível sem a interface).

## Como retomar
```powershell
git pull
powershell -NoProfile -File .\tests.ps1    # e também com pwsh
.\windhawk.ps1 -Exportar                   # se mexeu em mods; revise o diff (repo público)
.\vscode.ps1 -Exportar                     # se mexeu no VS Code
.\sandbox.ps1                              # rodada completa (~1 h; precisa do recurso Windows Sandbox)
```
Toda correção de bug ganha uma asserção em `tests.ps1` que falha no código antigo. Commits: um por grupo lógico, prefixo `feat|fix|docs|chore|test|refactor`, corpo explica o porquê.

Veja também: `docs/architecture.md`
