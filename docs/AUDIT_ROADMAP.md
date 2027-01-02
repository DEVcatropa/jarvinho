# Auditoria conjunta — estado e roadmap

Branch `fix/audit-real-execution-v2`, baseada na main `97f4bed` e
mesclada com a main atual (PR #70 entrou como #72 durante o trabalho;
conflitos resolvidos mantendo as correções mais restritivas de cada
lado). **Sem merge sem revisão.**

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

## Rodada P0/P1 pré-merge (2027-01-02, sem merge)

- Symlink/TOCTOU: qualquer componente symlink (diretório ou arquivo
  final) é recusado; escrita via temp exclusivo + rename (rename
  substitui o link, não segue). Risco residual: leitura ainda tem
  janela TOCTOU teórica (Dart sem openat/O_NOFOLLOW); mitigado com
  re-checagem pós-leitura.
- Execute negado por padrão: teto padrão só leitura; `run()` exige
  autorização explícita por tarefa (`authorized`), interseção com o
  teto. Tela de produção com write/execute desmarcados por padrão.
- Ambiente: allowlist (PATH/HOME/LANG/...), `includeParentEnvironment:
  false`; segredos do host não vazam para comandos.
- Cancelamento propaga para LLM: token em `postJson`/providers
  (`CancellableLlmProvider`); resposta cancelada é descartada e nenhum
  passo roda sobre ela. Limite: HTTP pode concluir no servidor.
- Patch estruturado com integridade: `PATCH` + `BASE_HASH` únicos;
  hash revalidado dentro do lock de escrita — arquivo alterado após
  aprovação não é sobrescrito. Diff com contexto e cabeçalho de hunk.
- `maxOutputChars` é teto estrito, marcador de truncamento incluído.
- Executor ligado ao fluxo de produção: tela "Task execution" no menu,
  com autorização por tarefa, aprovação de diff e botão cancelar.

## Blockers da equipe de robôs (2027-01-02)

- Bypass de escrita no fix-round fechado: `_applyPatch` exige
  `Operation.write` nas permissões efetivas da tarefa, venha o pedido
  de CHANGE ou de TEST.
- `_cap` com teto negativo/zero não lança; saída com whitespace
  truncada respeita o teto.
- Cancelamento entre aprovação e escrita impede a escrita; token já
  cancelado não dispara requisição LLM (`postJson` checa antes).
- Comparação exata de conteúdo é a autoridade antes de escrever
  (FNV-32 só liga a proposta à base mostrada ao modelo); integridade
  do patch capturada na aprovação e re-verificada.
- Diff multi-hunk (LCS, contexto 3), teste de ambiente com processo
  real (`/usr/bin/env`), widget test da tela, l10n pt/en e dispose.

### Risco residual TOCTOU (preciso)
Dart não expõe openat/O_NOFOLLOW. Mitigações: qualquer componente
symlink recusado, re-checagem após criar diretórios, temp exclusivo
com revalidação do pai, rename sobre o alvo, re-checagem pós-leitura.
Residual: um atacante local com escrita no workspace pode trocar um
componente entre a última checagem e o open/rename; na leitura isso
pode expor conteúdo fora da raiz, na escrita o rename substitui o
link final, mas um pai trocado na janela final ainda pode redirecionar.
Fechar de vez exige companion nativo com openat2/O_NOFOLLOW — fora do
escopo deste PR e registrado como risco conhecido, não como resolvido.
