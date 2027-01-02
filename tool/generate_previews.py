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
    "Configurar uma IA", "Conectores MCP", "Task execution", "Sentinel",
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
