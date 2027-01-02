# Autonomia controlada (backlog P2 #36)

Matriz publicada e aplicada em `lib/features/orchestrator/cognition.dart`
(`autonomyMatrix`), sobre as classes de operação existentes
(`Operation` em `lib/core/security.dart`). Confiança alta **nunca**
promove exclusão/execução a autônomo; confiança baixa (< 0,45) escala
até leitura para revisão humana.

| Operação | Autonomia | Significado |
|---|---|---|
| `read` | autônoma | pode concluir sozinho (com evidência suficiente) |
| `network` | aprovação | rede de saída exige aprovação humana |
| `write` | aprovação | escrita/edição/envio exige aprovação humana |
| `delete` | nunca autônoma | exclusão é decisão humana, sempre |
| `execute` | nunca autônoma | execução/deploy/merge é decisão humana, sempre |

O orquestrador classifica o que a tarefa faria (`classifyTaskOperation`,
verbos destrutivos/executivos vencem os fracos) e expõe
`OrchestratedResult.requiresApproval`; a tela da equipe de robôs sinaliza
quando aprovação é exigida. Permissões por ferramenta continuam valendo
por cima desta matriz (backlog #2/#10): autonomia não concede permissão.

## Cognição P2 (#23–#28, #37, #38)

Implementada em `cognition.dart` sobre o pipeline existente
(coordenador → especialista → verificador), sem um segundo sistema de
agentes:

- **#23 Autocrítica** — contradições internas (afirmação × negação,
  números conflitantes, antônimos) vetam um "VERDICT: OK".
- **#24 Alucinação** — afirmações com números/absolutos sem fonte são
  marcadas como não verificadas; citação `[n]` só vale se a fonte existe.
- **#25 Erros** — falhas vão para a memória técnica existente
  (`MemoryStore`, categoria `technical`) e viram aviso na próxima tarefa
  parecida.
- **#26 Planejamento hierárquico** — passos numerados com
  `(depends: N)` viram grafo: ordem topológica, ciclo/dependência
  desconhecida detectados, dependentes de passo falho bloqueados.
- **#27 Confiança** — estimada por evidência (verificação independente,
  fontes, afirmações sem fonte, contradições), nunca pelo tom; calibração
  medida na autoavaliação (Brier score, `calibrationError`).
- **#28 Especialistas dinâmicos** — tarefa simples roda só o especialista
  (1 chamada); segurança sempre aciona a equipe completa.
- **#37 Planejamento adaptativo** — verificação reprovada gera plano
  revisado pelo coordenador, com teto de replans; esgotado, para e
  reporta sem ciclo infinito.
- **#38 Verificação independente** — com 2+ provedores o verificador é
  outro provedor; `selfVerified` usa os provedores reais após failover,
  então auto-verificação nunca se disfarça de independente.
