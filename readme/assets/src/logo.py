"""Draw the Specstone pixel marks on a 16x16 grid: the trilithon for diagrams and the banner badge for the README.

Stones take the banner's warm grey, light comes from the top left, and each stone gets a dark outline, a lit top-left
edge, and two shade bands on its right and bottom.
"""
N = 16
PALETTE = {
    "o": "#2c2b33",  # outline
    "h": "#d6cbb2",  # lit edge
    "l": "#b6aa92",  # stone face
    "m": "#998d7c",  # shade band
    "s": "#6c6460",  # deep shade
    "x": "#d8d0bd",  # ground shadow on paper
    "g": "#6cc934",  # grass
    "G": "#2f8a2a",  # dark grass
    "b": "#3fa4f5",  # sky
    "B": "#8fcaf8",  # pale sky
    "w": "#ffffff",  # cloud
}


def _blank():
    return [["." for _ in range(N)] for _ in range(N)]


def _rows(y0, y1, x0, x1):
    return {y: (x0, x1) for y in range(y0, y1 + 1)}


def _streak(x, y0, y1, ch="m"):
    return [(x, y, ch) for y in range(y0, y1 + 1)]


def _stone(grid, spans, texture=()):
    """Paint one stone from {row: (x0, x1)} spans over whatever the grid already holds."""
    cells = {(x, y) for y, (x0, x1) in spans.items() for x in range(x0, x1 + 1)}
    for x, y in cells:
        if any(n not in cells for n in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
            grid[y][x] = "o"
            continue
        lit = (x, y - 2) not in cells or (x - 2, y) not in cells
        dark = (x + 2, y) not in cells or (x, y + 2) not in cells
        if lit and dark:
            grid[y][x] = "m"
        elif lit:
            grid[y][x] = "h"
        elif dark:
            grid[y][x] = "s"
        else:
            grid[y][x] = "m" if (x + 3, y) not in cells else "l"
    for x, y, ch in texture:
        if (x, y) in cells and grid[y][x] != "o":
            grid[y][x] = ch


def trilithon():
    """Two uprights under one lintel, as in the banner, with a ground shadow."""
    g = _blank()
    _stone(g, _rows(5, 14, 1, 5), _streak(3, 8, 10) + _streak(4, 11, 12, "s"))
    _stone(g, _rows(5, 14, 10, 14), _streak(12, 9, 11))
    _stone(g, {1: (1, 14), **_rows(2, 4, 0, 15), 5: (1, 14)}, _streak(9, 3, 3) + _streak(10, 3, 3) + _streak(11, 3, 3))
    for x in range(1, 15):
        if g[15][x] == ".":
            g[15][x] = "x"
    return g


def badge():
    """The trilithon on sky and grass inside a rounded square, a small copy of the banner."""
    g = _blank()
    for y in range(N):
        for x in range(N):
            if min(x, N - 1 - x) + min(y, N - 1 - y) >= 2:
                g[y][x] = "b" if y < 11 else "g"
    for x, y, ch in ((2, 3, "w"), (3, 3, "w"), (4, 3, "w"), (3, 2, "w"), (11, 2, "w"), (12, 2, "w"), (12, 1, "B")):
        g[y][x] = ch
    for x in range(3, 15, 3):
        g[13][x] = "G"
    _stone(g, _rows(7, 12, 3, 6))
    _stone(g, _rows(7, 12, 9, 12))
    _stone(g, _rows(4, 7, 2, 13))
    for y in range(N):
        for x in range(N):
            rim = min(x, N - 1 - x) + min(y, N - 1 - y) == 2 or x in (0, N - 1) or y in (0, N - 1)
            if g[y][x] != "." and rim:
                g[y][x] = "o"
    return g


def svg_group(grid, x, y, cell):
    """Return the grid as an SVG <g> at (x, y), each grid pixel drawn `cell` units wide."""
    rects = "".join(
        f'<rect x="{cx * cell}" y="{cy * cell}" width="{cell}" height="{cell}" fill="{PALETTE[ch]}"/>'
        for cy, row in enumerate(grid) for cx, ch in enumerate(row) if ch != ".")
    return f'<g transform="translate({x:g} {y:g})" shape-rendering="crispEdges">{rects}</g>'
