#!/usr/bin/env python3
"""Generate docs/brand/jarvinho-wordmark.svg (logo + stylized lettering).

Letters are converted to paths from a heavy rounded-feeling sans so the
wordmark renders identically everywhere (GitHub, light/dark, no webfont).
Needs fontTools and a Noto Sans Black / DejaVu Sans Bold font file.
"""
import glob
import os
import sys

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont

CANDIDATES = [
    "/usr/share/fonts/truetype/noto/NotoSans-Black.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "C:/Windows/Fonts/arialbd.ttf",
] + glob.glob("/usr/share/fonts/**/NotoSans-Black.ttf", recursive=True)

WORD = "jarvinho"  # normal dot over the i, no underline
SIZE = 168.0  # em size in SVG units
X0, BASELINE = 308.0, 202.0
TRACKING = -4.0  # tight, friendly lettering


def main() -> int:
    path = next((p for p in CANDIDATES if os.path.exists(p)), None)
    if not path:
        print("No heavy sans font found; install Noto Sans Black.", file=sys.stderr)
        return 1
    font = TTFont(path)
    glyphs = font.getGlyphSet()
    cmap = font.getBestCmap()
    upem = font["head"].unitsPerEm
    scale = SIZE / upem

    parts, x = [], X0
    for ch in WORD:
        name = cmap[ord(ch)]
        pen = SVGPathPen(glyphs)
        glyphs[name].draw(pen)
        d = pen.getCommands()
        # Flip Y (font space is up, SVG is down) and place on the baseline.
        parts.append(
            f'<path transform="translate({x:.1f} {BASELINE}) '
            f'scale({scale:.5f} {-scale:.5f})" d="{d}"/>'
        )
        advance = glyphs[name].width * scale
        x += advance + TRACKING

    letters = "\n      ".join(parts)
    width = int(x + 24)
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} 300" role="img" aria-labelledby="t">
  <title id="t">Jarvinho</title>
  <defs>
    <linearGradient id="brand" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#0D9488"/>
      <stop offset="0.55" stop-color="#2563EB"/>
      <stop offset="1" stop-color="#4F46E5"/>
    </linearGradient>
    <linearGradient id="face" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#1E293B"/>
      <stop offset="1" stop-color="#0B1226"/>
    </linearGradient>
  </defs>
  <!-- mascot (same geometry as mascote-jarvinho.svg) -->
  <g transform="translate(14 14) scale(0.531)">
    <rect width="512" height="512" rx="116" fill="url(#brand)"/>
    <line x1="256" y1="58" x2="256" y2="104" stroke="#F8FAFC" stroke-width="18" stroke-linecap="round"/>
    <circle cx="256" cy="48" r="24" fill="#FACC15"/>
    <rect x="62" y="224" width="44" height="104" rx="22" fill="#312E81"/>
    <rect x="406" y="224" width="44" height="104" rx="22" fill="#312E81"/>
    <rect x="96" y="104" width="320" height="300" rx="92" fill="#F8FAFC"/>
    <rect x="132" y="140" width="248" height="228" rx="64" fill="url(#face)"/>
    <circle cx="202" cy="238" r="26" fill="#2DD4BF"/>
    <circle cx="211" cy="229" r="8" fill="#F0FDFA"/>
    <path d="M288 238 Q316 218 344 238" fill="none" stroke="#2DD4BF" stroke-width="17" stroke-linecap="round"/>
    <path d="M202 312 Q262 344 322 300" fill="none" stroke="#A5B4FC" stroke-width="16" stroke-linecap="round"/>
    <rect x="226" y="424" width="60" height="14" rx="7" fill="#F8FAFC" opacity="0.85"/>
  </g>
  <!-- stylized lettering: heavy lowercase, tight tracking, brand gradient -->
  <g fill="url(#brand)">
      {letters}
  </g>
</svg>
'''
    out = os.path.join(os.path.dirname(__file__), "..", "docs", "brand",
                       "jarvinho-wordmark.svg")
    with open(out, "w", encoding="utf-8") as f:
        f.write(svg)
    print(f"wrote {out} ({width}x300)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
