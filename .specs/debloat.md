# debloat.ps1

Gatilho: ao alterar `debloat.ps1`.

## Objetivo
Tirar apps e serviços que o Windows instala por padrão e ajustar desempenho.

## Requisitos
- Roda como administrador. Cria ponto de restauração antes de qualquer mudança (`New-RestorePoint`, que diz quando o Windows não criou).
- Os ajustes são os itens do `tweaks.json` com `"scripts": ["debloat"]`, aplicados por `tweaks.ps1` (formato em `otimizacao.md`). Não escrever ajuste no script.
- Remove apps pré-instalados para todos os usuários e para novos usuários (provisioned). A lista são os itens `appx`: inclui Sticky Notes, To Do, Teams, Clipchamp, Cortana, Feedback Hub, Mapas, Solitaire, Widgets. Confira antes de rodar se usa algum.
- Registro via `Set-Reg` do `lib.ps1`.
- Desliga telemetria (`AllowTelemetry=0`, serviços `DiagTrack` e `dmwappushservice`), ID de anúncio, sugestões, Bing no menu Iniciar, widgets.
- Explorer: mostra extensões e ocultos, abre em "Este PC", menu de contexto clássico.
- Desempenho: plano Ultimate com GUID fixo, uma cópia só (ou Alto desempenho), Game DVR off, apps em segundo plano off, agendamento de GPU por hardware, `SystemResponsiveness=10`.
- Widgets: remove o pacote `MicrosoftWindows.Client.WebExperience`. O `TaskbarDa` não é usado: o driver UCPD (Windows 11 24H2+) bloqueia qualquer escrita nele.
- Valor de registro bloqueado pelo Windows vira aviso (`Write-Warning`) e o script segue.
- Reinicia o Explorer no fim; o usuário reinicia o PC.

## Status de teste
Sandbox sem erro já lendo o `tweaks.json` (2026-12-22; lá não existe UCPD nem apps da Store). Uma versão anterior rodou em outra máquina real; a atual, não.

## Fora do escopo
- Remover Outlook, Xbox, Edge ou PowerShell 5.1.
- Hibernação (máquina pode ser notebook).

## Desfazer
Pela aba Otimização do app, item a item. Apps removidos voltam pela Microsoft Store.

Veja também: `docs/architecture.md`
