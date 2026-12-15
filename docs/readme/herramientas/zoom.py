"""Recorta el cartel de neón de la captura 1080×2400 y lo amplía ×5 sin
suavizado, para la lupa de la imagen de nitidez."""
from pathlib import Path

from PIL import Image

build = Path(__file__).resolve().parents[3] / 'build/readme'
img = Image.open(build / 'fhd.png').convert('RGB')
# Busca el kanji 博 (rosa neón) dentro del cartel y toma un cuadro de 40×40 px
# Toma un cuadro de 80×80 px de pantalla (20×20 px del juego a ×4) sobre
# sus trazos: 80 → 400 = lupa ×5.
pink = (0xFF, 0x4F, 0xA3)
xs, ys = [], []
for y in range(400, 660):  # interior del marco (el borde también es rosa)
    for x in range(300, 780):
        if img.getpixel((x, y)) == pink:
            xs.append(x); ys.append(y)
x0, y0 = min(xs), min(ys)
crop = img.crop((x0 - 8, y0 - 8, x0 + 72, y0 + 72))
crop.resize((400, 400), Image.NEAREST).save(build / 'zoom.png')
print('zoom.png desde', (x0 + 4, y0 + 8))
