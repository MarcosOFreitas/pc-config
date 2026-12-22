# Padrão de código

Gatilho: ao escrever código, ou ao adicionar ou remover uma ferramenta.

## Ferramentas e comandos
| Parte | Format e lint | Testes |
|---|---|---|
| PowerShell | `tests.ps1` (5.1 e 7) | `tests.ps1` |
| Rust (`app/src-tauri`) | `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings` | `cargo test` |
| Svelte/TS (`app`) | `npm run check` (svelte-check) | `npm test` (Vitest) |

`tools/check.ps1` roda tudo o que existir.

## Regras
1. PowerShell: compatível com 5.1; regras em `AGENTS.md`.
2. Arquivos de config do app (`Cargo.toml`, `package.json`, `tauri.conf.json`, `vite.config.ts`, `tsconfig.json`): só os que o Tauri e o Vite exigem (ADR 0001).
3. Dependência nova só se a std, a plataforma ou uma dependência já instalada não resolver.
4. CSS próprio com variáveis (tokens) e tema escuro. Sem biblioteca de componentes até existir necessidade.
5. Identificadores e comentários em inglês. Texto da interface em português.
6. Comentário explica o porquê. Sem código morto.
7. Erro do motor chega à interface com a mensagem original. Nunca engolir erro.

Veja também: `docs/architecture.md`
