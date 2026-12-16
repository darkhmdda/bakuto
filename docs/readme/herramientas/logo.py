"""Logo de Bakuto para el README: los dos dados del icono de la app.

Parte de assets/images/logo.png (64×64, lo genera tool/icono_app.py desde
tool/logo.py) y escribe docs/readme/logo.svg (rectángulos nítidos) y
logo.png (×4, fondo transparente).
Uso: python3 -I docs/readme/herramientas/logo.py
"""
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent
SRC = OUT.parent.parent / 'assets/images/logo.png'

src = Image.open(SRC).convert('RGBA')
N = src.width
px = src.load()


def color(x, y):
    r, g, b, a = px[x, y]
    return None if a < 128 else f'#{r:02X}{g:02X}{b:02X}'


# SVG: une píxeles contiguos del mismo color de cada fila en un rectángulo
rects = []
for y in range(N):
    x = 0
    while x < N:
        c = color(x, y)
        if c is None:
            x += 1
            continue
        s = x
        while x < N and color(x, y) == c:
            x += 1
        rects.append(f'<rect x="{s}" y="{y}" width="{x - s}" height="1" fill="{c}"/>')

svg = (
    f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {N} {N}" width="256" height="256" '
    f'shape-rendering="crispEdges"><title>Bakuto</title>' + ''.join(rects) + '</svg>\n'
)
(OUT / 'logo.svg').write_text(svg)

img = src.resize((N * 4, N * 4), Image.NEAREST)
img.save(OUT / 'logo.png', optimize=True)
print('logo:', len(rects), 'rects,', (OUT / 'logo.png').stat().st_size, 'bytes png')
