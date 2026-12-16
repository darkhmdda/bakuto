"""Propuestas de logo/icono para sustituir al farolillo (32×32, paleta de Bakuto).

Genera en build/logos/:
  - <nombre>.png: cada logo a ×8 (256 px), sin suavizado.
  - propuestas.png: hoja comparativa con el icono adaptativo (círculo y
    redondeado), el tamaño real en la pantalla de inicio y el logo grande.

Uso: python3 -I tool/propuestas_logo.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'build/logos'
OUT.mkdir(parents=True, exist_ok=True)

C = {
    'night': (0x0B, 0x0A, 0x14), 'nightBlue': (0x16, 0x15, 0x30),
    'dusk': (0x26, 0x23, 0x4A), 'woodDark': (0x2A, 0x1A, 0x17),
    'wood': (0x4A, 0x2C, 0x22), 'woodLight': (0x7A, 0x4A, 0x32),
    'feltDark': (0x0E, 0x3B, 0x2E), 'felt': (0x17, 0x56, 0x3F),
    'lanternDark': (0x7A, 0x14, 0x24), 'lantern': (0xC8, 0x28, 0x3A),
    'lanternGlow': (0xFF, 0x6B, 0x4A), 'pink': (0xFF, 0x4F, 0xA3),
    'cyan': (0x4F, 0xE3, 0xFF), 'goldDark': (0x8A, 0x5A, 0x12),
    'gold': (0xE8, 0xB2, 0x3A), 'goldLight': (0xFF, 0xE0, 0x8A),
    'paper': (0xF2, 0xE6, 0xCF), 'ink': (0x14, 0x10, 0x1C),
    'grey': (0x6E, 0x6A, 0x86), 'greyLight': (0xA8, 0xA4, 0xC0),
}


def new():
    return Image.new('RGBA', (32, 32), (0, 0, 0, 0))


def rect(im, x, y, w, h, col):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            if 0 <= xx < 32 and 0 <= yy < 32:
                im.putpixel((xx, yy), C[col] + (255,))


def disc(im, cx, cy, r, col):
    """Círculo de radio r centrado en el píxel (cx, cy) o entre píxeles (.5)."""
    for y in range(32):
        for x in range(32):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 0.5:
                im.putpixel((x, y), C[col] + (255,))


def kanji(ch, size=16):
    """Bitmap del kanji con la fuente pixel DotGothic16 (sin suavizar)."""
    font = ImageFont.truetype(str(ROOT / 'assets/fonts/DotGothic16-Regular.ttf'), size)
    im = Image.new('L', (size + 4, size + 4), 0)
    ImageDraw.Draw(im).text((2, 0), ch, font=font, fill=255)
    box = im.point(lambda v: 255 if v > 110 else 0).getbbox()
    crop = im.crop(box).point(lambda v: 255 if v > 110 else 0)
    return crop


def stamp(im, bitmap, x, y, col):
    for yy in range(bitmap.height):
        for xx in range(bitmap.width):
            if bitmap.getpixel((xx, yy)):
                im.putpixel((x + xx, y + yy), C[col] + (255,))


def die(im, x, y, n, s=13):
    """Dado de frente s×s con bisel; el uno, rojo y grande."""
    rect(im, x + 1, y, s - 2, s, 'ink')
    rect(im, x, y + 1, s, s - 2, 'ink')
    rect(im, x + 1, y + 1, s - 2, s - 2, 'paper')
    rect(im, x + 1, y + s - 3, s - 2, 2, 'greyLight')
    rect(im, x + s - 3, y + 1, 2, s - 2, 'greyLight')
    rect(im, x + 2, y + 1, s - 5, 1, 'goldLight')
    c = (s - 2) // 2
    if n == 1:
        disc(im, x + c, y + c, 2.3, 'lantern')
        return
    pos = {2: [(0, 0), (2, 2)], 3: [(0, 0), (1, 1), (2, 2)],
           4: [(0, 0), (2, 0), (0, 2), (2, 2)],
           5: [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)],
           6: [(0, 0), (2, 0), (0, 1), (2, 1), (0, 2), (2, 2)]}[n]
    step = (s - 7) // 2
    for px, py in pos:
        rect(im, x + 2 + px * step, y + 2 + py * step, 2, 2, 'ink')


# --- A. Dados del chō-han: 1 y 5, suma par -----------------------------------
def dados():
    im = new()
    die(im, 3, 4, 1, 16)
    die(im, 13, 13, 5, 16)
    return im


# --- B. Ficha dorada con 博 ---------------------------------------------------
def ficha():
    im = new()
    disc(im, 15.5, 15.5, 15, 'ink')
    disc(im, 15.5, 15.5, 14, 'lantern')
    # Muescas blancas del canto.
    for x, y, w, h in [(14, 1, 4, 3), (14, 28, 4, 3), (1, 14, 3, 4), (28, 14, 3, 4),
                       (5, 5, 3, 3), (24, 5, 3, 3), (5, 24, 3, 3), (24, 24, 3, 3)]:
        rect(im, x, y, w, h, 'paper')
    disc(im, 15.5, 15.5, 10, 'goldDark')
    disc(im, 15.5, 15.5, 9, 'gold')
    k = kanji('博', 14)
    stamp(im, k, 16 - k.width // 2, 16 - k.height // 2, 'lanternDark')
    rect(im, 10, 8, 3, 1, 'goldLight')
    return im


# --- C. Cartel de neón 博, cuadrado ------------------------------------------
# 22×22 píxeles: a 2 dp por píxel su diagonal (62 dp) cabe en la zona segura de
# 66 dp, así ningún recorte del lanzador (círculo o redondeado) toca el marco.
def neon():
    im = new()
    rect(im, 5, 5, 22, 22, 'pink')
    rect(im, 6, 6, 20, 20, 'night')
    rect(im, 7, 7, 18, 18, 'nightBlue')
    k = kanji('博', 16)
    x = 16 - (k.width + 1) // 2
    stamp(im, k, x + 1, 8, 'lanternDark')
    stamp(im, k, x, 7, 'pink')
    rect(im, 10, 24, 12, 1, 'cyan')
    return im


# --- D. Cubilete con los dados ------------------------------------------------
def cubilete():
    im = new()
    h = 17
    for i in range(h):
        half = round(7 + 5 * i / h)
        y = 3 + i
        rect(im, 16 - half - 1, y, 2 * half + 2, 1, 'ink')
        band = i % 5 < 1
        rect(im, 16 - half, y, 2 * half, 1, 'wood' if band else 'woodLight')
        if not band:
            rect(im, 16 - half + 2, y, 1, 1, 'gold')
    rect(im, 3, 3 + h, 26, 2, 'woodDark')
    die(im, 4, 19, 1, 11)
    die(im, 17, 19, 3, 11)
    return im


# --- E. Daruma: un ojo pintado (el deseo pedido) y el otro en blanco ---------
def daruma():
    im = new()
    disc(im, 15.5, 17, 14, 'ink')
    disc(im, 15.5, 17, 13, 'lantern')
    rect(im, 6, 28, 20, 1, 'lanternDark')
    rect(im, 7, 8, 2, 4, 'lanternGlow')  # brillo
    # Cara.
    disc(im, 15.5, 14, 7, 'ink')
    disc(im, 15.5, 14, 6, 'paper')
    # Cejas gruesas.
    rect(im, 10, 9, 4, 2, 'ink')
    rect(im, 18, 9, 4, 2, 'ink')
    # Ojo izquierdo pintado; el derecho, en blanco con su contorno.
    rect(im, 11, 12, 3, 3, 'ink')
    rect(im, 18, 12, 3, 3, 'ink')
    rect(im, 19, 13, 1, 1, 'paper')
    # Bigote y barba grises.
    rect(im, 11, 17, 4, 1, 'grey')
    rect(im, 17, 17, 4, 1, 'grey')
    rect(im, 13, 19, 6, 1, 'grey')
    rect(im, 15, 16, 2, 1, 'lantern')  # nariz
    # Adorno dorado (福) en la barriga, como un sello.
    rect(im, 12, 22, 8, 5, 'goldDark')
    rect(im, 13, 23, 6, 3, 'gold')
    rect(im, 15, 23, 2, 3, 'goldDark')
    return im


# --- F. Naipe con el as y una ficha -------------------------------------------
def naipe():
    im = new()
    rect(im, 5, 2, 17, 24, 'ink')
    rect(im, 6, 3, 15, 22, 'paper')
    rect(im, 7, 4, 2, 3, 'ink')
    # Pica grande.
    for i, w in enumerate([1, 3, 5, 7, 9, 9, 9]):
        rect(im, 13 - w // 2, 8 + i, w, 1, 'ink')
    rect(im, 11, 15, 2, 1, 'ink'); rect(im, 14, 15, 2, 1, 'ink')
    rect(im, 13, 15, 1, 4, 'ink'); rect(im, 11, 18, 5, 1, 'ink')
    # Ficha delante.
    disc(im, 22, 22, 8, 'ink')
    disc(im, 22, 22, 7, 'lantern')
    for x, y in [(21, 15), (21, 28), (15, 21), (28, 21)]:
        rect(im, x, y, 2, 2, 'paper')
    disc(im, 22, 22, 4, 'gold')
    rect(im, 21, 20, 2, 1, 'goldLight')
    return im


PROPUESTAS = [
    ('A', 'DADOS', 'Los del cho-han: uno y cinco, par', dados),
    ('B', 'FICHA', 'Ficha de casino con el kanji de bakuto', ficha),
    ('C', 'NEÓN', 'El kanji del cartel del vestíbulo', neon),
    ('D', 'CUBILETE', 'El tsubo del cho-han con sus dados', cubilete),
    ('E', 'DARUMA', 'Amuleto de la suerte: un ojo pintado', daruma),
    ('F', 'NAIPE Y FICHA', 'As de picas con una ficha', naipe),
]


def adaptive(img, bg, shape, size):
    """Icono adaptativo: logo a 2 dp por píxel sobre 108 dp, recortado."""
    k = size / 72  # el icono visible son 72 dp de los 108
    full = round(108 * k)
    canvas = Image.new('RGBA', (full, full), bg + (255,))
    s = round(2 * k)
    big = img.resize((32 * s, 32 * s), Image.NEAREST)
    off = (full - 32 * s) // 2
    canvas.alpha_composite(big, (off, off))
    cut = (full - size) // 2
    canvas = canvas.crop((cut, cut, cut + size, cut + size))
    mask = Image.new('L', (size, size), 0)
    d = ImageDraw.Draw(mask)
    if shape == 'circle':
        d.ellipse((0, 0, size - 1, size - 1), fill=255)
    else:
        d.rounded_rectangle((0, 0, size - 1, size - 1), radius=size // 4, fill=255)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    out.paste(canvas, (0, 0), mask)
    return out


def sheet():
    font = ImageFont.truetype(str(ROOT / 'assets/fonts/Silkscreen-Regular.ttf'), 24)
    small = ImageFont.truetype(str(ROOT / 'assets/fonts/Silkscreen-Regular.ttf'), 16)
    colw, rowh = 520, 600
    W, H = colw * 3, rowh * 2
    out = Image.new('RGBA', (W, H), C['nightBlue'] + (255,))
    d = ImageDraw.Draw(out)
    for i, (letter, name, desc, fn) in enumerate(PROPUESTAS):
        img = fn()
        img.resize((256, 256), Image.NEAREST).save(OUT / f'{letter}_{name.split()[0].lower()}.png')
        x0 = (i % 3) * colw
        y0 = (i // 3) * rowh
        d.rectangle((x0 + 10, y0 + 10, x0 + colw - 10, y0 + rowh - 10), outline=C['dusk'] + (255,), width=3)
        d.text((x0 + 30, y0 + 26), f'{letter} · {name}', font=font, fill=C['goldLight'])
        d.text((x0 + 30, y0 + 60), desc.upper(), font=small, fill=C['greyLight'])
        big = img.resize((256, 256), Image.NEAREST)
        plate = Image.new('RGBA', (256, 256), C['night'] + (255,))
        plate.alpha_composite(big)
        out.alpha_composite(plate, (x0 + 30, y0 + 100))
        # Icono del móvil: círculo y redondeado, a tamaño real de inicio (~150 px
        # en una pantalla 1080) y otro más pequeño.
        out.alpha_composite(adaptive(img, C['night'], 'circle', 150), (x0 + 320, y0 + 110))
        out.alpha_composite(adaptive(img, C['night'], 'rounded', 150), (x0 + 320, y0 + 280))
        out.alpha_composite(adaptive(img, C['night'], 'circle', 72), (x0 + 30, y0 + 400))
        out.alpha_composite(adaptive(img, C['lantern'], 'circle', 72), (x0 + 120, y0 + 400))
        out.alpha_composite(adaptive(img, C['felt'], 'circle', 72), (x0 + 210, y0 + 400))
        d.text((x0 + 30, y0 + 490), 'FONDO NOCHE · ROJO · TAPETE', font=small, fill=C['grey'])
        d.text((x0 + 320, y0 + 450), 'ICONO DEL MÓVIL', font=small, fill=C['grey'])
    out.convert('RGB').save(OUT / 'propuestas.png')


if __name__ == '__main__':
    sheet()
    print(OUT / 'propuestas.png')
