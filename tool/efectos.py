"""Efectos de sonido propios de Bakuto, sintetizados (sin muestras de terceros).

Genera en assets/audio/efectos/ (OGG Vorbis, mono, 32 kHz):
  ruleta-giro      la bola rodando por la pista (3,4 s, lo que tarda en caer)
                   y sus botes al entrar en la casilla
  rodillos         zumbido mecánico de los rodillos en bucle (sin cortes)
  rodillo-para     golpe seco de un rodillo al parar
  premio           arpegio corto de koto (premio normal)
  premio-gordo     fanfarria con campanillas (premio grande)
  bola-1..3        bola de keno que sale
  acierto          campanita de acierto (keno)
  rascar-1..3      rascar el boleto con la uña
  turno            aviso suave: te toca (hold'em)
  cubilete         golpe del cubilete contra el tapete
  repartir-1..2    carta que sale del sabot (baccarat)
  puerta           tocar una mesa del vestíbulo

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


def koto(f, dur, bright=0.4985):
    n = int(dur * SR)
    period = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, period)
    out = np.empty(n)
    for i in range(n):
        out[i] = buf[i % period]
        buf[i % period] = bright * (buf[i % period] + buf[(i + 1) % period])
    return out * np.minimum(1, np.arange(n) / (0.003 * SR))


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
    """Bucle de 0,6 s: zumbido con traqueteo; el principio y el final casan."""
    dur = 0.6
    t = t_(dur)
    hum = np.sin(2 * np.pi * 110 * t) * 0.3 + np.sin(2 * np.pi * 220 * t) * 0.12
    buzz = lowpass(rng.uniform(-1, 1, len(t)), 0.9) * 0.5
    buf = hum + buzz
    # 12 clics por bucle (un símbolo que pasa), periodo exacto.
    for k in range(12):
        place(buf, click(0.008, 1500, 700), k * dur / 12, 0.35)
    return buf


def rodillo_para():
    buf = np.zeros(int(0.25 * SR))
    t = t_(0.25)
    thump = np.sin(2 * np.pi * (140 * np.exp(-t * 12)) * t) * np.exp(-t * 22)
    place(buf, thump, 0, 1.0)
    place(buf, click(0.04, 900, 90), 0, 0.6)
    return buf


# --- Premios ---------------------------------------------------------------------
def premio():
    buf = np.zeros(int(1.4 * SR))
    for k, d in enumerate([0, 2, 3, 5]):
        place(buf, koto(freq(note(d)), 1.0), k * 0.085, 0.8)
    place(buf, bell(freq(note(5, 6)), 1.0, 4), 0.34, 0.25)
    return buf


def premio_gordo():
    buf = np.zeros(int(2.6 * SR))
    seq = [0, 2, 3, 5, 7, 8, 10]
    for k, d in enumerate(seq):
        place(buf, koto(freq(note(d)), 1.3), k * 0.07, 0.75)
    for d in [5, 7, 10]:
        place(buf, koto(freq(note(d, 4)), 1.8, 0.4992), 0.5, 0.55)
    for k in range(10):
        place(buf, bell(freq(note(10 + (k % 3), 6)), 0.9, 5), 0.5 + k * 0.11, 0.18)
    return buf


# --- Keno, rasca, hold'em, chō-han, baccarat, vestíbulo -----------------------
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


def rascar(seed):
    r = np.random.default_rng(seed)
    dur = 0.16 + r.uniform(0, 0.06)
    t = t_(dur)
    noise = highpass(r.uniform(-1, 1, len(t)), 0.6)
    grain = 0.6 + 0.4 * np.sign(np.sin(2 * np.pi * (70 + r.uniform(-10, 10)) * t))
    env = np.sin(np.pi * t / dur) ** 0.7
    return noise * grain * env


def turno():
    buf = np.zeros(int(0.8 * SR))
    place(buf, bell(freq(note(3, 5)), 0.7, 4), 0, 0.6)
    place(buf, bell(freq(note(5, 5)), 0.7, 4), 0.11, 0.6)
    return buf


def cubilete():
    t = t_(0.35)
    thud = np.sin(2 * np.pi * (95 * np.exp(-t * 6)) * t) * np.exp(-t * 16)
    knock = lowpass(rng.uniform(-1, 1, len(t)), 0.8) * np.exp(-t * 40)
    buf = thud + knock * 0.6
    place(buf, click(0.02, 1300, 200), 0.03, 0.3)
    place(buf, click(0.02, 1500, 220), 0.07, 0.2)
    return buf


def repartir(seed):
    r = np.random.default_rng(seed)
    t = t_(0.12)
    swish = highpass(r.uniform(-1, 1, len(t)), 0.85) * np.sin(np.pi * t / 0.12) ** 2
    buf = np.concatenate([swish * 0.7, np.zeros(int(0.05 * SR))])
    place(buf, click(0.015, 700, 300), 0.1, 0.5)
    return buf


def puerta():
    buf = np.zeros(int(0.5 * SR))
    place(buf, koto(freq(note(5, 4)), 0.5), 0, 0.7)
    place(buf, koto(freq(note(8, 4)), 0.45), 0.05, 0.6)
    return buf


if __name__ == '__main__':
    save('ruleta-giro', ruleta_giro())
    save('rodillos', rodillos(), peak=0.6)
    save('rodillo-para', rodillo_para())
    save('premio', premio())
    save('premio-gordo', premio_gordo())
    for i, p in enumerate([520, 600, 680], 1):
        save(f'bola-{i}', bola(p), peak=0.7)
    save('acierto', acierto(), peak=0.7)
    for i in range(1, 4):
        save(f'rascar-{i}', rascar(i), peak=0.6)
    save('turno', turno(), peak=0.6)
    save('cubilete', cubilete())
    for i in range(1, 3):
        save(f'repartir-{i}', repartir(i), peak=0.6)
    save('puerta', puerta(), peak=0.6)
