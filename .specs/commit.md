# Commits

Gatilho: antes de qualquer commit.

1. Formato `tipo: assunto` no imperativo, curto. Tipos: `feat`, `fix`, `docs`, `refactor`, `test`, `chore`.
2. O corpo explica o porquê.
3. Um commit por grupo lógico.
4. Só commitar com `tools/check.ps1` verde.
5. O dono faz o `git push`. Nunca fazer push, abrir PR ou apagar branch sem pedido.
6. Versão do app segue SemVer. Mudança visível ao usuário entra no `CHANGELOG.md`.

Bom: `fix: restore empty Windhawk string settings`. Ruim: `ajustes`.

Veja também: `CHANGELOG.md`
