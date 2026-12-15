"""SVG del README: banner animado, separador y paleta.

Todo el texto se convierte en trazos con fontTools (Silkscreen y DotGothic16,
las fuentes del juego), así se ve igual en cualquier sistema. Solo CSS dentro
del SVG: funciona en <img> de GitHub y respeta prefers-reduced-motion.

Uso (desde la raíz del repo):
  python3 -I docs/readme/herramientas/logo.py
  python3 -I docs/readme/herramientas/svgs.py
"""
import base64
import random
from pathlib import Path
from xml.dom import minidom

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'docs/readme'
SILK = TTFont(ROOT / 'assets/fonts/Silkscreen-Regular.ttf')
DOT = TTFont(ROOT / 'assets/fonts/DotGothic16-Regular.ttf')

# Paleta del juego (lib/core/pixel.dart)
NIGHT, NIGHT_BLUE, DUSK = '#0B0A14', '#161530', '#26234A'
WOOD_DARK, WOOD = '#2A1A17', '#4A2C22'
FELT = '#17563F'
LANTERN, LANTERN_GLOW = '#C8283A', '#FF6B4A'
PINK, CYAN = '#FF4FA3', '#4FE3FF'
GOLD_DARK, GOLD, GOLD_LIGHT = '#8A5A12', '#E8B23A', '#FFE08A'
PAPER, GREY = '#F2E6CF', '#A8A4C0'

REDUCED = '@media (prefers-reduced-motion: reduce){*{animation:none!important}}'


def text_path(font, text, size, x, y, spacing=0.0):
    """Devuelve (d, ancho) del texto como trazo, con la línea base en y."""
    upm = font['head'].unitsPerEm
    scale = size / upm
    cmap = font.getBestCmap()
    gs = font.getGlyphSet()
    hmtx = font['hmtx']
    pen = SVGPathPen(gs)
    cx = x
    for ch in text:
        name = cmap.get(ord(ch))
        if name is None:
            raise ValueError(f'La fuente no tiene {ch!r}')
        tp = TransformPen(pen, (scale, 0, 0, -scale, cx, y))
        gs[name].draw(tp)
        cx += hmtx[name][0] * scale + spacing
    width = cx - x - (spacing if text else 0)
    return pen.getCommands(), width


def width_of(font, text, size, spacing=0.0):
    return text_path(font, text, size, 0, 0, spacing)[1]


def save(name, svg):
    minidom.parseString(svg)  # falla si el XML no es válido
    (OUT / name).write_text(svg)
    print(f'{name}: {len(svg.encode()) // 1024} KB')


def coin_rects(s):
    """Ficha dorada pixel de 7×7 (como Px.coin del juego), escala s."""
    px = [
        (2, 0, 3, 1, GOLD_DARK), (1, 1, 5, 5, GOLD), (0, 2, 7, 3, GOLD),
        (2, 6, 3, 1, GOLD_DARK), (2, 2, 2, 2, GOLD_LIGHT), (3, 3, 1, 1, GOLD_DARK),
    ]
    return ''.join(
        f'<rect x="{x * s}" y="{y * s}" width="{w * s}" height="{h * s}" fill="{c}"/>'
        for x, y, w, h, c in px
    )


