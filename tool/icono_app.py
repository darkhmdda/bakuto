"""Icono de la app Android a partir del logo pixel (docs/readme/logo.png, 32×32 a ×8).

Genera en android/app/src/main/res:
  - mipmap-anydpi-v26/ic_launcher.xml: icono adaptativo (Android 8+), con fondo de
    color, primer plano y capa monocroma para los iconos temáticos (Android 13+).
  - mipmap-*/ic_launcher_foreground.png y ic_launcher_monochrome.png: el farolillo
    escalado a un múltiplo entero (2 dp por píxel del logo: cabe en la zona segura).
  - mipmap-*/ic_launcher.png: icono clásico para Android 7 o anterior.
  - values/ic_launcher_background.xml: color de fondo (Palette.night).

Uso: python3 -I tool/icono_app.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / 'android/app/src/main/res'
NIGHT = (0x0B, 0x0A, 0x14, 255)
# Costillas y tinta (dado y sus puntos): huecos en la capa monocroma para que se
# vean el dibujo del farolillo y el dado, y no una mancha.
HOLES = {(0x7A, 0x14, 0x24), (0x14, 0x10, 0x1C)}

DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}

logo = Image.open(ROOT / 'docs/readme/logo.png').convert('RGBA')
logo = logo.resize((32, 32), Image.NEAREST)  # el PNG es el logo a ×8


def placed(img, size, scale, bg=None):
    """[img] escalado ×[scale] sin suavizado y centrado en un lienzo de [size]."""
    big = img.resize((32 * scale, 32 * scale), Image.NEAREST)
    canvas = Image.new('RGBA', (size, size), bg or (0, 0, 0, 0))
    off = (size - 32 * scale) // 2
    canvas.alpha_composite(big, (off, off))
    return canvas


mono = Image.new('RGBA', (32, 32), (0, 0, 0, 0))
for y in range(32):
    for x in range(32):
        r, g, b, a = logo.getpixel((x, y))
        if a and (r, g, b) not in HOLES:
            mono.putpixel((x, y), (255, 255, 255, 255))

for name, d in DENSITIES.items():
    folder = RES / f'mipmap-{name}'
    folder.mkdir(parents=True, exist_ok=True)
    fg_size = round(108 * d)
    scale = round(2 * d)  # 2 dp por píxel del logo: ×2, ×3, ×4, ×6 y ×8 (enteros)
    placed(logo, fg_size, scale).save(folder / 'ic_launcher_foreground.png')
    placed(mono, fg_size, scale).save(folder / 'ic_launcher_monochrome.png')

    legacy = round(48 * d)
    lscale = max(1, int(legacy * 0.9) // 32)
    placed(logo, legacy, lscale, NIGHT).save(folder / 'ic_launcher.png')

(RES / 'mipmap-anydpi-v26').mkdir(exist_ok=True)
(RES / 'mipmap-anydpi-v26/ic_launcher.xml').write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@color/ic_launcher_background" />\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
    '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />\n'
    '</adaptive-icon>\n'
)
(RES / 'values/ic_launcher_background.xml').write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<resources>\n'
    '    <color name="ic_launcher_background">#0B0A14</color>\n'
    '</resources>\n'
)
print('Icono generado en', RES)
