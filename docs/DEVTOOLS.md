# Dev tools — backlog P2 items 26, 29–35 (consolidated)

Supervised/verified developer features, consolidated from the two
overlapping devtools branches (#86/#87) onto current `main`. The
hierarchical task DAG (#26) lives in `lib/features/tasks/`; smart
Git, targeted tests, rollback, bug fixing, architecture and docs
checks are split between `lib/features/tasks/`,
`lib/features/analysis/`, `lib/features/github/` and
`lib/features/devtools/` (local Git analysis + the Dev tools
screen, reachable from the home menu). Dynamic-specialist routing
(#28) is intentionally not duplicated here; it stays with the
cognition work (#89). Dependency analysis (#31) extends the
Sentinel-based report already in `main` (#80) instead of
re-implementing it.

Shared rules for all of them:

- **No new shell surface.** The only commands ever run are the
  existing sandbox allowlist forms (`git status --porcelain`,
  `git diff`, `git diff --cached`, `flutter test …`, `flutter/dart
  analyze`), through `SandboxExecutor`/`parseAllowedCommand`.
  `pub outdated` is *parsed* when supplied as text, never executed.
- **Analysis is read-only; action is supervised.** Reports and
  suggestions are data the user reviews. Anything that writes goes
  through diff approval + write authorization + verify-by-reread,
  exactly like the task runner.
- **Deletion is default-deny.** Rolling back a patch that created a
  file would delete that file; that happens only with
  `Operation.delete` authorized or explicit consent naming the
  deletion. Write + execute alone never delete, and approving a
  patch diff is not deletion consent. Without it the created file
  is kept and reported (`skippedDeleteNotAuthorized`).
- **Untrusted input stays data.** Diffs, lockfiles, test output and
  model replies are capped and secret-redacted; embedded instructions
  can never approve or authorize anything.
- **Honest states.** Nothing is "fixed", "rolled back" or "in sync"
  without evidence (exit codes, hashes, re-reads).

## 26. Hierarchical planning — `task_graph.dart`

Task DAG with parent goals and dependencies: topological
order/waves, cycle/duplicate/unknown ids refused, dependents of a
failed node blocked and never executed, parent rollup. The
supervised task runner plan accepts `[id=x depends=y,z]` suffixes,
validates the graph (invalid = nothing executed) and blocks
dependents in `run()`.

## 29. Smart Git — `diff_analysis.dart` + `git_insight.dart`

Two deterministic, read-only sides:

- GitHub PR diffs (`lib/features/github/diff_analysis.dart`):
  summary, risks (sensitive paths, secret-shaped added lines with
  values never echoed), suggested conventional commit, conflict
  markers, GitHub `mergeable`, and overlapping-hunk /
  delete-vs-modify detection between diffs. Fed into the PR summary
  prompt so the model summarizes computed facts.
- Local change sets (`lib/features/devtools/git_insight.dart`):
  parses allowlisted `git status --porcelain` + `git diff` output
  into a summary (paths, +/− lines, staged), risks (unmerged
  conflicts and leftover conflict markers **before merge**,
  secret-like additions with content redacted, binary/oversized
  changes, code without tests, `pubspec.yaml` without lockfile,
  untracked paths) and a conventional-commit suggestion.

Suggestion only: nothing stages, commits or merges.

## 30. Automatic rollback — `rollback.dart`

Pre-patch snapshot + selective restore when verification fails.
A file is restored only while it still holds exactly what the patch
wrote; a file the user changed afterwards is left untouched and
reported. Restores are verified by re-reading. A file the patch
created is removed only by a `DeletableWorkspace` (`FileWorkspace`,
same symlink confinement as reads/writes), only while its content
is still the patched content, and only with `Operation.delete`
authorized or explicit deletion consent (see the default-deny rule
above); otherwise the report says honestly that the created file
remains. The task screen exposes this as an off-by-default
checkbox naming the deletion.

Wired into `SupervisedTaskRunner`: a failing/inconclusive test step
after applied CHANGE patches (or failed fix rounds) rolls them back
automatically, with the run's effective permission set as the
authorization.

## 31. Dependency analysis — `sentinel/dependency_report.dart`

Reuses Sentinel instead of duplicating it: inventory parsing,
exploitability ranking, typosquat/abandoned heuristics and fix
proposals, plus the outdated/incompatible dimension from parsed
`pub outdated --json` (already in `main` via #80). Consolidated
from #86: pubspec constraint parsing (`parsePubspecConstraints`)
and whether a vulnerability's fixed version is reachable under the
current constraint (`constraintAllows`); when it is not, the
suggested action is to widen the constraint first. Report rows are
dependency + risk + suggested action; upgrades are proposals for
the supervised patch flow, never applied here. Unchecked
dependencies report `unknown`, never "safe".

## 32. Targeted tests — `test_selection.dart`

Selection by changed files: direct and transitive import graph
(a test importing a file that depends on the changed file, with
the edge as evidence), name mirror (flat and mirrored layouts) and
feature area, each pick carrying its reason. Core/config/unknown/
unmapped changes honestly fall back to the full suite; docs-only
selects nothing. During development the targeted command runs
first and a failure stops there; **before delivery the full suite
is always the gate** (`flutter test`).
CLI: `dart run tool/select_tests.dart <files>|--since <ref>`.

## 33. Bug fixing — `bug_fix.dart`

Reproduce first with an allowlisted regression test command
(already passing ⇒ `notReproduced`, nothing changed), probable
cause from the failing output (redacted), structured patch bound
to the base hash, exact-diff approval, base revalidation (never
clobbers a user change), regression + targeted verification, and
selective rollback on failure (item 30). `verified` only with
fail-before/pass-after evidence. Authorization is per operation
and default-deny: `Operation.execute` to run tests,
`Operation.write` to apply, and `Operation.delete` or a
`confirmDeletion` callback naming the file to delete a
patch-created file during rollback.

## 34. Architectural analysis — `analysis/architecture.dart`

Local static analysis over supplied sources: per-file metrics
(code lines, branching complexity, import fan-in/fan-out, public
declarations), duplicated normalized line blocks, import cycles,
core→feature layering violations, oversized/complex/high-coupling
components. Output is metrics + refactor candidates with the
threshold each crossed — heuristics for human review, not
verdicts, and nothing modified. `tool/architecture_report.dart`
generates `docs/ARCHITECTURE.md`; the Dev tools screen scopes it
to Dart files changed in `git status` and says so.

## 35. Automatic documentation — `analysis/api_docs.dart`

Compares before/after sources and flags new public API without a
doc comment, changed public signatures without a doc comment, and
removed public API without a changelog mention; pre-existing
undocumented API is not flagged. `draftDocumentation` drafts
Markdown for flagged declarations with TODO placeholders, for
review — never applied automatically.
CLI: `dart run tool/check_api_docs.dart [baseRef]`.

> CI wiring note: the GitHub integration used to publish this PR
> cannot modify `.github/workflows/*` (403, no workflows
> permission), so the step below is ready to paste into
> `.github/workflows/ci.yml` by a maintainer — it is **not** in
> this PR's diff:
>
> ```diff
>        - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
>          with:
>            persist-credentials: false
> +          # Parent commit needed by the docs/API sync check (#35).
> +          fetch-depth: 2
>        ...
>        - run: flutter analyze
> +      # Docs/API sync (#35): new/changed public API must be documented,
> +      # removed public API must be in the changelog.
> +      - run: dart run tool/check_api_docs.dart HEAD^1
> +      # Final gate (#32) always runs the complete suite; targeted
> +      # selection (tool/select_tests.dart) is for development only.
>        - run: flutter test
> ```
