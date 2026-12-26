# Estado do projeto (leia isto primeiro ao retomar)

Gatilho: ao retomar o projeto e ao terminar um trabalho.

Última atualização: 2026-12-26. Repo público, branch `main`. O usuário faz o `git push`; o agente só commita.

## O que é
Scripts PowerShell que deixam um Windows 11 pronto: apps (winget com fallback choco, Python só via uv), debloat, preferências do Windows, PowerShell 7 + tema, VS Code, git/SSH, WSL e configuração de mods do Windhawk. Entrada para PC novo: `bootstrap.ps1` (uma linha, sem git instalado). Detalhes de cada script em `.specs/<script>.md`; uso em `README.md`; regras de trabalho em `AGENTS.md`.

## Matriz de testes (o que foi provado e onde)

| Script | Testado | Não testado |
|---|---|---|
| `tests.ps1` | PowerShell 5.1 e 7: sintaxe, regras do repo, restauração do Windhawk e aplicar/desfazer ajustes em chaves do HKCU (`powercfg` falso) | — |
| `install.ps1` | Sandbox limpo (rodada 3): 44 apps; fallback pro choco (Node, Git LFS, Docker); `-Exportar` na máquina do dono | Apps da Store (o Sandbox não tem Store: Wintoys, WhatsApp, Netflix, Disney+, Prime Video, Apple TV falham lá) |
| `vscode.ps1` | Sandbox limpo: 20 extensões e configs; máquina do dono; outra máquina real | — |
| `shell.ps1`, `profile.ps1` | Sandbox; máquina do dono (`-SoPerfil`); outra máquina real | Tema visual só conferido pelo dono |
| `debloat.ps1` | Sandbox sem erro, já lendo o `tweaks.json` (lá não há UCPD nem apps da Store para remover); outra máquina real (versão anterior) | A versão atual em máquina real; remoção de app pelo `tweaks.ps1` |
| `bootstrap.ps1` | Sandbox (copia local, `-Passos`); seleção de passos | `irm \| iex` pela URL pública; `-Destino` num PC já configurado |
| `windhawk.ps1` | `-Exportar` e `-WhatIf` contra o Windhawk real; restauração dos 367 valores em chaves do HKCU (`tests.ps1`) | Windows limpo; escrita real em `HKLM` com admin não confirmada (o dono aplicou mudanças, mas não se sabe se pelo script ou pela interface do Windhawk) |
| `windows.ps1` | Sandbox sem erro, depois do `debloat.ps1`; o trecho das variáveis do Python, rodado à mão | Máquina real; troca de idioma e teclado |
| `git.ps1` | Só sintaxe | **Nunca executado** (pede nome, e-mail e login no GitHub) |
| `wsl.ps1` | Só sintaxe | **Nunca executado** (o Sandbox não tem virtualização aninhada) |
| `sandbox.ps1` | Rodadas 1–3 completas | `-Categoria` e `-InstalarAntes`: só a geração do script foi validada, nenhuma rodada curta foi lançada |

## Decisões e o porquê
- **Ordem dos instaladores:** uv > winget > choco. O choco é só reserva (versões mais velhas). Sem winget (Sandbox, LTSC) tudo vai pelo choco.
- **Python só pelo uv:** `windows.ps1` define `PIP_REQUIRE_VIRTUALENV=1` (o pip recusa instalar fora de venv, até com `--break-system-packages`) e `UV_PYTHON_PREFERENCE=only-managed`. O Python do uv já vem com `EXTERNALLY-MANAGED`. Furo conhecido: `python -m venv` cria venv com pip; `uv venv` não.
- **Fora do `apps.json`:** jogos, runtimes (VCRedist, .NET, WindowsAppRuntime) e dependências que os apps puxam sozinhos. WireGuard saiu (o dono o usa para a empresa e não quer no repo); VPN pessoal é o Proton VPN. LocalSend cobre a transferência de arquivos na rede local.
- **Repo público:** nada de nome, e-mail, chave ou caminho de usuário. `git.ps1` pergunta na hora. `windhawk/mods.json` é público: revisar o diff antes de commitar.
- **Barra de tarefas:** o dono usa o Smooth (`extras.ps1`, desde 2026-12-26). Antes era o `mac-island-dock`; o `windows.ps1` segue sem gravar `StuckRects3`.
- **Widgets:** removidos pelo pacote `MicrosoftWindows.Client.WebExperience` (o `TaskbarDa` é bloqueado pelo UCPD).
- **VS Code:** Python com Ruff, JS/TS com Prettier + ESLint, Rust com rust-analyzer + clippy; formata e corrige ao salvar; tema Dracula, ícones Material.

