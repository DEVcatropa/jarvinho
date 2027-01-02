#!/usr/bin/env python3
"""Regenerate README previews from the current home-menu labels.

The GitHub integration used by the docs robot only pushes UTF-8 files,
so previews are SVG (text), rendered from the same labels/order as
lib/features/home/home_menu_screen.dart. They are faithful previews,
not device captures. Run after any menu/feature change:

    python3 tool/generate_previews.py
"""
from html import escape
from pathlib import Path

# Keep in sync with lib/features/home/home_menu_screen.dart (pt-BR labels;
# "Task execution" and "Sentinel" are currently unlocalized in the app).
ITEMS = [
    "Conversa", "Explicar em palavras simples", "GitHub", "Comparar modelos",
    "Biblioteca de prompts", "Entrevista", "Fotografar código",
    "Equipe de robôs", "Laboratório de Defesa", "Guia para iniciantes",
    "Configurar uma IA", "Conectores MCP", "Task execution", "Sentinel", "Dev tools",
    "Configurações",
]
HIGHLIGHT = {"Task execution", "Sentinel"}

W, COLS, PAD, GAP, CARD_H = 720, 2, 32, 16, 132
rows = (len(ITEMS) + COLS - 1) // COLS
card_w = (W - 2 * PAD - GAP) // COLS
H = 210 + rows * (CARD_H + GAP) + PAD

parts = [
    f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" '
    f'viewBox="0 0 {W} {H}" role="img" aria-label="Jarvinho home menu '
    'preview with Task execution and Sentinel">',
    f'<rect width="{W}" height="{H}" fill="#f4f7fb"/>',
    '<text x="32" y="52" font-family="sans-serif" font-size="30" '
    'font-weight="700" fill="#101828">O que posso fazer por você?</text>',
    '<text x="360" y="112" text-anchor="middle" font-family="sans-serif" '
    'font-size="44" font-weight="800" fill="#2456d6">jarvinho</text>',
    '<text x="360" y="150" text-anchor="middle" font-family="sans-serif" '
    'font-size="19" fill="#475467">Toque em uma coisa, ou diga '
    '"abre o menu" quando quiser.</text>',
]
for i, label in enumerate(ITEMS):
    x = PAD + (i % COLS) * (card_w + GAP)
    y = 190 + (i // COLS) * (CARD_H + GAP)
    hot = label in HIGHLIGHT
    fill = "#e8efff" if hot else "#ffffff"
    stroke = "#2456d6" if hot else "#d0d7e3"
    weight = "700" if hot else "400"
    parts.append(
        f'<rect x="{x}" y="{y}" width="{card_w}" height="{CARD_H}" rx="16" '
        f'fill="{fill}" stroke="{stroke}" stroke-width="{"3" if hot else "1.5"}"/>'
    )
    parts.append(
        f'<text x="{x + card_w // 2}" y="{y + CARD_H // 2 + 7}" '
        f'text-anchor="middle" font-family="sans-serif" font-size="22" '
        f'font-weight="{weight}" fill="#101828">{escape(label)}</text>'
    )
parts.append("</svg>")

out = Path(__file__).resolve().parent.parent / "docs/screenshots/home-menu.svg"
out.write_text("\n".join(parts) + "\n", encoding="utf-8")
print(f"wrote {out}")

# --- Defense performance chart -------------------------------------------
# Evidence-based, not a marketing percentage: bars count the security
# test cases actually present in the repo per area (static count of
# test()/testWidgets() declarations). Regenerated with the previews so
# the docs robot keeps it current as tests are added.
import re

ROOT = Path(__file__).resolve().parent.parent
GROUPS = [
    ("Sentinel / supply chain",
     ["test/sentinel_test.dart", "test/sentinel_knowledge_test.dart"]),
    ("Zero Trust / MCP permissions",
     ["test/mcp_brain_test.dart", "test/mcp_client_test.dart",
      "test/sentinel_mcp_permissions_test.dart",
      "test/zero_trust_sentinel_incomplete_test.dart",
      "test/supply_chain_zero_trust_test.dart"]),
    ("Verified task execution",
     ["test/audit_real_execution_test.dart", "test/task_runner_test.dart",
      "test/audit_blockers_test.dart"]),
    ("Defense Lab (authorized)",
     ["test/defense_lab_test.dart"]),
    ("Audit phases / P0-P1",
     ["test/audit_phases_test.dart", "test/audit_p0_p1_test.dart"]),
]
counts = []
for label, files in GROUPS:
    n = 0
    for f in files:
        p = ROOT / f
        if p.exists():
            n += len(re.findall(r"\btest(?:Widgets)?\s*\(",
                                 p.read_text(encoding="utf-8")))
    counts.append((label, n))

CW, PAD2, ROW, TOP = 720, 32, 54, 120
CH = TOP + ROW * len(counts) + 56
max_n = max(n for _, n in counts) or 1
bar_max = CW - PAD2 - 300
parts = [
    f'<svg xmlns="http://www.w3.org/2000/svg" width="{CW}" height="{CH}" '
    f'viewBox="0 0 {CW} {CH}" role="img" aria-label="Defense performance '
    'chart: security test cases per area">',
    f'<rect width="{CW}" height="{CH}" fill="#f4f7fb"/>',
    '<text x="32" y="48" font-family="sans-serif" font-size="27" '
    'font-weight="700" fill="#101828">Desempenho de defesa — evidências</text>',
    '<text x="32" y="80" font-family="sans-serif" font-size="17" '
    'fill="#475467">Casos de teste de segurança por área no repositório '
    '(contagem real, não porcentagem)</text>',
]
for i, (label, n) in enumerate(counts):
    y = TOP + i * ROW
    w = max(4, round(bar_max * n / max_n))
    parts.append(
        f'<text x="32" y="{y + 22}" font-family="sans-serif" '
        f'font-size="17" fill="#101828">{escape(label)}</text>')
    parts.append(
        f'<rect x="300" y="{y}" width="{w}" height="26" rx="6" '
        f'fill="#2456d6"/>')
    parts.append(
        f'<text x="{308 + w}" y="{y + 20}" font-family="sans-serif" '
        f'font-size="17" font-weight="700" fill="#101828">{n}</text>')
parts.append(
    f'<text x="32" y="{CH - 18}" font-family="sans-serif" font-size="14" '
    f'fill="#667085">Gerado por tool/generate_previews.py a partir dos '
    f'testes em test/ · total {sum(n for _, n in counts)} casos</text>')
parts.append("</svg>")
out2 = ROOT / "docs/screenshots/defense-performance.svg"
out2.write_text("\n".join(parts) + "\n", encoding="utf-8")
print(f"wrote {out2} counts={counts}")
