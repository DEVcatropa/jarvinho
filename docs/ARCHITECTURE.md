# Architecture report

92 files, 19699 code lines, 45 refactor candidate(s), 27 duplicated block pair(s).

| File | Code lines | Complexity | Fan-in | Fan-out |
|---|---:|---:|---:|---:|
| lib/features/tasks/task_runner.dart | 1208 | 183 | 8 | 10 |
| lib/features/orchestrator/orchestrator.dart | 970 | 126 | 1 | 6 |
| lib/features/sentinel/sentinel.dart | 744 | 88 | 5 | 0 |
| lib/features/sentinel/knowledge_engine.dart | 719 | 98 | 1 | 1 |
| lib/features/chat/chat_screen.dart | 650 | 98 | 1 | 19 |
| lib/l10n/app_localizations_pt.dart | 634 | 2 | 1 | 1 |
| lib/l10n/app_localizations_en.dart | 625 | 22 | 2 | 1 |
| lib/l10n/app_localizations_fr.dart | 623 | 1 | 1 | 1 |
| lib/l10n/app_localizations_es.dart | 622 | 1 | 1 | 1 |
| lib/l10n/app_localizations_ja.dart | 599 | 1 | 1 | 1 |
| lib/l10n/app_localizations_zh.dart | 585 | 1 | 1 | 1 |
| lib/core/l10n/pack_localizations.dart | 538 | 3 | 1 | 2 |
| lib/features/interview/interview_screen.dart | 455 | 42 | 1 | 4 |
| lib/l10n/app_localizations.dart | 341 | 9 | 23 | 6 |
| lib/features/orchestrator/claim_check.dart | 319 | 54 | 2 | 1 |
| lib/features/settings/settings_screen.dart | 310 | 29 | 1 | 5 |
| lib/features/github/github_screen.dart | 306 | 36 | 1 | 6 |
| lib/features/tasks/task_execution_screen.dart | 300 | 24 | 1 | 6 |
| lib/features/sentinel/sentinel_screen.dart | 275 | 25 | 1 | 5 |
| lib/features/mcp/tool_loop.dart | 268 | 27 | 2 | 9 |
| lib/features/sentinel/threat_intel.dart | 259 | 63 | 2 | 1 |
| lib/features/tasks/bug_fix.dart | 255 | 36 | 0 | 5 |
| lib/features/tasks/process_executor_io.dart | 254 | 41 | 0 | 2 |
| lib/features/github/diff_analysis.dart | 249 | 54 | 1 | 1 |
| lib/features/mcp/mcp_screen.dart | 237 | 47 | 2 | 7 |
| lib/core/voice/voice_commands.dart | 236 | 22 | 1 | 0 |
| lib/features/sentinel/dependency_report.dart | 231 | 52 | 1 | 1 |
| lib/features/defense_lab/defense_lab_screen.dart | 228 | 19 | 1 | 4 |
| lib/features/compare/compare_screen.dart | 221 | 29 | 2 | 4 |
| lib/features/tasks/task_recovery.dart | 219 | 45 | 3 | 3 |

## Refactor candidates

