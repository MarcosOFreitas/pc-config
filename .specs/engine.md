# engine.ps1

Gatilho: ao alterar `engine.ps1` ou os comandos Tauri que o chamam.

## Objetivo
Motor do app (`app/`): o Rust chama o script no Windows PowerShell 5.1 e lê um objeto JSON por linha.

## Requisitos
- Ações fechadas por `ValidateSet`: `list` (apps do `apps.json` com estado, versão e atualização), `search` (`-Source winget|msstore|choco|npm|pypi -Query`), `icons` (JSON `[{key, name}]` dos instalados pela entrada padrão; devolve data URI por `key`, sem listar os apps de novo), `install` e `update` (`-Items "manager:id,manager:id"`, em fila), `module` (baixa o `Microsoft.WinGet.Client`), `tweaks` (itens do `tweaks.json` com o estado detectado), `apply` e `undo` (`-Items "id,id"`), `restore` (ponto de restauração, eleva) e `probe` (teste de elevação, não muda nada).
- Aba Personalização: `personalize` (escolhas e ícones com o estado lido), `personalize-set` (JSON `{id, value}` pela entrada padrão), `explorer` (reinicia o shell) e `mod-set` (só o filho elevado de `personalize-set`, `-Items "id=valor"`).
- Desinstalação: `uninstall` (fila), `purge` (desinstala e lista os resquícios, gravados em `%LOCALAPPDATA%\pc-config\leftovers.json`) e `clean` (`-Items` com os ids da lista; eleva só se algum item pedir).
- Abas Terminal e VS Code: `font-preview` (`-Items` com a fonte), `extensions-remove` (fila), `terminal`, `terminal-save` (JSON pela entrada padrão, validado antes da primeira escrita), `terminal-link`, `font` (fila; só as fontes da lista), `extensions` (fila; ids no formato `publisher.nome`), `prompt` (`-Query` com o tema, para a prévia), `gallery` (`-Query` opcional; Marketplace), `vscode`, `vscode-diff`, `vscode-apply`, `vscode-export`. Nada dessas abas eleva.
- IDs e termo de busca são validados antes de tudo; fora do padrão sai com `{"error": ...}` e código 1.
- Cancelar: o app cria `%LOCALAPPDATA%\pc-config\cancel` e apaga ao iniciar outra fila. As filas (`install`, `update`, `uninstall`, `purge`, `apply`, `undo`, `clean`, `font`, `extensions`) conferem o arquivo antes de cada item; a linha `done` traz `cancelled`.
- `install` chama `install.ps1 -Item` (mesma ordem e fallback); `update` chama `winget upgrade`, `choco upgrade`, `npm install -g pkg@latest` ou `uv tool upgrade`.
- npm: instalados lidos das pastas de pacote e busca pela API do registry. O `--json` do `npm` pode sair corrompido (`***`).
- `apply` e `undo` sempre elevam (um UAC por lote); antes de `apply` tenta um ponto de restauração. A ordem é a do `tweaks.json`.
- `-Admin` (`install`, `update`, `probe`) roda em um filho elevado; o pai repassa o progresso lendo `%LOCALAPPDATA%\pc-config\logs\job-<pid>.jsonl`. `-LogFile` só aceita esse padrão.
- `ErrorActionPreference = 'Continue'` (chama `choco`, `uv` e `npm`).
- Sem o módulo `Microsoft.WinGet.Client`: `module = false` e estado desconhecido para apps do winget.
- Segurança em `.specs/security.md`.

## Status de teste
`tests.ps1`: `list` devolve todos os apps; `probe` sem admin; entradas inválidas recusadas. Busca, ícones, fila e elevação testadas à mão (ver `status.md`). `module` nunca rodou pelo app.

Veja também: `docs/architecture.md`
