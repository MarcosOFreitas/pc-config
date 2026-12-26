# tests.ps1 e lib.ps1

Gatilho: ao alterar `tests.ps1` ou `lib.ps1`.

## tests.ps1
Rodar antes de cada commit, nos dois shells:
```powershell
powershell -NoProfile -File .\tests.ps1
pwsh -NoProfile -File .\tests.ps1
```
Sai com 1 se algo falhar. Cada bug corrigido ganha uma asserção que falha no código antigo.

| Asserção | Protege contra |
|---|---|
| Todo `.ps1` compila (5.1 e 7) | Erro de sintaxe |
| Nenhum script usa `IsInRole('Administrators')` | Falha em Windows em pt-BR (`Administradores`) |
| Nenhum `.ps1` tem `C:\Users\<nome>` | Dado pessoal no repo público |
| `debloat.ps1` não escreve `TaskbarDa` | Erro do UCPD |
| `debloat`, `windows` e `windhawk` usam o `lib.ps1` | Cópias divergentes do `Set-Reg` |
| `Set-Reg` vira aviso em valor bloqueado | Aborto do script no UCPD |
| `Get-RegValue` lê `-100` como `-100` | Comparação errada de DWord negativo |
| `install.ps1` checa `Get-Command winget` | Quebra sem winget |
| `install`, `vscode`, `git`, `wsl`, `engine` sem `ErrorActionPreference='Stop'` | Aborto por stderr redirecionado no 5.1 |
| `engine.ps1 -Action list` devolve todos os apps; `probe` reporta 5 passos | App com lista incompleta ou sem progresso |
| `engine.ps1` vê o Python do uv com `UV_PYTHON_PREFERENCE` definida | Python marcado como não instalado |
| `install.ps1` manda a saída dos instaladores para `Out-Host` | Saída vazando no retorno e sumindo do log |
| `windows.ps1` não grava `StuckRects3` | O Smooth esconde a barra e devolve o estado anterior; um valor fixo seria o que ele devolve |
| `windows.ps1` define `PIP_REQUIRE_VIRTUALENV` e `UV_PYTHON_PREFERENCE` | Perder as travas do Python |
| Itens do `tweaks.json` completos e com id único | Ajuste que não faz nada ou sobrescreve o backup de outro |
| Risco conhecido, nenhum valor de registro em dois ajustes, serviço com padrão do Windows, nenhum preset com risco alto | Desfazer de um ajuste quebrando outro; preset marcando item perigoso |
| Desfazer devolve valor binário | Máscara de efeitos visuais perdida |
| Cópia do plano de energia com GUID fixo | Um plano novo a cada execução do `debloat.ps1` |
| `engine.ps1` e `install.ps1` leem o `apps.json` como UTF-8 | Nome acentuado quebrado no 5.1 |
| `terminal.json` ausente mantém o perfil; nomes de alias perigosos recusados; ida e volta | Preferências quebrando o perfil ou `Alias:..` |
| Windows Terminal mantém tamanho da fonte e nomes acentuados | `shell.ps1` antigo trocava o objeto `font` e lia como ANSI no 5.1 |
| `profile.ps1` aplica as preferências (só com pwsh) | Arquivo salvo e ignorado |
| `install.ps1` pula `opcional` | Quatro terminais instalados em todo PC novo |
| `engine.ps1` recusa fonte fora da lista e id de extensão ou busca com caractere de shell, valida o que vem da entrada padrão | Instalar ou gravar o que a tela não oferece |
| Fonte Nerd com nome curto (`NF`) é listada; códigos de terminal não vão para o log; `sandbox.ps1` usa `--source winget` | Fonte instalada que o app não enxerga |
| Presets só citam ids existentes; `seguro` e `recomendado` cumprem o que prometem | Preset que arrisca o que diz não arriscar |
| Ponto de restauração pulado pelo Windows não é reportado como criado | Falsa proteção |
| Escolhas da Personalização: só valor listado, mod ausente não é escrito, auto-ocultar sobrevive ao reinício do Explorer | Opção perdida ou gravada onde não vale |
| Esquema de cores e tamanho vão para o `settings.json` sem perder o resto da fonte; tema inválido é recusado | Prévia que grava ou executa o que não devia |
| `app/tests/ansi.test.ts` (`npm test`): cores do prompt na prévia | Prévia ilegível |
| Resquícios: só nome exato; genérico, em uso, junção ou fora das pastas conhecidas é recusado, também na remoção | Apagar o que não é do app desinstalado |
| Ícones da bandeja só de programas que existem; GUIDs de pasta resolvidos | Lista cheia de versões antigas |
| `app/tests/theme.test.ts`: borda de campo com 3:1 nos dois temas | Campo que não se acha |
| `cargo test`: o `apps.json` é regravado byte a byte e as operações de categoria | Edição que estraga a lista |
| `cargo test`: importar lista (somar, substituir, ida e volta, arquivo malicioso) | Lista perdida ou ID perigoso aceito |
| `cargo test`: cópia dos scripts do app instalado (pasta vazia, atualização, clone git) | Perder a lista do usuário numa versão nova |
| `.\sandbox.ps1 -Passos instalador` (`tools/installer_check.ps1`) | Instalador que não abre ou deixa resto |
| `vscode-diff` aponta chave e `vscode-apply` guarda `.bak` (`APPDATA` temporário) | Segredo no repo público; configuração perdida |
| Aplicar, detectar e desfazer em chaves de teste | Desfazer que não restaura o valor anterior |
| Desfazer o que não está aplicado nem salvo não faz nada | Padrão do Windows por cima da escolha do usuário |
| Desfazer energia grava no plano de onde o valor foi lido (`powercfg` falso) | Valor do plano novo gravado no plano antigo |
| `engine.ps1` recusa id de ajuste fora do catálogo e devolve todos | Elevar com entrada inválida |
| `windhawk.ps1 -Raiz` restaura todos os valores do `mods.json` (tipo e conteúdo) e é idempotente | Valores vazios ignorados, tipos errados |

O teste do Windhawk cria chaves em `HKCU:\Software\PcConfigTests` (sem admin) e as apaga no fim. Se um teste abortar no meio, apague a chave à mão.

## lib.ps1
Funções compartilhadas; dot-source (`. "$PSScriptRoot\lib.ps1"`), nunca copiar:
- `Set-Reg path name value [type]`: grava e, se o Windows bloquear, avisa e segue.
- `Get-RegValue path name`: lê pelo `RegistryKey.GetValue` (DWord negativo correto).

Veja também: `docs/architecture.md`
