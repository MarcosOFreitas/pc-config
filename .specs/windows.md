# windows.ps1

Gatilho: ao alterar `windows.ps1`.

## Objetivo
Preferências do Windows, separadas do `debloat.ps1` (que só remove).

## Requisitos
- Roda como administrador. Idempotente. Usa `Set-Reg` (`lib.ps1`): valor bloqueado vira aviso, não erro.
- Os ajustes são os itens do `tweaks.json` com `"scripts": ["windows"]`; só região, hora e idioma ficam no script.
- Aparência: modo escuro (apps e sistema).
- Barra: ícones centralizados, sem busca, sem Visão de Tarefas. Com o `mac-island-dock` em modo `dock` (`windhawk/mods.json`) esses três ajustes não aparecem; valem se o mod for desligado. A ocultação automática fica com o mod `mac-island-dock` do Windhawk (`hiding.hideWhen = mouseAway`): ele liga e desliga o auto-ocultar do Windows sozinho, e um valor fixo no registro brigaria com ele.
- Iniciar: sem recomendados nem itens recentes (`HideRecommendedSection` só vale em Education/Enterprise).
- Região: fuso `E. South America Standard Time`, serviço `w32time` automático e `w32tm /resync`, idioma pt-BR (só troca a lista se o primeiro não for pt-BR; inclui ABNT2), cultura pt-BR, local Brasil.
- Arquivos: caminhos longos, modo desenvolvedor, Storage Sense (temporários, lixeira com 30 dias, só com pouco disco).
- Python só pelo uv (variáveis de ambiente do usuário): `PIP_REQUIRE_VIRTUALENV=1` (o pip recusa instalar fora de um venv, mesmo com `--break-system-packages`) e `UV_PYTHON_PREFERENCE=only-managed` (o uv nunca usa um Python do sistema). Não impede o pip dentro de um venv criado com `python -m venv`; `uv venv` não traz pip. Valem só em terminais abertos depois.
- Energia (na tomada): nunca suspende nem hiberna, tela desliga em 15 min.
- Reinicia o Explorer no fim; idioma e teclado valem após reiniciar.

## Status de teste
Sandbox sem erro (2026-12-22, depois do `debloat.ps1`); nunca rodou numa máquina real (lá não há UCPD, Windows Terminal nem idioma real).

## Fora do escopo
- Navegador padrão e associações de arquivo: o UCPD bloqueia.
- Transparência, sons, hibernação (`hiberfil.sys`).

## Desfazer
Pela aba Otimização do app. Região, hora e idioma não têm desfazer.

Veja também: `docs/architecture.md`
