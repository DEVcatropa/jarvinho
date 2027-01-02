# Docs robot

A scheduled robot keeps this repository's public explanation current so
the README never describes an old Jarvinho.

## What it does

- Runs **weekly** (Mondays, America/Sao_Paulo) and after releases when
  asked.
- Compares `README.md` / `README.pt-BR.md`, the previews in
  `docs/screenshots/` and the feature list against what is actually on
  `main` (merged PRs, `CHANGELOG.md`, home-menu labels).
- If anything is stale, it updates both READMEs (English and
  Portuguese, same facts), regenerates previews with
  `python3 tool/generate_previews.py`, opens a PR, waits for CI green
  and squash-merges. If nothing is stale, it stays silent.
- Previews are SVG rendered from the app's menu labels/order — the
  publishing integration only pushes UTF-8 files, so binary PNG
  screenshots cannot be refreshed by the robot. They are labeled as
  previews, not device captures.
- It never invents features: every claim must exist in code or docs on
  `main`, and limitations (e.g. bridge-only MCP presets, no PC
  companion yet) are stated plainly.
