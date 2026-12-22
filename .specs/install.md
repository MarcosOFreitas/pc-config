# install.ps1

Gatilho: ao alterar `install.ps1`.

## Objetivo
Instalar os apps de `apps.json` numa máquina nova, sem interação.

## Requisitos
- Roda como administrador, no Windows PowerShell 5.1 ou 7.
- Para cada entrada, tenta em ordem: `uv` > `npm` > `winget` > `choco`. Passa para o próximo só se o anterior falhar.
- Entradas com `"opcional": true` ficam de fora da rodada completa; só por `-Item` ou pelo app.
- `-Item manager:id` instala um app só, com ou sem admin (usado pelo app). Usa a entrada do `apps.json`, se houver, para ter o fallback; ID fora do padrão é recusado.
- `uv: "python"` instala o interpretador (`uv python install --default`); outro valor usa `uv tool install`.
- Sem winget no PATH (Sandbox, LTSC): avisa e usa só o choco; entradas sem `choco` falham. Se o winget falha (ex.: código 1618, MSI ocupado), cai no choco.
- `$ErrorActionPreference = 'Continue'` e resultado pelo `$LASTEXITCODE` (no 5.1, stderr redirecionado é fatal sob `Stop`). A saída dos instaladores vai para `Out-Host`, senão vaza no retorno de `Install-App` e some do log. Falha ao instalar o Chocolatey vira erro só daquele app.
- IDs da Microsoft Store (`9` + 11 caracteres ou `XP` + 12) usam `--source msstore`.
- App já instalado é pulado (`winget list --exact`).
- Chocolatey é instalado sozinho só quando a primeira entrada precisa dele.
- `-Categoria` limita às categorias pedidas.
- No fim, lista o que falhou e sai com código 1.
- `-Exportar` (sem admin): compara `winget export` com `apps.json` e lista o que está instalado e fora da lista, ignorando runtimes.

## Fora do escopo
- Games, runtimes (VCRedist, .NET, WindowsAppRuntime) e dependências que os apps puxam sozinhos. Formato e regras do `apps.json` em `apps.md`.
- Desinstalar apps que saíram da lista.

## Status de teste
Sandbox limpo (rodada 3): 44 apps instalados; Node, Git LFS e Docker pelo fallback choco; falharam só os 6 apps da Store (o Sandbox não tem Store). `-Exportar` testado na máquina do dono.

## TODO
- `--preview` em `uv python install --default`.
- Store pode exigir conta Microsoft logada.

Veja também: `docs/architecture.md`
