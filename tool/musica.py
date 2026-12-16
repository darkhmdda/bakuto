"""Música de fondo de Bakuto: composición propia, sintetizada aquí mismo.

Un bucle tranquilo de garito nocturno en la escala japonesa miyako-bushi
(re, mi♭, sol, la, si♭): koto pulsado (Karplus-Strong), bajo de triángulo,
un colchón suave y percusión ligera (taiko grave y "hyōshigi" de madera).
Termina con un acorde final que se apaga poco a poco, un respiro de
silencio y vuelve a empezar con una entrada suave: así el bucle no se
siente como un corte.

Uso: python3 -I tool/musica.py  ->  assets/audio/musica/garito.ogg
Necesita numpy y ffmpeg (con libvorbis).
"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets/audio/musica/garito.ogg'

SR = 32000
BPM = 84
BEAT = 60 / BPM
BARS = 16
LENGTH = int(SR * BEAT * 4 * BARS)
rng = np.random.default_rng(1983)

# Escala miyako-bushi sobre re (MIDI): re mi♭ sol la si♭ en varias octavas.
SCALE = [0, 1, 5, 7, 8]


def note(degree, octave=4):
    """Grado de la escala (puede pasar de 5) -> número MIDI."""
    o, d = divmod(degree, len(SCALE))
    return 62 + 12 * (octave - 4 + o) + SCALE[d]


def freq(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


FADE_START = 1.0  # s tras el último compás en que empieza a apagarse
FADE = 4.0        # s que tarda en apagarse
BREATH = 1.0      # s de silencio antes de volver a empezar
FADE_IN = 0.6     # s de entrada suave al principio
TOTAL = LENGTH + int(SR * (FADE_START + FADE + BREATH))
mix = np.zeros(TOTAL + SR * 4)  # margen para colas


def put(signal, start_beat, gain):
    i = int(start_beat * BEAT * SR)
    mix[i:i + len(signal)] += signal * gain


def koto(f, dur):
    """Cuerda pulsada (Karplus-Strong) con un brillo que se apaga."""
    n = int(dur * SR)
    period = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, period)
    out = np.empty(n)
    for i in range(n):
        out[i] = buf[i % period]
        nxt = buf[(i + 1) % period]
        buf[i % period] = 0.4985 * (buf[i % period] + nxt)
    attack = np.minimum(1, np.arange(n) / (0.004 * SR))
    return out * attack


def triangle(f, dur, decay=1.5):
    t = np.arange(int(dur * SR)) / SR
    wave_ = 2 * np.abs(2 * ((t * f) % 1) - 1) - 1
    env = np.exp(-t * decay) * np.minimum(1, t / 0.01)
    rel = np.minimum(1, (dur - t) / 0.05)
    return wave_ * env * rel


def pad(freqs, dur):
    t = np.arange(int(dur * SR)) / SR
    s = sum(np.sin(2 * np.pi * f * t + 0.3 * np.sin(2 * np.pi * 0.2 * t))
            for f in freqs)
    env = np.minimum(1, t / 1.2) * np.minimum(1, (dur - t) / 1.2)
    return s * env / len(freqs)


def taiko(dur=0.5):
    t = np.arange(int(dur * SR)) / SR
    f = 70 * np.exp(-t * 6) + 45
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)


def wood(dur=0.08):
    t = np.arange(int(dur * SR)) / SR
    return (np.sin(2 * np.pi * 1450 * t) + 0.5 * np.sin(2 * np.pi * 2900 * t)) \
        * np.exp(-t * 60)


def hat(dur=0.05):
    t = np.arange(int(dur * SR)) / SR
    noise = rng.uniform(-1, 1, len(t))
    noise = np.diff(noise, prepend=0)  # agudo
    return noise * np.exp(-t * 90)


# --- Melodía: (compás, tiempo, grado, duración en tiempos) -------------------
# Frase A (compases 0-3), A' (4-7), B (8-11), A'' (12-15).
A = [(0, 0, 5, 1.5), (0, 1.5, 6, 0.5), (0, 2, 7, 2),
     (1, 0, 6, 1), (1, 1, 5, 1), (1, 2, 3, 2),
     (2, 0, 4, 1), (2, 1, 3, 0.5), (2, 1.5, 2, 0.5), (2, 2, 1, 1), (2, 3, 2, 1),
     (3, 0, 0, 4)]
A2 = [(0, 0, 5, 1.5), (0, 1.5, 6, 0.5), (0, 2, 7, 1), (0, 3, 9, 1),
      (1, 0, 8, 1.5), (1, 1.5, 7, 0.5), (1, 2, 6, 2),
      (2, 0, 7, 1), (2, 1, 6, 1), (2, 2, 5, 1), (2, 3, 3, 1),
      (3, 0, 4, 3), (3, 3, 3, 1)]
B = [(0, 0, 8, 2), (0, 2, 7, 1), (0, 3, 8, 1),
     (1, 0, 10, 3), (1, 3, 9, 1),
     (2, 0, 8, 1), (2, 1, 7, 1), (2, 2, 6, 0.5), (2, 2.5, 7, 0.5), (2, 3, 5, 1),
     (3, 0, 6, 2), (3, 2, 4, 2)]
A3 = [(0, 0, 5, 1.5), (0, 1.5, 6, 0.5), (0, 2, 7, 2),
      (1, 0, 6, 1), (1, 1, 5, 1), (1, 2, 3, 1), (1, 3, 4, 1),
      (2, 0, 3, 1), (2, 1, 2, 1), (2, 2, 1, 1), (2, 3, 2, 1),
      (3, 0, 0, 3), (3, 3, -1, 1)]

for start, phrase in ((0, A), (4, A2), (8, B), (12, A3)):
    for bar, beat, deg, dur in phrase:
        b = (start + bar) * 4 + beat
        f = freq(note(deg, 4))
        put(koto(f, max(1.2, dur * BEAT + 0.6)), b, 0.30)
        if dur >= 2:  # en las notas largas, el eco una octava abajo
            put(koto(f / 2, 1.5), b + 0.5, 0.10)

# --- Bajo y armonía por compás (grado de la raíz) ----------------------------
roots = [0, 0, 3, 0, 0, 3, 4, 0, 3, 4, 3, 2, 0, 0, 3, 0]
for bar, r in enumerate(roots):
    f = freq(note(r, 2))
    for beat, d in ((0, 1.5), (1.5, 0.5), (2, 1), (3, 1)):
        g = 0.22 if beat in (0, 2) else 0.13
        put(triangle(f if beat != 3 else f * 1.5, d * BEAT * 0.95), bar * 4 + beat, g)
    chord = [freq(note(r + k, 3)) for k in (0, 2, 4)]
    put(pad(chord, 4 * BEAT + 1.2), bar * 4, 0.06)

# --- Percusión ---------------------------------------------------------------
for bar in range(BARS):
    put(taiko(), bar * 4, 0.35)
    put(taiko(), bar * 4 + 2.5, 0.18)
    for eighth in range(8):
        put(hat(), bar * 4 + eighth / 2, 0.035 if eighth % 2 else 0.05)
    if bar % 2 == 1:
        put(wood(), bar * 4 + 3.5, 0.12)

# --- Final: la tónica que se queda sonando -----------------------------------
end = BARS * 4
put(koto(freq(note(0, 4)), 5.0), end, 0.22)
put(koto(freq(note(0, 3)), 5.0), end + 0.02, 0.10)
put(koto(freq(note(4, 3)), 4.0), end + 0.5, 0.08)
put(triangle(freq(note(0, 2)), 4.0, decay=0.9), end, 0.15)
put(pad([freq(note(k, 3)) for k in (0, 2, 4)], 5.5), end, 0.07)
put(taiko(0.8), end, 0.20)

song = mix[:TOTAL].copy()
# Un poco de "sala": eco corto y suave (sin dar la vuelta al final).
delay = int(0.18 * SR)
song[delay:] += song[:-delay].copy() * 0.18
# Se apaga despacio (curva suave) y deja un respiro de silencio.
t = np.arange(TOTAL) / SR - (LENGTH / SR + FADE_START)
song *= np.clip(np.cos(np.clip(t / FADE, 0, 1) * np.pi / 2), 0, 1) ** 2
# Entrada suave para que el reinicio no golpee.
n_in = int(FADE_IN * SR)
song[:n_in] *= np.sin(np.linspace(0, np.pi / 2, n_in)) ** 2
song /= np.max(np.abs(song)) * 1.12
loop = song

pcm = (loop * 32767).astype('<i2')
OUT.parent.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory() as tmp:
    wav = Path(tmp) / 'garito.wav'
    with wave.open(str(wav), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(wav),
                    '-c:a', 'libvorbis', '-q:a', '3', str(OUT)], check=True)
print(f'{OUT} ({TOTAL / SR:.1f} s, {OUT.stat().st_size // 1024} KB)')
