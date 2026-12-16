"""Efectos grabados con licencia abierta, preparados para Bakuto.

Descarga los paquetes originales en build/sonidos/, recorta, normaliza a -1 dB
de pico y convierte a OGG mono en assets/audio/libres/. Los créditos y las
licencias están en CREDITS.md y en assets/audio/libres/LICENCIAS.md.

Fuentes:
  - Kenney (kenney.nl), CC0 1.0: Interface Sounds, Impact Sounds y RPG Audio.
  - "Oculus Audio Pack 01" de Oculus VR, LLC, CC BY 4.0, tal como lo publica
    facebookincubator/Meta-open-sound (renombrado a UCS, vistas previas OGG).

Uso: python3 -I tool/sonidos_libres.py  (necesita git, curl, numpy y ffmpeg)
"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / 'build/sonidos'
OUT = ROOT / 'assets/audio/libres'
SR = 44100

KENNEY_PACKS = 'https://github.com/mge372585-png/kenney-audio-packs'
KENNEY_RPG = 'https://github.com/Boyquotes/kenney-rpg-audio-for-godot'
OCULUS = ('https://raw.githubusercontent.com/facebookincubator/Meta-open-sound/'
          'main/corpora/oculus-audio-pack/ogg/')

# destino: (origen, desde s, duración s o None, fundido final s)
OCULUS_FILES = {
    'premio': ('MUSCStngr_VictoryMallet_OS_01', 0, 2.4, 0.6),
    'premio-gordo': ('MUSCStngr_VictoryOrchestral_OS_01', 0, None, 0.3),
    'monedas': ('OBJCoin_CoinsUI_LOOP_01', 0, 1.6, 0.5),
    'logro': ('MUSCStngr_LevelUpMallet_OS_01', 0, None, 0.3),
    'rango': ('MUSCStngr_LevelUpOrchestral_OS_01', 0, None, 0.3),
    'palanca-1': ('MECHLvr_LeverPull_OS_05', 0, None, 0.1),
    'palanca-2': ('MECHLvr_LeverPull_OS_06', 0, None, 0.1),
    'turno': ('UIAlert_Notification_OS_05', 0, None, 0.05),
}
KENNEY_FILES = {
    'rascar-1': ('interface-sounds', 'scratch_001'),
    'rascar-2': ('interface-sounds', 'scratch_002'),
    'rascar-3': ('interface-sounds', 'scratch_003'),
    'rodillo-para-1': ('impact-sounds', 'impactGeneric_light_000'),
    'rodillo-para-2': ('impact-sounds', 'impactGeneric_light_001'),
    'rodillo-para-3': ('impact-sounds', 'impactGeneric_light_002'),
    'cubilete-1': ('impact-sounds', 'impactWood_medium_000'),
    'cubilete-2': ('impact-sounds', 'impactWood_medium_001'),
    'puerta-1': ('rpg', 'cloth_1'),
    'puerta-2': ('rpg', 'cloth_2'),
}


def fetch():
    SRC.mkdir(parents=True, exist_ok=True)
    packs = SRC / 'kenney-audio-packs'
    if not packs.exists():
        subprocess.run(['git', 'clone', '-q', '--depth', '1', KENNEY_PACKS, packs],
                       check=True)
        for z in packs.glob('*.zip'):
            subprocess.run(['unzip', '-q', '-o', z, '-d', packs / z.stem], check=True)
    rpg = SRC / 'kenney-rpg'
    if not rpg.exists():
        subprocess.run(['git', 'clone', '-q', '--depth', '1', KENNEY_RPG, rpg],
                       check=True)
    oc = SRC / 'oculus'
    oc.mkdir(exist_ok=True)
    for name, *_ in OCULUS_FILES.values():
        f = oc / f'{name}.ogg'
        if not f.exists():
            subprocess.run(['curl', '-sfL', OCULUS + f.name, '-o', f], check=True)


def kenney_path(pack, name):
    if pack == 'rpg':
        return SRC / 'kenney-rpg/addons/kenney rpg audio' / f'{name}.ogg'
    return SRC / f'kenney-audio-packs/kenney_{pack}/Audio/{name}.ogg'


def load(path):
    """Decodifica a mono float a 44,1 kHz con ffmpeg."""
    raw = subprocess.run(
        ['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR),
         '-f', 'f32le', '-'], check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def trim_silence(x, floor=0.003):
    loud = np.nonzero(np.abs(x) > floor)[0]
    if len(loud) == 0:
        return x
    return x[max(0, loud[0] - 32):loud[-1] + 1]


def save(name, x, peak=0.89):
    x = x / max(1e-9, np.max(np.abs(x))) * peak
    pcm = (np.clip(x, -1, 1) * 32767).astype('<i2')
    with tempfile.NamedTemporaryFile(suffix='.wav') as tmp:
        with wave.open(tmp.name, 'wb') as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', tmp.name,
                        '-c:a', 'libvorbis', '-q:a', '4', OUT / f'{name}.ogg'],
                       check=True)
    print(f'{name}.ogg  {len(x) / SR:.2f} s')


def fade(x, secs):
    n = min(len(x), int(secs * SR))
    if n:
        x = x.copy()
        x[-n:] *= np.linspace(1, 0, n) ** 2
    return x


def rodillos(ticks):
    """Bucle de 0,6 s: 12 clics reales de Kenney (un símbolo que pasa cada
    50 ms) sobre un zumbido grave muy suave; el final casa con el principio."""
    dur = 0.6
    n = int(dur * SR)
    t = np.arange(n) / SR
    buf = np.sin(2 * np.pi * 100 * t) * 0.04 + np.sin(2 * np.pi * 200 * t) * 0.015
    rng = np.random.default_rng(7)
    for k in range(12):
        tick = ticks[k % len(ticks)] * (0.75 + 0.25 * rng.random())
        at = int(k * n / 12)
        end = min(n, at + len(tick))
        buf[at:end] += tick[:end - at]
    return buf


if __name__ == '__main__':
    fetch()
    OUT.mkdir(parents=True, exist_ok=True)
    for dest, (name, start, dur, fd) in OCULUS_FILES.items():
        x = trim_silence(load(SRC / 'oculus' / f'{name}.ogg'))
        x = x[int(start * SR):]
        if dur:
            x = x[:int(dur * SR)]
        save(dest, fade(x, fd))
    for dest, (pack, name) in KENNEY_FILES.items():
        save(dest, trim_silence(load(kenney_path(pack, name))))
    ticks = [trim_silence(load(kenney_path('interface-sounds', f'tick_00{i}')))
             for i in (1, 2, 4)]
    save('rodillos', rodillos(ticks), peak=0.6)
