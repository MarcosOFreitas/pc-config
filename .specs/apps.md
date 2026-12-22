# apps.json

Gatilho: ao alterar `apps.json`.

Fonte única da lista de apps (o `install.ps1` lê só este arquivo). Não duplicar a lista aqui.

## Formato
```jsonc
{ "winget": "Publisher.App", "choco": "app" }   // winget; choco é o fallback
{ "winget": "9XXXXXXXXXXX", "nome": "App" }     // Microsoft Store (--source msstore)
{ "uv": "ruff" }                                 // ferramenta Python (uv tool install)
{ "uv": "python", "nome": "..." }                // interpretador (uv python install --default --preview)
{ "npm": "prettier" }                            // pacote global do npm
{ "choco": "wget" }                              // só choco
```
`"opcional": true` marca uma entrada que o `install.ps1` pula na rodada completa (outros terminais).

`nome` é opcional e só aparece nas mensagens e no app. Ordem de tentativa por entrada: uv > npm > winget > choco.

O app grava no arquivo (adicionar, mover, tirar, categorias): ele regrava tudo com uma entrada por linha e o `]` de cada categoria em linha própria. Comentários e linhas em branco não são suportados.

## Categorias
O usuário pode criar outras pelo app (nome de até 30 letras, números, espaço e `- _ & +`, sem repetir só mudando maiúsculas). As do repo:
`Navegador`, `Dev`, `Linguagens`, `Terminal`, `Utilitarios`, `Seguranca`, `Comunicacao`, `Midia`, `Python`.
- `Terminal` é a que o `shell.ps1` instala (`-Categoria Terminal`).
- `Python` está **vazia de propósito**: é onde entram ferramentas `{ "uv": "..." }`. O Python em si fica em `Linguagens`.

## Regras
- Fora da lista: jogos, runtimes (VCRedist, .NET, WindowsAppRuntime, GameInput), dependências que os apps puxam, Edge e o que o Windows já traz.
- Tirados por escolha do dono: CrystalDiskInfo, WizTree, WireGuard (uso na empresa, fora do repo), Python do winget (só uv).
- Docker Desktop fica em `Dev` com fallback choco; o winget às vezes falha com código 1618 (MSI ocupado).
- Para saber o que está instalado e fora da lista: `.\install.ps1 -Exportar`.
- Apps da Store não instalam no Sandbox; na máquina real, nunca foram testados.

Veja também: `docs/architecture.md`
