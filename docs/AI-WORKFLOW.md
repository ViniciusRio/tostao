# Fluxo de trabalho com agentes

Como Claude Code e Codex trabalham neste repositório: papéis separados, revisão cruzada e aprovação humana. Regras, comandos e correções recorrentes ficam no `AGENTS.md`; o estado atual, no `STATUS.md`.

## Papéis

| Papel | Quem | Responsabilidade |
|---|---|---|
| Implementador | Claude Code | Implementa, corrige os problemas apontados e escreve o handoff |
| Revisor adversarial | Codex | Revisa a spec e o diff **somente leitura**; aponta problemas e não corrige |
| Aprovador | Vinícius | Aprova a spec, testa no aparelho, faz o merge e instala a release |

De tempos em tempos, inverta os papéis em uma tarefa para evitar pontos cegos.

## Etapas

### 1. Planejar
- Mudança relevante começa com uma change no OpenSpec (`proposal.md`, `design.md`, `tasks.md`, specs). Valide com `openspec validate <change>`.
- O Codex revisa a spec antes do código, e Vinícius a aprova. Nenhuma implementação (inclusive `/openspec-apply-change`) começa antes das duas coisas.
- Change que mexe no schema do Room declara a migração e o teste de migração no `design.md`.
- **Exceções, sem change:**
  - Tarefa pequena (typo, uma linha, ajuste trivial): um agente resolve, sem o fluxo completo, com a explicação no chat.
  - Mudança de processo ou documentação: o plano aprovado vale como spec.

### 2. Implementar
- O trabalho acontece em branch própria (`feat/...`, `fix/...`, `chore/...`, `docs/...`), criada **antes** da primeira edição, nunca na `main`.
- O progresso fica no `tasks.md` da change. Faça a menor mudança que satisfaça a tarefa, sem refactors não relacionados.
- Commit, push e PR só com autorização explícita. Aprovar um plano ou spec que nomeia a branch e declara que autoriza essas operações vale só para ela. Nunca autoriza push na `main`, force-push ou merge.
- **Pronto para o handoff:** testes, lint e build rodados pelo próprio implementador (comandos no `AGENTS.md`), e `STATUS.md` atualizado. Com migração, o teste de migração roda no aparelho. Falha anterior à mudança é relatada, não escondida nem corrigida sem explicar.

### 3. Handoff
O implementador abre o PR e escreve o handoff na descrição, com o formato de `.github/pull_request_template.md`. Em "Arquivos alterados" e "Decisões", ligue código a conceito com `arquivo:linha`.

### 4. Revisar
- Antes de revisar, `git fetch` e compare com `origin/main`: a `main` local pode estar atrasada e trazer para o diff commits já integrados.
- O implementador dispara a revisão do Codex logo depois de abrir o PR (de spec, código ou documentação, inclusive de branch antiga reaberta), e também as rodadas seguintes, sem esperar pedido. Isso não autoriza merge.
- No Claude Code, a revisão roda pelo agente `codex:codex-rescue` em modo somente leitura (os comandos `/codex:review` e `/codex:adversarial-review` só Vinícius dispara). Pelo CLI, use `--sandbox read-only`: a configuração padrão do Codex permite escrita.
- O revisor começa pela spec da mudança e abre o código e as specs dos fluxos afetados pelo diff, mesmo que a spec não os cite. Não lê toda a documentação. Foco explícito em migração do Room, backup/restauração e dinheiro em centavos quando o diff tocar esses pontos.
- Saída curta, com `arquivo:linha`:
  - **Bloqueante:** volta para o implementador corrigir.
  - **Sugestão:** fica registrada e não bloqueia o merge.
- A rodada seguinte confere cada problema original contra o diff corrigido, não só o código novo.
- **Máximo de 3 rodadas**, e só se abre uma nova enquanto houver bloqueante ou item parcial. Depois da 3ª, Vinícius decide.
- O resultado vai como comentário no PR ("Revisão do Codex, rodada N"), antes de reportar a Vinícius. Nada de revisão em arquivos do repositório.

### 5. Aprovar
- Só Vinícius faz merge. Nenhum agente faz merge, por nenhum meio, mesmo que o comando não esteja bloqueado. O GitHub não permite aprovar o próprio PR, então **o merge é a aprovação**.
- O ruleset `protect-main` exige PR (0 aprovações) e bloqueia force-push e exclusão, sem bypass. Confira com `gh api repos/ViniciusRio/tostao/rules/branches/main`, que deve listar `pull_request`, `non_fast_forward` e `deletion`.
- **Essas proteções não garantem a regra.** O ruleset não consegue exigir aprovação, e os agentes usam credenciais que conseguem fazer merge (a chave SSH e o token do `gh` de Vinícius). O `deny` de `.claude/settings.json` (quando estiver na `main`) é local e só cobre certos textos de comando. Só uma conta separada para os agentes, sem permissão de merge, garantiria a regra; até lá, ela depende de os agentes a seguirem.
- **O merge não prova o teste no aparelho.** Em mudança de UI ou de Room, o teste no A26 acontece antes do merge.
- **Release:** há usuário com dados reais. A versão nova é instalada por cima da anterior, com a mesma chave e o `versionCode` incrementado, e só depois do merge. Merge, instalação da release e arquivamento da change (`/openspec-archive-change`) são fases distintas; registre cada uma só depois de acontecer.

