# 0002: PowerShell como motor, elevação por ação

Gatilho: ao mudar como o app altera o sistema.

Status: aceito em 2026-12-22.

## Contexto
Os scripts já instalam, configuram e têm armadilhas resolvidas (`.specs/status.md`). Reescrever em Rust perderia isso e criaria duas fontes.

## Decisão
O app chama o Windows PowerShell 5.1 para ler e alterar o sistema; a troca é por JSON. O app roda sem admin e eleva só a ação que precisa.

## Consequências
- Um lugar só para cada regra; os scripts continuam usáveis sem o app.
- Abrir o PowerShell tem atraso: consultar em lote e guardar o resultado.
- Os scripts precisam de um modo não interativo que devolva JSON.

Regras: `.specs/security.md`, `.specs/repo_structure.md`
