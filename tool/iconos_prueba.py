"""Prueba de iconos: tres entradas en el menú del móvil (Bakuto A, C y D),
cada una con una propuesta de tool/propuestas_logo.py, fondo transparente.

Genera en android/app/src/main/res los recursos ic_logo_a/c/d (adaptativo con
fondo transparente, primer plano, capa monocroma e icono clásico). El
manifiesto declara un activity-alias por icono; todos abren la misma app.

Uso: python3 -I tool/iconos_prueba.py
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import propuestas_logo as pl  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / 'android/app/src/main/res'
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
LOGOS = {'a': pl.dados, 'c': pl.neon, 'd': pl.cubilete}


def placed(img, size, scale):
    big = img.resize((32 * scale, 32 * scale), Image.NEAREST)
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    off = (size - 32 * scale) // 2
    canvas.alpha_composite(big, (off, off))
    return canvas


def mono(img):
    """Capa monocroma: blanco donde hay dibujo, huecos en los trazos oscuros."""
    out = Image.new('RGBA', (32, 32), (0, 0, 0, 0))
    for y in range(32):
        for x in range(32):
            r, g, b, a = img.getpixel((x, y))
            if a and (r * 299 + g * 587 + b * 114) / 1000 > 60:
                out.putpixel((x, y), (255, 255, 255, 255))
    return out


for key, fn in LOGOS.items():
    logo = fn()
    m = mono(logo)
    for name, d in DENSITIES.items():
        folder = RES / f'mipmap-{name}'
        folder.mkdir(parents=True, exist_ok=True)
        fg = round(108 * d)
        scale = round(2 * d)
        placed(logo, fg, scale).save(folder / f'ic_logo_{key}_foreground.png')
        placed(m, fg, scale).save(folder / f'ic_logo_{key}_monochrome.png')
        legacy = round(48 * d)
        placed(logo, legacy, max(1, int(legacy * 0.9) // 32)).save(
            folder / f'ic_logo_{key}.png'
        )
    (RES / 'mipmap-anydpi-v26').mkdir(exist_ok=True)
    (RES / f'mipmap-anydpi-v26/ic_logo_{key}.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@android:color/transparent" />\n'
        f'    <foreground android:drawable="@mipmap/ic_logo_{key}_foreground" />\n'
        f'    <monochrome android:drawable="@mipmap/ic_logo_{key}_monochrome" />\n'
        '</adaptive-icon>\n'
    )
print('Iconos de prueba en', RES)
