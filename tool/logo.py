"""Logo de Bakuto: dos dados del chō-han (1 y 5, suma par) en perspectiva
isométrica pixel, 64×64 con fondo transparente y colores de la paleta.

Cada píxel se calcula a partir de la geometría del cubo (cara, posición en la
cara, puntos), sin suavizado: el resultado es pixel art nítido que escala a
múltiplos enteros.

Genera:
  - assets/images/logo.png         el logo a 64×64 (lo usa Acerca de)
  - docs/readme/logo.png           el logo a ×4 (256 px) para el README
  - build/logos/logo_x8.png        vista previa a ×8

Uso: python3 -I tool/logo.py  (lo importan tool/icono_app.py y el README)
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
N = 64

C = {
    'ink': (0x14, 0x10, 0x1C), 'paper': (0xF2, 0xE6, 0xCF),
    'greyLight': (0xA8, 0xA4, 0xC0), 'grey': (0x6E, 0x6A, 0x86),
    'goldLight': (0xFF, 0xE0, 0x8A), 'lantern': (0xC8, 0x28, 0x3A),
    'lanternDark': (0x7A, 0x14, 0x24), 'lanternGlow': (0xFF, 0x6B, 0x4A),
    'dusk': (0x26, 0x23, 0x4A),
}

# Puntos de cada cara en coordenadas de la cara (0..1).
PIPS = {
    1: [(0.5, 0.5)],
    2: [(0.27, 0.27), (0.73, 0.73)],
    3: [(0.25, 0.25), (0.5, 0.5), (0.75, 0.75)],
    4: [(0.27, 0.27), (0.73, 0.27), (0.27, 0.73), (0.73, 0.73)],
    5: [(0.25, 0.25), (0.75, 0.25), (0.5, 0.5), (0.25, 0.75), (0.75, 0.75)],
    6: [(0.27, 0.22), (0.73, 0.22), (0.27, 0.5), (0.73, 0.5),
        (0.27, 0.78), (0.73, 0.78)],
}

# Color de cada cara (luz arriba a la izquierda) y de su borde interior.
FACE = {'top': 'paper', 'left': 'greyLight', 'right': 'grey'}


def cube_pixel(px, py, ox, oy, L, H, faces):
    """Qué color tiene el píxel (px, py) dentro del dado cuyo vértice superior
    está en (ox, oy); None si cae fuera. [faces] = puntos de cada cara."""
    dx = px + 0.5 - ox
    dy = py + 0.5 - oy
    # Cara de arriba: rombo (0,0) (L,L/2) (0,L) (-L,L/2).
    u = (dx / L + 2 * dy / L) / 2
    v = (2 * dy / L - dx / L) / 2
    if 0 <= u <= 1 and 0 <= v <= 1:
        return face_color('top', u, v, faces['top'], L)
    # Cara izquierda: desde (-L, L/2), ejes (L, L/2) y vertical H.
    if -L <= dx <= 0:
        u = (dx + L) / L
        w = (dy - L / 2 - u * L / 2) / H
        if 0 <= w <= 1:
            return face_color('left', u, w, faces['left'], L)
    # Cara derecha: desde (0, L), ejes (L, -L/2) y vertical H.
    if 0 <= dx <= L:
        u = dx / L
        w = (dy - L + u * L / 2) / H
        if 0 <= w <= 1:
            return face_color('right', u, w, faces['right'], L)
    return None


def face_color(face, u, v, n, L):
    big = n == 1
    for cu, cv in PIPS[n]:
        r = 0.25 if big else 0.105
        d = ((u - cu) ** 2 + (v - cv) ** 2) ** 0.5
        if d <= r:
            if big:
                # El uno, rojo con brillo arriba a la izquierda.
                if (u - cu) + (v - cv) < -r * 0.75:
                    return 'lanternGlow'
                return 'lantern' if d <= r * 0.8 else 'lanternDark'
            return 'ink'
    # Bisel: la arista superior de cada cara, más clara.
    edge = 1.3 / L
    if face == 'top' and (u < edge or v < edge):
        return 'goldLight'
    if face == 'left' and v < edge:
        return 'paper'
    return FACE[face]


def logo():
    im = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    L, H = 17, 19
    dice = [
        # (vértice superior x, y, caras) — de atrás hacia delante.
        (20, 5, {'top': 1, 'left': 2, 'right': 3}),
        (44, 20, {'top': 5, 'left': 4, 'right': 6}),
    ]
    # Cada dado con su contorno de tinta, de atrás hacia delante: así el de
    # delante se separa con una línea del de detrás.
    for ox, oy, faces in dice:
        layer = Image.new('RGBA', (N, N), (0, 0, 0, 0))
        filled = set()
        for y in range(N):
            for x in range(N):
                col = cube_pixel(x, y, ox, oy, L, H, faces)
                if col:
                    layer.putpixel((x, y), C[col] + (255,))
                    filled.add((x, y))
        for x, y in filled:
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < N and 0 <= ny < N and (nx, ny) not in filled:
                    layer.putpixel((nx, ny), C['ink'] + (255,))
        im.alpha_composite(layer)
    return im


if __name__ == '__main__':
    im = logo()
    out = ROOT / 'build/logos'
    out.mkdir(parents=True, exist_ok=True)
    im.resize((N * 8, N * 8), Image.NEAREST).save(out / 'logo_x8.png')
    bbox = im.getbbox()
    print('caja', bbox)