- `lib/features/tasks/task_runner.dart` — oversized component: split by responsibility (1208)
- `lib/features/tasks/task_runner.dart` — high branching complexity: extract decision logic (183)
- `lib/features/orchestrator/orchestrator.dart` — oversized component: split by responsibility (970)
- `lib/features/orchestrator/orchestrator.dart` — high branching complexity: extract decision logic (126)
- `lib/features/sentinel/sentinel.dart` — oversized component: split by responsibility (744)
- `lib/features/sentinel/sentinel.dart` — high branching complexity: extract decision logic (88)
- `lib/features/sentinel/knowledge_engine.dart` — oversized component: split by responsibility (719)
- `lib/features/sentinel/knowledge_engine.dart` — high branching complexity: extract decision logic (98)
- `lib/features/chat/chat_screen.dart` — oversized component: split by responsibility (650)
- `lib/features/chat/chat_screen.dart` — high branching complexity: extract decision logic (98)
- `lib/l10n/app_localizations_pt.dart` — oversized component: split by responsibility (634)
- `lib/l10n/app_localizations_en.dart` — oversized component: split by responsibility (625)
- `lib/l10n/app_localizations_fr.dart` — oversized component: split by responsibility (623)
- `lib/l10n/app_localizations_es.dart` — oversized component: split by responsibility (622)
- `lib/l10n/app_localizations.dart` — high coupling (fan-in 23 + fan-out 6) (29)
- `lib/features/sentinel/threat_intel.dart` — high branching complexity: extract decision logic (63)
- `lib/app_controller.dart` — high coupling (fan-in 16 + fan-out 21) (37)
- `lib/core/llm/llm_provider.dart` — high coupling (fan-in 23 + fan-out 1) (24)
- `lib/core/llm/anthropic_provider.dart <-> lib/core/llm/gemini_provider.dart` — duplicated code blocks (8)
- `lib/core/llm/anthropic_provider.dart <-> lib/core/llm/ollama_provider.dart` — duplicated code blocks (6)
- `lib/core/llm/anthropic_provider.dart <-> lib/core/llm/openai_provider.dart` — duplicated code blocks (10)
- `lib/core/llm/gemini_provider.dart <-> lib/core/llm/ollama_provider.dart` — duplicated code blocks (7)
- `lib/core/llm/gemini_provider.dart <-> lib/core/llm/openai_provider.dart` — duplicated code blocks (10)
- `lib/core/llm/ollama_provider.dart <-> lib/core/llm/openai_provider.dart` — duplicated code blocks (7)
- `lib/core/llm/anthropic_provider.dart <-> lib/core/llm/demo_provider.dart` — duplicated code blocks (4)
- `lib/core/llm/demo_provider.dart <-> lib/core/llm/gemini_provider.dart` — duplicated code blocks (4)
- `lib/core/llm/demo_provider.dart <-> lib/core/llm/ollama_provider.dart` — duplicated code blocks (4)
- `lib/core/llm/demo_provider.dart <-> lib/core/llm/openai_provider.dart` — duplicated code blocks (4)
- `lib/core/security/idempotency.dart <-> lib/core/security/permission_audit.dart` — duplicated code blocks (5)
- `lib/core/security/idempotency.dart <-> lib/features/tasks/task_recovery.dart` — duplicated code blocks (1)
- `lib/core/security/permission_audit.dart <-> lib/features/tasks/task_recovery.dart` — duplicated code blocks (1)
- `lib/features/chat/explain_error.dart <-> lib/features/chat/plain_code.dart` — duplicated code blocks (2)
- `lib/features/chat/chat_screen.dart <-> lib/features/compare/compare_screen.dart` — duplicated code blocks (11)
- `lib/features/chat/chat_screen.dart <-> lib/features/interview/interview_screen.dart` — duplicated code blocks (14)
- `lib/features/chat/chat_screen.dart <-> lib/features/github/github_screen.dart` — duplicated code blocks (11)
- `lib/features/github/github_screen.dart <-> lib/features/interview/interview_screen.dart` — duplicated code blocks (12)
- `lib/features/defense_lab/defense_lab_screen.dart <-> lib/features/guide/guide_screen.dart` — duplicated code blocks (11)
- `lib/features/orchestrator/orchestrator_screen.dart <-> lib/features/tasks/task_execution_screen.dart` — duplicated code blocks (2)
- `lib/features/orchestrator/orchestrator_screen.dart <-> lib/features/sentinel/sentinel_screen.dart` — duplicated code blocks (1)
- `lib/features/sentinel/sentinel_screen.dart <-> lib/features/tasks/task_execution_screen.dart` — duplicated code blocks (3)
- `lib/features/sentinel/knowledge_engine.dart <-> lib/features/sentinel/sentinel.dart` — duplicated code blocks (1)
- `lib/features/analysis/architecture.dart <-> lib/features/tasks/test_selection.dart` — duplicated code blocks (3)
- `lib/l10n/app_localizations_en.dart <-> lib/l10n/app_localizations_es.dart` — duplicated code blocks (2)
- `lib/l10n/app_localizations_en.dart <-> lib/l10n/app_localizations_fr.dart` — duplicated code blocks (1)
- `lib/l10n/app_localizations_es.dart <-> lib/l10n/app_localizations_pt.dart` — duplicated code blocks (4)

