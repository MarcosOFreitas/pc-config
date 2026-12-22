# Roadmap

Gatilho: fim de cada fase ou mudança de prioridade.

## Feito
**Fase 0, prova técnica** (2026-12-22). `app/` lista o `apps.json` com estado real; provados o `Microsoft.WinGet.Client`, a elevação com progresso e a bandeja com janela destruída.

**Fase 1, aba Aplicativos** (2026-12-22). Busca em várias origens, ícones, instalar, atualizar (um ou lote, com ou sem admin), adicionar por comando ou pela busca, menu da bandeja. Regras em `.specs/aplicativos.md`.

**Fase 2, aba Otimização** (2026-12-22). `tweaks.json` extraído de `debloat.ps1` e `windows.ps1`, com detectar, aplicar e desfazer. Regras em `.specs/otimizacao.md`.

**Fase 3, aba Programação** (2026-12-22). Terminal (tema, histórico, autocomplete, aliases, fonte, shell, outros terminais) e VS Code (extensões, settings). Regras em `.specs/programacao.md`.

**Fase 4, ajustes pedidos pelo dono** (2026-12-22). Categorias próprias, presets e ponto de restauração, aba Personalização (`.specs/personalizacao.md`), aba Ajustes, prévia do terminal, extensões mais baixadas.

**Fase 5, pedidos do dono depois de usar** (2026-12-22). Desinstalar (com resquícios), extensões removíveis, lista ou blocos, filtros e animações, ícones do relógio claros, prévia de Nerd Font, abas Terminal e VS Code.

**Fase 6, revisão de UI/UX** (2026-12-22). Barra lateral, menos controles e menos ruído, filtro nos ajustes, barra de salvar no Terminal, alternadores, seções no VS Code e contraste dos campos.

## Agora
**Distribuição:** o instalador já é gerado; falta testar, assinar, publicar no GitHub Releases e o `bootstrap.ps1` abrir o app. Sem assinatura de código, o SmartScreen avisa e o Controle de Aplicativo Inteligente bloqueia.

Ordem das fases:

```mermaid
timeline
    title Fases
    Fase 0 : prova técnica
    Fase 1 : Aplicativos e bandeja
    Fase 2 : Otimização
    Fase 3 : Programação
    Fase 4 : Personalização e ajustes
    Fase 5 : Desinstalação e tela de apps
    Fase 6 : Revisão de UI e UX
    Depois : instalador assinado e publicado
```
