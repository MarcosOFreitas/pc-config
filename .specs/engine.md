# engine.ps1

Gatilho: ao alterar `engine.ps1` ou os comandos Tauri que o chamam.

## Objetivo
Motor do app (`app/`): o Rust chama o script no Windows PowerShell 5.1 e lê um objeto JSON por linha.

## Requisitos
- Ações fechadas por `ValidateSet`: `list` (apps do `apps.json` com estado, versão e atualização), `search` (`-Source winget|msstore|choco|npm|pypi -Query`), `icons` (data URI por `manager:id`), `install` e `update` (`-Items "manager:id,manager:id"`, em fila), `module` (baixa o `Microsoft.WinGet.Client`), `tweaks` (itens do `tweaks.json` com o estado detectado), `apply` e `undo` (`-Items "id,id"`) e `probe` (teste de elevação, não muda nada).
- Aba Programação: `terminal`, `terminal-save` (JSON pela entrada padrão, validado antes da primeira escrita), `terminal-link`, `font` e `extensions` (fila; só itens das listas fixas), `vscode`, `vscode-diff`, `vscode-apply`, `vscode-export`. Nada disso eleva.
- IDs e termo de busca são validados antes de tudo; fora do padrão sai com `{"error": ...}` e código 1.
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
