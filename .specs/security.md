# Segurança

Gatilho: ao chamar processo, elevar privilégio, ler entrada do usuário, adicionar dependência ou variável de ambiente.

1. **`.env`**: nunca ler, listar nem imprimir arquivo `.env*`, exceto `.env.example`. Hoje o projeto não usa variável secreta.
2. Segredo nunca no código, no log, no commit nem em mensagem de erro.
3. Repo público: sem nome, e-mail, chave ou caminho de usuário.
4. Comando colado pelo usuário **nunca é executado**. O app extrai gerenciador e ID e descarta o resto.
5. ID de pacote é validado (`^[A-Za-z0-9][A-Za-z0-9._+-]*$`) no Rust e de novo no motor.
6. Processo é chamado com argumentos separados. Nunca montar linha de comando por concatenação, nunca `Invoke-Expression` com dado externo.
7. O app roda sem admin. Só a ação que precisa é elevada (UAC), em um processo que aceita apenas ações conhecidas.
8. A interface só carrega arquivos locais. CSP restrita no `tauri.conf.json`; comandos Tauri liberados um a um.
9. Risco conhecido: os scripts ficam em pasta gravável pelo usuário e rodam elevados, como hoje. Outro processo do mesmo usuário poderia alterá-los antes do UAC.
10. Dependência nova: versão fixada no lockfile e motivo no commit. Rodar `cargo audit` e `npm audit` antes de release.

Veja também: `docs/architecture.md`
