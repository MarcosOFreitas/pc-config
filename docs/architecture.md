# Arquitetura

Gatilho: novo módulo, integração ou mudança no modo de chamar o motor.

O PC-Config é um conjunto de scripts PowerShell que ganha um app desktop por cima. Os scripts são o motor e continuam funcionando sozinhos. O app é Tauri 2 (Rust) com interface Svelte 5, em `app/`; o ponto de entrada no motor é `engine.ps1`. As abas Aplicativos, Otimização, Personalização, Terminal, VS Code e Ajustes funcionam; Em Ajustes, a aparência é só da janela e fica no `localStorage` do WebView; a pasta dos scripts fica em `%APPDATA%\pc-config\folder.txt`. A fila de instalação vive no núcleo Rust, porque a janela pode ser fechada no meio.

## Componentes
```mermaid
flowchart LR
    user((Usuário)) --> ui[Interface Svelte<br>Aplicativos, Otimização,<br>Personalização, Terminal, VS Code]
    ui --> core[Núcleo Rust<br>bandeja, fila, log]
    core --> engine[Motor PowerShell]
    engine --> pm[winget, choco, uv]
    engine --> win[Registro, serviços, powercfg]
    engine --> dev[Terminal e VS Code]
    engine --> market[Marketplace do VS Code]
    engine --> fonts[GitHub do Nerd Fonts<br>só a prévia]
    core --> data[(apps.json)]
```
O núcleo fala com o motor por processo: entrada validada, saída em JSON.

## Ação com administrador
```mermaid
sequenceDiagram
    participant U as Interface
    participant C as Núcleo (sem admin)
    participant E as Motor elevado
    U->>C: atualizar selecionados como admin
    C->>E: UAC, runas, pedido em JSON
    E-->>C: progresso em arquivo de log
    C-->>U: eventos por item
    E-->>C: resultado e código de saída
```
Processo elevado não devolve stdout ao processo comum, por isso o progresso passa por arquivo.

## Onde ficam os dados
| Dado | Lugar |
|---|---|
| Lista de apps | `apps.json` no repo |
| Ajustes do Windows | `tweaks.json` no repo |
| Preferências do usuário e do terminal | `%APPDATA%\pc-config` |
| Logs (`app.log` e progresso das filas elevadas) | `%LOCALAPPDATA%\pc-config\logs` |
| Pedido de parar a fila | `%LOCALAPPDATA%\pc-config\cancel` |

O app localiza o repo pela pasta escolhida em Ajustes ou, sem escolha, por `~\pc-config` (a mesma do `bootstrap.ps1`). O instalador (NSIS, por usuário) leva os scripts dentro dele; na abertura o app os copia para essa pasta, menos quando ela já é um clone git (`src-tauri/src/seed.rs`).

## Desenvolver
Precisa de Rust (toolchain MSVC), Node.js e Build Tools do Visual Studio com C++. O Build Tools não está no `apps.json`. O usuário final precisa só do WebView2, que o Windows 11 traz.

```powershell
cd app; npm install; npm run tauri dev
```

## Não verificado
- Instalar o `Microsoft.WinGet.Client` numa máquina limpa.
- Instalador publicado no GitHub Releases.

Decisões: `docs/adr/indice.md`.

Regras: `.specs/repo_structure.md`, `.specs/security.md`
