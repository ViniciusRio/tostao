# AGENTS.md — Tostão

App Android de finanças pessoais, offline, em pt-BR. Kotlin, Jetpack Compose (Material 3) e Room. Sem servidor e sem conta.

## Fluxo de trabalho
Claude Code implementa, Codex revisa somente leitura (até 5 rodadas), AGY faz o QA de aceite com o app rodando, Vinícius aprova e faz o merge. Detalhes (etapas, handoff, rodadas de revisão, QA, modo reserva, Kanzo): [docs/AI-WORKFLOW.md](docs/AI-WORKFLOW.md).
- Mudança relevante começa por um change OpenSpec, revisado pelo Codex e aprovado pelo Vinícius **antes** do código. Tarefas triviais (typo, ajuste de uma linha) pulam a spec. Mudança de processo ou documentação usa o plano aprovado por Vinícius, com a branch nomeada, como spec; o Codex a revisa no PR.
- Crie a branch (`feat/...`, `fix/...`, `chore/...`, `docs/...`) **antes** da primeira edição. Nunca trabalhe na `main`. Commit, push e PR só com autorização explícita.
- **Pronto** = lint, testes e build verdes, rodados pelo implementador, e `STATUS.md` atualizado. O handoff vai na descrição do PR (`.github/pull_request_template.md`).
- Só o Vinícius faz merge. Agente nunca faz merge, por nenhum meio.
- Exceção, modo reserva: com 10% da cota do Claude Code, o AGY vira implementador naquela branch e o Codex segue revisando. Os PRs dele recebem o label `sem-qa-independente` e só vão para a `main` depois que o Claude Code roda os cenários de aceite.

## Comandos
```bash
./gradlew :app:testDebugUnitTest            # testes de domínio (JVM)
./gradlew :app:assembleDebug                # build
./gradlew :app:lintDebug                    # lint (relatório em app/build/reports/)
./gradlew :app:compileDebugAndroidTestKotlin
./gradlew :app:connectedDebugAndroidTest    # testes instrumentados (hoje: repositório com banco em memória); precisa de aparelho ou emulador
./gradlew :app:installDebug
openspec validate <change>
```
Saída e testes (economia de tokens):
- Rode o Gradle com `set -o pipefail; ./gradlew <tarefa> -q 2>&1 | tail -50` (o `openspec validate` não aceita `-q`).
- Durante o trabalho, teste focado: `./gradlew :app:testDebugUnitTest --tests "*MoneyTest*" -q`. A suíte completa roda uma vez, antes do handoff.
- Se falhar, procure o erro (`grep -n "FAILED\|error:"`) antes de abrir o relatório. Nunca imprima o relatório HTML nem o logcat completo.

## Estrutura (`app/src/main/java/com/viniciusrio/tostao/`)
- `domain/`: regras puras e testáveis. A lógica nova vai aqui, com teste em `app/src/test`.
- `data/`: Room e repositório. O schema é exportado em `app/schemas/`.
- `ui/`: Compose; a navegação é uma pilha própria (`MainViewModel.backStack` + `Route`), sem Navigation Compose e sem `SaveableStateHolder`.
- `openspec/specs/`: comportamento vigente. `openspec/changes/`: mudanças em andamento.

## Convenções
- Texto de UI, specs e commits em pt-BR. Nas specs, os cabeçalhos estruturais e os termos SHALL/MUST ficam em inglês.
- Dinheiro sempre em centavos (`Long`). Use `Money.parse` e `Money.format`, nunca `Double`.
- Datas e horas no fuso do aparelho (`vm.zone`). Transações efetivadas = `dateTimeMillis <= agora`.
- Relatórios e orçamentos ignoram transferências e ajustes de saldo.
- O backup é JSON versionado (`BackupCodec.FORMAT_VERSION`): versões antigas continuam restaurando, e o arquivo fica separado das entidades do Room.
- Acessibilidade: área de toque mínima de 48 dp, descrição para leitor de tela, e a cor nunca é a única informação.

## Correções recorrentes
- Não implemente na `main` "só para testar": crie a branch antes.
- Ao abrir qualquer PR (spec ou código), o implementador dispara a revisão do Codex na hora, sem esperar o pedido, sempre somente leitura, e registra o resultado no PR antes de reportar ao Vinícius. Vale também para PR de documentação e para PR de branch antiga reaberta.
- Migrações do Room: nunca use `fallbackToDestructiveMigration`. Não reconstrua uma tabela referenciada por FK com `ON DELETE CASCADE` (`DROP TABLE categories` apaga `budget_categories`). Prefira `ADD COLUMN`. Toda migração exige um teste de migração próprio (`MigrationTestHelper` a partir do schema exportado), rodado no aparelho; hoje não existe nenhum, e `connectedDebugAndroidTest` sozinho não cobre migração.
- Ordem da lista de transações: o empate de horário usa o `rowid`. O snapshot e o backup preservam a ordem de inserção.
- Um id criado de forma assíncrona (ex.: nova categoria) precisa valer como seleção antes de o Flow do Room emiti-lo.
- Há usuário com dados reais na versão release. A atualização tem de ser instalada por cima, com a mesma chave de assinatura, e com o `versionCode` incrementado.
