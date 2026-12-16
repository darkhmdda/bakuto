"""Icono de la app Android a partir del logo de los dados (tool/logo.py, 64×64).

Genera en android/app/src/main/res:
  - mipmap-anydpi-v26/ic_launcher.xml: icono adaptativo (Android 8+) con fondo
    transparente, primer plano y capa monocroma para los iconos temáticos
    (Android 13+).
  - mipmap-*/ic_launcher_foreground.png y ic_launcher_monochrome.png: el logo a
    1 dp por píxel (×2, ×3 y ×4 exactos en xhdpi, xxhdpi y xxxhdpi), centrado
    en los 108 dp del icono adaptativo y dentro del círculo visible de 72 dp.
  - mipmap-*/ic_launcher.png: icono clásico para Android 7 o anterior.
  - mipmap-*/launch_logo.png: los dados de la pantalla de carga (128 dp).
  - drawable/splash_logo.xml: los dados en vectorial (un rectángulo por tramo
    de píxeles) para la pantalla de carga de Android 12 o más, con margen para
    que la máscara circular del sistema no los corte.

Uso: python3 -I tool/icono_app.py
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import logo as lg  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / 'android/app/src/main/res'
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
INK = lg.C['ink']

logo = lg.logo()
N = logo.width

# Capa monocroma: el dibujo en blanco; contornos y puntos (tinta) son huecos
# para que se lean los dados y no una mancha.
mono = Image.new('RGBA', (N, N), (0, 0, 0, 0))
for y in range(N):
    for x in range(N):
        r, g, b, a = logo.getpixel((x, y))
        if a and (r, g, b) != INK:
            mono.putpixel((x, y), (255, 255, 255, 255))


def placed(img, size, px):
    """[img] a [px] píxeles de lado, sin suavizado, centrado en [size]."""
    big = img.resize((px, px), Image.NEAREST)
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    off = (size - px) // 2
    canvas.alpha_composite(big, (off, off))
    return canvas


for name, d in DENSITIES.items():
    folder = RES / f'mipmap-{name}'
    folder.mkdir(parents=True, exist_ok=True)
    fg = round(108 * d)
    placed(logo, fg, round(N * d)).save(folder / 'ic_launcher_foreground.png')
    placed(mono, fg, round(N * d)).save(folder / 'ic_launcher_monochrome.png')
    legacy = round(48 * d)
    # El clásico, lo más grande posible a escala entera (o reducido en mdpi).
    k = int(legacy * 0.95) // N
    placed(logo, legacy, N * k if k else int(legacy * 0.95)).save(
        folder / 'ic_launcher.png'
    )
    # Pantalla de carga: el logo a 2 dp por píxel (128 dp).
    placed(logo, round(128 * d), round(2 * N * d)).save(folder / 'launch_logo.png')
    for old in folder.glob('ic_logo_*.png'):
        old.unlink()

(RES / 'mipmap-anydpi-v26/ic_launcher.xml').write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@android:color/transparent" />\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
    '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />\n'
    '</adaptive-icon>\n'
)
for old in (RES / 'mipmap-anydpi-v26').glob('ic_logo_*.xml'):
    old.unlink()
bg = RES / 'values/ic_launcher_background.xml'
if bg.exists():
    bg.unlink()

# Pantalla de carga de Android 12+: el sistema enseña el icono en 240 dp y solo
# deja ver el círculo central de 2/3. Con un lienzo de 136 unidades, el
# cuadrado de 64 del logo (diagonal 90,5) cabe entero en ese círculo (90,7).
V = 136
off = (V - N) // 2
paths = {}
for y in range(N):
    x = 0
    while x < N:
        r, g, b, a = logo.getpixel((x, y))
        if not a:
            x += 1
            continue
        s0 = x
        while x < N and logo.getpixel((x, y)) == (r, g, b, a):
            x += 1
        color = f'#FF{r:02X}{g:02X}{b:02X}'
        paths.setdefault(color, []).append(
            f'M{s0 + off},{y + off}h{x - s0}v1h-{x - s0}z')
vector = (
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<!-- Generado por tool/icono_app.py: los dados del logo en vectorial. -->\n'
    '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
    '    android:width="240dp" android:height="240dp"\n'
    f'    android:viewportWidth="{V}" android:viewportHeight="{V}">\n'
    + ''.join(f'    <path android:fillColor="{c}" android:pathData="{"".join(d)}" />\n'
              for c, d in paths.items())
    + '</vector>\n'
)
(RES / 'drawable').mkdir(exist_ok=True)
(RES / 'drawable/splash_logo.xml').write_text(vector)

# El logo dentro del juego (Acerca de).
logo.save(ROOT / 'assets/images/logo.png')
print('Icono generado en', RES)
