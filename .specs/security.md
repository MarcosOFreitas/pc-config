# Segurança

Gatilho: ao chamar processo, elevar privilégio, ler entrada do usuário, adicionar dependência ou variável de ambiente.

1. **`.env`**: nunca ler, listar nem imprimir arquivo `.env*`, exceto `.env.example`. Hoje o projeto não usa variável secreta.
2. Segredo nunca no código, no log, no commit nem em mensagem de erro.
3. Repo público: sem nome, e-mail, chave ou caminho de usuário.
4. Comando colado pelo usuário **nunca é executado**. O app extrai gerenciador e ID e descarta o resto.
5. ID de pacote é validado no Rust e de novo no motor: `^[A-Za-z0-9][A-Za-z0-9._+-]*$`; no npm, `^(@[a-z0-9][a-z0-9._-]*/)?[a-z0-9][a-z0-9._-]*$`. O termo da busca aceita só letras, números, espaço e `. _ - + @ /`: o `npm` é um `.cmd` e passa pelo `cmd.exe`. ID de ajuste só é aceito se existir no `tweaks.json`, conferido antes de elevar. Escolha da Personalização só aceita valor listado em `options`. ID de extensão do VS Code segue `publisher.nome` (o `code` é um `.cmd`).
6. Processo é chamado com argumentos separados. Nunca montar linha de comando por concatenação, nunca `Invoke-Expression` com dado externo. Exceção: o `install.ps1` executa o script oficial de instalação do Chocolatey baixado por HTTPS, como a documentação do Chocolatey manda.
7. O app roda sem admin. Só a ação que precisa é elevada (UAC), em um processo que aceita apenas ações conhecidas.
8. A interface só carrega arquivos locais. CSP restrita no `tauri.conf.json`; comandos Tauri liberados um a um.
9. Riscos conhecidos: o `terminal.json` (pasta do usuário) vira código no `profile.ps1`, inclusive em pwsh elevado, como o próprio `$PROFILE`; elevar com a senha de outra conta grava os ajustes de `HKCU` naquela conta; os scripts ficam em pasta gravável pelo usuário e rodam elevados, como hoje. Outro processo do mesmo usuário poderia alterá-los antes do UAC, ou apontar o app para outra pasta (`folder.txt`). Fechar isso pede instalação por máquina em pasta protegida; aceito enquanto o app for de uso próprio.
10. Remover resquício: a lista fica em arquivo do usuário e a remoção pode rodar elevada, então `Test-Leftover` confere de novo cada item (filho direto ou `fabricante\app` de uma pasta conhecida, nome não genérico, não é junção, não está em uso por outro programa, nada dentro de `SOFTWARE\Microsoft` no registro). Da interface só chega o id. Um processo do mesmo usuário que altere a lista consegue, no máximo, mandar para a Lixeira outra pasta dessas, e depois de um UAC.
11. O que o app baixa sozinho (fonte da prévia) tem versão fixada e hash conferido.
12. Dependência nova: versão fixada no lockfile e motivo no commit. Rodar `cargo audit` e `npm audit` antes de release.
13. O app instalado só grava scripts em `~\pc-config` (nunca na pasta escolhida em Ajustes), nunca num clone git, e faz `.bak` do que substituir. O que entra no instalador é a lista `bundle.resources` do `tauri.conf.json`: só arquivo versionado do repo.
14. Lista importada: tamanho limitado, campos e IDs conferidos no Rust antes de gravar, `.bak` da atual, e nada é instalado sem clique.

Veja também: `docs/architecture.md`
