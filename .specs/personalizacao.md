# Aba Personalização

Gatilho: ao alterar barra de tarefas, ícones do sistema ou da bandeja, área de trabalho ou tema pelo app.

1. Escolhas ficam em `settings` do `tweaks.json`; o código é `personalize.ps1`. Cada escolha vale na hora em que é feita e mostra o estado lido da máquina.
2. Só grava valor que está em `options`. Sem backup: a opção anterior está na própria lista.
3. Ocultar a barra usa `SHAppBarMessage`, não o `StuckRects3`. O Windows só salva o auto-ocultar quando o shell fecha direito: `Restart-Explorer` guarda o estado e o reaplica.
4. O Windows 11 (build 26300) ignora `HideSCANetwork` e `HideSCAVolume`, e esconder o indicador de idioma pelo registro faz aparecer uma barra flutuante. Rede, volume, bateria e idioma passam pelo mod `taskbar-tray-system-icon-tweaks` do Windhawk (grava em `HKLM`, eleva). Sem o mod, a tela avisa e não grava.
5. O `mac-island-dock` substitui a barra e o próprio dock avisa para não combinar com mods que mudam a barra: a tela mostra o aviso quando ele está ativo.
6. Ícones de apps na bandeja: `HKCU\Control Panel\NotifyIconSettings` (`IsPromoted`), um item por programa. O registro lembra tudo que já teve ícone: mostrar só o que ainda existe no disco, com o nome do executável (`FileDescription`) e o ícone guardado (`IconSnapshot`). Os caminhos vêm com GUIDs de pasta. A tela desenha o canto da barra para mostrar o efeito.
7. Reiniciar o Explorer só pelo botão, nunca sozinho.
8. Escolha com até três opções é um alternador; com mais, lista. Controle que não pode ser usado (mod ausente) não é desenhado: um aviso diz quais são.

## Formato de `settings` no `tweaks.json`
`id` (`a-z0-9-`), `group`, `title`, `default` (o padrão do Windows), `options` (`value` inteiro e `label`), `restart` opcional e um destino: `path` + `name` (em `HKCU`, `DWord`), `mod` + `name` (configuração de mod do Windhawk) ou `special: autohide`.

Veja também: `docs/architecture.md`
