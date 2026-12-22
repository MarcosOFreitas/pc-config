# Aba Otimização

Gatilho: ao alterar debloat, energia, desempenho ou preferências do Windows.

1. Cobre o que `debloat.ps1` e `windows.ps1` fazem hoje: apps pré-instalados, telemetria, anúncios, Explorer, desempenho, energia, aparência, barra, Iniciar. Novos ajustes entram aqui.
2. Fonte única: um `tweaks.json` lido pelos scripts e pelo app. Nenhum ajuste duplicado no código.
3. Cada item tem: id, categoria, título, explicação, risco, detectar, aplicar e desfazer.
4. A tela mostra o estado real detectado. Nada vem marcado como aplicado sem leitura.
5. O app guarda o valor anterior antes de aplicar. Item sem desfazer (ex.: remover app) avisa isso antes.
6. Antes de aplicar um lote, criar ponto de restauração.
7. Registro passa por `lib.ps1` (`Set-Reg`, `Get-RegValue`). Valor bloqueado (UCPD) aparece como "bloqueado pelo Windows".
8. Manter as travas do Python (`PIP_REQUIRE_VIRTUALENV`, `UV_PYTHON_PREFERENCE`).
9. Windhawk: só restaurar e exportar configurações (não há comando de instalação).

Veja também: `docs/architecture.md`
