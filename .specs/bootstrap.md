# bootstrap.ps1

Gatilho: ao alterar `bootstrap.ps1`.

## Objetivo
Configurar um PC recém-formatado com um único comando, sem git instalado:

```powershell
irm https://raw.githubusercontent.com/MarcosOFreitas/pc-config/main/bootstrap.ps1 | iex
```

## Requisitos
- Roda no Windows PowerShell 5.1, como administrador (senão avisa e para).
- Baixa o zip da `main` para `~\pc-config` e desbloqueia os arquivos. Pasta durável: o `$PROFILE` aponta para ela.
- Se `~\pc-config` já é clone git, usa como está.
- Ordem: `debloat` > `windows` > `shell` > `install` > `windhawk` > `wsl` > `vscode` > `git`. Falha num passo não para os outros; no fim lista o que falhou.
- `-Passos` escolhe e `-Pular` remove passos; a ordem é sempre a fixa acima. Nome inválido falha na validação; seleção vazia avisa e para.
- `-Destino` muda a pasta do repo (PC já configurado: aponte para o clone existente, evita segunda cópia e não muda o `$PROFILE`).
- Parâmetros via `& ([scriptblock]::Create((irm <url>))) -Pular debloat`; `irm | iex` usa os padrões.
- O passo `windhawk` só restaura configurações e lista os mods que faltam (mods se instalam pela interface); roda depois do `install`, que instala o Windhawk.
- O passo `wsl` pode pedir reinício; `git` é interativo (nome, e-mail, login no GitHub).
- Atualiza o PATH da sessão entre passos.
- No fim, transforma a pasta em clone git ligado a `origin/main`.

## Decisões
- Repo público: download sem autenticação.

## Status de teste
Testado no Sandbox com cópia local (o convidado usa o repo mapeado, não a URL) e a seleção de passos. **Nunca testado** via `irm | iex` com a URL pública, nem `-Destino` num PC já configurado.

Veja também: `docs/architecture.md`
