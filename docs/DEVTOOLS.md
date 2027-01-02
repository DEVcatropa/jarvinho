# Dev tools — backlog P2 items 29–35

Supervised/verified developer features in `lib/features/devtools/`,
reachable from the home menu (**Dev tools**) and, for rollback, from
the supervised task screen. Shared rules for all of them:

- **No new shell surface.** The only commands ever run are the
  existing sandbox allowlist forms (`git status --porcelain`,
  `git diff`, `git diff --cached`, `flutter test …`, `flutter/dart
  analyze`), through `SandboxExecutor`/`parseAllowedCommand`.
  `pub outdated` is *parsed* when supplied as text, never executed.
- **Analysis is read-only; action is supervised.** Reports and
  suggestions are data the user reviews. Anything that writes goes
  through diff approval + write authorization + verify-by-reread,
  exactly like the task runner.
- **Untrusted input stays data.** Diffs, lockfiles, test output and
  model replies are capped and secret-redacted; embedded instructions
  can never approve or authorize anything.
- **Honest states.** Nothing is "fixed", "rolled back" or "in sync"
  without evidence (exit codes, hashes, re-reads).

## 29. Smart Git — `git_insight.dart`

Parses allowlisted `git status --porcelain` + `git diff` output into
a summary (paths, +/− lines, staged), risks (unmerged conflicts and
leftover conflict markers **before merge**, secret-like additions
with content redacted, binary/oversized changes, code without tests,
`pubspec.yaml` without lockfile, untracked paths) and a
conventional-commit suggestion. Suggestion only: nothing stages or
commits.

## 30. Automatic rollback — `patch_rollback.dart`

Pre-patch snapshot + selective restore when verification fails.
A file is restored only while it still holds exactly what the patch
wrote; a file the user changed afterwards is left untouched and
reported as a conflict. Restores are verified by re-reading. A file
the patch created is removed only by a `DeletableWorkspace`
(`FileWorkspace`, same symlink confinement as reads/writes) and only
while its content is still the patched content; otherwise the report
says honestly that the created file remains.

Wired into `SupervisedTaskRunner` (`autoRollback`, enabled by
default in the task screen): a fix patch whose retest still fails is
rolled back before the next fix round, so rounds start from the
original content. A CHANGE step has no verification command, so
rollback triggers on failed verification, not on approval.

## 31. Dependency analysis — `dependency_analysis.dart`

Reuses Sentinel (`lib/features/sentinel/`) instead of duplicating
it: inventory parsing, exploitability ranking, typosquat/abandoned
heuristics and proven-fix proposals. Adds the currency view:
pubspec constraints, parsed `pub outdated --json`, outdated vs
incompatible (solver cannot reach latest), and whether a fixed
version is reachable under the current constraint. Report rows are
dependency + risk + suggested action; upgrades are proposals for
the supervised patch flow, never applied here. Vulnerability data
comes from Sentinel's advisory lookup (network-gated there).

## 32. Targeted tests — `targeted_tests.dart`

Selection by changed files: naming convention
(`lib/…/x.dart` → `test/x_test.dart`, mirrored layout), changed test
files themselves, and the import graph (tests importing a changed
file directly or transitively, with the edge as evidence). Build
config, platform folders and shared test helpers honestly require
the full suite. During development the targeted command runs first
and a failure stops there; **before delivery the full suite is
always the gate** (`flutter test`), and reports distinguish a
targeted pass from a gate pass.

## 33. Bug fixing — `bug_fix.dart`

Probable cause (exception, stack frames, failing tests, ranked
causes from the failure output), then a structured, hash-bound
patch proposal, exact-diff approval, apply + verify by re-read, and
validation: the regression command must fail before and pass after,
targeted tests must pass, and any verification failure rolls the
patch back (item 30). Not reproduced ⇒ nothing proposed or changed.
The regression command must be an allowlisted test command; that
failing-then-passing test is the regression evidence.

## 34. Architectural analysis — `architecture_analysis.dart`

Local static analysis over supplied sources: per-file metrics
(code lines, declarations, import fan-in/fan-out), duplicated
normalized line blocks, import cycles, layering violations (core →
features, feature → other feature internals), oversized and
high-coupling components. Output is metrics + ranked refactor
candidates with the threshold each crossed — no black-box score,
nothing modified. The Dev tools screen scopes it to Dart files
changed in `git status` and says so.

## 35. Automatic documentation — `auto_documentation.dart`

Extracts public top-level declarations, compares before/after, and
flags added/signature-changed public API with neither a `///` doc
comment nor a mention in the docs. Drafts Markdown documentation
from signatures/doc comments with TODO placeholders, for review —
never applied automatically. `tool/check_public_api_docs.dart`
checks a PR diff in warn mode (annotations, exit 0); `--strict`
exists for when the team chooses to enforce it.

> CI wiring note: the GitHub integration used to publish this PR
> cannot modify `.github/workflows/*` (403, no workflows
> permission), so the step below is ready to paste into
> `.github/workflows/ci.yml` by a maintainer — it is **not** in
> this PR's diff:
>
> ```yaml
>       - name: Public API documentation check (warn)
>         if: github.event_name == 'pull_request'
>         continue-on-error: true
>         env:
>           BASE_REF: ${{ github.base_ref }}
>         run: |
>           git fetch --no-tags --depth=1 origin "$BASE_REF"
>           git diff FETCH_HEAD HEAD > "$RUNNER_TEMP/pr.diff"
>           dart tool/check_public_api_docs.dart "$RUNNER_TEMP/pr.diff"
> ```
