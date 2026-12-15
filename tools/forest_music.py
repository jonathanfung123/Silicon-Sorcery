"""Writes music/forest_theme.wav, the forest's peaceful music, made from scratch so it has no
licence to credit: a pad under a slow flute tune and a harp-like pluck, with wind and
distant birds, in D major. It is 64 seconds (16 bars at 60 bpm) and loops without a seam.

    python3 tools/forest_music.py

Needs numpy and scipy (only for writing the track, never for the game).
"""

import wave

import numpy as np
from scipy import signal

SR = 22050
BPM = 60
BEAT = 60 / BPM
BARS = 16
LENGTH = BARS * 4 * BEAT
N = int(LENGTH * SR)
TAIL = int(4 * SR)                     # notes and echoes running past the end wrap round to the start
rng = np.random.default_rng(11)

left = np.zeros(N + TAIL)
right = np.zeros(N + TAIL)


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def put(wave_, start, pan=0.0, gain=1.0):
    """Mixes a mono wave in at `start` seconds; pan runs from -1 (left) to 1 (right)."""
    i = int(start * SR)
    n = min(len(wave_), len(left) - i)
    if n <= 0:
        return
    angle = (pan + 1) * np.pi / 4
    left[i:i + n] += wave_[:n] * gain * np.cos(angle)
    right[i:i + n] += wave_[:n] * gain * np.sin(angle)


def tt(seconds):
    return np.arange(int(seconds * SR)) / SR


def pad(midis, start, length):
    """A soft, slowly swelling chord: each note is a few detuned sines."""
    t = tt(length + 1.6)
    env = np.minimum(1, t / 1.4) * np.minimum(1, np.maximum(0, (length + 1.6 - t) / 1.6))
    mix = np.zeros_like(t)
    for m in midis:
        f = hz(m)
        for detune in (-0.0018, 0, 0.0018):
            mix += np.sin(2 * np.pi * f * (1 + detune) * t + rng.random() * 6.28)
        mix += 0.25 * np.sin(2 * np.pi * 2 * f * t) * 0.5
    mix *= env / (len(midis) * 3)
    put(mix, start, pan=-0.2, gain=0.38)
    put(mix, start, pan=0.2, gain=0.0)


def bass(midi, start, length):
    t = tt(length + 0.8)
    env = np.minimum(1, t / 0.25) * np.exp(-t * 0.35) * np.minimum(1, np.maximum(0, (length + 0.8 - t) / 0.8))
    put(np.sin(2 * np.pi * hz(midi) * t) * env, start, gain=0.1)


def pluck(midi, start, pan, gain=0.16):
    t = tt(2.4)
    f = hz(midi)
    env = np.minimum(1, t / 0.004) * np.exp(-t * 2.6)
    w = np.sin(2 * np.pi * f * t) + 0.45 * np.sin(4 * np.pi * f * t) * np.exp(-t * 5) \
        + 0.2 * np.sin(6 * np.pi * f * t) * np.exp(-t * 9)
    put(w * env, start, pan, gain)


def flute(midi, start, beats):
    length = beats * BEAT
    t = tt(length + 0.35)
    f = hz(midi)
    vib = 0.0045 * np.minimum(1, np.maximum(0, t - 0.35) / 0.6) * np.sin(2 * np.pi * 5.0 * t)
    phase = 2 * np.pi * np.cumsum(f * (1 + vib)) / SR
    tone = np.sin(phase) + 0.14 * np.sin(2 * phase) + 0.05 * np.sin(3 * phase)
    breath = signal.sosfilt(signal.butter(2, [f * 1.6, f * 3.2], "bandpass", fs=SR, output="sos"),
                            rng.standard_normal(len(t))) * 0.35
    env = np.minimum(1, t / 0.09) * np.minimum(1, np.maximum(0, (length + 0.35 - t) / 0.35))
    env *= 0.85 + 0.15 * np.sin(2 * np.pi * 0.9 * t)
    put((tone + breath * np.minimum(1, t / 0.12) * np.exp(-t * 1.5)) * env, start, pan=0.12, gain=0.26)


def chirp(start, pan, f0, f1, dur, gain):
    t = tt(dur)
    sweep = f0 + (f1 - f0) * (t / dur) ** 1.4
    phase = 2 * np.pi * np.cumsum(sweep) / SR
    env = np.sin(np.pi * t / dur) ** 2
    put((np.sin(phase) + 0.2 * np.sin(2 * phase)) * env, start, pan, gain)


# ---- the music ---------------------------------------------------------------------------
# one chord a bar: Dmaj7, Bm7, Gmaj7, Asus4 (resolving to A)
CHORDS = [
    ([50, 57, 61, 66], 38, [62, 66, 69, 73]),
    ([47, 54, 57, 62], 35, [59, 62, 66, 69]),
    ([43, 50, 54, 59, 66], 31, [59, 62, 66, 71]),
    ([45, 52, 57, 62], 33, [57, 61, 64, 69]),
]
ARP = [0, 1, 2, 3, 2, 1, 2, 3]            # which chord tone each eighth note plays

