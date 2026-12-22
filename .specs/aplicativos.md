# Aba Aplicativos

Gatilho: ao alterar instalação, atualização, lista de apps ou bandeja no app.

## Lista
1. Fonte única: `apps.json` (formato em `.specs/apps.md`). Mostrar por categoria, com ícone, nome, origem (winget, Store, choco, uv), versão e estado.
2. Ícone: do app instalado (registro `DisplayIcon` ou pacote). Sem ícone, mostrar a inicial do nome.
3. Estado e atualizações do winget vêm do módulo `Microsoft.WinGet.Client` (objetos). Não interpretar a tabela do `winget.exe`: é traduzida e truncada.
4. Se o módulo faltar, pedir confirmação antes de instalar.

6. O usuário cria e exclui categorias, move apps entre elas e tira apps da lista (nada é desinstalado). Tudo vai para o `apps.json`, então `install.ps1` também instala as categorias criadas. `Terminal` não pode ser excluída (`shell.ps1`).
7. Com uma categoria aberta, as ações em lote valem só para ela e a busca adiciona nela.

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
4. Toda escrita passa por `catalog.rs`, que regrava o arquivo no mesmo formato (uma entrada por linha, ordem mantida).
5. Entrada repetida não é gravada.

## Instalar e atualizar
1. A instalação reusa a ordem e o fallback do `install.ps1` (uv > npm > winget > choco).
2. Atualizar um, os selecionados ou todos os da lista. Apps fora do `apps.json` não entram.
3. Lote é uma fila, um de cada vez (instaladores MSI não rodam em paralelo: erro 1618). Uma falha não para a fila; o resumo lista as falhas.
4. Opção "como administrador" por execução. Um UAC por lote, não por app.
5. Alguns instaladores por usuário recusam admin: mostrar o erro e sugerir repetir sem admin.
6. Mostrar progresso e log de cada item.

## Bandeja
1. Fechar a janela mantém o app na bandeja. A janela é destruída (não só escondida) para liberar o WebView.
2. Menu: abrir, verificar atualizações, atualizar tudo, atualizar tudo como administrador, sair.
3. Ícone ou tooltip mostra quantas atualizações existem.
4. Uma só instância do app.

Fora do escopo até pedido: iniciar com o Windows, desinstalar, fixar versão.

Veja também: `docs/architecture.md`
