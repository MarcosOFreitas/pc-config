# Changelog

Formato [Keep a Changelog](https://keepachangelog.com/pt-BR/) com SemVer. Histórico anterior a este arquivo está no git.

## [Unreleased]
### Fixed
- IDs da Microsoft Store que começam com `XP` usam a origem `msstore`.

### Added
- App desktop, aba Aplicativos: lista com ícones e atualizações, busca em várias origens, adicionar por comando, instalar e atualizar em fila (com ou sem admin) e menu na bandeja.
- `apps.json` aceita `{ "npm": "pacote" }`; `install.ps1 -Item` instala um app só.
- `engine.ps1`: motor do app.
- Especificações do app desktop (Aplicativos, Otimização, Programação) e roadmap.
- `tools/check.ps1`: roda todas as checagens.
