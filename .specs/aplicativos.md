# Aba Aplicativos

Gatilho: ao alterar instalação, atualização, desinstalação, lista de apps ou bandeja no app.

## Lista
1. Fonte única: `apps.json` (formato em `.specs/apps.md`). Mostrar por categoria, com ícone, nome, origem (winget, Store, choco, uv), versão e estado.
2. Ícone: do app instalado (registro `DisplayIcon` ou pacote). Sem ícone, mostrar a inicial do nome.
3. Estado e atualizações do winget vêm do módulo `Microsoft.WinGet.Client` (objetos). Não interpretar a tabela do `winget.exe`: é traduzida e truncada.
4. Se o módulo faltar, pedir confirmação antes de instalar.

6. O usuário cria e exclui categorias, move apps entre elas e tira apps da lista (nada é desinstalado). Tudo vai para o `apps.json`, então `install.ps1` também instala as categorias criadas. `Terminal` não pode ser excluída (`shell.ps1`).
7. Com uma categoria aberta, as ações em lote valem só para ela e a busca adiciona nela.

## Recomendados
1. Alternância "Minha lista / Recomendados" na aba. Fonte das sugestões: `recommended.json` (mesmo formato do `apps.json`), que vem com o app e é atualizado junto com ele. O `install.ps1` não instala nada dele.
2. Entram os mais baixados no Chocolatey (o winget não publica contagem), sem drivers, componentes nem programas descontinuados, mais os de uso comum por categoria. IDs conferidos com `winget show` em 2026-12-22.
3. O motor marca o que já está instalado (`-Action recommended`). Cada item pode ser instalado direto ou adicionado à lista, como um resultado de busca.
4. Só a leitura muda: nada é instalado sem clique.

## Buscar
1. Uma barra de busca: o usuário digita o nome e vê, por origem, nome, ID, versão e se já está instalado.
2. Origens: winget e Microsoft Store (`Find-WinGetPackage`), Chocolatey (`choco search -r`), npm (API de busca do registry). PyPI (uv) só por nome exato: não há API de busca.
3. As origens rodam em paralelo; a que falhar ou não existir na máquina não segura as outras.
4. De um resultado dá para instalar direto ou adicionar à lista.
5. Scoop, .NET tool e PowerShell Gallery ficam de fora até pedido.

## Adicionar
1. Duas formas: colar o comando (`winget install ...`, `choco install ...`, `npm install -g ...`, `uv tool install ...`) ou escolher um resultado da busca.
2. O comando colado segue `.specs/security.md` regras 4 e 5.
3. O usuário escolhe a categoria e confirma. O app grava no `apps.json` e avisa que o arquivo é público.
4. Toda escrita passa por `catalog.rs`, que regrava o arquivo no mesmo formato (uma entrada por linha, ordem mantida), deixando o anterior em `apps.json.bak`.
5. Entrada repetida não é gravada.

## Instalar e atualizar
1. A instalação reusa a ordem e o fallback do `install.ps1` (uv > npm > winget > choco).
2. Atualizar um, os selecionados ou todos os da lista. Apps fora do `apps.json` não entram.
3. Lote é uma fila, um de cada vez (instaladores MSI não rodam em paralelo: erro 1618). Uma falha não para a fila; o resumo lista as falhas.
4. Opção "como administrador" por execução. Um UAC por lote, não por app.
5. Alguns instaladores por usuário recusam admin: mostrar o erro e sugerir repetir sem admin.
6. Mostrar progresso e log de cada item.
7. Parar: o botão encerra a fila depois do item atual. O item atual pode ser forçado a parar (mata o processo do motor e seus filhos) só em fila sem admin; o app não alcança processo elevado.
8. Consulta (lista, busca, ícones, abas) que não responde em 5 minutos é encerrada com aviso.

## Tela
1. Lista ou blocos, escolha guardada na janela. Os dois usam a mesma marcação (`AppItem.svelte`); só o CSS muda.
2. Filtro por estado (todos, instalados, atualizações, faltando). Ação em lote nunca atinge item escondido por filtro ou categoria.
3. A barra de ações aparece quando há seleção e mostra só o que se aplica. Em cada app: instalar ou atualizar, o ícone de desinstalar (se instalado) e o menu `⋯` (mover, tirar da lista).
4. Animação só em resposta a um clique, curta, e nenhuma quando o Windows pede menos movimento.

