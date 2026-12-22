# 0001: App em Tauri 2 + Svelte 5

Gatilho: ao reconsiderar a stack do app.

Status: aceito em 2026-12-22. O dono pediu interface bonita e app otimizado, inclinado a Rust, e delegou a escolha. Pode mudar antes do primeiro código.

## Contexto
O app precisa de três abas, bandeja, boa aparência, pouco consumo parado e rodar num Windows 11 recém-instalado.

## Decisão
Tauri 2 (núcleo Rust) com Svelte 5 e TypeScript.

| Opção | Por que não |
|---|---|
| Rust com egui | Visual bonito exige muito trabalho próprio |
| Rust com Slint | Menos componentes, exemplos e material que web |
| C# com WPF ou WinUI | Bom no Windows, mas o dono prefere Rust |
| Python com PySide6 | Pede uv e Python antes de abrir; visual mais trabalhoso |
| Electron | Leva um navegador inteiro junto; mais memória e disco |

## Consequências
- Interface em HTML e CSS; executável pequeno; usa o WebView2 do Windows.
- Três linguagens no repo: Rust, TypeScript e PowerShell.
- O projeto passa a ter `Cargo.toml`, `package.json` e afins. A regra da skill de specs de usar `requirements.txt` e não criar arquivos de config não se aplica.
- Quem desenvolve precisa de Rust, Node.js e Build Tools. O usuário final não.

Regras: `.specs/code_patterns.md`
