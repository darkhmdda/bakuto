"""Convierte las composiciones a WebP comprimido en docs/readme/."""
from pathlib import Path

from PIL import Image

root = Path(__file__).resolve().parents[3]
for name in ('vitrina', 'mesas', 'nitidez'):
    src = root / 'build/readme' / f'{name}.png'
    dst = root / 'docs/readme' / f'{name}.webp'
    Image.open(src).convert('RGB').save(dst, 'WEBP', quality=82, method=6)
    print(f'{dst.name}: {dst.stat().st_size // 1024} KB')
