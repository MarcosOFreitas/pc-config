# Aba Otimização

Gatilho: ao alterar debloat, energia, desempenho ou preferências do Windows.

1. Cobre o que `debloat.ps1` e `windows.ps1` fazem e mais ajustes só do app. Categorias: Telemetria, Privacidade, IA, Anúncios, Animações, Barra e Iniciar, Explorer, Desempenho, Energia, Jogos, Atualizações, Sistema, Desenvolvimento, Pré-instalados.
2. Fonte única: um `tweaks.json` lido pelos scripts e pelo app. Nenhum ajuste duplicado no código.
3. Cada item tem: id, categoria, título, explicação, risco, detectar, aplicar e desfazer.
4. A tela mostra o estado real detectado. Nada vem marcado como aplicado sem leitura.
5. O app guarda o valor anterior antes de aplicar. Item sem desfazer (ex.: remover app) avisa isso antes.
6. Antes de aplicar um lote, criar ponto de restauração.
7. Registro passa por `lib.ps1` (`Set-Reg`, `Get-RegValue`). Valor bloqueado (UCPD) aparece como "bloqueado pelo Windows".
8. Manter as travas do Python (`PIP_REQUIRE_VIRTUALENV`, `UV_PYTHON_PREFERENCE`).
9. Windhawk: só restaurar e exportar configurações (não há comando de instalação).
10. Preset só marca os itens; quem aplica é o usuário. `seguro`: risco baixo e tudo com desfazer. `recomendado`: risco baixo e inclui o `seguro`. Nenhum preset marca item de risco alto. O `tests.ps1` cobra isso.
11. Há um botão de ponto de restauração. O Windows cria um por 24 h e ignora o resto só com aviso: a resposta vem da lista de pontos (`New-RestorePoint`), nunca do comando.

12. Filtro por estado (todos, não aplicados, aplicados). Aplicar nunca atinge item escondido pelo filtro.
13. Item com `restart: true` não repete "reiniciar" na descrição: a tela já acrescenta o aviso.
14. Risco: `baixo`; `medio` (perde um conforto ou recurso secundário); `alto` (perde uma função do PC ou uma proteção). Aplicar item `alto` pede confirmação com a descrição na tela. Não entram ajustes que desligam o Defender, o firewall, o UAC ou o Windows Update.
15. Categorias na barra lateral (seletor quando ela está recolhida), filtro por nível (recomendados, médio, alto) e selo "Recomendado" nos itens do preset `recomendado`.
16. Ajuste novo só do app tem `"scripts": []`: `debloat.ps1` e `windows.ps1` não passam a aplicar nada sem decisão explícita.
17. Duas entradas não gravam o mesmo valor de registro (o desfazer de uma quebraria a outra).

## Formato do `tweaks.json`
Três listas: `tweaks`, `presets` (`id`, `title`, `description`, `tweaks` com ids) e `settings` (ver `.specs/personalizacao.md`).

Cada item de `tweaks` tem `id` (`a-z0-9-`), `category`, `title`, `description`, `risk` (`baixo`, `medio` ou `alto`), `scripts` (`debloat`, `windows` ou vazio), `restart` opcional e ao menos um efeito:

| Campo | Efeito | Desfazer |
|---|---|---|
| `registry` | `path`, `name`, `value`, `type` (padrão `DWord`), `removeKey` | valor salvo; sem salvo, apaga o valor |
| `services` | desativa; `default` é o tipo de inicialização do Windows | tipo salvo ou `default` |
| `env` | variável de ambiente do usuário | valor salvo ou remove |
| `power` | índice AC do plano ativo | valor salvo, no plano de onde foi lido; sem salvo, `default` no plano ativo |
| `plan` | ativa cópia de Desempenho Máximo com GUID fixo | plano salvo ou Equilibrado |
| `appx` | remove para todos e para novos usuários | não há |

O valor anterior fica em `%APPDATA%\pc-config\tweaks-backup.json`. O valor é salvo só na primeira aplicação: aplicar de novo não troca o original pelo estado atual. Desfazer confere o que voltou; se o Windows recusar algo, responde `bloqueado` (o app mostra falha) e mantém o salvo para tentar de novo. Sem valor salvo, desfazer volta ao padrão do Windows só se o ajuste estiver aplicado; senão não faz nada. A ordem do arquivo é a ordem de aplicação: `plan` antes de `power`. A detecção é em `tweaks.ps1` (`Test-Tweak`).

Veja também: `docs/architecture.md`