# ---------------------------------------------------------------- banner
def banner():
    W, H = 1200, 360
    rnd = random.Random(8)
    logo64 = base64.b64encode((OUT / 'logo.png').read_bytes()).decode()

    title = 'BAKUTO'
    t_size, t_sp = 120, 6
    tx, ty = 352, 178
    t_d, t_w = text_path(SILK, title, t_size, tx, ty, t_sp)

    lema = 'EL GARITO NOCTURNO DE PIXEL ART'
    l_size = 24
    l_d, l_w = text_path(SILK, lema, l_size, tx + 4, ty + 46, 1)
    lema2 = 'CASINO SIMULADO · SIN DINERO REAL'
    l2_d, _ = text_path(SILK, lema2, 16, tx + 4, ty + 76, 1)

    kanji_d, k_w = text_path(DOT, '博徒', 64, 0, 0)

    # Etiquetas en "pastillas"
    tags = [('ANDROID', CYAN), ('PIXEL ART', PINK), ('SIN DINERO REAL', GOLD),
            ('+18', LANTERN_GLOW), ('EN DESARROLLO', GREY)]
    pills, px_ = [], tx + 4
    for label, color in tags:
        tw = width_of(SILK, label, 16, 1)
        d, _ = text_path(SILK, label, 16, px_ + 12, ty + 128, 1)
        pills.append(
            f'<rect x="{px_}" y="{ty + 108}" width="{tw + 24:.0f}" height="28" rx="4" '
            f'fill="{NIGHT}" fill-opacity=".55" stroke="{color}" stroke-width="2"/>'
            f'<path d="{d}" fill="{color}"/>'
        )
        px_ += tw + 24 + 10

    stars = ''.join(
        f'<rect class="tw" style="animation-delay:-{rnd.random() * 4:.2f}s" '
        f'x="{rnd.randrange(0, W)}" y="{rnd.randrange(0, 230)}" '
        f'width="{s}" height="{s}" fill="{GREY}"/>'
        for s in [3] * 34 + [6] * 6
    )
    coins = ''.join(
        f'<g class="coin" style="animation-delay:-{i * 1.7:.1f}s;animation-duration:{9 + i % 3}s">'
        f'<use href="#coin" x="{x}" y="-30"/></g>'
        for i, x in enumerate([40, 300, 980, 1130, 700, 520])
    )
    floor = ''.join(
        f'<rect x="0" y="{y}" width="{W}" height="2" fill="{WOOD}"/>'
        for y in range(288, H, 16)
    )

    kx, ky = 1000, 70  # cartel de neón con el kanji
    kanji_box = (
        f'<g class="neon"><rect x="{kx}" y="{ky}" width="152" height="104" fill="{NIGHT}"/>'
        f'<rect x="{kx + 5}" y="{ky + 5}" width="142" height="94" fill="none" stroke="{PINK}" stroke-width="3"/>'
        f'<path transform="translate({kx + 76 - k_w / 2:.1f} {ky + 76})" d="{kanji_d}" fill="{PINK}"/></g>'
    )

    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="Bakuto: el garito nocturno de pixel art. Casino simulado, sin dinero real.">
