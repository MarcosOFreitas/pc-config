# extras.ps1

Gatilho: ao alterar `extras.ps1`.

## Objetivo
Baixar o Smooth e o WinRust, que não estão no winget nem no choco, e rodá-los em modo de teste. O script não instala nada.

## Requisitos
- Versão e SHA256 fixos no script. Versão nova: trocar os dois juntos, conferindo o hash nas releases oficiais.
- Arquivo com hash diferente é descartado e nada roda. Um executável diferente já na pasta vira `.bak`.
- Destino: `%USERPROFILE%\Apps\<nome>\`.
- `-Testar smooth`: `smooth.exe --try`, ao lado da barra do Windows, sem tomar teclas. Fecha com `smooth.exe --quit`.
- `-Testar winrust`: `WinRust.exe try <minutos>` (padrão 15), pede admin. A barra do WinRust sai sozinha no fim.
- Opcional: não entra no `bootstrap.ps1` nem no `apps.json`.

## Conflitos (por que só modo de teste)
| Item | Bate com |
|---|---|
| Smooth instalado (`--install`) | `mac-island-dock`, `overhaulded-alt-tab` (Windhawk), barra e Alt+Tab do `rustyfiles` se ligados |
| WinRust `topbar` | `mac-island-dock`, Smooth |
| WinRust `rust-explorer` | `rustyfiles` (mesmas chaves de abrir pasta) |
| WinRust `rust-search` | `rustyfiles` (Alt+Space) |

## Riscos
- Nenhum dos dois executáveis é assinado. O download pelo script não marca o arquivo como vindo da internet, então o SmartScreen não avisa: o hash fixo é a conferência.
- A instalação completa do WinRust cria a tarefa `WinRust-update`, que roda como SYSTEM. O modo de teste não a cria (lido no código, não observado).

## Status de teste
Testado: descarte por hash errado (`tests.ps1`, 5.1 e 7), download real dos dois e `-Testar smooth` na máquina do dono (processo responde; o visual não foi conferido). Não testado: `-Testar winrust`.

## Fora do escopo
Instalação permanente, atualização automática e aba no app.

Veja também: `docs/architecture.md`
