# Roadmap

Gatilho: fim de cada fase ou mudança de prioridade.

## Agora
**Fase 0, prova técnica.** Criar `app/` (Tauri 2 + Svelte 5). Uma tela que lista os apps do `apps.json` com estado real. Provar três riscos: JSON do `Microsoft.WinGet.Client`, elevação com progresso, bandeja com janela destruída.

**Fase 1, aba Aplicativos.** Ícones, instalar, atualizar (um, lote, com ou sem admin), adicionar app, bandeja. Regras em `.specs/aplicativos.md`.

## Depois
**Fase 2, aba Otimização.** Extrair `tweaks.json` de `debloat.ps1` e `windows.ps1`, com detectar e desfazer. Regras em `.specs/otimizacao.md`.

**Fase 3, aba Programação.** Terminal e VS Code. Regras em `.specs/programacao.md`.

## Mais tarde
Distribuição: instalador publicado no GitHub Releases e `bootstrap.ps1` abrindo o app. Sem assinatura de código, o SmartScreen avisa na primeira execução.

Ordem das fases:

```mermaid
timeline
    title Fases
    Fase 0 : prova técnica
    Fase 1 : Aplicativos e bandeja
    Fase 2 : Otimização
    Fase 3 : Programação
    Depois : instalador
```
