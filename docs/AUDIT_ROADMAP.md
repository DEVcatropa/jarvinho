# Auditoria conjunta — estado e roadmap

Branch `fix/audit-real-execution`, baseada na main `97f4bed`. **Sem merge
sem revisão.** Sobreposição conhecida: o PR #70 (`audit/phases-1-5`) toca
`task_runner.dart`, `orchestrator.dart`, `tool_loop.dart` e
`memory_store.dart`; ao integrar os dois, resolver conflitos mantendo as
correções mais restritivas de cada um.

## Implementado neste PR (P0/P1 viáveis)

### P0 — segurança, permissões, execução real
- Cancelamento real: `CancellationToken` + `ProcessSandboxExecutor`
  (SIGTERM → SIGKILL, limpeza de timers/subscriptions). Timeout mata o
  processo; não é `Future.timeout` abandonando o processo.
- Patch real: diff apresentado, aprovação explícita do diff
  (`confirmPatch`), escrita, re-leitura e verificação por hash antes de
  reportar sucesso. Confirmação genérica não aplica patch; correção
  negada/inconclusiva não é retestada.
- READ lê de verdade via `TaskWorkspace`; CHANGE só escreve com patch
  aprovado. Sem workspace/caminho seguro: `notExecuted`, fase
  planning/proposal — nunca fingido como execução.
- Estados explícitos `approved/rejected/notExecuted/timeout/inconclusive`
  no runner e no verificador do orquestrador (só a primeira linha conta;
  `VERDICT: OK` citado dentro de problemas não aprova).
- Allowlist estrita de comandos (argv, sem shell): metacaracteres,
  segunda linha, `cat ~/.ssh`, `.env`, traversal, flags perigosas
  (`git diff --output=`) bloqueados.
- Permissões por operação (read/write/delete/execute/network) separadas
  no runner e no loop MCP; delete/network nunca por padrão; ferramenta
  desconhecida falha fechada como execute.
- MCP: resultado de ferramenta é dado não confiável, delimitado, com
  teto de tamanho e segredos redigidos; não autoriza outra operação.
  JSON dentro de resposta normal não executa ferramenta (só resposta
  exatamente JSON). Descrições/schemas achatados e limitados.
- Segredos redigidos em saídas, erros, audit log e resultados MCP.
- `FileWorkspace` confinado à raiz: traversal, dotfiles e symlink que
  escapa da raiz bloqueados (re-resolução após criar diretórios).

### P1 — confiabilidade, memória, recuperação
- Limites de recursos: passos, timeout por comando, deadline total da
  tarefa, teto de saída, iterações e timeout/tamanho no loop MCP,
  teto de entradas/tamanho na memória.
- Falha de provedor não repete ação já executada (planejamento, proposta
  e correção tratam erro sem reexecutar teste/escrita).
- Memória: leitura tolerante a corrupção (linha ruim é pulada), dedupe,
  fallback v1 quando v2 ilegível, migração preservada.
- Observabilidade: audit log requested/authorized/executed/verified/
  denied, redigido e limitado, no `TaskReport`.
- Lock de escrita (mutex assíncrono) serializando aplicação de patches.
- Cada correção tem teste de regressão reproduzindo a falha original,
  incluindo adversariais (comandos, cancelamento com processo real,
  prompt injection, confirmações sensíveis).

## Roadmap (não implementado — P2/P3 e limites conhecidos)

- P2 autonomia: replanning adaptativo limitado, benchmark de autonomia,
  verificação independente com segundo provedor obrigatório, contexto de
  conversa longa com sumarização verificável, estados de UX
  (planning/waiting/executing/verifying) na tela de tarefas.
- P2 multi-agente: papéis com permissões próprias por agente.
- P3 performance/custo: tracking de custo por tarefa/provedor, fallback
  inteligente por custo/qualidade, testes de longa duração em CI.
- Atualizações seguras: integridade (assinatura/hash) e rollback do
  auto-update via GitHub Releases.
- Limites conhecidos: timeout de ferramenta MCP para de esperar, mas o
  transporte não tem API de cancelamento (chamada no servidor pode
  terminar); PC Mode companion ainda não existe como produto (executor
  real é desktop/condicional, web nega); diff é prefixo/sufixo, não
  Myers completo; memória sem embeddings; telas sem testes de widget;
  lock de arquivo é intra-processo, não entre processos.