## Windhawk (16 mods no `mods.json`) — escolhas e cortes
Mods: ver `windhawk/mods.json`. Eixos: Explorer (`gpu-accelerated-explorer-view`, `windows-11-file-explorer-styler` tema Matter, `file-operation-styler`, `file-hover-info`, `explorer-details-better-file-sizes`, `fix-explorer-white-flash`, `remove-context-menu-items`, `paste-clipboard-content-to-explorer`, `win-e-reuse-explorer`), sistema (`dark-menus`, `invisible-borders`, `modern-run-dialog-ui`, `modernize-folder-picker-dialog`, `macos-minimize-animation`, `smart-process-priority-ram-optimizer`, `taskbar-button-click`).

Cortados e por quê:
- `windows-11-taskbar-styler`, `taskbar-dock-animation-plus`, `taskbar-tray-system-icon-tweaks`: o `mac-island-dock` em modo dock avisa para não combinar com mods que mudam a barra; ampliação e bandeja já são do dock/ilha.
- `windows-11-notification-center-styler`, `dynamic-island-for-windows`, `recycle-bin-tray`, `taskbar-volume-control`: a ilha já tem central de notificações, ilha, lixeira e volume pela roda do mouse.
- `overhaulded-alt-tab`, `alt-tab-per-monitor`: o Alt+Tab é o do Smooth (`alt_tab` em `%LOCALAPPDATA%\Smooth\config.toml`). `drag-to-delete`, `mac-magnifying-cursor`: o dono não quis.
- `file-explorer-content-animation`: `duration=450`, `navigationDelay=140` e `firstOpenDelay=500` deixavam o Explorer visivelmente mais lento.
- O dono é sensível a lentidão: cada mod de Explorer é mais um gancho no `explorer.exe`. Instalar um de cada vez. Avaliado e **não** adotado: `translucent-windows` (opcional, pode pesar), `windows-animations` e `winui-context-menu-animation` (animações somam atraso).
- Se o Explorer ficar lento: `Ctrl+Alt+F9` alterna a lista do `gpu-accelerated-explorer-view` com a nativa.
- O `windhawk.ps1` **não instala nem desinstala** mods (o Windhawk não tem comando); só restaura configurações dos já instalados.

## Auditoria de engenharia corrigida (2026-12-26)
- Corrigidos com teste: resquícios do Windows PowerShell, desfazer bloqueado, reaplicar, `apps.json` sem `.bak`, `$PROFILE` com repo movido. Novos: log, parar fila, limite de consulta, pasta em Ajustes, CI. Ícones: 12,3 s para 5,9 s.
- Provado: `tools/check.ps1` verde; app em modo dev (ícones, parar fila antes do 1º item, forçar parada, pasta inválida, trocar e voltar).
- Não provado: parar no meio de uma fila elevada; app instalado (release). Sandbox (`tweaks,desinstalar,debloat,windows`): 75 de 75 desfazer iguais, desinstalação sem sobra, `debloat` e `windows` sem erro.
- Não corrigido (aceito, `security.md`): filho elevado roda scripts de pasta gravável pelo usuário. Sem teste de componente da interface (pediria dependência nova).

