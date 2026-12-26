# PC-Config

Scripts para configurar uma máquina Windows 11 do zero: apps, debloat, preferências do Windows, shell, VS Code, git, WSL e mods do Windhawk.

> **Retomando o projeto?** Leia [`.specs/status.md`](.specs/status.md): o que foi testado e o que não, decisões, armadilhas e pendências.

## Máquina nova

Abra o PowerShell **como administrador** e rode:

```powershell
irm https://raw.githubusercontent.com/MarcosOFreitas/pc-config/main/bootstrap.ps1 | iex
```

Baixa o repo para `~\pc-config`, roda todos os scripts na ordem e deixa a pasta como clone git (atualize com `git pull`). Reinicie no fim.

### Escolher passos

`irm | iex` não aceita parâmetros; para passá-los use `[scriptblock]::Create`:

```powershell
# tudo menos o debloat
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/MarcosOFreitas/pc-config/main/bootstrap.ps1))) -Pular debloat

# PC já configurado: só apps e VS Code, usando o clone que já existe
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/MarcosOFreitas/pc-config/main/bootstrap.ps1))) -Passos install,vscode -Destino $HOME\dev\pc-config
```

| Parâmetro | Valores | Padrão |
|---|---|---|
| `-Passos` | `debloat`, `windows`, `shell`, `install`, `windhawk`, `wsl`, `vscode`, `git` (ordem fixa) | todos |
| `-Pular` | mesmos valores | nenhum |
| `-Destino` | pasta do repo | `~\pc-config` |

Num PC já configurado, rode `.\vscode.ps1 -Exportar` antes: o passo `vscode` sobrescreve `settings.json`.

## App desktop

Os scripts estão ganhando um app com as abas Aplicativos, Otimização, Personalização, Terminal, VS Code e Ajustes. A aba Otimização mostra o estado real de mais de 100 ajustes (`tweaks.json`: os do `debloat.ps1` e do `windows.ps1` e outros só do app), por categoria (telemetria, IA, animações, anúncios e mais), com nível de risco, presets e ponto de restauração, e aplica ou desfaz. A aba Personalização muda a barra de tarefas, os ícones, a área de trabalho e o tema. A aba Terminal configura cores, fonte e prompt (com prévia), histórico, autocomplete e aliases; a aba VS Code cuida de extensões e settings. A aba Aplicativos: busca em winget, Microsoft Store, Chocolatey, npm e PyPI, adiciona ao `apps.json` (também colando o comando), organiza em categorias suas, instala, atualiza e desinstala em lote (com limpeza opcional do que sobrar), com ou sem administrador, em lista ou blocos, e fica na bandeja; **Recomendados** mostra apps populares por categoria (`recommended.json`), para instalar ou adicionar à lista. Veja o [roadmap](docs/roadmap.md) e a [arquitetura](docs/architecture.md).

