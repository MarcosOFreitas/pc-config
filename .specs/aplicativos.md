# Aba Aplicativos

Gatilho: ao alterar instalação, atualização, lista de apps ou bandeja no app.

## Lista
1. Fonte única: `apps.json` (formato em `.specs/apps.md`). Mostrar por categoria, com ícone, nome, origem (winget, Store, choco, uv), versão e estado.
2. Ícone: do app instalado (registro `DisplayIcon` ou pacote). Sem ícone, mostrar a inicial do nome.
3. Estado e atualizações do winget vêm do módulo `Microsoft.WinGet.Client` (objetos). Não interpretar a tabela do `winget.exe`: é traduzida e truncada.
4. Se o módulo faltar, pedir confirmação antes de instalar.

## Adicionar
1. Duas formas: colar o comando (`winget install ...`, `choco install ...`, `uv tool install ...`) ou buscar pelo nome.
2. O comando colado segue `.specs/security.md` regras 4 e 5.
3. O usuário escolhe a categoria e confirma. O app grava no `apps.json` e avisa que o arquivo é público.
4. Ao gravar, manter a ordem e uma entrada por linha, para o diff ficar pequeno.
5. Entrada repetida não é gravada.

## Instalar e atualizar
1. A instalação reusa a ordem e o fallback do `install.ps1` (uv > winget > choco).
2. Atualizar um, os selecionados ou todos.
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