for bar in range(BARS):
    pads, root, tones = CHORDS[bar % 4]
    start = bar * 4 * BEAT
    pad(pads, start, 4 * BEAT)
    bass(root, start, 4 * BEAT)
    for i, which in enumerate(ARP):
        # a gentle harp, which rests every other eighth in the quietest bars
        if bar % 8 in (3, 7) and i % 2:
            continue
        pluck(tones[which], start + i * BEAT / 2, pan=-0.4 + 0.8 * (i / 7), gain=0.13 if i else 0.16)

D5, E5, Fs5, A5, B4, A4, Fs4, D4 = 74, 76, 78, 81, 71, 69, 66, 62
# the tune: (bar, beat in the bar, midi, beats)
TUNE = [
    # first phrase, over Dmaj7 Bm7 Gmaj7 A
    (0, 0, Fs5, 2), (0, 2, E5, 1), (0, 3, D5, 1),
    (1, 0, D5, 1.5), (1, 1.5, B4, 0.5), (1, 2, A4, 2),
    (2, 0, B4, 1), (2, 1, D5, 1), (2, 2, E5, 1), (2, 3, D5, 1),
    (3, 0, A4, 3),
    # second phrase, answering it higher
    (4, 0, A5, 2), (4, 2, Fs5, 1), (4, 3, E5, 1),
    (5, 0, Fs5, 2), (5, 2, D5, 2),
    (6, 0, E5, 1), (6, 1, D5, 1), (6, 2, B4, 2),
    (7, 0, A4, 2),
    # the first again, with a lilt
    (8, 0, Fs5, 1.5), (8, 1.5, A5, 0.5), (8, 2, E5, 1), (8, 3, D5, 1),
    (9, 0, D5, 1.5), (9, 1.5, B4, 0.5), (9, 2, A4, 2),
    (10, 0, B4, 1), (10, 1, D5, 1), (10, 2, E5, 2),
    (11, 0, Fs5, 3),
    # and home
    (12, 0, A5, 1.5), (12, 1.5, Fs5, 0.5), (12, 2, E5, 2),
    (13, 0, Fs5, 1), (13, 1, E5, 1), (13, 2, D5, 2),
    (14, 0, E5, 1), (14, 1, D5, 1), (14, 2, B4, 1), (14, 3, A4, 1),
    (15, 0, D5, 3.5),
]
for bar, beat, midi, beats in TUNE:
    flute(midi, (bar * 4 + beat) * BEAT, beats)

# ---- reverb on everything so far ---------------------------------------------------------
def reverb(wave_, seed):
    r = np.random.default_rng(seed)
    t = np.arange(int(2.6 * SR)) / SR
    ir = r.standard_normal(len(t)) * np.exp(-t / 0.75)
    ir = signal.sosfilt(signal.butter(2, 4500, "lowpass", fs=SR, output="sos"), ir)
    ir[: int(0.02 * SR)] *= np.linspace(0, 1, int(0.02 * SR))
    ir /= np.sqrt(np.sum(ir ** 2))
    return signal.fftconvolve(wave_, ir)[: len(wave_)]


dry_l, dry_r = left.copy(), right.copy()
left = dry_l * 0.72 + reverb(dry_l, 1) * 0.42
right = dry_r * 0.72 + reverb(dry_r, 2) * 0.42

# ---- the forest itself, which gets no reverb ---------------------------------------------
t = np.arange(N + TAIL) / SR
low = signal.butter(2, 520, "lowpass", fs=SR, output="sos")
for channel, phase in ((left, 0.0), (right, 1.7)):
    gust = 0.55 + 0.45 * np.sin(2 * np.pi * t / 21.3 + phase)
    gust *= 0.7 + 0.3 * np.sin(2 * np.pi * t / 7.1 + phase * 2)
    channel += signal.sosfilt(low, rng.standard_normal(len(t))) * gust * 0.09

SPECIES = [                                   # (start Hz, end Hz, length, note count, spacing)
    (3600, 4700, 0.09, 3, 0.13), (2900, 2300, 0.14, 2, 0.2), (4200, 5200, 0.05, 6, 0.07),
    (2600, 3400, 0.18, 1, 0.0),
]
for _ in range(20):
    where = rng.uniform(1.5, LENGTH - 3)
    species = SPECIES[rng.integers(len(SPECIES))]
    pan = rng.uniform(-0.9, 0.9)
    gain = rng.uniform(0.025, 0.055)
    for k in range(species[3]):
        chirp(where + k * species[4], pan, species[0], species[1], species[2], gain)

# ---- finish: fold the tail back round so it loops, and write it -------------------------
out = np.stack([left, right], axis=1)
out[:TAIL] += out[N:N + TAIL]
out = out[:N]
out -= out.mean(axis=0)
out *= 0.7 / np.max(np.abs(out))
pcm = (out * 32767).astype("<i2")
with wave.open("music/forest_theme.wav", "wb") as f:
    f.setnchannels(2)
    f.setsampwidth(2)
    f.setframerate(SR)
    f.writeframes(pcm.tobytes())
print("wrote music/forest_theme.wav,", round(LENGTH), "seconds")