### 6. Modo reserva (limite do Claude Code)
- O gatilho é ter **10% da cota restante**. O agente não lê a cota com segurança: ele para quando Vinícius avisa ou quando o Claude Code alerta.
- Ele para num ponto limpo e escreve o handoff. Faz commit WIP na branch só se tiver autorização de commit para ela; sem autorização, deixa as mudanças na pasta de trabalho e o handoff diz isso.
- O Codex assume o papel de implementador nessa branch (a exceção prevista no `AGENTS.md`) e continua a partir do handoff, de `git diff origin/main...HEAD` (o que já foi commitado na branch) e, para o que ainda não foi, de `git status --short` (inclusive arquivos não rastreados), `git diff --cached` e `git diff`.
- PRs desse período recebem o label `sem-revisao-cruzada`. Quando o Claude Code voltar, revisa esses PRs com os papéis invertidos. Nada desse período vai para a `main` antes disso.
- Confira que não há `ANTHROPIC_API_KEY` no ambiente, para não trocar a cobrança da assinatura pela da API.

## Isolamento

Branch não isola a pasta de trabalho. Quando dois agentes editam ao mesmo tempo, use worktrees:

```bash
git worktree add ../tostao-claude feat/minha-tarefa
git worktree add ../tostao-codex feat/outra-tarefa
```

No fluxo sequencial, o revisor somente leitura pode revisar o commit sem worktree próprio.

## Onde cada coisa fica

| Arquivo | Uso |
|---|---|
| `AGENTS.md` | Fonte única de regras, comandos, estrutura e correções recorrentes |
| `CLAUDE.md` | Importa o `AGENTS.md`; só notas específicas do Claude Code |
| `STATUS.md` | Estado atual, ~15 linhas; fonte única. Atualizado quando um agente para |
| `openspec/specs/` | Comportamento vigente |
| `openspec/changes/*/tasks.md` | Progresso das tarefas |
| `design.md` do OpenSpec | Decisão de uma change, com motivo |
| `docs/decisions/` | Decisão que vale além de uma change (ADR). Crie a pasta quando surgir a primeira |
| Quadro do Kanzo (`~/kanzo`, fora do repositório) | Visão do backlog e do andamento; só acompanha |
| Descrição e comentários do PR | Handoff e revisão |
| `re/` | Engenharia reversa local; ignorado pelo Git e nunca publicado (ver `docs/engenharia-reversa.md`) |

Quando um agente repetir um erro já corrigido, acrescente-o às correções recorrentes do `AGENTS.md`. Deixe de fora o que o agente consegue ler no código.

## Quadro de acompanhamento (Kanzo)

O [Kanzo](https://github.com/emanuele-em/kanzo) mostra o backlog e o andamento num kanban local (http://localhost:4242), que os agentes acessam pelo MCP `kanzo`, identificando o projeto pelo remote do Git. Ele **só acompanha**: specs, `tasks.md`, `STATUS.md` e PRs continuam sendo as fontes de verdade.

- Um cartão por change do OpenSpec ou tarefa pequena. A change e o PR dela compartilham o cartão, que recebe a URL do PR. O cartão leva links, não cópia do conteúdo.
- **Pegar trabalho:** o implementador usa `next_task` e move o cartão para `doing` ao começar. Cartões marcados como Human são de Vinícius; agente não pega.
- **Handoff:** ao abrir o PR, o cartão vai para `review`, com um comentário curto. O handoff completo continua no PR.
- **Concluir:** só Vinícius move para `done`, depois do merge. Mover o cartão não é aprovação.
- **Dependências:** use `waits_on`; o `next_task` pula os bloqueados.
- Se o quadro divergir do repositório, vale o repositório, e o cartão é corrigido.

## Commits

Conventional Commits em pt-BR (`feat: ...`, `fix: ...`, `docs: ...`, `chore: ...`). O agente é identificado pelo trailer `Co-Authored-By`, não pelo prefixo; cada commit leva o trailer do agente que o escreveu, por exemplo:

```
Co-Authored-By: Claude <noreply@anthropic.com>
```

## Economia de tokens

O que gasta é o que o agente lê: cada arquivo, log ou saída é reenviado a cada turno.

- **Leitura sob demanda:** só a spec da change e as specs dos fluxos tocados, inclusive nas revisões.
- **Saída curta:** rode o Gradle com `set -o pipefail; <comando> 2>&1 | tail -50`. Se falhar, procure o erro (`grep -n "FAILED\|error:"`) antes de abrir o relatório. Nunca imprima o relatório HTML do lint ou dos testes nem o logcat completo.
- **Testes focados** durante o trabalho (`./gradlew :app:testDebugUnitTest --tests "*Money*"`); suíte completa uma vez, antes do handoff.
- **Uma sessão por tarefa:** `/clear` no Claude Code ou `/new` no Codex ao trocar de tarefa. O handoff carrega o contexto.
- **Compactar no meio de uma tarefa:** `/compact mantenha: objetivo, arquivos alterados, teste que falha, próximo passo`.
- **Revisão isolada:** o `codex:codex-rescue` roda em subagente e devolve só o resultado.
- **Trocar de ferramenta só entre etapas** (spec, implementação, revisão), nunca no meio de uma edição.

| Tarefa | Modelo | Esforço |
|---|---|---|
| Spec, arquitetura, migração do Room, formato do backup | Opus / modelo forte do Codex | Alto |
| Implementação a partir de spec aprovada | Sonnet / modelo padrão | Médio |
| Busca, renomeações, docs, arquivamento de change | Haiku / mini | Baixo |

## Revisão periódica do processo

A cada alguns ciclos, verifique:
- A revisão do Codex acha problemas reais ou só detalhes? Se for só detalhe, ajuste o foco do prompt ou inverta os papéis.
- O `STATUS.md` continua curto?
- O `AGENTS.md` está crescendo com coisas que o código já mostra?
- O ruleset da `main` continua ativo?
