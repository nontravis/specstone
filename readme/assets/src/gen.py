#!/usr/bin/env python3
"""Generate the three pixel-theme README diagrams as HTML next to this file.

Rebuild the PNGs: run this file, export each HTML's SVG to ../<name>.png at scale 2 with a headless browser
(Playwright: `page.locator("svg").screenshot(scale="device")` at device scale factor 2), then run round_corners.py
(needs Pillow).
"""
import math
from html import escape
from pathlib import Path

import logo

OUT = Path(__file__).resolve().parent
W, H = 960, 600

C = dict(
    paper="#f4f1e8", paper2="#e9e3d3", ink="#33323a", muted="#6e6556",
    soft="#a39a88", accent="#3c8d2f", accent_tint="#dcefd2",
    link="#2b78c9", link_tint="#dbe9f7", stone="#e2dccd",
)

class Font:
    """One pixel font and the sizes that fit it into the diagram boxes."""

    def __init__(self, family, query, name, sub, label, char_w, weight=400,
                 label_family=None, label_query=None):
        self.family, self.query = family, query
        self.name, self.sub, self.label = name, sub, label
        self.char_w, self.weight = char_w, weight
        self.label_family = label_family or family
        self.label_query = label_query

    @property
    def css(self):
        return f"'{self.family}', system-ui, sans-serif"

    @property
    def label_css(self):
        return f"'{self.label_family}', ui-monospace, monospace"

    @property
    def queries(self):
        return "&".join(f"family={q}" for q in (self.query, self.label_query) if q)


F = Font("Jersey 20", "Jersey+20", name=24, sub=20, label=18, char_w=7.5,
         label_family="VT323", label_query="VT323")

LOGO, LOGO_GAP = 32, 8  # trilithon at 2 units per grid pixel, then the gap before its word
SPECSTONE_W = 88  # rendered width of the SPECSTONE eyebrow, measured in the browser
HUB_GAP, HUB_TEXT_W = 12, 120  # loop hub: gap after the logo, then the width of "markdown in git" as rendered


def page(slug, eyebrow, h1, desc, body, h=H):
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>{escape(h1)}</title>
  <link href="https://fonts.googleapis.com/css2?{F.queries}&display=swap" rel="stylesheet">
  <style>
    *, *::before, *::after {{ box-sizing: border-box; margin: 0; padding: 0; }}
    body {{ font-family: {F.css}; background: {C['paper']};
      color: {C['ink']}; min-height: 100vh; display: flex; align-items: center;
      justify-content: center; padding: 3rem 2rem; }}
    .frame {{ max-width: 1200px; width: 100%; }}
    .diagram-container {{ width: 100%; overflow-x: auto; }}
    .eyebrow {{ font-family: {F.label_css}; font-size: {F.sub}px; letter-spacing: 0.1em;
      text-transform: uppercase; color: {C['muted']}; margin-bottom: 0.4rem; }}
    h1 {{ font-family: {F.css}; font-weight: {F.weight}; font-size: {F.name * 1.6:g}px;
      line-height: 1.1; margin-bottom: 1.5rem; }}
    svg {{ width: 100%; min-width: {W}px; display: block; }}
    svg .nm {{ font-family: {F.css}; font-weight: {F.weight}; font-size: {F.name}px; fill: {C['ink']}; }}
    svg .sb {{ font-family: {F.label_css}; font-size: {F.sub}px; fill: {C['muted']}; }}
    svg .eb {{ font-family: {F.label_css}; font-size: {F.sub}px; letter-spacing: 0.1em; fill: {C['muted']}; }}
    svg .lb {{ font-family: {F.label_css}; font-size: {F.label}px; letter-spacing: 0.04em; fill: {C['muted']}; }}
    svg .ch {{ font-family: {F.label_css}; font-size: 17px; }}
    @media print {{ .diagram-container {{ overflow-x: visible; }} svg {{ min-width: 0; }} }}
  </style>