**Instalar:** rode o `PC-Config_<versão>_x64-setup.exe` (instala só para o seu usuário, sem admin). Na primeira abertura o app copia os scripts para `~\pc-config`; se essa pasta já for um clone git, usa o clone sem mexer. Uma versão nova atualiza os scripts (os que você alterou ganham `.bak`) e mantém `apps.json`, `vscode\` e `windhawk\`. **Desinstalar:** Configurações do Windows > Aplicativos instalados; a pasta `~\pc-config` fica, porque o seu perfil do PowerShell pode carregar arquivos dela. O instalador não é assinado: o SmartScreen avisa na primeira execução, e um PC com o **Controle de Aplicativo Inteligente** ligado (Segurança do Windows > Controle de aplicativos e navegador) bloqueia o arquivo sem opção de continuar.

**Levar a lista para outro PC:** na aba Aplicativos, menu `⋯` > **Exportar lista** (sai em Downloads). No outro PC, **Importar lista…**, depois **Instalar os que faltam**.

**Gerar o instalador** (sai em `app\src-tauri\target\release\bundle\nsis`):

```powershell
cd app; npm install; npm run tauri build
```

Para rodar em modo dev (Rust, Node.js e Build Tools do Visual Studio instalados):

```powershell
cd app; npm install; npm run tauri dev
```

## Scripts avulsos

Abra o PowerShell **como administrador** na pasta do repo:

```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
.\debloat.ps1   # remove bloat, telemetria, ajustes de desempenho (reinicie depois)
.\windows.ps1   # preferências: modo escuro, barra de tarefas, Iniciar, região, arquivos, energia
.\shell.ps1     # PowerShell 7, ferramentas de terminal, perfil, fonte, Windows Terminal
.\install.ps1   # demais apps de apps.json
.\windhawk.ps1  # restaura as configurações dos mods do Windhawk (instale os mods antes)
.\wsl.ps1       # WSL + Ubuntu + .wslconfig
.\extras.ps1 -Instalar smooth  # Smooth (barra, Start e Alt+Tab); sem admin
.\vscode.ps1    # extensões e configs do VS Code
.\git.ps1       # git config, chave SSH, login no GitHub
```

Cada script roda sozinho e pode ser repetido: o que já está instalado é pulado.

| Script | O que faz | Opções |
|---|---|---|
| `bootstrap.ps1` | Baixa o repo e roda todos os scripts abaixo | — |
| `install.ps1` | Instala os apps de `apps.json`: `uv` > `winget` > `choco` (fallback). Sem winget usa só o choco | `-Categoria Dev,Terminal` (nomes em [`.specs/apps.md`](.specs/apps.md)), `-Exportar` (lista apps instalados fora do `apps.json`) |
| `windows.ps1` | Preferências do Windows: tema escuro; barra centralizada, sem busca nem Visão de Tarefas (a ocultação automática não é gravada: quem esconde a barra é o Smooth); Iniciar sem recomendados; fuso de Brasília, hora automática, pt-BR ABNT2; caminhos longos, modo desenvolvedor, Storage Sense; sem suspender na tomada; Python só pelo uv (`PIP_REQUIRE_VIRTUALENV=1`, `UV_PYTHON_PREFERENCE=only-managed`) | — |
| `windhawk.ps1` | Restaura configurações de `windhawk/mods.json` nos mods já instalados e lista os que faltam instalar (o Windhawk não tem comando de instalação) | `-Exportar` (salva as da máquina), `-WhatIf` |
| `sandbox.ps1` | Testa o bootstrap num Windows Sandbox limpo, sem intervenção, e mostra o log | `-Passos`, `-TimeoutMin`, `-Categoria` e `-InstalarAntes` (rodada curta, sem o bootstrap) |
| `tests.ps1` | Checagens dos scripts e da restauração do Windhawk (rode antes de commitar) | — |
| `lib.ps1` | Funções compartilhadas (`Set-Reg`, `Get-RegValue`); não é um passo | — |
| `git.ps1` | Nome/email (perguntados na hora), config global, chave SSH ed25519, `gh auth login` e envio da chave pública | — |
| `wsl.ps1` | WSL + Ubuntu, `.wslconfig` com metade da RAM e das CPUs | `-Distro` |
| `extras.ps1` | Baixa Smooth e WinRust (fora do winget e do choco) com versão e SHA256 fixos; instala o Smooth se pedido (o WinRust, só teste). Conflitos com os mods e o rustyfiles em [`.specs/extras.md`](.specs/extras.md) | `-Instalar smooth`, `-Testar smooth\|winrust`, `-Minutos` |
| `shell.ps1` | Categoria `Terminal` + `$PROFILE` apontando para `profile.ps1` + Meslo Nerd Font + Windows Terminal padrão | `-SoPerfil` |
| `profile.ps1` | Perfil do pwsh: tema Oh My Posh `amro`, autocomplete, zoxide, aliases | — |
| `debloat.ps1` | Ponto de restauração, remove apps, telemetria, anúncios, ajustes de Explorer e desempenho | — |
| `vscode.ps1` | Instala `vscode/extensions.txt` e copia `vscode/settings.json` e `keybindings.json` | `-Exportar` |

## Adicionar um app

Edite `apps.json`, na categoria certa:

```jsonc
{ "winget": "Publisher.App", "choco": "app" }   // winget com fallback choco
{ "winget": "9XXXXXXXXXXX", "nome": "App" }     // Microsoft Store
{ "uv": "ruff" }                                 // ferramenta Python (uv tool install)
{ "npm": "prettier" }                            // pacote global do npm
{ "winget": "wez.wezterm", "opcional": true }    // fica fora da rodada completa
```

## Estrutura do repo

| Caminho | Conteúdo |
|---|---|
| `*.ps1` | Os scripts da tabela acima |
| `apps.json` | Lista de apps por categoria |
| `recommended.json` | Sugestões da aba Aplicativos |
| `vscode/` | `extensions.txt`, `settings.json`, `keybindings.json` |
| `windhawk/mods.json` | Mods e configurações do Windhawk (exportado da máquina) |
| `themes/amro.omp.json` | Cópia local do tema Oh My Posh (funciona offline) |
| `.specs/` | Regras curtas: por script, por aba do app e gerais (`status.md` primeiro) |
| `docs/` | Arquitetura, roadmap e decisões |
| `tools/check.ps1` | Roda todas as checagens |
| `AGENTS.md` | Regras para quem edita o repo (incluindo agentes); `CLAUDE.md` importa |

## Testar

```powershell
powershell -NoProfile -File .\tests.ps1   # e também com pwsh
.\sandbox.ps1                             # rodada completa num Windows Sandbox limpo (~1 h)
```

O Sandbox não tem Microsoft Store, WSL nem reinício: veja os limites em [`.specs/sandbox.md`](.specs/sandbox.md).

## Windhawk

O Windhawk não tem comando para instalar mods. O `windhawk.ps1` só restaura as configurações dos mods **já instalados** e lista os que faltam, com o link de cada um. Fluxo numa máquina nova: instalar o Windhawk (`install.ps1`), instalar os mods listados pela interface, rodar `.\windhawk.ps1` como admin. Para atualizar o repo depois de mexer nos mods: `.\windhawk.ps1 -Exportar` e revisar o diff (repo público). A lista atual e o porquê dos cortes estão em [`.specs/status.md`](.specs/status.md).

## Aliases do perfil

| Alias | Comando |
|---|---|
| `ls` / `ll` / `lt` | `eza` (lista, detalhada, árvore) |
| `cat` | `bat` |
| `z <pasta>` | `zoxide` |
| `lg` / `g` / `gs` | `lazygit` / `git` / `git status -sb` |
| `..` / `...` | sobe 1 / 2 pastas |
| `which`, `touch` | equivalentes do Unix |

## Dados pessoais

O repo é público. Nome, email, chaves SSH e tokens **não** ficam aqui: o `git.ps1` pergunta na hora e grava só no `~/.gitconfig` e em `~/.ssh`. O `.gitignore` bloqueia chaves, `.env` e `mcp.json`.

## Specs

Requisitos e decisões de cada script em [`.specs/`](.specs/).
