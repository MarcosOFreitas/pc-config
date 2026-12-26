# Changelog

Formato [Keep a Changelog](https://keepachangelog.com/pt-BR/) com SemVer. Histórico anterior a este arquivo está no git.

## [Unreleased]
### Fixed
- Desinstalação completa não oferece mais as chaves e pastas do Windows PowerShell nem nada em `SOFTWARE\Microsoft` como resquício.
- Desfazer um ajuste que o Windows recusa mostra falha e guarda o valor original; aplicar duas vezes não perde o original.
- App desktop: adicionar, mover e remover apps deixam `apps.json.bak`.
- Mudar o repo de pasta não faz mais cada terminal abrir com erro (vale para perfis ligados de novo com `.\shell.ps1 -SoPerfil`).
- App desktop: ícones carregam em cerca de metade do tempo.
- IDs da Microsoft Store que começam com `XP` usam a origem `msstore`.
- `debloat.ps1` não cria um plano de energia novo a cada execução.
- Nomes acentuados do `apps.json` são lidos certo no PowerShell 5.1.
- `shell.ps1` não perde o tamanho da fonte nem estraga nomes acentuados do Windows Terminal.

### Added
- App desktop: parar uma fila (depois do item atual, ou forçando o item em fila sem admin) e limite de 5 minutos para consultas presas.
- App desktop: log em `%LOCALAPPDATA%\pc-config\logs\app.log`.
- App desktop, aba Ajustes: escolher a pasta dos scripts.
- GitHub Actions roda o `tools/check.ps1`.
- `rustyfiles` (gerenciador de arquivos, via choco) na lista padrão, em Utilitarios.
- `Orca` (ambiente para agentes de código, via winget) na lista padrão, em Dev.
- `extras.ps1`: baixa Smooth e WinRust com SHA256 fixo, roda os dois em modo de teste e instala o Smooth (`-Instalar smooth`).

### Removed
- Flow Launcher saiu da lista padrão: o `rustyfiles` já faz a busca rápida.
- Mods `mac-island-dock` e `overhaulded-alt-tab` saíram do `windhawk\mods.json`: a barra e o Alt+Tab são do Smooth.
- App desktop, aba Otimização: mais de 60 ajustes novos (telemetria, privacidade, IA, anúncios, animações, jogos, atualizações e outros), categorias na barra lateral, risco alto com confirmação, filtro por nível, selo "Recomendado" e presets Privacidade, Sem IA, Sem animações e Jogos.
- App desktop: **Recomendados** na aba Aplicativos, com os apps mais baixados e os de uso comum por categoria.
- App desktop: exportar e importar a lista de apps, e "Instalar os que faltam" também na vista com todas as categorias.
- App desktop: instalador (`npm run tauri build`) que leva os scripts e os copia para `~\pc-config`.
- App desktop: recolher a lista de categorias na barra lateral.
- App desktop: cartão de instalação e atualização com PC animado, item atual, posição no lote e última linha do instalador.
- App desktop: barra lateral recolhível com as categorias, filtro de ajustes por estado, barra de alterações não salvas no Terminal, alternadores na Personalização e VS Code em três seções.
- App desktop: ícone de desinstalar em cada app, bordas de campo visíveis e nome curto para app não instalado.
- App desktop: desinstalar apps (só o desinstalador, ou completa com revisão dos resquícios) e extensões do VS Code.
- App desktop, aba Aplicativos: lista ou blocos, filtro por estado, barra de ações na seleção e animações curtas.
- App desktop, aba Terminal: prévia da Nerd Font antes de instalar.
- App desktop, aba Personalização: ícones perto do relógio com nome, ícone e um desenho do canto da barra.
- App desktop: categorias próprias (criar, mover, tirar, excluir) e ações em lote por categoria.
- App desktop, aba Personalização: barra de tarefas, ícones do sistema e da bandeja, área de trabalho e tema.
- App desktop, aba Ajustes: tema claro ou escuro, tamanho do texto e logos em cinza (opcional). Os ícones da interface não têm cor.
- Presets de otimização e botão de ponto de restauração.
- Prévia do terminal com esquema de cores, fonte, tamanho e prompt; lista das extensões mais baixadas do VS Code.
- App desktop, aba Aplicativos: lista com ícones e atualizações, busca em várias origens, adicionar por comando, instalar e atualizar em fila (com ou sem admin) e menu na bandeja.
- `apps.json` aceita `{ "npm": "pacote" }`; `install.ps1 -Item` instala um app só.
- App desktop, abas Terminal e VS Code.
- WezTerm, Alacritty, Warp e Tabby no `apps.json` como opcionais.
- App desktop, aba Otimização: ajustes com estado real, aplicar e desfazer.
- `tweaks.json` passa a ser a lista de ajustes do `debloat.ps1` e do `windows.ps1`.
- `engine.ps1`: motor do app.
- Especificações do app desktop (Aplicativos, Otimização, Programação) e roadmap.
- `tools/check.ps1`: roda todas as checagens.
