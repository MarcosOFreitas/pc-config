# engine.ps1

Gatilho: ao alterar `engine.ps1` ou os comandos Tauri que o chamam.

## Objetivo
Motor do app (`app/`): o Rust chama o script no Windows PowerShell 5.1 e lê um objeto JSON por linha.

## Requisitos
- Ações fechadas por `ValidateSet`: `list` (apps do `apps.json` com estado, versão e atualização) e `probe` (teste de elevação, não muda nada).
- `-Admin` roda a ação elevada em um filho; o pai repassa o progresso lendo `%LOCALAPPDATA%\pc-config\logs\probe-<pid>.jsonl`. `-LogFile` só aceita esse padrão.
- `ErrorActionPreference = 'Continue'` (chama `choco` e `uv`).
- Sem o módulo `Microsoft.WinGet.Client`: `module = false` e estado desconhecido para apps do winget.
- Segurança em `.specs/security.md`.

## Status de teste
`tests.ps1`: `list` devolve todos os apps; `probe` sem admin. Elevação testada à mão (ver `status.md`).

Veja também: `docs/architecture.md`