5. As categorias ficam na barra lateral, como subitens de Aplicativos. Ela recolhe para ícones abaixo de 900 px (o botão troca e a escolha é guardada); recolhida, um seletor de categoria aparece na tela.
6. Só o que foge do normal é desenhado: "Instalado" é dito apenas ao leitor de tela, o gerenciador só aparece quando não é o winget, e o ID fica na dica do nome. App não instalado e sem `nome` mostra a parte do ID que nomeia o app (`Get-ShortName`).
7. Os ícones da última leitura ficam no `localStorage` e aparecem enquanto os novos são lidos.
8. Janela larga: o conteúdo não passa de 1100 px, menos na vista em blocos.
9. A lista de categorias da barra pode ser recolhida (escolha guardada); recolhida, o seletor de categoria aparece na tela.
10. Trabalho em andamento: cartão preso no topo com a ação e o nome do item, posição no lote, última linha do instalador e um PC animado. A animação roda mesmo com os efeitos de animação do Windows desligados (é o único sinal de que uma instalação longa está viva); as demais seguem o Windows.

## Levar a lista para outro PC
1. Menu "mais opções" do topo: **Exportar lista** grava uma cópia do `apps.json` em Downloads (`pc-config-apps.json`, sem sobrescrever); **Importar lista…** lê um arquivo desses.
2. Importar não instala nada. O app mostra quantos apps o arquivo tem e pergunta: somar à lista atual (só o que falta, por gerenciador e ID) ou substituir. A lista anterior fica em `apps.json.bak`.
3. O arquivo é entrada não confiável: `catalog.rs` confere categorias, campos e IDs; uma entrada inválida recusa o arquivo inteiro. A categoria `Terminal` é mantida.
4. "Instalar os que faltam" vale para a vista aberta, pede confirmação e, em "Todas", pula os opcionais.

## Desinstalar
1. Pelo próprio gerenciador (`winget`, `choco`, `npm`, `uv`), sempre com confirmação. A entrada continua no `apps.json`.
2. Duas formas: só desinstalar, ou completa (`purge`), que depois lista o que sobrou. Nada é apagado sem o usuário marcar e confirmar.
3. Resquício só é procurado depois que a desinstalação deu certo, pelo nome exato do app (nunca por trecho): pasta de programa ou de dados, atalho que ficou sem destino e chave de registro. Nome genérico, pasta usada por outro programa e junção ficam de fora (`uninstall.ps1`, `Test-Leftover`).
4. Começa marcado só o que é do programa. Configurações, dados e chaves começam desmarcados.
5. Arquivo vai para a Lixeira; chave de registro é exportada para `%LOCALAPPDATA%\pc-config\backups` antes de apagar.
6. Limites conhecidos: instalação fora das pastas padrão, pasta com nome diferente do app, serviços, tarefas agendadas e entradas de inicialização não são procurados. Pasta maior que a cota da Lixeira é apagada de vez pelo Windows.

## Bandeja
1. Fechar a janela mantém o app na bandeja. A janela é destruída (não só escondida) para liberar o WebView.
2. Menu: abrir, verificar atualizações, atualizar tudo, atualizar tudo como administrador, sair.
3. Ícone ou tooltip mostra quantas atualizações existem.
4. Uma só instância do app.

## Pasta dos scripts e log
1. Padrão: `~\pc-config` (no modo dev, o repo). Em Ajustes dá para apontar outra pasta (um clone em outro lugar); só é aceita se tiver `engine.ps1` e `apps.json`, e fica em `%APPDATA%\pc-config\folder.txt`. Se a pasta escolhida sumir, volta a valer a padrão. Só a padrão recebe os scripts do instalador.
2. Log em `%LOCALAPPDATA%\pc-config\logs\app.log` (hora UTC): abertura, filas, linhas do motor e erros. Passando de 1 MB vira `app.old.log`.

Fora do escopo até pedido: iniciar com o Windows, fixar versão, listar tudo o que está instalado no PC.

Veja também: `docs/architecture.md`