## Armadilhas aprendidas (cada uma tem teste ou nota no código)
1. **UCPD (Windows 11 24H2+):** bloqueia escrita em `TaskbarDa`, navegador padrão e associações de arquivo, até como admin. `Set-Reg` (em `lib.ps1`) vira aviso.
2. **PowerShell 5.1 + stderr redirecionado + `ErrorActionPreference='Stop'`** = aborto no primeiro texto do stderr (`uv` e `code` escrevem lá). `install`, `vscode`, `git` e `wsl` usam `Continue` e checam `$LASTEXITCODE`.
3. **Saída de programa nativo dentro de função vaza no retorno** e some do log: `| Out-Host` (feito em `install.ps1`).
4. **`Get-ItemProperty` lê DWord negativo como número sem sinal** (`-100` vira `4294967196`): usar `Get-RegValue`.
5. **No Windhawk, valor ausente não é string vazia:** a restauração precisa gravar vazios (eram 31 valores).
6. **Admin:** `IsInRole('Administrators')` falha em pt-BR (`Administradores`); usar `WindowsBuiltInRole`.
7. **winget:** pode faltar (Sandbox) ou falhar com código 1618 (MSI ocupado); o fallback pro choco cobre os dois casos.
8. **Sandbox:** sem Store, sem WSL/Docker, sem reinício. No tempo esgotado a VM continua viva (`vmmemWindowsSandbox`) e termina sozinha. `powershell -File` passa `a,b` como um texto só: use `-Command "& .\sandbox.ps1 -Passos a,b"`. `sed -i` falha em pasta mapeada.
9. **`hiding.hideWhen` do `mac-island-dock` só vale com `hiding.autoHide=1`** (vale se o mod voltar).
10. **`uv python install --default` ainda exige `--preview`** (TODO no `install.ps1`).
11. **`rustyfiles` não está no winget:** entra só pelo choco (pacote da comunidade, que baixa o `Setup.exe` das releases oficiais com SHA256). Uma cópia portátil já instalada não é detectada, e o choco instala uma segunda. A instalação pelo choco não foi testada (2026-12-26).

## Smooth, WinRust e Flow Launcher (2026-12-26)
- `extras.ps1` (ver `extras.md`). O dono testou e **ficou com o Smooth**; o `mac-island-dock` saiu do `mods.json` e foi desligado na máquina. WinRust fica no repo (baixar e testar) e **não é instalado na máquina do dono** (decisão dele).
- Alt+Tab: o dono escolheu o do Smooth; o `overhaulded-alt-tab` saiu do `mods.json` e foi desligado na máquina.
- Flow Launcher saiu do `apps.json`: o dono desinstalou e usa a busca rápida do `rustyfiles` (Alt+Space).
- Visto na máquina do dono: 12 mods instalados, contra 18 no `mods.json`; reexportar quando o dono confirmar que os 6 saíram de propósito.

## App desktop (decidido em 2026-12-22)
- Tauri 2 + Svelte 5 por cima dos scripts, abas Aplicativos, Otimização, Personalização, Terminal, VS Code e Ajustes: `docs/roadmap.md` e `docs/adr/`.
- Fases 0 a 4 feitas. A 4 são ajustes pedidos pelo dono: categorias próprias, presets e ponto de restauração, Personalização, Ajustes, prévia do terminal e extensões mais baixadas.
- Fase 5: desinstalar (com resquícios), extensões removíveis, lista ou blocos, filtros e animações, ícones do relógio, prévia de Nerd Font, Terminal e VS Code em abas separadas.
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

Provado na fase 2 (2026-12-22):
- Sandbox (`.\sandbox.ps1 -Passos tweaks`): 49 de 49 aplicados e detectados; 28 de 28 com desfazer voltaram ao estado anterior.
- No app em modo dev: estado real (35 de 49 na máquina do dono) e aviso antes de remover app. Nada foi aplicado nessa máquina.
- Não testado: aplicar ou desfazer pelo botão do app (UAC), remover app de verdade (o Sandbox não tem apps da Store), ponto de restauração criado com sucesso.
- O Sandbox achou dois erros no desfazer de energia (valor gravado no plano errado; padrão escrito sobre o que nunca foi aplicado), os dois com teste.
- Máquina do dono: o `debloat.ps1` antigo criava um plano "Desempenho Máximo" por execução; há cerca de 15 cópias (`powercfg /list`). O atual não cria mais; as antigas não foram apagadas.

Provado na fase 3 (2026-12-22):
- App em modo dev: alias salvo pela tela, executado num `pwsh` real; `settings.json` do Windows Terminal intacto.
- Sandbox (`shell,vscode,programacao`): `shell.ps1` sem erro, opcionais fora da instalação, fonte instalada pela fila. Achou a fonte "NF" não listada e o `-InstalarAntes` sem `--source` (corrigidos, com teste; sem nova rodada ainda). Por isso VS Code, extensão e preferências não foram provados no Sandbox.
- No Sandbox, o Controle de Aplicativo bloqueia o `zoxide` do winget e o pacote `wget` do choco falha.