</head>
<body>
  <div class="frame">
    <p class="eyebrow">{escape(eyebrow)}</p>
    <h1>{escape(h1)}</h1>
    <div class="diagram-container">
      <svg viewBox="0 0 {W} {h}" xmlns="http://www.w3.org/2000/svg" role="img" aria-labelledby="{slug}-title {slug}-desc">
        <title id="{slug}-title">{escape(h1)}</title>
        <desc id="{slug}-desc">{escape(desc)}</desc>
        <defs>
{markers()}
          <pattern id="{slug}-px" width="16" height="16" patternUnits="userSpaceOnUse">
            <rect x="0" y="0" width="2" height="2" fill="{C['ink']}" opacity="0.08"/>
          </pattern>
        </defs>
        <rect width="100%" height="100%" fill="{C['paper']}"/>
        <rect width="100%" height="100%" fill="url(#{slug}-px)"/>
{body}
      </svg>
    </div>
  </div>
</body>
</html>
"""


def markers():
    pts = "0,0 3,0 3,2 6,2 6,3 10,3 10,7 6,7 6,8 3,8 3,10 0,10"
    out = []
    for mid, color in (("arrow", C["muted"]), ("arrow-accent", C["accent"]), ("arrow-link", C["link"]),
                       ("arrow-soft", C["soft"])):
        out.append(f'          <marker id="{mid}" viewBox="0 0 10 10" markerWidth="10" markerHeight="10" '
                   f'markerUnits="userSpaceOnUse" refX="10" refY="5" orient="auto">'
                   f'<polygon points="{pts}" fill="{color}" shape-rendering="crispEdges"/></marker>')
    return "\n".join(out)


def t(x, y, s, cls, anchor="start", fill=None):
    f = f' style="fill: {fill}"' if fill else ""  # a fill attribute would lose to the class rule
    return f'<text x="{x:g}" y="{y:g}" class="{cls}" text-anchor="{anchor}"{f}>{escape(s)}</text>'


STYLES = {
    "stone": ("stone", "ink"),
    "focal": ("accent_tint", "accent"),
    "input": ("paper", "ink"),
    "link": ("link_tint", "link"),
    "hub": ("paper2", "ink"),
    "tile": ("paper", "ink"),
}


def stone(x, y, w, h, kind="stone", dashed=False):
    fill, stroke = (C[k] for k in STYLES[kind])
    dash = ' stroke-dasharray="6,4"' if dashed else ""
    parts = [
        f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{C["paper"]}"/>',
        f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}" stroke="{stroke}" '
        f'stroke-width="3"{dash} shape-rendering="crispEdges"/>',
    ]
    if not dashed:
        i = 4.5
        parts.append(f'<polyline points="{x+i},{y+h-i} {x+i},{y+i} {x+w-i},{y+i}" fill="none" '
                     f'stroke="#ffffff" stroke-opacity="0.75" stroke-width="2" shape-rendering="crispEdges"/>')
        parts.append(f'<polyline points="{x+w-i},{y+i} {x+w-i},{y+h-i} {x+i},{y+h-i}" fill="none" '
                     f'stroke="{C["ink"]}" stroke-opacity="0.15" stroke-width="2" shape-rendering="crispEdges"/>')
    return "\n".join(parts)


def node(x, y, w, h, name, sub, kind="stone", dashed=False):
    cx, cy = x + w / 2, y + h / 2
    return "\n".join([
        stone(x, y, w, h, kind, dashed),
        t(cx, cy - 1, name, "nm", "middle"),
        t(cx, cy + F.sub * 0.6 + 8, sub, "sb", "middle"),
    ])


def label(x, y, s, color):
    w = round(len(s) * F.char_w) + 16
    return (f'<rect x="{x - w / 2:g}" y="{y - 13:g}" width="{w}" height="20" fill="{C["paper"]}"/>\n'
            + t(x, y + 2, s, "lb", "middle", color))


def line(x1, y1, x2, y2, color="muted"):
    mk = {"muted": "arrow", "accent": "arrow-accent", "link": "arrow-link"}[color]
    return (f'<line x1="{x1:.2f}" y1="{y1:.2f}" x2="{x2:.2f}" y2="{y2:.2f}" stroke="{C[color]}" '
            f'stroke-width="3" marker-end="url(#{mk})"/>')


def mark(x, y):
    """The trilithon and the SPECSTONE word as a corner mark whose top-left is (x, y)."""
    return "\n".join([
        logo.svg_group(logo.trilithon(), x, y, LOGO / logo.N),
        t(x + LOGO + LOGO_GAP, y + LOGO / 2 + 7, "SPECSTONE", "eb", fill=C["ink"]),
    ])


# ---------------------------------------------------------------- A: layers
def diagram_a():
    x0, w = 88, 784
    rows = [
        ("PEOPLE", "Owner, Agent, Subagent", "you approve, agents draft", "stone"),
        ("SKILLS", "10 Specstone skills", "Claude Code · Codex · Cursor", "stone"),
        ("CLI", "specstone  (or stn)", "context · new · set · check", "stone"),
        ("CORE", "Index, check, write, render", "one binary, answers fast", "focal"),
    ]
    out = [mark(x0, 20)]
    y = 72
    for tag, name, sub, kind in rows:
        out.append(stone(x0, y, w, 72, kind))
        out.append(t(x0 + 20, y + 42, tag, "eb", fill=C["accent"] if kind == "focal" else None))
        out.append(t(x0 + 116, y + 42, name, "nm"))
        out.append(t(x0 + w - 20, y + 42, sub, "sb", "end"))
        y += 80
    # docs layer, split into two stones
    half = (w - 8) // 2
    out.append(stone(x0, y, half, 72, "stone"))
    out.append(t(x0 + 20, y + 42, "DOCS", "eb"))
    out.append(t(x0 + 116, y + 42, "PRD", "nm"))
    out.append(t(x0 + half - 20, y + 42, "what and why", "sb", "end"))
    sx = x0 + half + 8
    out.append(stone(sx, y, half, 72, "stone"))
    out.append(t(sx + 20, y + 42, "Spec", "nm"))
    out.append(t(sx + half - 20, y + 42, "how, per industry", "sb", "end"))
    docs_bottom = y + 72
    # pack container and tiles
    py = docs_bottom + 40
    arrow_x = sx + half / 2
    out.insert(0, line(arrow_x, py - 1.5, arrow_x, docs_bottom + 1.5))
    out.append(f'<rect x="{x0}" y="{py}" width="{w}" height="88" fill="{C["paper2"]}" '
               f'stroke="{C["soft"]}" stroke-width="2" shape-rendering="crispEdges"/>')
    out.append(label(arrow_x + 44, py - 18, "SHAPES", C["muted"]))
    tiles = [("software-", "tech"), ("design-", "system"), ("marketing", ""),
             ("personal-", "branding"), ("agent-", "skills"), ("+ your", "own pack")]
    for i, (a, b) in enumerate(tiles):
        tx = x0 + 16 + i * 128
        last = i == len(tiles) - 1
        out.append(stone(tx, py + 16, 112, 56, "tile", dashed=last))
        if b:
            out.append(t(tx + 56, py + 40, a, "sb", "middle", C["ink"]))
            out.append(t(tx + 56, py + 58, b, "sb", "middle", C["ink"]))
        else:
            out.append(t(tx + 56, py + 49, a, "sb", "middle", C["ink"]))
    out.append(t(W / 2, py + 120, "PACKS · pick one per industry · docs stay plain markdown in git",
                 "eb", "middle"))
    return page("layers", "Layer stack", "What Specstone is made of",
                "Five layers from the people who ask down to PRD and spec docs, shaped by an industry pack.",
                "\n".join(out), h=H + 40)


# ---------------------------------------------------------------- B: loop
def diagram_b():
    cx, cy, R = 480, 288, 232
    sw, sh = 160, 60
    hw, hh = 232, 88
    stations = [
        ("Brainstorm", "brainstorming-sdd"),
        ("Draft", "new · set"),
        ("Check", "specstone check"),
        ("Approve", "you sign off"),
        ("Plan", "plan-sdd"),
        ("Build", "context → code"),
        ("Sync", "sync-sdd"),
    ]
    n = len(stations)
    focal = 3
    thetas = [math.radians(-90 + k * 360 / n) for k in range(n)]
    boxes = []
    for th in thetas:
        px, py = cx + R * math.cos(th), cy + R * math.sin(th)
        boxes.append((round((px - sw / 2) / 4) * 4, round((py - sh / 2) / 4) * 4))

    def inside(ang, k, pad=1.5):
        x, y = cx + R * math.cos(ang), cy + R * math.sin(ang)
        bx, by = boxes[k]
        return bx - pad <= x <= bx + sw + pad and by - pad <= y <= by + sh + pad

    def edge(k, direction):
        d = 0.0
        while inside(thetas[k] + direction * d, k):
            d += 0.0002
        return thetas[k] + direction * d

    def pt(a):
        return cx + R * math.cos(a), cy + R * math.sin(a)

    arcs = []
    for k in range(n):
        j = (k + 1) % n
        a0, a1 = edge(k, +1), edge(j, -1)
        (x0, y0), (x1, y1) = pt(a0), pt(a1)
        arcs.append(f'<path d="M {x0:.3f} {y0:.3f} A {R} {R} 0 0 1 {x1:.3f} {y1:.3f}" fill="none" '
                    f'stroke="{C["muted"]}" stroke-width="3" marker-end="url(#arrow)"/>')

    def box_hit(px, py, ux, uy, half_w, half_h):
        cand = []
        if abs(ux) > 1e-9:
            cand.append(half_w / abs(ux))
        if abs(uy) > 1e-9:
            cand.append(half_h / abs(uy))
        s = min(cand)
        return px + ux * s, py + uy * s

    spokes = []
    marker_gap = 4
    for k, lab in {1: "DRAFTS", 3: "APPROVED", 6: "UPDATES"}.items():
        bx, by = boxes[k]
        scx, scy = bx + sw / 2, by + sh / 2
        dx, dy = cx - scx, cy - scy
        L = math.hypot(dx, dy)
        ux, uy = dx / L, dy / L
        a = box_hit(scx, scy, ux, uy, sw / 2 + 1.5, sh / 2 + 1.5)
        b = box_hit(cx, cy, -ux, -uy, hw / 2 + 1.5 + marker_gap, hh / 2 + 1.5 + marker_gap)
        spokes.append(f'<line class="spoke" x1="{a[0]:.2f}" y1="{a[1]:.2f}" x2="{b[0]:.2f}" y2="{b[1]:.2f}" '
                      f'stroke="{C["soft"]}" stroke-width="3" stroke-dasharray="5,4" marker-end="url(#arrow-soft)"/>')
        lw, lh = round(len(lab) * F.char_w) + 16, 20
        nx, ny = -uy, ux
        if (abs(uy) < 0.9 and ny > 0) or (abs(uy) >= 0.9 and nx < 0):
            nx, ny = -nx, -ny
        off = 8 + abs(nx) * lw / 2 + abs(ny) * lh / 2
        f = 0.6
        mx = a[0] + (b[0] - a[0]) * f + nx * off
        my = a[1] + (b[1] - a[1]) * f + ny * off
        spokes.append(label(mx, my + 3, lab, C["muted"]))

    out = arcs + spokes
    for k, (name, sub) in enumerate(stations):
        bx, by = boxes[k]
        out.append(node(bx, by, sw, sh, name, sub, "focal" if k == focal else "stone"))
    out.append(stone(cx - hw / 2, cy - hh / 2, hw, hh, "hub"))
    logo_x = cx - (LOGO + HUB_GAP + HUB_TEXT_W) / 2
    text_x = logo_x + LOGO + HUB_GAP + HUB_TEXT_W / 2
    out.append(logo.svg_group(logo.trilithon(), logo_x, cy - LOGO / 2, LOGO / logo.N))
    out.append(t(text_x, cy - 1, "PRD + Spec", "nm", "middle"))
    out.append(t(text_x, cy + F.sub * 0.6 + 8, "markdown in git", "sb", "middle"))
    # legend strip
    ly = 576
    out.append(f'<line x1="328" y1="{ly}" x2="368" y2="{ly}" stroke="{C["muted"]}" stroke-width="3" marker-end="url(#arrow)"/>')
    out.append(t(380, ly + 5, "next step", "sb"))
    out.append(f'<line x1="500" y1="{ly}" x2="540" y2="{ly}" stroke="{C["soft"]}" stroke-width="3" stroke-dasharray="5,4" marker-end="url(#arrow-soft)"/>')
    out.append(t(552, ly + 5, "writes docs", "sb"))
    return page("loop", "Loop", "How a change moves through Specstone",
                "Seven steps from brainstorm to sync circle the PRD and spec docs, which each pass reads or updates.",
                "\n".join(out))


# ---------------------------------------------------------------- C: data flow
def group(x, y, w, h, title, chips):
    """A dashed category box holding one chip per example tool; the last chip is the reader's own."""
    out = [stone(x, y, w, h, dashed=True), t(x + w / 2, y + 30, title, "nm", "middle")]
    pad, gap, chip_h = 12, 8, 28
    chip_w = (w - 2 * pad - gap) / 2
    for i, chip in enumerate(chips):
        cx = x + pad + (i % 2) * (chip_w + gap)
        cy = y + 44 + (i // 2) * (chip_h + 8)
        out.append(stone(cx, cy, chip_w, chip_h, "tile", dashed=i == len(chips) - 1))
        out.append(t(cx + chip_w / 2, cy + 19, chip, "ch", "middle", C["ink"]))
    return "\n".join(out)


def diagram_c():
    ix, ox, nw = 32, 712, 216
    bx, bw, by, bh = 312, 336, 108, 408
    out = []
    r = 8
    left = [(120, 64), (204, 120), (344, 120)]
    right = [(120, 64), (204, 120), (344, 64)]
    lys = [y + h / 2 for y, h in left]
    rys = [y + h / 2 for y, h in right]
    mid = 312

    def path(d, color="muted", marker=True):
        mk = {"muted": "arrow", "link": "arrow-link"}[color]
        end = f' marker-end="url(#{mk})"' if marker else ""
        return f'<path d="{d}" fill="none" stroke="{C[color]}" stroke-width="3"{end}/>'

    # every input joins one entry into Specstone; one exit fans out to every output
    lx, ex = ix + nw + 1.5, (ix + nw + bx) / 2
    top_l, bot_l = min(lys), max(lys)
    out.append(path(f"M {lx} {top_l} H {ex - r} Q {ex} {top_l} {ex} {top_l + r} "
                    f"V {bot_l - r} Q {ex} {bot_l} {ex - r} {bot_l} H {lx}", marker=False))
    for y in lys:
        if top_l < y < bot_l:
            out.append(path(f"M {lx} {y} H {ex - 1.5}", marker=False))
    out.append(path(f"M {ex + 1.5} {mid} H {bx - 1.5}"))
    sx, rx, tx = bx + bw + 1.5, (bx + bw + ox) / 2, ox - 1.5
    out.append(path(f"M {sx} {mid} H {rx - 1.5}", "link", marker=False))
    top_r, bot_r = min(rys), max(rys)
    out.append(path(f"M {rx} {top_r + r} V {bot_r - r}", "link", marker=False))
    out.append(path(f"M {rx} {top_r + r} Q {rx} {top_r} {rx + r} {top_r} H {tx}", "link"))
    out.append(path(f"M {rx} {bot_r - r} Q {rx} {bot_r} {rx + r} {bot_r} H {tx}"))
    for y in rys:
        if top_r < y < bot_r:
            out.append(path(f"M {rx + 1.5} {y} H {tx}", "link"))
    out.append(t(ix + nw / 2, 72, "YOU BRING", "eb", "middle"))
    lead = (LOGO + LOGO_GAP + SPECSTONE_W) / 2
    out.append(logo.svg_group(logo.trilithon(), bx + bw / 2 - lead, 72 - LOGO / 2 - 7, LOGO / logo.N))
    out.append(t(bx + bw / 2 - lead + LOGO + LOGO_GAP, 72, "SPECSTONE", "eb", fill=C["ink"]))
    out.append(t(ox + nw / 2, 72, "YOU GET", "eb", "middle"))
    out.append(node(ix, left[0][0], nw, left[0][1], "Your idea", "a sentence is enough", "input"))
    out.append(group(ix, left[1][0], nw, left[1][1], "Brainstorm plugins",
                     ["superpowers", "BMAD", "AI Hero", "yours"]))
    out.append(group(ix, left[2][0], nw, left[2][1], "Existing specs",
                     ["Spec Kit", "Kiro", "BMAD docs", "your docs"]))
    out.append(node(ox, right[0][0], nw, right[0][1], "Agent context", "≤ 3 calls per task", "link"))
    out.append(group(ox, right[1][0], nw, right[1][1], "Plan & build plugins",
                     ["superpowers", "BMAD", "AI Hero", "yours"]))
    out.append(node(ox, right[2][0], nw, right[2][1], "Shareable HTML", "specstone build"))
    out.append(f'<rect x="{bx}" y="{by}" width="{bw}" height="{bh}" fill="{C["accent_tint"]}" '
               f'fill-opacity="0.45" stroke="{C["accent"]}" stroke-width="3" shape-rendering="crispEdges"/>')
    inner_x, inner_w = bx + 24, bw - 48
    out.append(node(inner_x, 124, inner_w, 76, "PRD", "goals · features · stories"))
    spec_y = 212
    out.append(stone(inner_x, spec_y, inner_w, 136))
    out.append(t(inner_x + inner_w / 2, spec_y + 30, "Spec, shaped by packs", "nm", "middle"))
    chips = ["tech", "design", "marketing", "branding", "skills", "your pack"]
    chip_w, chip_h, gap, pad = 76, 32, 18, 12
    for i, chip in enumerate(chips):
        cx = inner_x + pad + (i % 3) * (chip_w + gap)
        cy = spec_y + 44 + (i // 3) * (chip_h + 12)
        out.append(stone(cx, cy, chip_w, chip_h, "tile", dashed=chip == "your pack"))
        out.append(t(cx + chip_w / 2, cy + 21, chip, "ch", "middle", C["ink"]))
    out.append(node(inner_x, 360, inner_w, 68, "check, then approve", "0 findings, then you sign off", "hub"))
    out.append(t(bx + bw / 2, 470, "plain markdown in your git repo", "sb", "middle"))
    ly = 572
    out.append(f'<rect x="300" y="{ly - 10}" width="40" height="20" fill="none" stroke="{C["ink"]}" '
               f'stroke-width="3" stroke-dasharray="6,4" shape-rendering="crispEdges"/>')
    out.append(t(352, ly + 5, "examples: any markdown tool fits", "sb"))
    out.append(f'<line x1="620" y1="{ly}" x2="660" y2="{ly}" stroke="{C["link"]}" stroke-width="3" marker-end="url(#arrow-link)"/>')
    out.append(t(672, ly + 5, "agents read docs", "sb"))
    return page("dataflow", "Data flow", "Specstone sits between the tools you already use",
                "Ideas and plugin output go into Specstone's PRD and spec docs, and agents, plan plugins, and HTML come out.",
                "\n".join(out))


DIAGRAMS = (("a-layers", diagram_a), ("b-loop", diagram_b), ("c-dataflow", diagram_c))


def write_all(outdir):
    outdir.mkdir(parents=True, exist_ok=True)
    for name, fn in DIAGRAMS:
        (outdir / f"{name}.html").write_text(fn(), encoding="utf-8")


if __name__ == "__main__":
    write_all(OUT)
