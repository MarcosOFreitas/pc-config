# extras.ps1

Gatilho: ao alterar `extras.ps1`.

## Objetivo
Baixar o Smooth e o WinRust, que não estão no winget nem no choco, rodá-los em modo de teste e instalar o Smooth.

## Requisitos
- Versão e SHA256 fixos no script. Versão nova: trocar os dois juntos, conferindo o hash nas releases oficiais.
- Arquivo com hash diferente é descartado e nada roda. Um executável diferente já na pasta vira `.bak`.
- Destino: `%USERPROFILE%\Apps\<nome>\`.
- `-Testar smooth`: `smooth.exe --try`, ao lado da barra do Windows, sem tomar teclas. Fecha com `smooth.exe --quit`.
- `-Testar winrust`: `WinRust.exe try <minutos>` (padrão 15), pede admin. A barra do WinRust sai sozinha no fim. O teste só cobre a `topbar`: com o Smooth instalado, feche-o antes. O dono não instala o WinRust na máquina dele.
- `-Instalar smooth`: `smooth.exe --install` (vai para `%LOCALAPPDATA%\Programs\Smooth` e abre) e grava `HKCU\...\Run\Smooth`, que o `--install` não cria. Recusa rodar como admin. Se já está instalado, não mexe (o Smooth se atualiza sozinho).
- Opcional: não entra no `bootstrap.ps1` (que roda como admin) nem no `apps.json`.

## Conflitos
| Item | Bate com |
|---|---|
| Smooth instalado | `mac-island-dock` (retirado do `mods.json`), `overhaulded-alt-tab` (retirado do `mods.json`; o Alt+Tab é o do Smooth), barra e Alt+Tab do `rustyfiles` se ligados |
| WinRust `topbar` | `mac-island-dock`, Smooth |
| WinRust `rust-explorer` | `rustyfiles` (mesmas chaves de abrir pasta) |
| WinRust `rust-search` | `rustyfiles` (Alt+Space) |

## Riscos
- Nenhum dos dois executáveis é assinado. O download pelo script não marca o arquivo como vindo da internet, então o SmartScreen não avisa: o hash fixo é a conferência.
- A instalação completa do WinRust cria a tarefa `WinRust-update`, que roda como SYSTEM. O modo de teste não a cria (lido no código, não observado).

## Status de teste
Testado: descarte por hash errado (`tests.ps1`, 5.1 e 7), download real dos dois e `-Testar smooth` na máquina do dono (processo responde; o visual não foi conferido). `-Instalar smooth` na máquina do dono: instalado em `%LOCALAPPDATA%\Programs\Smooth`, processo de pé e entrada `Run` gravada; não testado: subir sozinho no login. Não testado: `-Testar winrust`.

## Fora do escopo
Instalação permanente do WinRust, atualização automática e aba no app. Desinstalar o Smooth: Aplicativos instalados do Windows.

Veja também: `docs/architecture.md`
