"""Efectos de sonido propios de Bakuto, sintetizados (sin muestras de terceros).

Genera en assets/audio/efectos/ (OGG Vorbis, mono, 32 kHz):
  ruleta-giro      la bola rodando por la pista (3,4 s, lo que tarda en caer)
                   y sus botes al entrar en la casilla
  bola-1..3        bola de keno que sale
  acierto          campanita de acierto (keno)
  repartir-1..2    carta que sale del sabot (baccarat)
  rodillos         bucle de los rodillos girando: zumbido del motor y el
                   tictac de los símbolos al pasar (tragaperras)
  tragaperras-premio  campanillas de la máquina al ganar (tragaperras)
  rascar-1..3      moneda que rasca el cartón: ruido grave y granulado, sin
                   agudos (rasca y gana)

Los demás efectos son grabaciones con licencia abierta (tool/sonidos_libres.py).

Uso: python3 -I tool/efectos.py  (necesita numpy y ffmpeg)
"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets/audio/efectos'
SR = 32000
rng = np.random.default_rng(2026)

# Escala miyako-bushi (la de la música): re mi♭ sol la si♭.
SCALE = [0, 1, 5, 7, 8]


def note(degree, octave=5):
    o, d = divmod(degree, len(SCALE))
    return 62 + 12 * (octave - 4 + o) + SCALE[d]


def freq(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def t_(dur):
    return np.arange(int(dur * SR)) / SR


def lowpass(x, k):
    """Paso bajo de un polo (k cerca de 1 = más grave)."""
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = k * acc + (1 - k) * v
        y[i] = acc
    return y


def highpass(x, k):
    return x - lowpass(x, k)


def click(dur=0.012, tone=3200, decay=420):
    t = t_(dur)
    return (np.sin(2 * np.pi * tone * t) * 0.6 + rng.uniform(-1, 1, len(t)) * 0.5) * np.exp(-t * decay)




def bell(f, dur, decay=3.0):
    t = t_(dur)
    partials = [(1, 1.0), (2.76, 0.45), (5.4, 0.25), (8.93, 0.12)]
    s = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * decay * (1 + r / 3)) for r, a in partials)
    return s * np.minimum(1, t / 0.002)


def place(buf, sig, at, gain=1.0):
    i = int(at * SR)
    j = min(len(buf), i + len(sig))
    buf[i:j] += sig[: j - i] * gain


def save(name, x, peak=0.85):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    fade = min(len(x), int(0.004 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)
    pcm = (x * 32767).astype(np.int16)
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix='.wav') as tmp:
        with wave.open(tmp.name, 'wb') as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        subprocess.run(
            ['ffmpeg', '-loglevel', 'error', '-y', '-i', tmp.name,
             '-c:a', 'libvorbis', '-q:a', '4', str(OUT / f'{name}.ogg')],
            check=True,
        )
    print(f'{name}.ogg  {len(x) / SR:.2f} s')


# --- Ruleta ------------------------------------------------------------------
def ruleta_giro():
    dur = 3.4 + 0.6
    buf = np.zeros(int(dur * SR))
    t = t_(3.4)
    # Rodadura: ruido grave que pierde fuerza y velocidad.
    roll = lowpass(rng.uniform(-1, 1, len(t)), 0.97)
    speed = 1 - t / 3.4
    wobble = 0.75 + 0.25 * np.sin(2 * np.pi * (9 * t - 2.5 * t * t))
    place(buf, roll * (0.25 + 0.75 * speed) * wobble, 0, 0.9)
    # La bola pasa por los separadores: clics cada vez más espaciados.
    at = 0.05
    while at < 2.7:
        rate = 26 * (1 - at / 3.0) ** 1.6 + 3
        place(buf, click(0.01, 2600 + rng.uniform(-300, 300), 500), at, 0.18 * (1 - at / 3.4) + 0.05)
        at += 1 / rate
    # Botes al caer en la casilla y asentarse.
    for k, (gap, g) in enumerate([(2.78, 0.9), (2.98, 0.7), (3.12, 0.55), (3.22, 0.4), (3.29, 0.3), (3.34, 0.2)]):
        place(buf, click(0.03, 1800 - k * 120, 160), gap, g)
    return buf






# --- Tragaperras ---------------------------------------------------------------
def rodillos():
    """Bucle exacto de 1 s: 20 símbolos por segundo y el motor de fondo."""
    n = SR
    r = np.random.default_rng(7)
    # Zumbido: ruido grave hecho cíclico (el final funde con el principio).
    extra = int(0.1 * SR)
    hum = lowpass(r.uniform(-1, 1, n + extra), 0.93)
    fade = np.linspace(0, 1, extra)
    hum[:extra] = hum[:extra] * fade + hum[n:] * (1 - fade)
    hum = hum[:n]
    t = t_(1.0)
    motor = 0.35 * np.sin(2 * np.pi * 95 * t) + 0.15 * np.sin(2 * np.pi * 190 * t)
    buf = (hum * 1.6 + motor * 0.25) * (0.8 + 0.2 * np.sin(2 * np.pi * 20 * t))
    # Tictac suave de plástico: grave y corto, con algo de variación.
    for k in range(20):
        tick = click(0.012, 900 + r.uniform(-80, 80), 650)
        tick = np.concatenate([tick, np.zeros(1)])
        at = int(k * SR / 20)
        j = min(n, at + len(tick))
        buf[at:j] += tick[: j - at] * (0.55 + r.uniform(-0.08, 0.08))
    return buf


def tragaperras_premio():
    """Campanillas que suben y repican, como la máquina al pagar."""
    buf = np.zeros(int(1.5 * SR))
    seq = [7, 9, 10, 12, 10, 12, 14, 12, 14]
    for k, d in enumerate(seq):
        place(buf, bell(freq(note(d, 4)), 0.5, 7), k * 0.085, 0.7)
    place(buf, bell(freq(note(15, 4)), 0.8, 3.5), len(seq) * 0.085, 0.9)
    place(buf, bell(freq(note(12, 4)), 0.8, 3.5), len(seq) * 0.085, 0.5)
    return buf


# --- Rasca y gana -----------------------------------------------------------------
def rascar(seed):
    """Moneda sobre el cartón: granos graves, sin pitidos agudos."""
    r = np.random.default_rng(100 + seed)
    dur = 0.16
    t = t_(dur)
    noise = lowpass(r.uniform(-1, 1, len(t)), 0.82)  # corta por encima de ~1 kHz
    noise = highpass(noise, 0.97)  # y sin retumbo
    grains = np.zeros(len(t))
    at = 0.0
    while at < dur:
        g = np.hanning(int(r.uniform(0.006, 0.014) * SR))
        place(grains, g * r.uniform(0.4, 1.0), at, 1.0)
        at += r.uniform(0.008, 0.02)
    env = np.sin(np.pi * t / dur) ** 0.6
    # Paso bajo doble después de los granos: nada de chillidos.
    return lowpass(lowpass(noise * grains * env, 0.8), 0.8)


# --- Keno y baccarat ---------------------------------------------------------------
def bola(pitch):
    t = t_(0.14)
    f = pitch * np.exp(-t * 6)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 30)
    place(s, click(0.01, 2200, 600), 0, 0.3)
    return s


def acierto():
    buf = np.zeros(int(0.7 * SR))
    place(buf, bell(freq(note(7, 6)), 0.7, 5), 0, 0.8)
    place(buf, bell(freq(note(10, 6)), 0.6, 6), 0.06, 0.5)
    return buf








def repartir(seed):
    r = np.random.default_rng(seed)
    t = t_(0.12)
    swish = highpass(r.uniform(-1, 1, len(t)), 0.85) * np.sin(np.pi * t / 0.12) ** 2
    buf = np.concatenate([swish * 0.7, np.zeros(int(0.05 * SR))])
    place(buf, click(0.015, 700, 300), 0.1, 0.5)
    return buf




if __name__ == '__main__':
    save('rodillos', rodillos(), peak=0.6)
    save('tragaperras-premio', tragaperras_premio(), peak=0.75)
    for i in range(1, 4):
        save(f'rascar-{i}', rascar(i), peak=0.45)
    save('ruleta-giro', ruleta_giro())
    for i, p in enumerate([520, 600, 680], 1):
        save(f'bola-{i}', bola(p), peak=0.7)
    save('acierto', acierto(), peak=0.7)
    for i in range(1, 3):
        save(f'repartir-{i}', repartir(i), peak=0.6)
