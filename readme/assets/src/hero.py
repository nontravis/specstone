#!/usr/bin/env python3
"""Generate the README hero sources as HTML next to this file: the banner badge and the pixel slogan.

GitHub cannot load web fonts in a README, so the slogan ships as PNG, one for each colour scheme. Rebuild the PNGs:
run this file, then export each HTML's SVG to ../<name>.png at device scale factor 2 with a transparent background
(Playwright: `page.locator("svg").screenshot(omit_background=True)`).
"""
from pathlib import Path

import logo

OUT = Path(__file__).resolve().parent
SLOGAN = "Specs carved in stone outlast the code."
INK = {"slogan-light": "#33323a", "slogan-dark": "#f4f1e8"}
SIZE = 24  # Silkscreen draws on an 8 px grid, so stay on a multiple of 8
W, H = 632, 32  # slogan width at SIZE as rendered, plus a few pixels each side


def page(title, svg):
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>{title}</title>
  <link href="https://fonts.googleapis.com/css2?family=Silkscreen&display=swap" rel="stylesheet">
  <style>body {{ margin: 0; background: transparent; }} svg {{ display: block; }}</style>
</head>
<body>
{svg}
</body>
</html>
"""


def badge():
    size = 96
    return page("Specstone badge", f'<svg width="{size}" height="{size}" viewBox="0 0 {size} {size}" '
                f'xmlns="http://www.w3.org/2000/svg">{logo.svg_group(logo.badge(), 0, 0, size // logo.N)}</svg>')


def slogan(ink):
    return page(SLOGAN, f'<svg width="{W}" height="{H}" viewBox="0 0 {W} {H}" xmlns="http://www.w3.org/2000/svg" '
                f'font-family="Silkscreen, monospace" font-size="{SIZE}" fill="{ink}">'
                f'<text x="{W / 2:g}" y="{H - 8}" text-anchor="middle">{SLOGAN}</text></svg>')


def write_all(outdir):
    (outdir / "badge.html").write_text(badge(), encoding="utf-8")
    for name, ink in INK.items():
        (outdir / f"{name}.html").write_text(slogan(ink), encoding="utf-8")


if __name__ == "__main__":
    write_all(OUT)