<title>Bakuto</title>
<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
<stop offset="0" stop-color="{NIGHT}"/><stop offset=".55" stop-color="{NIGHT_BLUE}"/><stop offset=".8" stop-color="{DUSK}"/>
</linearGradient>
<linearGradient id="tg" x1="0" y1="0" x2="1" y2="0">
<stop offset="0" stop-color="{PINK}"/><stop offset=".5" stop-color="{GOLD}"/><stop offset="1" stop-color="{CYAN}"/>
</linearGradient>
<linearGradient id="sheen" x1="0" y1="0" x2="1" y2="0">
<stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".5" stop-color="#fff" stop-opacity=".85"/><stop offset="1" stop-color="#fff" stop-opacity="0"/>
</linearGradient>
<radialGradient id="glow"><stop offset="0" stop-color="{LANTERN_GLOW}" stop-opacity=".55"/><stop offset="1" stop-color="{LANTERN_GLOW}" stop-opacity="0"/></radialGradient>
<clipPath id="tclip"><path d="{t_d}"/></clipPath>
<clipPath id="frame"><rect width="{W}" height="{H}" rx="24"/></clipPath>
<symbol id="coin" viewBox="0 0 21 21" width="21" height="21">{coin_rects(3)}</symbol>
</defs>
<style>
.tw{{animation:tw 4s steps(2,end) infinite}}
@keyframes tw{{0%,60%{{opacity:1}}61%,100%{{opacity:.15}}}}
.glow{{transform-box:fill-box;transform-origin:center;animation:pulse 3.2s ease-in-out infinite}}
@keyframes pulse{{0%,100%{{opacity:.55;transform:scale(.92)}}50%{{opacity:1;transform:scale(1.06)}}}}
.sheen{{animation:sheen 5s ease-in-out infinite}}
@keyframes sheen{{0%{{transform:translateX(-260px)}}55%,100%{{transform:translateX({t_w + 120:.0f}px)}}}}
.coin{{animation:fall 10s linear infinite;opacity:0}}
@keyframes fall{{0%{{transform:translateY(0);opacity:0}}10%{{opacity:.85}}80%{{opacity:.85}}100%{{transform:translateY(400px);opacity:0}}}}
.neon{{animation:neon 6s steps(1,end) infinite}}
@keyframes neon{{0%,46%,50%,100%{{opacity:1}}47%,49%{{opacity:.35}}}}
.sway{{animation:bob 3.2s steps(4,end) infinite}}
@keyframes bob{{0%,100%{{transform:translateY(0)}}50%{{transform:translateY(-6px)}}}}
{REDUCED}
</style>
<g clip-path="url(#frame)">
<rect width="{W}" height="{H}" fill="url(#sky)"/>
<rect y="272" width="{W}" height="{H - 272}" fill="{WOOD_DARK}"/>
{floor}
{stars}
{coins}
<circle class="glow" cx="182" cy="168" r="150" fill="url(#glow)"/>
<g class="sway"><image x="70" y="56" width="224" height="224" href="data:image/png;base64,{logo64}" xlink:href="data:image/png;base64,{logo64}" style="image-rendering:pixelated"/></g>
<path d="{t_d}" fill="url(#tg)"/>
<g clip-path="url(#tclip)"><g transform="skewX(-20)"><rect class="sheen" x="{tx + 60}" y="{ty - 100}" width="160" height="110" fill="url(#sheen)"/></g></g>
<path d="{l_d}" fill="{PAPER}"/>
<path d="{l2_d}" fill="{GREY}"/>
{''.join(pills)}
{kanji_box}
</g>
</svg>
'''
    save('banner.svg', svg)
    print(f'  título {t_w:.0f} px, lema {l_w:.0f} px, etiquetas hasta x={px_:.0f}')


# ------------------------------------------------------------- separador
def separador():
    W, H = 1200, 24
    dots = ''.join(
        f'<rect x="{x}" y="10" width="4" height="4" fill="url(#sg)"/>' for x in range(0, W, 8)
    )
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="presentation">
<defs>
<linearGradient id="sg" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="{W}" y2="0">
<stop offset="0" stop-color="{PINK}" stop-opacity="0"/><stop offset=".2" stop-color="{PINK}"/><stop offset=".5" stop-color="{GOLD}"/><stop offset=".8" stop-color="{CYAN}"/><stop offset="1" stop-color="{CYAN}" stop-opacity="0"/>
</linearGradient>
<radialGradient id="gl"><stop offset="0" stop-color="#fff" stop-opacity=".9"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
<symbol id="coin" viewBox="0 0 21 21" width="21" height="21">{coin_rects(3)}</symbol>
</defs>
<style>
.g{{animation:run 6s linear infinite}}
@keyframes run{{0%{{transform:translateX(-80px)}}100%{{transform:translateX({W + 80}px)}}}}
.c{{transform-box:fill-box;transform-origin:center;animation:spin 2.4s steps(4,end) infinite}}
@keyframes spin{{0%{{transform:scaleX(1)}}50%{{transform:scaleX(.2)}}100%{{transform:scaleX(1)}}}}
{REDUCED}
</style>
{dots}
<ellipse class="g" cx="0" cy="12" rx="60" ry="10" fill="url(#gl)"/>
<rect x="{W / 2 - 18}" y="0" width="36" height="24" fill="{NIGHT}" fill-opacity="0"/>
<g class="c"><use href="#coin" x="{W / 2 - 10.5}" y="1.5"/></g>
</svg>
'''
    save('separador.svg', svg)


# ---------------------------------------------------------------- paleta
def paleta():
    colores = [
        ('NOCHE', NIGHT), ('FAROLILLO', LANTERN), ('NEÓN ROSA', PINK), ('NEÓN CIAN', CYAN),
        ('ORO', GOLD), ('PAPEL', PAPER), ('TAPETE', FELT), ('MADERA', WOOD),
    ]
    W, H = 1200, 200
    sw, gap = 128, 16
    x0 = (W - (len(colores) * sw + (len(colores) - 1) * gap)) / 2
    parts = []
    for i, (name, hexc) in enumerate(colores):
        x = x0 + i * (sw + gap)
        parts.append(
            f'<rect x="{x:.0f}" y="24" width="{sw}" height="{sw - 32}" rx="6" fill="{hexc}" '
            f'stroke="{GREY}" stroke-opacity=".5" stroke-width="2"/>'
        )
        nd, nw = text_path(SILK, name, 16, 0, 0, 1)
        parts.append(f'<path transform="translate({x + sw / 2 - nw / 2:.1f} 146)" d="{nd}" fill="{PAPER}"/>')
        hd, hw = text_path(SILK, hexc, 16, 0, 0, 1)
        parts.append(f'<path transform="translate({x + sw / 2 - hw / 2:.1f} 172)" d="{hd}" fill="{GREY}"/>')
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="Paleta de colores de Bakuto">
<title>Paleta de Bakuto</title>
<rect width="{W}" height="{H}" rx="16" fill="{NIGHT}"/>
{''.join(parts)}
</svg>
'''
    save('paleta.svg', svg)


if __name__ == '__main__':
    banner()
    separador()
    paleta()
