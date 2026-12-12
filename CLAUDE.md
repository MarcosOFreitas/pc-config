# CLAUDE.md

Windows 11 machine setup in PowerShell. See README.md for usage and `.specs/` for per-script requirements.

**Resuming work? Read `.specs/STATUS.md` first**: test matrix (what was proven where and what never ran), decisions and why, pitfalls, pending items. Update it at the end of any work (matrix, decisions, pending) together with the touched `.specs/<script>.md`. README and `.specs/` are written in Portuguese; keep that.

## Workflow
- The user does `git push`; commit only (one commit per logical group, type prefix, body explains why). Never push, open a PR or delete a branch unasked.
- Run `tests.ps1` in both shells before every commit. When a script behavior that only a clean Windows can show changes (install, bootstrap, shell, vscode, windows), run `.\sandbox.ps1` (details in `.specs/sandbox.md`). It cannot cover the Microsoft Store, WSL/Docker or Windhawk.
- Say honestly what was and was not run; never call something "done" without the command that proves it. `windows.ps1`, `git.ps1` and `wsl.ps1` have never run end to end.
- `windhawk/mods.json` and `vscode/` come from the owner's machine (`-Exportar`): never invent entries by hand, and review the diff because the repo is public.

## Rules
- Scripts must run on **Windows PowerShell 5.1** (a fresh machine has no pwsh yet). No `??`, `?.`, ternary, `-AsHashtable`. Only `profile.ps1` is pwsh-only.
- Every script is idempotent: skip what is already installed/configured; back up a user file as `.bak` before overwriting it.
- App list lives only in `apps.json`. Order per entry: `uv` > `winget` > `choco`. Store IDs (`9XXXXXXXXXXX`) use `--source msstore`.
- Python tools and interpreter go through `uv`, never pip/winget Python. `windows.ps1` enforces it with `PIP_REQUIRE_VIRTUALENV=1` and `UV_PYTHON_PREFERENCE=only-managed`.
- `profile.ps1` is loaded from `$PROFILE` by path: do not move or rename it.
- **Public repo.** No secrets and no personal data (name, email, keys, tokens, machine paths like `C:\Users\<name>`). Ask for them at run time; store only in user files outside the repo.
- Scripts end with `exit 0` on success and `exit 1` on failure: `bootstrap.ps1` reads `$LASTEXITCODE`.
- Mark known gaps with `# TODO:` comments; keep `.specs/` in sync when behavior changes.

- Admin check: `IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)`, never the group name (it is localized: `Administradores` on pt-BR).
- Registry access goes through `lib.ps1`: `Set-Reg` warns instead of failing on values Windows locks (UCPD); `Get-RegValue` reads negative DWords correctly (`Get-ItemProperty` does not). Dot-source it, never copy the functions.
- Do not write `TaskbarDa` (UCPD blocks it).
- Scripts that call native tools (`install`, `vscode`, `git`, `wsl`) use `$ErrorActionPreference = 'Continue'` and check `$LASTEXITCODE`: in 5.1, stderr text of a native command is fatal under `Stop` when stderr is redirected. Pipe native installer output to `Out-Host` so it does not leak into a function's return value.
- Windhawk: no install CLI. `windhawk.ps1` restores settings of installed mods only; an absent registry value is not an empty string; `hiding.hideWhen` of `mac-island-dock` needs `hiding.autoHide=1`.

## Check before commit
```powershell
powershell -NoProfile -File .\tests.ps1
pwsh -NoProfile -File .\tests.ps1
```
Each fixed bug gets an assertion in `tests.ps1` that fails on the old code.
