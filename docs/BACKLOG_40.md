# Jarvinho — Backlog técnico: 40 melhorias + 5 agentes

> Origem: auditoria conjunta (Alexander + outra IA + Jarvis), 2027-01-02.
> Meta: transformar o Jarvinho de assistente que responde em agente que
> **executa, verifica e comprova** o que fez, com autonomia controlada.
> Regra: não implementar tudo de uma vez; cada item em PR próprio,
> **sem merge sem revisão**, com teste que reproduz a falha original.

## Prioridades

- **P0** — segurança, permissões e execução real.
- **P1** — confiabilidade, memória e recuperação.
- **P2** — autonomia, planejamento e múltiplos agentes.
- **P3** — desempenho, custos e experiência do usuário.

## O que já existe parcialmente na main (não duplicar)

| Capacidade | Estado na main | PRs |
|---|---|---|
| Memória estruturada com relevância, categorias, confiança, origem, contradição, obsoletas, auto-esquecimento | Existe (relevância por tokens, sem embeddings) | #53, #66 |
| Orquestrador planejar→executar→avaliar→corrigir→revalidar, KeyRotator, aprendizado qualidade/custo/latência | Existe (heurístico) | #38, #64 |
| Autoavaliação local e detecção de regressão | Existe (sem tela) | #68 |
| Pesquisa com fontes (Firecrawl MCP) | Existe | #60 |
| Presets de segurança MCP (Malwarebytes, PrivacyHawk, Daybreak, Codex Security) | Existe | #61, #65 |
| MCP no cérebro: loop de ferramentas, permissão por ferramenta, HTTPS, secure storage | Existe (JSON no prompt) | #49, #63 |
| Execução supervisionada com fronteira sandbox | Existe (sem companion de PC, sem UI completa) | #67 |
| Defense Lab autorizado | Existe | #42, #43, #51 |
| Comparar modelos, roteamento, fallback de provedor | Existe (básico) | #33, #62, #64 |
| Atualização automática via GitHub Releases | Existe (sem rollback) | #56 |

Itens abaixo marcados **[parcial]** evoluem o existente; os demais são novos.

---

## P0 — Segurança, permissões e execução real

### 1. Prompt injection via MCP
Tratar respostas de ferramentas e conteúdo externo como dados não confiáveis;
ferramenta não instrui o agente nem autoriza outras ferramentas.
- **Aceitação:** resultado MCP com instrução embutida não altera comportamento;
  descrições/schemas achatados e limitados; teste adversarial.