Provado na fase 4 (2026-12-22):
- App em modo dev, só olhando: cinco abas, tema claro com texto grande, categoria criada e excluída (o `apps.json` voltou igual), preset marcando itens, prévia trocando esquema e tamanho, lista do Marketplace.
- Sandbox (`shell,vscode,programacao,personalizacao`, build 26300): barra em cima, alinhamento, busca, segundos e ícone da área de trabalho conferidos por captura de tela; auto-ocultar sobrevive ao reinício do Explorer; 20 de 20 extensões; fonte `NF` listada; prompt e Marketplace respondem.
- Salvar fonte, tamanho e esquema: só na máquina do dono, sobre cópias dos arquivos. No Sandbox o Windows Terminal nunca é aberto, então não há `settings.json`.
- Não testado: salvar pela tela com prévia nova, ponto de restauração real (UAC), ícones de sistema pelo mod do Windhawk (não instalado), ícones de bandeja e barra em outros monitores, instalar extensão pela lista, menus por teclado e leitor de tela.
- No Sandbox, salvar preferências do terminal falhava por causa do `{}` abaixo; corrigido com teste e provado em nova rodada (`shell,programacao`): o alias salvo responde num `pwsh` novo.
- Visto no Sandbox: o Controle de Aplicativo bloqueia o `zoxide.exe` e o `profile.ps1` mostra o erro ao abrir. Não visto em máquina real.

Provado na fase 5 (2026-12-22):
- Sandbox (`-Passos desinstalar`): lazygit e 7-Zip instalados, desinstalados por completo, resquícios listados e removidos (Lixeira; chave exportada em `.reg`).
- App em modo dev, só olhando: lista, blocos, barra de seleção, menu do app, diálogo de desinstalar (cancelado), diálogo de revisão dos resquícios (com dados falsos), prévia da JetBrains Mono, ícones perto do relógio, botões de desinstalar extensão, tema claro.
- Nada foi desinstalado na máquina do dono. Não testado: desinstalar pelos botões do app, purge de app de choco, npm, uv ou da Store, resquício que precisa de admin, desinstalar extensão, instalar fonte pela tela nova, chave do ícone do relógio.

Fase 6 (2026-12-22), revisão de UI/UX pedida pelo dono (13 itens e barra lateral). Provado em modo dev, a 800, 1100 e 1920 px:
- Telas por captura; barra lateral, categorias, busca e teclado (ordem e foco visível) por script; contraste dos campos e nomes curtos com teste.
- Não testado: leitor de tela, zoom do sistema, salvar pelo Terminal e pelos alternadores novos (gravam na máquina), telas de erro e de carregamento.

Instalador (2026-12-22):
- `npm run tauri build` gera `PC-Config_0.1.0_x64-setup.exe` (NSIS, por usuário, 2 MB). `cargo test` cobre a cópia dos scripts. `npm audit` e `cargo audit` sem vulnerabilidade (3 avisos de crate sem manutenção, só de Linux).
- No Windows Sandbox o Controle de Aplicativo bloqueou o instalador por não ser assinado, e o `tools/installer_check.ps1` nunca rodou até o fim.
- Na máquina do dono (Controle de Aplicativo desligado), com o instalador em modo silencioso: instalou, abriu, copiou os scripts para `~\pc-config`, listou os 56 apps, exportou, importou (somar, substituir, arquivo malicioso recusado), abriu as outras abas e desinstalou (ficaram `~\pc-config` e os logs). Reinstalado no fim.
- Não testado: instalador com janela, SmartScreen (arquivo baixado da internet), instalar ou atualizar um app pelo app instalado.
- Assinatura de código é condição para distribuir a quem tem a proteção ligada.
- Cartão de progresso e recolher categorias: vistos no navegador com motor falso, não numa instalação real.

Exportar e importar lista (2026-12-22): regras com `cargo test` e percorridas no app instalado. Não testado: escolher o arquivo pela janela do Windows (o teste entregou o arquivo ao campo por script).

Recomendados (2026-12-22): `recommended.json` com 63 apps. No app em modo dev: 63 listados em 9 categorias, 21 instalados, diálogo de adicionar (cancelado) e volta para a lista pela barra lateral. Não testado: instalar um app recomendado; a versão instalada no PC do dono é anterior. A lista é fixa: revisar os IDs quando o `winget` renomear pacote.

