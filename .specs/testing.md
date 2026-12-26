# Testes

Gatilho: ao criar ou alterar comportamento, ou ao corrigir bug.

1. `powershell -NoProfile -File .\tools\check.ps1` roda tudo.
2. Todo bug corrigido ganha um teste que falha no código antigo.
3. Motor PowerShell: asserção em `tests.ps1` (lista em `.specs/tests.md`). Comportamento que só Windows limpo mostra: `.\sandbox.ps1`.
4. Rust: testar as funções puras (parser do comando colado, validação de IDs, leitura e escrita do `apps.json`) com `cargo test`.
5. Interface: testar só lógica com ramificação. Layout se confere rodando o app.
6. Testes não instalam, não desinstalam e não mudam o registro fora de `HKCU:\Software\PcConfigTests`.
7. Dizer o que foi e o que não foi testado, e registrar na matriz de `.specs/status.md`.
8. O GitHub Actions (`.github/workflows/check.yml`) roda o `tools/check.ps1` a cada push em `main` e em pull request.

Sem cobertura mínima em número até existir código do app (`# TODO` na fase 1 do roadmap).

Veja também: `docs/architecture.md`