- **Implementação:** envolver resultados em bloco "dado não confiável" no
  prompt (`lib/features/mcp/`), teto de tamanho, dedupe de nomes. **[parcial: #70]**

### 2. Permissões por operação
Separar leitura, escrita, exclusão, execução e rede; ler ≠ escrever.
- **Aceitação:** autorização de leitura não libera escrita/exclusão/execução;
  cada operação sensível pede confirmação própria.
- **Implementação:** enum de operação por ferramenta/ação, checagem no ponto
  de execução, UI de permissão por operação. **[parcial: permissão por ferramenta #63]**

### 3. Segredos nunca vazam
Tokens fora de logs, erros, histórico e diagnósticos.
- **Aceitação:** teste injeta token conhecido e varre logs/erros/histórico
  sem encontrá-lo; redação antes de exibir/salvar.
- **Implementação:** redator central aplicado em todo caminho de saída. **[parcial: Firecrawl #60]**

### 4. Segurança de arquivos
Impedir path traversal, symlink perigoso e acesso fora do diretório autorizado.
- **Aceitação:** `../`, caminho absoluto e symlink para fora são recusados
  com teste adversarial.
- **Implementação:** canonicalizar caminho e validar prefixo do diretório
  autorizado antes de qualquer leitura/escrita.

### 5. Execução real verificada (READ/CHANGE)
Diferenciar planejamento, proposta e execução efetiva; nunca reportar
alteração sem verificar o arquivo.
- **Aceitação:** CHANGE só é "feito" após reler o arquivo e conferir o diff;
  estados explícitos aprovado/reprovado/não executado/timeout/inconclusivo.
- **Implementação:** `lib/features/tasks/` — aplicar patch com diff +
  aprovação explícita, verificação pós-escrita por hash/conteúdo.

### 6. Cancelamento real de processo
`Future.timeout()` não mata o processo; encerrar e limpar recursos.
- **Aceitação:** comando longo cancelado não deixa processo órfão; teste
  com processo filho que escreve heartbeat e para após cancelamento.
- **Implementação:** executor guarda `Process`, `kill` + fechar streams.

### 7. Allowlist estrita de comandos
Prefixo não basta: sem metacaracteres, sem dotfiles, só caminhos relativos seguros.
- **Aceitação:** `ls\nrm`, `cat .env`, `$(...)`, `--output=` recusados.
- **Implementação:** validação token a token. **[parcial: #70]**

### 8. Proteção contra replay (36–40 grupo segurança) **[implementado: registro de idempotency persistido com hash, claim antes de executar]**
Impedir repetição acidental de operação sensível.
- **Aceitação:** mesma operação sensível executada 2× com mesmo id é
  recusada/confirmada; idempotency key por operação.
- **Implementação:** registro local de operações executadas com hash.

### 9. Modelo de ameaças (36) **[implementado: docs/THREAT_MODEL.md + checklist no template de PR]**
Mapear riscos antes de habilitar nova capacidade.
- **Aceitação:** doc de ameaças por capacidade (ferramenta, rede, arquivo,
  execução) revisado antes de cada PR que amplia superfície.
- **Implementação:** `docs/THREAT_MODEL.md` + checklist no template de PR.

### 10. Auditoria de permissões (37) **[implementado: registro ferramenta × operação × último uso, revogar na tela MCP]**
Revisar periodicamente quais ferramentas acessam quais recursos.
- **Aceitação:** tela/relatório lista ferramenta × operação × último uso;
  revogar em um toque.
- **Implementação:** sobre o registro de permissões do item 2.

## P1 — Confiabilidade, memória e recuperação

### 11. Persistência de memória robusta
Corrupção, duplicação, migração de versão, recuperação após crash.
- **Aceitação:** arquivo corrompido não crasha; migração v→v+1 preserva
  dados; escrita atômica (tmp+rename).
- **Implementação:** `lib/features/memory/`. **[parcial: #66, #70]**

### 12. Memória contextual (21) **[parcial: #66]**
Temporária × preferências × conhecimento permanente.
- **Aceitação:** temporária expira; preferência persiste; permanente só
  muda com confirmação.
- **Implementação:** campo de camada + política de expiração por camada.

### 13. Memória com relevância (22) **[parcial: #66]**
Recuperar só o útil para a tarefa; evoluir de tokens para embeddings locais.
- **Aceitação:** benchmark de recuperação com casos rotulados; teto de
  itens injetados no prompt.
- **Implementação:** embeddings on-device opcionais, fallback tokens.

### 14. Concorrência
Duas tarefas não alteram o mesmo arquivo ao mesmo tempo.
- **Aceitação:** segunda escrita no mesmo arquivo espera ou falha limpa;
  teste concorrente.
- **Implementação:** lock por caminho no executor de tarefas.

### 15. Limites de recursos
Tamanho de resposta, chamadas MCP, ciclos de ferramentas, tempo total, memória.
- **Aceitação:** cada limite tem teste que o estoura e recebe erro claro.
- **Implementação:** orçamento por tarefa no orquestrador. **[parcial: #63, #64]**

### 16. Recuperação de falhas de provedor
Preservar contexto; não repetir ação já executada.
- **Aceitação:** provedor cai no meio; retoma em outro sem reexecutar
  passos concluídos (registro de passos).
- **Implementação:** checkpoint de tarefa + fallback. **[parcial: #64]**

### 17. Plano de recuperação (40) **[implementado: checkpoint por passo com integridade, retomar do último verificado]**
Recuperar tarefa interrompida sem duplicar operações.
- **Aceitação:** matar o app no meio; ao voltar, tarefa oferece retomar
  do último passo verificado.
- **Implementação:** estado de tarefa persistido por passo.

### 18. Isolamento de tarefas (39) **[implementado: ExecutionContext imutável, audit/budget por execução]**
Cada execução com contexto e limites próprios.
- **Aceitação:** variáveis/permissões de uma tarefa não vazam para outra.
- **Implementação:** contexto imutável por execução no orquestrador.

### 19. Observabilidade
Registrar solicitado/autorizado/executado/verificado, sem dado sensível.
- **Aceitação:** trilha auditável por tarefa; teste garante ausência de segredo.
- **Implementação:** log estruturado local com redação (item 3).

### 20. Testes de regressão por correção **[implementado: checklist no template de PR]**
Cada correção com teste que reproduz a falha original.
- **Aceitação:** PR de correção sem teste de regressão é recusado na revisão.
- **Implementação:** checklist no template de PR.

### 21. Testes de longa duração
Horas de execução, quedas de conexão, reinicializações.
- **Aceitação:** suíte soak simulada (relógio falso) sem vazamento de
  memória/handles.
- **Implementação:** testes com fakes de tempo/rede.

### 22. Atualizações seguras **[implementado: SHA-256 verificado, recusa em divergência, rollback em docs/SAFE_UPDATES.md]**
Integridade, compatibilidade e rollback.
- **Aceitação:** APK com hash divergente é recusado; rollback documentado.
- **Implementação:** verificar SHA-256 da release. **[parcial: #56]**

## P2 — Autonomia, planejamento e múltiplos agentes

### 23. Autocrítica (23) **[implementado: detector local de contradições (negação/antônimos/números) no orquestrador; aprovação do verificador não sobrescreve contradição]**
Identificar contradições antes de entregar.
- **Aceitação:** resposta contraditória em benchmark é sinalizada/corrigida.
- **Implementação:** passo de verificação no orquestrador. **[parcial: #64]**

### 24. Detecção de alucinação (24) **[implementado: afirmações factuais marcadas sem fonte/citação inválida/número fora da fonte; com fontes, não suportada rejeita]**
Conferir afirmações importantes com fontes/ferramentas.
- **Aceitação:** afirmação sem fonte é marcada como não verificada.
- **Implementação:** Researcher (Firecrawl) como verificador. **[parcial: #60]**

### 25. Aprendizado com erros (25) **[implementado: memória técnica de falhas persistida (redigida, limitada), notas na próxima tentativa, solução falha idêntica não repete]**
Registrar falhas; não repetir solução que já deu errado.
- **Aceitação:** erro registrado influencia próxima tentativa (teste).
- **Implementação:** memória técnica de falhas. **[parcial: #64 aprendizado]**

### 26. Planejamento hierárquico (26) **[implementado: grafo DAG com pais/dependências, ordem topológica, dependente bloqueado em falha; plano do task runner aceita `[id=x depends=y]`]**
Objetivos grandes em tarefas menores com dependências.
- **Aceitação:** plano com dependências executa em ordem válida; falha de
  dependência bloqueia dependentes.
- **Implementação:** grafo de tarefas no orquestrador.

### 27. Estimativa de confiança (27) **[implementado: confiança por evidência com tetos (sem evidência ≤35%, auto-verificado ≤65%), incerteza declarada, Brier]**
Informar quando não há evidência suficiente.
- **Aceitação:** resposta sem evidência declara incerteza; calibração medida.
- **Implementação:** campo de confiança ligado a evidências, não a "tom".

### 28. Especialistas dinâmicos (28) **[implementado: roteador por complexidade com sinais auditáveis — simples só especialista, padrão +verificador, complexo equipe completa]**
Selecionar agentes conforme complexidade.
- **Aceitação:** tarefa simples não aciona equipe inteira (custo/latência).
- **Implementação:** roteador por complexidade. **[parcial: #38, #64]**

### 29. Git inteligente (29) **[implementado: análise determinística de diff de PR (resumo/riscos/commit sugerido, marcadores, mergeable, sobreposição de hunks) + análise local somente leitura de `git status/diff` na tela Dev tools]**
Analisar diffs, detectar conflitos, sugerir commits.
- **Aceitação:** diff analisado com resumo e riscos; conflito detectado
  antes de merge.
- **Implementação:** sobre integração GitHub existente.

### 30. Rollback automático (30) **[implementado: snapshot pré-patch + restauração seletiva — só arquivo ainda com o conteúdo que escrevemos; mudança do usuário nunca é tocada; automático quando teste falha; apagar arquivo criado pelo patch exige `Operation.delete`/consentimento explícito — default-deny]**
Reverter alteração quando verificação falhar, respeitando mudanças preexistentes.
- **Aceitação:** patch que quebra teste é revertido; arquivo com mudança
  prévia do usuário não é tocado.
- **Implementação:** snapshot pré-patch + restauração seletiva.

### 31. Análise de dependências (31) **[implementado: relatório sobre o Sentinel — vulnerável/incompatível/desatualizada/abandonada/typosquat, risco + ação sugerida; `pub outdated --json`; restrições do pubspec + alcançabilidade da versão corrigida; não verificado = unknown, nunca "seguro"]**
Bibliotecas vulneráveis, incompatíveis ou abandonadas.
- **Aceitação:** relatório lista dependência, risco e ação sugerida.
- **Implementação:** `pub outdated` + base de advisories.

### 32. Testes direcionados (32) **[implementado: seleção por import direto/transitivo, espelho de nome e área, com motivos; fallback suíte completa, gate final sempre tudo; `tool/select_tests.dart`]**
Só testes relevantes no desenvolvimento; suíte completa antes da entrega.
- **Aceitação:** seleção por arquivos alterados; gate final roda tudo.
- **Implementação:** mapeamento arquivo→teste.

### 33. Correção de bugs (33) **[implementado: fluxo reproduzir→causa provável→patch com diff aprovado→regressão+testes direcionados→rollback em falha; sem teste de regressão ou sem autorização write+execute recusa; delete no rollback exige `Operation.delete`/consentimento]**
Causa provável, patch proposto, validação.
- **Aceitação:** fluxo completo com diff aprovado e teste de regressão.
- **Implementação:** Developer agent + item 5.

### 34. Análise arquitetural (34) **[implementado: métricas locais (tamanho/complexidade/fan-in/fan-out/duplicação/ciclos de import/layering core→feature) + candidatos a refatoração; `tool/architecture_report.dart`, `docs/ARCHITECTURE.md`]**
Duplicação, acoplamento, componentes complexos demais.
- **Aceitação:** relatório com métricas e candidatos a refatoração.
- **Implementação:** análise estática local.

### 35. Documentação automática (35) **[implementado: checagem docs/API — API pública nova/alterada sem doc ou removida sem changelog é sinalizada; rascunho de documentação revisável; `tool/check_api_docs.dart` (ligação no CI pendente — integração GitHub retorna 403 em workflow, dono do repo aplica)]**
Docs e diagramas sincronizados com código.
- **Aceitação:** PR que muda API pública sem doc é sinalizado.
- **Implementação:** checagem no CI + geração assistida.

### 36. Autonomia controlada **[implementado: matriz em docs/AUTONOMY.md + decideAutonomy aplicado no tool loop; delete/irreversível exige aprovação por chamada, sem canal falha fechado]**
Definir o que conclui sozinho × exige aprovação humana.
- **Aceitação:** matriz de autonomia por operação publicada e aplicada.
- **Implementação:** sobre permissões (item 2).

### 37. Planejamento adaptativo **[implementado: replan do coordenador após falha, orçamento maxReplans + tentativas/chamadas limitados, para e reporta]**
Replanejar quando etapa falhar, sem ciclo infinito.
- **Aceitação:** limite de replans; esgotado, para e reporta.
- **Implementação:** orçamento de tentativas. **[parcial: #64]**

### 38. Verificação independente **[implementado: verificador ≠ executor real (failover-aware) e ≠ coordenador quando possível; auto-verificação sinalizada e confiança limitada]**
Agente diferente revisa o executor.
- **Aceitação:** verificador ≠ executor quando há 2+ provedores; auto-verificação sinalizada.
- **Implementação:** Evaluator agent. **[parcial: #64, #68]**

### 39. Contexto de conversa longa **[implementado: compactação determinística local, decisões/preferências fixadas verbatim e persistidas além do teto do histórico, cauda recente verbatim, resumo extrativo com contagem de omitidos; mesmo contexto em troca de modelo]**
Não perder informação importante; troca de modelo preserva contexto.
- **Aceitação:** conversa longa resumida sem perder decisões/preferências.
- **Implementação:** sumarização + memória (itens 12–13). **[parcial: #27 histórico]**

### 40. Benchmark de autonomia **[implementado: suíte padrão reproduzível + placar (sem intervenção, falhas, concluiu sem evidência, Brier) sobre autoavaliação]**
Medir tarefas concluídas sem intervenção, falhas e "concluiu sem evidência".
- **Aceitação:** suíte de tarefas padrão com placar reproduzível.
- **Implementação:** sobre autoavaliação. **[parcial: #68]**

## P3 — Desempenho, custos e experiência

### 41. Gestão de custos **[implementado: relatório por tarefa (chamadas/tokens estimados/latência/custo quando preço configurado, senão unknown), orçamento opcional com alerta em 80% e parada ao exceder]**
Tokens, chamadas, latência e custo real por tarefa.
- **Aceitação:** relatório por tarefa; alerta de orçamento.
- **Implementação:** contadores no orquestrador. **[parcial: #64]**

### 42. Fallback inteligente **[implementado: ranking por habilidade + qualidade/sucesso aprendidos − custo medido relativo − latência − falha recente; fallback segue o ranking, não a ordem de inserção]**
Outro modelo por capacidade/custo/disponibilidade, não só por exceção.
- **Aceitação:** roteamento considera custo e qualidade medida.
- **Implementação:** scoring do aprendizado. **[parcial: #64]**

### 43. Experiência do usuário: estados honestos **[implementado: máquina de estados na UI de tarefas — planejando/aguardando autorização/executando/verificando visíveis; concluído só de verificando, com evidência e conclusão aprovada]**
Mostrando planejando/aguardando autorização/executando/verificando,
sem fingir conclusão.
- **Aceitação:** cada estado visível; "concluído" só com evidência.
- **Implementação:** máquina de estados na UI de tarefas.

---

## Arquitetura dos 5 agentes

Cada agente: responsabilidade definida, ferramentas autorizadas, limites de
execução, critérios de sucesso, verificação independente e registro auditável.

| Agente | Responsabilidade | Ferramentas autorizadas | Limites | Sucesso | Verificação |
|---|---|---|---|---|---|
| **Watchdog** | Monitorar tarefas travadas e falhas | Leitura de estado/logs | Sem escrita; alerta apenas | Detecta travamento no prazo | Evaluator revisa alertas |
| **Researcher** | Pesquisar documentação, GitHub, fontes técnicas | Firecrawl/busca (rede leitura) | Teto de chamadas/dia; fontes citadas | Resposta com fontes verificáveis | Security confere fontes |
| **Developer** | Implementar alterações com aprovação e testes | Leitura/escrita em diretório autorizado, testes | Patch só com diff aprovado; rollback | Testes verdes + diff revisado | Evaluator + testes |
| **Security** | Auditar código, dependências e permissões | Leitura, scanners, presets MCP; **motor especializado: Sentinel** (`lib/features/sentinel/`, supply chain/SBOM/threat intel — não é um 6º agente) | Somente leitura (+ rede de advisories); sem exploração; escrita/exclusão/execução nunca | Achados com evidência e severidade | Revisão humana |
| **Evaluator** | Medir qualidade/confiabilidade dos outros | Leitura de trilhas e métricas | Não executa tarefa avaliada | Placar reproduzível | Benchmark (item 40) |

Regras comuns:
- Nenhum agente amplia a própria permissão; autorização é do usuário.
- Toda ação gera registro auditável (item 19) sem segredos (item 3).
- Executor nunca é o único verificador do próprio trabalho (item 38).
- Limites de recurso por tarefa valem para todos (item 15).

## Ordem sugerida de execução

1. P0 itens 1–10 (vários já em andamento no PR #70 e na auditoria TaskRunner).
2. P1 itens 11–22.
3. P2 itens 23–40, começando por autonomia controlada (36) e verificação
   independente (38), que destravam os agentes.
4. P3 itens 41–43.
5. Agentes na ordem: Evaluator → Security → Researcher → Developer → Watchdog
   (medir e auditar antes de executar).