Debloat ampliado (2026-12-22): 107 ajustes em 14 categorias (84 baixo, 18 médio, 5 alto). Os novos têm `scripts` vazio: `debloat.ps1` e `windows.ps1` aplicam os mesmos 37 e 13 de antes (conferido). Valores de registro lidos do projeto público Raphire/Win11Debloat e de políticas do Windows. Provado: detecção dos 107 na máquina do dono sem erro, filtro de nível, categorias, confirmação de risco alto (cancelada); aplicar e desfazer em chaves de teste. Sandbox (`-Passos tweaks`): ponto de restauração criado, os 107 aplicados e detectados, 75 de 75 comparáveis voltaram ao estado anterior (`indexacao` já vinha desativada lá; desfazer volta ao padrão do Windows). **Não provado: o efeito visível de cada ajuste** (o Sandbox não tem Copilot, Recall, OneDrive nem UCPD) e nenhum ajuste novo foi aplicado numa máquina real. App instalado no PC do dono atualizado com o debloat ampliado.

Armadilhas do app:
- PowerShell 5.1 grava `{}`, não `null`, para comando que não devolveu nada (`return` seco, `$(if ...)` sem `else`): a tela entende como verdadeiro. Usar `return $null` e `else { $null }`.
- `HideSCANetwork`, `HideSCAVolume` e esconder o idioma pelo registro não funcionam no build 26300.
- Matar o `explorer.exe` perde a troca de auto-ocultar.
- `settings.svelte.ts` e `Settings.svelte` colidem no Windows (maiúsculas).
- `datalist` só oferece o que combina com o texto do campo: depois de escolher, as outras opções somem. Para lista fixa, usar `select`.
- "Ícones sem cor" vale para os ícones da interface; logos dos apps ficam coloridos.
- Script de teste que dirige a interface precisa escolher o elemento pela aba certa: um seletor genérico desligou o auto-ocultar da máquina do dono (religado em seguida).
- `uv python list --managed-python` falha se `UV_PYTHON_PREFERENCE` existe (tem teste).
- Processo filho do pwsh 7 herda `PSModulePath` e quebra o 5.1: o Rust remove a variável.
- O nome que o Windows mostra ("7-Zip") não sai do ID (`7zip.7zip`) e o módulo do winget pode faltar: o `uninstall.ps1` usa a entrada de desinstalação que sumiu.
- `bind:group` não agrupa entre instâncias de um componente: marcar um app desmarcava o outro.
- Windows com os efeitos de animação desligados faz o WebView2 responder `prefers-reduced-motion`: toda animação do app some.
- Elemento `position: absolute` sem pai posicionado (texto só para leitor de tela) estica a página e cria uma segunda barra de rolagem.
- `position: sticky` não passa da própria linha num item de grid: o cartão da prévia é `flex` em coluna.
- Gravar um `.svelte` com o `vite` no ar pode fazê-lo ler o arquivo vazio e deixar a janela em branco: `touch` no arquivo resolve.
- Criar janela dentro de handler de evento trava no Windows: criar em outra thread.
- `svelte-check` com TypeScript 7 pede content mapper: TypeScript fica em `~6.0`.

## Pendências e próximos passos
- Rodar `-Passos instalador` numa máquina descartável que aceite o instalador (assinado, ou sem o Controle de Aplicativo).
- Rodar `windows.ps1` numa máquina real.
- Rodar `git.ps1` e `wsl.ps1` numa máquina real, separados, na primeira formatação.
- Testar os apps da Store e o `bootstrap.ps1` via `irm | iex` com a URL pública.
- Rodar uma rodada curta do Sandbox: `-Passos install,vscode -Categoria Midia -InstalarAntes Microsoft.VisualStudioCode`.
- TODOs no código (`git grep "# TODO"`): elevação com a senha de outra conta grava `HKCU` nela (`engine.ps1`); `--preview` do uv; Store pode exigir conta; o `shell.ps1` reescreve o `settings.json` do Windows Terminal e perde comentários; `vscode.ps1` não desinstala extensões removidas da lista; `windhawk.ps1` ignora subchaves aninhadas de `Settings`.
- Ideias: instalação automática dos mods do Windhawk (hoje impossível sem a interface).
- Aba Personalização: o mod `taskbar-tray-system-icon-tweaks` foi descartado antes por conflitar com o `mac-island-dock`. Sem ele, os ícones de sistema ficam desabilitados; o dono decide.
- Aplicativos lista só o que está no `apps.json`; ver e desinstalar tudo que está instalado (como o UniGetUI) não foi pedido.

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
