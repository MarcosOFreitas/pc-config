# AGENTS.md

## Project
Windows 11 machine setup in PowerShell, becoming a desktop app (Tauri 2 + Svelte 5) with tabs Aplicativos, Otimização, Personalização, Terminal, VS Code and Ajustes. The app lives in `app/` and calls `engine.ps1`; the tabs work; `npm run tauri build` makes the installer, not yet published.

Tamanho: médio

**Resuming work? Read `.specs/status.md` first**: test matrix, decisions and why, pitfalls, pending items. Update it at the end of any work together with the touched spec. README, `.specs/` and `docs/` are written in Portuguese; keep that.

## Commands
```powershell
powershell -NoProfile -File .\tools\check.ps1   # everything
powershell -NoProfile -File .\tests.ps1         # PowerShell only, 5.1
pwsh -NoProfile -File .\tests.ps1               # PowerShell only, 7
cd app; npm install; npm run tauri dev          # run the app
```
**Done means `tools/check.ps1` passes.** If it fails, fix the cause; do not disable the check.

## Workflow
- The user does `git push`; commit only (one commit per logical group, type prefix, body explains why). Never push, open a PR or delete a branch unasked.
- When a script behavior that only a clean Windows can show changes (install, bootstrap, shell, vscode, windows), run `.\sandbox.ps1` (details in `.specs/sandbox.md`). It cannot cover the Microsoft Store, WSL/Docker or Windhawk.
- Say honestly what was and was not run; never call something "done" without the command that proves it. `git.ps1` and `wsl.ps1` have never run end to end; `windows.ps1` only in the Sandbox.
- `windhawk/mods.json` and `vscode/` come from the owner's machine (`-Exportar`): never invent entries by hand, and review the diff because the repo is public.

## Rules
- Scripts must run on **Windows PowerShell 5.1** (a fresh machine has no pwsh yet). No `??`, `?.`, ternary, `-AsHashtable`. Only `profile.ps1` is pwsh-only.
- Every script is idempotent: skip what is already installed/configured; back up a user file as `.bak` before overwriting it.
- Windows tweaks live only in `tweaks.json` (format in `.specs/otimizacao.md`); `debloat.ps1` and `windows.ps1` apply them through `tweaks.ps1`.
- Uninstall leftovers are found and removed only by `uninstall.ps1`; every removal passes `Test-Leftover` and goes to the Recycle Bin (registry keys are exported first).
- Choices of the Personalização tab are the `settings` list of `tweaks.json`; only `personalize.ps1` reads and writes them.
- `apps.json` is rewritten only by `catalog.rs`; keep its one-entry-per-line layout (a test compares byte for byte).
- Terminal preferences and Windows Terminal edits go through `terminal.ps1`; `profile.ps1` reads `%APPDATA%\pc-config\terminal.json` with it.
- Suggestions for the app are in `recommended.json` (same format, never installed by `install.ps1`).
- App list lives only in `apps.json`. Order per entry: `uv` > `winget` > `choco`. Store IDs (`9XXXXXXXXXXX`) use `--source msstore`.
- Python tools and interpreter go through `uv`, never pip/winget Python. `windows.ps1` enforces it with `PIP_REQUIRE_VIRTUALENV=1` and `UV_PYTHON_PREFERENCE=only-managed`.
- `profile.ps1` is loaded from `$PROFILE` by path: do not move or rename it.
- **Public repo.** No secrets and no personal data (name, email, keys, tokens, machine paths like `C:\Users\<name>`). Ask for them at run time; store only in user files outside the repo.
- Never read or print `.env*` files, except `.env.example`.
- Scripts end with `exit 0` on success and `exit 1` on failure: `bootstrap.ps1` reads `$LASTEXITCODE`.
- Mark known gaps with `# TODO:` comments; keep `.specs/` in sync when behavior changes.

- Admin check: `IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)`, never the group name (it is localized: `Administradores` on pt-BR).
- Registry access goes through `lib.ps1`: `Set-Reg` warns instead of failing on values Windows locks (UCPD); `Get-RegValue` reads negative DWords correctly (`Get-ItemProperty` does not). Dot-source it, never copy the functions.
- Do not write `TaskbarDa` (UCPD blocks it).
- Scripts that call native tools (`install`, `vscode`, `git`, `wsl`) use `$ErrorActionPreference = 'Continue'` and check `$LASTEXITCODE`: in 5.1, stderr text of a native command is fatal under `Stop` when stderr is redirected. Pipe native installer output to `Out-Host` so it does not leak into a function's return value.
- Windhawk: no install CLI. `windhawk.ps1` restores settings of installed mods only; an absent registry value is not an empty string; `hiding.hideWhen` of `mac-island-dock` needs `hiding.autoHide=1`.

## Map
| File | Read when |
|---|---|
| `.specs/status.md` | resuming work |
| `app/tests/` | changing `app/src/lib/ansi.ts` (run with `npm test`) |
| `.specs/repo_structure.md` | adding a top-level folder or unsure where a file goes |
| `.specs/code_patterns.md` | writing code |
| `.specs/commit.md` | committing |
| `.specs/testing.md`, `.specs/tests.md` | changing behavior or fixing a bug |
| `.specs/security.md` | processes, elevation, user input, dependencies |
| `.specs/aplicativos.md`, `otimizacao.md`, `personalizacao.md`, `programacao.md` | working on that app tab |
| `.specs/<script>.md` | changing that script |
| `docs/architecture.md`, `docs/roadmap.md`, `docs/adr/` | understanding the app and its decisions |

## Before finishing
Update as needed: the touched spec and its doc, `.specs/status.md`, `CHANGELOG.md` (user-visible change), an ADR (architecture decision).
