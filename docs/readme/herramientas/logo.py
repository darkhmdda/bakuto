"""Logo de Bakuto: farolillo (chōchin) pixel art de 32×32 con un dado.

Genera docs/readme/logo.svg (rectángulos nítidos) y logo.png (×8, fondo
transparente, pocos colores). Uso: python3 -I docs/readme/herramientas/logo.py
"""
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent
N = 32

# Colores de la paleta del juego (lib/core/pixel.dart)
C = {
    'k': '#14101C',  # tinta
    'r': '#C8283A',  # farolillo
    'd': '#7A1424',  # farolillo oscuro (costillas)
    'l': '#FF6B4A',  # brillo del farolillo
    'g': '#E8B23A',  # oro
    'o': '#8A5A12',  # oro oscuro
    'y': '#FFE08A',  # oro claro
    'p': '#F2E6CF',  # papel (dado)
    'n': '#FF4FA3',  # neón rosa (punto central del dado)
}

grid = [[None] * N for _ in range(N)]


def put(x, y, c):
    if 0 <= x < N and 0 <= y < N:
        grid[y][x] = c


def hline(x0, x1, y, c):
    for x in range(x0, x1 + 1):
        put(x, y, c)


# Cuerda y gancho
# (oro oscuro: la tinta no se vería sobre fondo oscuro)
for y in range(0, 4):
    put(15, y, 'o'); put(16, y, 'o')
hline(14, 17, 0, 'o')

# Tapa superior dorada
hline(10, 21, 4, 'k')
hline(9, 22, 5, 'o'); put(9, 5, 'k'); put(22, 5, 'k')
hline(10, 21, 5, 'g'); hline(11, 14, 5, 'y')
hline(9, 22, 6, 'k')

# Cuerpo del farolillo: silueta redondeada
widths = {7: (7, 24), 8: (6, 25), 9: (5, 26)}
for y in range(10, 22):
    widths[y] = (4, 27)
widths.update({22: (5, 26), 23: (6, 25), 24: (7, 24)})
for y, (a, b) in widths.items():
    hline(a, b, y, 'r')
    put(a - 1, y, 'k'); put(b + 1, y, 'k')
    # brillo a la izquierda
    put(a + 1, y, 'l')
    if 9 <= y <= 22:
        put(a + 2, y, 'l')
    # sombra a la derecha
    put(b, y, 'd')
hline(8, 23, 6, 'k')
hline(8, 23, 25, 'k')
# Costillas del papel
for y in (9, 13, 18, 22):
    a, b = widths[y]
    for x in range(a + 3, b):
        put(x, y, 'd')

# Dado en el centro (10×10) con 5 puntos
x0, y0 = 11, 11
for y in range(y0, y0 + 10):
    for x in range(x0, x0 + 10):
        edge = y in (y0, y0 + 9) or x in (x0, x0 + 9)
        put(x, y, 'k' if edge else 'p')
for (px, py, c) in [(2, 2, 'k'), (6, 2, 'k'), (4, 4, 'n'), (2, 6, 'k'), (6, 6, 'k')]:
    for dx in (0, 1):
        for dy in (0, 1):
            put(x0 + px + dx, y0 + py + dy, c)

# Tapa inferior y borla
hline(10, 21, 26, 'o'); put(9, 26, 'k'); put(22, 26, 'k')
hline(11, 20, 26, 'g')
hline(10, 21, 27, 'k')
for y in range(28, 32):
    put(15, y, 'g'); put(16, y, 'o')
hline(14, 17, 31, 'g')

# SVG: une píxeles contiguos de cada fila en un solo rectángulo
rects = []
for y in range(N):
    x = 0
    while x < N:
        c = grid[y][x]
        if c is None:
            x += 1
            continue
        s = x
        while x < N and grid[y][x] == c:
            x += 1
        rects.append(f'<rect x="{s}" y="{y}" width="{x - s}" height="1" fill="{C[c]}"/>')

svg = (
    f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {N} {N}" width="256" height="256" '
    f'shape-rendering="crispEdges"><title>Bakuto</title>' + ''.join(rects) + '</svg>\n'
)
(OUT / 'logo.svg').write_text(svg)

img = Image.new('RGBA', (N, N), (0, 0, 0, 0))
for y in range(N):
    for x in range(N):
        c = grid[y][x]
        if c:
            h = C[c].lstrip('#')
            img.putpixel((x, y), tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,))
img = img.resize((N * 8, N * 8), Image.NEAREST)
img.save(OUT / 'logo.png', optimize=True)
print('logo:', len(rects), 'rects,', (OUT / 'logo.png').stat().st_size, 'bytes png')
