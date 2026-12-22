# Organização do repositório

Gatilho: pasta nova de primeiro nível, ou dúvida de onde um arquivo fica.

```
PC-Config/
├── *.ps1, *.json           # motor: scripts usados sozinhos ou pelo app
├── app/                    # app desktop
│   ├── src/                # interface Svelte + TypeScript
│   └── src-tauri/          # Rust: bandeja, janela, chamada do motor, cópia dos scripts no app instalado
├── themes/, vscode/, windhawk/   # dados exportados ou usados pelos scripts (temas do prompt e esquemas de cores)
├── tools/                  # checagens e testes que uma pessoa roda
├── .specs/                 # regras curtas para o agente
└── docs/                   # explicação para humanos
```

```mermaid
flowchart LR
    ui[app/src] -->|invoke| rust[app/src-tauri]
    rust -->|powershell.exe, JSON| engine[scripts .ps1]
    engine --> data[(apps.json e demais dados)]
```

A dependência vai só nesse sentido.

## Regras
1. Os scripts ficam na raiz: a URL do `bootstrap.ps1` e o `$PROFILE` apontam para esses caminhos.
2. A interface não toca no sistema. Ela chama comandos do Rust.
3. O Rust não altera o Windows. Ele chama o motor PowerShell.
4. Os scripts continuam funcionando sem o app.
5. Nomes em snake_case. Exceções: `src-tauri`, `lib.ps1` e afins já existentes, componentes Svelte em PascalCase, `README.md`, `AGENTS.md`, `CLAUDE.md`, `CHANGELOG.md`.

Veja também: `docs/architecture.md`