## Duplication

- lib/core/llm/anthropic_provider.dart <-> lib/core/llm/demo_provider.dart (4 shared block(s))
- lib/core/llm/anthropic_provider.dart <-> lib/core/llm/gemini_provider.dart (8 shared block(s))
- lib/core/llm/anthropic_provider.dart <-> lib/core/llm/ollama_provider.dart (6 shared block(s))
- lib/core/llm/anthropic_provider.dart <-> lib/core/llm/openai_provider.dart (10 shared block(s))
- lib/core/llm/demo_provider.dart <-> lib/core/llm/gemini_provider.dart (4 shared block(s))
- lib/core/llm/demo_provider.dart <-> lib/core/llm/ollama_provider.dart (4 shared block(s))
- lib/core/llm/demo_provider.dart <-> lib/core/llm/openai_provider.dart (4 shared block(s))
- lib/core/llm/gemini_provider.dart <-> lib/core/llm/ollama_provider.dart (7 shared block(s))
- lib/core/llm/gemini_provider.dart <-> lib/core/llm/openai_provider.dart (10 shared block(s))
- lib/core/llm/ollama_provider.dart <-> lib/core/llm/openai_provider.dart (7 shared block(s))
- lib/core/security/idempotency.dart <-> lib/core/security/permission_audit.dart (5 shared block(s))
- lib/core/security/idempotency.dart <-> lib/features/tasks/task_recovery.dart (1 shared block(s))
- lib/core/security/permission_audit.dart <-> lib/features/tasks/task_recovery.dart (1 shared block(s))
- lib/features/analysis/architecture.dart <-> lib/features/tasks/test_selection.dart (3 shared block(s))
- lib/features/chat/chat_screen.dart <-> lib/features/compare/compare_screen.dart (11 shared block(s))
- lib/features/chat/chat_screen.dart <-> lib/features/github/github_screen.dart (11 shared block(s))
- lib/features/chat/chat_screen.dart <-> lib/features/interview/interview_screen.dart (14 shared block(s))
- lib/features/chat/explain_error.dart <-> lib/features/chat/plain_code.dart (2 shared block(s))
- lib/features/defense_lab/defense_lab_screen.dart <-> lib/features/guide/guide_screen.dart (11 shared block(s))
- lib/features/github/github_screen.dart <-> lib/features/interview/interview_screen.dart (12 shared block(s))
- lib/features/orchestrator/orchestrator_screen.dart <-> lib/features/sentinel/sentinel_screen.dart (1 shared block(s))
- lib/features/orchestrator/orchestrator_screen.dart <-> lib/features/tasks/task_execution_screen.dart (2 shared block(s))
- lib/features/sentinel/knowledge_engine.dart <-> lib/features/sentinel/sentinel.dart (1 shared block(s))
- lib/features/sentinel/sentinel_screen.dart <-> lib/features/tasks/task_execution_screen.dart (3 shared block(s))
- lib/l10n/app_localizations_en.dart <-> lib/l10n/app_localizations_es.dart (2 shared block(s))
- lib/l10n/app_localizations_en.dart <-> lib/l10n/app_localizations_fr.dart (1 shared block(s))
- lib/l10n/app_localizations_es.dart <-> lib/l10n/app_localizations_pt.dart (4 shared block(s))
