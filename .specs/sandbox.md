# sandbox.ps1

Gatilho: ao alterar ou rodar `sandbox.ps1`.

## Objetivo
Testar o repo num Windows limpo e descartável (Windows Sandbox), sem intervenção, e trazer o log de volta.

## Pré-requisito
Recurso do Windows ativo (admin, uma vez, depois reiniciar):
```powershell
Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All
```
Sem ele, o script avisa e sai com erro.

## Como funciona
1. Recusa rodar se já houver `WindowsSandbox*` ou `vmmemWindowsSandbox` (a VM fica viva se uma rodada estourar o tempo).
2. Cria `%TEMP%\pc-config-sandbox` e grava lá o `run.ps1` do convidado e o `test.wsb`.
3. O `.wsb` mapeia o repo em `C:\src` (somente leitura), a pasta de log em `C:\out` e roda `run.ps1` no logon.
4. O `run.ps1` copia o repo para `$HOME\pc-config`, instala o winget se faltar (`Repair-WinGetPackageManager`), roda o `bootstrap.ps1 -Passos ...` com `2>&1 | Out-Host`, confere 20 comandos no PATH, grava `done.txt` e desliga a VM.
5. O host espera o `done.txt` (até `-TimeoutMin`), imprime a cauda do log (`-Tail`) e fecha a janela. No tempo esgotado deixa a janela aberta e avisa: a VM termina sozinha e o log continua sendo escrito em `%TEMP%\pc-config-sandbox\log.txt`.

## Parâmetros
- `-Passos programacao`: roda `tools/programming_check.ps1` (fonte, extensão, preferências, VS Code). Use com `shell,vscode,programacao -InstalarAntes Microsoft.VisualStudioCode`.
- `-Passos instalador`: roda `tools/installer_check.ps1` (instala o app pelo instalador, abre, atualiza por cima e desinstala). Gere antes: `cd app; npm run tauri build`.
- `-Passos desinstalar`: roda `tools/uninstall_check.ps1` (instala, desinstala por completo e remove os resquícios).
- `-Passos personalizacao`: roda `tools/personalize_check.ps1` (aplica escolhas da aba e grava capturas de tela em `%TEMP%\pc-config-sandbox`).
- `-Passos tweaks`: roda `tools/tweaks_roundtrip.ps1` (aplica todos os ajustes, desfaz e compara). Com ele os passos rodam direto, sem o bootstrap.
- `-Passos` (padrão `debloat, windows, shell, install, vscode`; `wsl` e `git` ficam de fora: virtualização aninhada e entrada interativa).
- `-TimeoutMin` (90), `-Tail` (150).
- `-Categoria`: rodada curta; pula o bootstrap e chama `install.ps1 -Categoria` e os demais passos direto.
- `-InstalarAntes`: IDs do winget instalados antes dos passos (ex.: `Microsoft.VisualStudioCode` para testar só o `vscode.ps1`, sem puxar o Docker de 917 MB).

Listas com vírgula: use `powershell -Command "& .\sandbox.ps1 -Passos install,vscode"`; com `-File` o PowerShell passa um texto só.

## Limites do ambiente (não são bugs do repo)
- Sem Microsoft Store: apps `9XXXXXXXXXXX` falham (erro `0x8a15003b`).
- Sem WSL nem Docker funcionando; sem reinício; Windows reduzido (sem UCPD, sem Windows Terminal).
- O Windhawk injeta no Explorer: não validável aqui (`windhawk` fora dos passos).
- Uma rodada completa leva cerca de 1 h (o Docker Desktop baixa 917 MB pelo choco).

## Histórico
- Rodada 1: achou o `install.ps1` quebrando sem winget.
- Rodada 2: achou a saída dos instaladores vazando no retorno e o aborto por stderr redirecionado.
- Rodada 3: 44 apps instalados, `vscode.ps1` com 20 extensões, 20 comandos verificados; falharam só os 6 apps da Store.

## TODO
- Nenhuma rodada curta (`-Categoria`) foi lançada de verdade; só a geração do script do convidado foi validada.

Veja também: `docs/architecture.md`
