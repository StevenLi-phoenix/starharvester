#!/usr/bin/env python3
"""Synthesises every sound of the game: no samples, no external material.

    python3 tools/audio/build_audio.py [sfx] [music]

Sound effects share one palette (music box, glass, felt, brass) and one key, D
major pentatonic, so anything the player does stays in tune with the music. The
music is five layers of equal length that loop without a seam: everything is
rendered into a circular buffer, tails and reverb included.
"""
import sys
import wave
from pathlib import Path

import numpy as np
import soundfile

ROOT = Path(__file__).resolve().parents[2]
SR = 44100
RNG = np.random.default_rng(7)


def hz(note: float) -> float:
    """MIDI note number to frequency."""
    return 440.0 * 2 ** ((note - 69) / 12)


def t(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * SR)) / SR


def env(n: int, attack: float, decay: float) -> np.ndarray:
    x = np.arange(n) / SR
    return np.minimum(1.0, x / max(attack, 1e-4)) * np.exp(-np.maximum(0, x - attack) / decay)


def lowpass(x: np.ndarray, cutoff, order: int = 2) -> np.ndarray:
    """One-pole cascade; `cutoff` may be an array that moves over time."""
    c = np.broadcast_to(np.asarray(cutoff, float), x.shape)
    a = 1 - np.exp(-2 * np.pi * c / SR)
    y = x
    for _ in range(order):
        out = np.empty_like(y)
        state = 0.0
        for i in range(len(y)):
            state += a[i] * (y[i] - state)
            out[i] = state
        y = out
    return y


def spectrum_filter(x: np.ndarray, curve) -> np.ndarray:
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * curve(f), len(x))


def noise(seconds: float) -> np.ndarray:
    return RNG.standard_normal(int(seconds * SR))


def bell(f: float, seconds: float, bright: float = 1.0) -> np.ndarray:
    """Music box tine: a few inharmonic partials, the high ones die first."""
    x = t(seconds)
    out = np.zeros_like(x)
    for ratio, level, decay in ((1.0, 1.0, 0.42), (2.0, 0.32, 0.26), (3.01, 0.20 * bright, 0.14), (5.43, 0.13 * bright, 0.07), (8.9, 0.06 * bright, 0.035)):
        out += level * np.sin(2 * np.pi * f * ratio * x) * np.exp(-x / (decay * seconds))
    out *= np.minimum(1.0, x / 0.002)
    return out


def glass(f: float, seconds: float) -> np.ndarray:
    x = t(seconds)
    wobble = 1 + 0.002 * np.sin(2 * np.pi * 5 * x)
    out = np.sin(2 * np.pi * f * x * wobble) + 0.4 * np.sin(2 * np.pi * f * 2.76 * x) * np.exp(-x / (0.2 * seconds))
    return out * env(len(x), 0.012, 0.35 * seconds)


def thump(f0: float, f1: float, seconds: float, decay: float) -> np.ndarray:
    x = t(seconds)
    f = f1 + (f0 - f1) * np.exp(-x / 0.028)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x / decay)


def place(parts, seconds: float) -> np.ndarray:
    out = np.zeros(int(seconds * SR))
    for start, level, sound in parts:
        i = int(start * SR)
        n = min(len(sound), len(out) - i)
        out[i:i + n] += level * sound[:n]
    return out


def room(x: np.ndarray, wet: float = 0.22, seconds: float = 0.8) -> np.ndarray:
    ir = np.random.default_rng(3).standard_normal(int(seconds * SR)) * np.exp(-t(seconds) / (seconds * 0.22))
    ir = spectrum_filter(ir, lambda f: 1 / (1 + (f / 3500) ** 2))
    ir /= np.sqrt(np.sum(ir ** 2))
    n = len(x) + len(ir)
    tail = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    return np.concatenate([x, np.zeros(len(ir))]) + wet * tail


def finish(x: np.ndarray, peak: float) -> np.ndarray:
    x = x - np.mean(x)
    quiet = np.nonzero(np.abs(x) > 0.0012 * np.max(np.abs(x)))[0]
    x = x[:quiet[-1] + 1]
    fade = min(len(x), int(0.012 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)
    return x / np.max(np.abs(x)) * peak


D5, E5, FS5, A5, B5, D6, E6, FS6, A6 = 74, 76, 78, 81, 83, 86, 88, 90, 93


def sfx() -> dict[str, np.ndarray]:
    s = {}
    s["hover"] = finish(bell(hz(A6), 0.09, 0.3), 0.10)
    s["pick"] = finish(place([(0, 1, bell(hz(D6), 0.14)), (0, 0.5, thump(300, 160, 0.08, 0.02))], 0.2), 0.32)
    s["open"] = finish(room(place([(0, 0.8, bell(hz(D5), 0.3)), (0.045, 0.8, bell(hz(A5), 0.35))], 0.5), 0.15), 0.34)
    s["place"] = finish(room(place([(0, 1.0, thump(420, 180, 0.12, 0.03)), (0.01, 0.8, bell(hz(FS5), 0.35)), (0.07, 0.7, bell(hz(A5), 0.4))], 0.6), 0.15), 0.42)
    s["deny"] = finish(place([(0, 1, lowpass(np.sign(np.sin(2 * np.pi * 150 * t(0.09))), 700) * env(int(0.09 * SR), 0.004, 0.05)),
                              (0.10, 1, lowpass(np.sign(np.sin(2 * np.pi * 126 * t(0.13))), 600) * env(int(0.13 * SR), 0.004, 0.06))], 0.3), 0.30)
    # A pick hitting crystal: click, felt body, glassy ring.
    click = spectrum_filter(noise(0.03), lambda f: np.exp(-((f - 4200) / 2600) ** 2)) * env(int(0.03 * SR), 0.0005, 0.007)
    s["tap"] = finish(room(place([(0, 0.30, click), (0, 0.9, thump(520, 210, 0.12, 0.028)), (0.002, 0.55, bell(hz(A5), 0.32, 1.4)), (0.004, 0.22, bell(hz(E6) * 1.01, 0.2))], 0.4), 0.10), 0.46)
    boom = lowpass(noise(0.35), 420) * env(int(0.35 * SR), 0.002, 0.09)
    s["land"] = finish(room(place([(0, 1.0, thump(190, 58, 0.4, 0.10)), (0, 1.6, boom), (0.02, 0.30, bell(hz(D5), 0.6)), (0.09, 0.22, bell(hz(A5), 0.6))], 0.8), 0.15), 0.62)
    s["impact"] = finish(room(place([(0, 1.0, thump(150, 40, 0.5, 0.14)), (0, 2.6, boom)], 0.7), 0.25), 0.60)
    s["landing"] = finish(room(place([(0, 1.0, thump(120, 38, 0.9, 0.28)), (0, 2.4, lowpass(noise(0.9), 500) * env(int(0.9 * SR), 0.01, 0.25)),
                                       (0.10, 0.45, bell(hz(D5), 1.4)), (0.22, 0.45, bell(hz(FS5), 1.4)), (0.34, 0.45, bell(hz(A5), 1.6)), (0.50, 0.5, bell(hz(D6), 1.8))], 2.4), 0.35, 1.4), 0.62)
    s["upgrade"] = finish(room(place([(0, 0.6, thump(300, 120, 0.15, 0.04))] + [(0.055 * i, 0.7, bell(hz(n), 0.55)) for i, n in enumerate((D5, FS5, A5, D6))], 1.0), 0.22), 0.48)
    s["recipe"] = finish(room(place([(0, 0.8, bell(hz(A5), 0.3)), (0.07, 0.8, bell(hz(E5), 0.3)), (0.14, 0.8, bell(hz(B5), 0.4))], 0.6), 0.18), 0.40)
    s["remove"] = finish(room(place([(0, 0.9, thump(260, 70, 0.25, 0.07)), (0, 0.6, bell(hz(A5), 0.25)), (0.06, 0.6, bell(hz(D5), 0.4))], 0.6), 0.15), 0.42)
    s["queue"] = finish(room(place([(0, 0.8, glass(hz(D6), 0.5)), (0.06, 0.8, glass(hz(FS6), 0.6))], 0.8), 0.25), 0.36)
    s["link"] = finish(room(place([(0, 0.8, glass(hz(D5), 0.5)), (0.08, 0.8, glass(hz(A5), 0.5)), (0.16, 0.9, glass(hz(E6), 0.8))], 1.1), 0.3), 0.42)
    s["pop"] = finish(room(place([(0, 0.9, thump(700, 160, 0.12, 0.03)), (0, 1.2, lowpass(noise(0.16), 2600) * env(int(0.16 * SR), 0.001, 0.035)), (0.015, 0.5, bell(hz(D6), 0.35))], 0.5), 0.18), 0.48)

    def sweep(seconds, low, high, up=True):
        x = noise(seconds)
        n = len(x)
        c = low * (high / low) ** (np.sin(np.linspace(0, np.pi, n)) if up is None else (np.linspace(0, 1, n) if up else np.linspace(1, 0, n)))
        return lowpass(x, c) * np.sin(np.linspace(0, np.pi, n)) ** 1.5

    s["whoosh"] = finish(sweep(0.55, 180, 1500, None), 0.30)
    s["launch"] = finish(room(place([(0, 1.5, sweep(1.5, 120, 1400)), (0, 0.9, thump(90, 44, 0.9, 0.3)), (0.05, 0.10, glass(hz(D5), 1.2)), (0.35, 0.10, glass(hz(A5), 1.2))], 1.9), 0.25), 0.52)
    s["chart"] = finish(room(place([(0.035 * i, 0.5, bell(hz(n), 0.7, 0.6)) for i, n in enumerate((D5, A5, D6, FS6, A6))], 1.0), 0.4, 1.4), 0.34)
    s["goal"] = finish(room(place([(0.075 * i, 0.7, bell(hz(n), 0.8)) for i, n in enumerate((A5, B5, D6, FS6))] + [(0.30, 0.35, glass(hz(A6), 0.9))], 1.4), 0.3, 1.2), 0.46)
    s["tech"] = finish(room(place([(0, 0.35, glass(hz(D5 - 12), 1.8)), (0, 0.35, glass(hz(A5 - 12), 1.8))] + [(0.09 * i, 0.6, bell(hz(n), 1.2)) for i, n in enumerate((D5, FS5, A5, E6, FS6, A6))], 2.3), 0.38, 1.6), 0.52)

    def brass(note, seconds, attack=0.05):
        x = t(seconds)
        f = hz(note)
        out = sum(np.sin(2 * np.pi * f * k * x + 0.3 * np.sin(2 * np.pi * 4.6 * x)) / k ** 1.25 for k in range(1, 9))
        return lowpass(out, 500 + 2200 * np.minimum(1, x / (attack * 4))) * env(len(x), attack, seconds * 0.45)

    s["doctrine"] = finish(room(place([(0, 0.5, brass(n, 2.0)) for n in (50, 57, 62, 66)] + [(0.12 + 0.08 * i, 0.5, bell(hz(n), 1.4)) for i, n in enumerate((A5, D6, FS6, A6))], 2.6), 0.4, 1.8), 0.58)
    x = t(0.9)
    zap = np.sin(2 * np.pi * np.cumsum(110 * (12 ** (x / 0.9))) / SR) * np.exp(-x / 0.35)
    s["surge"] = finish(room(place([(0, 0.7, thump(200, 46, 0.7, 0.18)), (0, 0.35, zap), (0, 0.8, sweep(0.8, 300, 6000))] + [(0.05 * i, 0.45, bell(hz(n), 0.9, 1.6)) for i, n in enumerate((D5, A5, D6, A6))], 1.5), 0.35, 1.2), 0.62)
    s["ready"] = finish(room(place([(0, 0.7, glass(hz(A5), 0.6)), (0.10, 0.8, glass(hz(D6), 0.9))], 1.2), 0.35), 0.36)
    s["comet"] = finish(room(place([(0.07 * i, 0.55 - 0.05 * i, bell(hz(n), 1.0, 0.7)) for i, n in enumerate((A6, FS6, E6, B5, A5, FS5))] + [(0, 0.5, sweep(1.2, 800, 5000, None))], 1.8), 0.5, 1.8), 0.40)
    s["alarm"] = finish(room(place([(0.17 * i, 0.7, bell(hz(n), 0.5, 1.4)) for i, n in enumerate((B5, FS5, B5, FS5))], 1.0), 0.25), 0.44)
    s["align"] = finish(room(place([(0, 0.30, brass(n, 3.0, 0.25)) for n in (38, 50, 57, 62)] + [(0.11 * i, 0.45, glass(hz(n), 1.8)) for i, n in enumerate((D5, FS5, A5, B5, D6, FS6, A6))], 3.6), 0.55, 2.2), 0.62)
    s["panel"] = finish(room(place([(0, 0.9, thump(160, 50, 0.6, 0.15)), (0, 0.45, brass(50, 1.4, 0.02)), (0.02, 0.6, bell(hz(D5), 1.2)), (0.02, 0.5, bell(hz(A5), 1.2)), (0.12, 0.5, bell(hz(D6), 1.4))], 1.9), 0.4, 1.6), 0.60)
    s["start"] = finish(room(place([(0, 0.25, brass(n, 2.6, 0.2)) for n in (50, 57, 64)] + [(0.13 * i, 0.5, bell(hz(n), 1.4)) for i, n in enumerate((D5, A5, E6, FS6))], 3.0), 0.45, 1.8), 0.50)
    down = t(3.2)
    s["dark"] = finish(room(place([(0, 1.0, np.sin(2 * np.pi * np.cumsum(220 * 0.12 ** (down / 3.2)) / SR) * np.minimum(1, down / 0.05) * np.exp(-down / 1.8)),
                                    (0, 1.0, sweep(3.0, 60, 2400, False))], 3.6), 0.4, 2.0), 0.55)
    s["finale"] = finish(room(place([(0, 1.6, thump(110, 34, 2.0, 0.6)), (0, 2.0, lowpass(noise(2.0), 900) * env(int(2.0 * SR), 0.005, 0.5))]
                                     + [(0, 0.45, brass(n, 7.0, 0.06)) for n in (38, 45, 50, 54, 57, 62, 66)]
                                     + [(0.4 + 0.16 * i, 0.5, bell(hz(n), 2.4)) for i, n in enumerate((D5, FS5, A5, D6, FS6, A6, D6 + 12))], 8.0), 0.6, 3.0), 0.85)
    return s


# --- music --------------------------------------------------------------------

BEAT = 60 / 72
BARS = 24
LOOP = int(round(BARS * 4 * BEAT * SR))

# Two bars each: Dmaj9, Bm11, Gmaj9, A6sus, and a brighter middle section.
CHORDS = [
    (38, (57, 61, 64, 66)), (35, (57, 62, 64, 66)), (43, (57, 59, 62, 66)), (45, (57, 59, 62, 64)),
    (38, (57, 61, 64, 69)), (42, (57, 61, 64, 68)), (43, (59, 62, 66, 69)), (45, (59, 61, 64, 69)),
    (35, (59, 62, 66, 69)), (43, (59, 62, 64, 69)), (40, (59, 62, 66, 67)), (45, (57, 62, 64, 67)),
]
SCALE = [62, 64, 66, 69, 71, 74, 76, 78, 81, 83, 86]


class Loop:
    def __init__(self):
        self.left = np.zeros(LOOP)
        self.right = np.zeros(LOOP)

    def add(self, beat: float, sound: np.ndarray, level: float, pan: float = 0.0):
        start = int(beat * BEAT * SR)
        index = (start + np.arange(len(sound))) % LOOP
        np.add.at(self.left, index, sound * level * np.cos((pan + 1) * np.pi / 4))
        np.add.at(self.right, index, sound * level * np.sin((pan + 1) * np.pi / 4))

    def reverb(self, wet: float, seconds: float, tone: float):
        for name, seed in (("left", 11), ("right", 12)):
            x = getattr(self, name)
            ir = np.random.default_rng(seed).standard_normal(int(seconds * SR)) * np.exp(-t(seconds) / (seconds * 0.24))
            ir = spectrum_filter(ir, lambda f: (f / (f + 120)) / (1 + (f / tone) ** 2))
            ir /= np.sqrt(np.sum(ir ** 2))
            setattr(self, name, x + wet * np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir, LOOP), LOOP))

    def stereo(self, peak: float) -> np.ndarray:
        both = np.stack([self.left, self.right], 1)
        both -= both.mean(0)
        return both / np.max(np.abs(both)) * peak


def pad_voice(note: float, seconds: float, bright: float) -> np.ndarray:
    x = t(seconds)
    out = np.zeros_like(x)
    for cents, phase in ((-6, 0.1), (5, 0.6), (0, 0.3)):
        f = hz(note + cents / 100)
        for k in range(1, 10):
            if f * k > 9000:
                break
            out += np.sin(2 * np.pi * (f * k * x + phase * k)) / k ** (2.1 - bright) * (0.8 + 0.2 * np.sin(2 * np.pi * (0.07 + 0.013 * k) * x + k))
    swell = np.sin(np.linspace(0, np.pi, len(x))) ** 0.8
    return out * swell


def music() -> dict[str, np.ndarray]:
    layers = {}
    rng = np.random.default_rng(5)

    pad = Loop()
    for i, (root, notes) in enumerate(CHORDS):
        for j, note in enumerate(notes):
            pad.add(i * 8 - 1.0, pad_voice(note - 12 if j < 2 else note, 10 * BEAT, 0.25), 0.16, (-0.6, 0.5, -0.2, 0.7)[j])
        pad.add(i * 8 - 1.0, pad_voice(root + 12, 10 * BEAT, 0.0), 0.16)
    pad.reverb(0.7, 5.0, 2600)
    layers["pad"] = pad.stereo(0.50)

    bells = Loop()
    motif = [(0, 4), (1.5, 6), (2, 7), (3.5, 5), (5, 8), (6.5, 7)]
    answer = [(0.5, 9), (2, 7), (3, 6), (4.5, 5), (6, 7)]
    for i, (root, notes) in enumerate(CHORDS):
        for beat, degree in (motif if i % 2 == 0 else answer):
            if rng.random() < 0.14:
                continue
            note = SCALE[(degree + (i // 4) * 1) % len(SCALE)]
            nearest = min((n + o for n in notes for o in (0, 12, 24)), key=lambda n: abs(n - note))
            note = nearest if rng.random() < 0.55 else note
            bells.add(i * 8 + beat, bell(hz(note + (12 if note < 72 else 0)), 2.6, 0.7), 0.30 * rng.uniform(0.75, 1.0), rng.uniform(-0.6, 0.6))
    bells.reverb(0.55, 4.0, 4200)
    layers["bells"] = bells.stereo(0.42)

    bass = Loop()
    for i, (root, notes) in enumerate(CHORDS):
        for beat, length, level in ((0, 3.4, 1.0), (3.5, 0.9, 0.5), (4.5, 3.0, 0.8)):
            x = t(length * BEAT)
            f = hz(root)
            tone = np.sin(2 * np.pi * f * x) + 0.42 * np.sin(4 * np.pi * f * x) * np.exp(-x / 0.7) + 0.16 * np.sin(6 * np.pi * f * x) * np.exp(-x / 0.3)
            shape = np.minimum(1, x / 0.02) * np.minimum(1, (x[-1] - x) / 0.18) * np.exp(-x / 2.6)
            bass.add(i * 8 + beat, tone * shape, 0.5 * level)
    bass.reverb(0.12, 1.6, 900)
    layers["bass"] = bass.stereo(0.50)

    pulse = Loop()
    pattern = [0, 2, 1, 3, 2, 1, 3, 2]
    for i, (root, notes) in enumerate(CHORDS):
        for step in range(32):
            beat = step * 0.25 * 1.0
            accent = 1.0 if step % 8 == 0 else 0.62 if step % 4 == 0 else 0.42
            if step % 2 == 1 and (step * 7 + i) % 5 < 2:
                continue
            note = notes[pattern[step % 8]] + (12 if step % 16 >= 8 else 0)
            x = t(0.5)
            f = hz(note)
            wood = (np.sin(2 * np.pi * f * x) + 0.25 * np.sin(2 * np.pi * f * 3.93 * x) * np.exp(-x / 0.03)) * np.exp(-x / 0.13) * np.minimum(1, x / 0.002)
            pulse.add(i * 8 + beat, wood, 0.30 * accent, 0.55 * np.sin(step * 0.8))
        for beat in range(8):
            tick = spectrum_filter(rng.standard_normal(int(0.08 * SR)), lambda f: np.exp(-((f - 6800) / 2600) ** 2)) * env(int(0.08 * SR), 0.001, 0.016)
            pulse.add(i * 8 + beat + 0.5, tick, 0.55, -0.3 if beat % 2 else 0.3)
        for beat in (0, 4):
            pulse.add(i * 8 + beat, thump(110, 46, 0.4, 0.11), 0.55)
    pulse.reverb(0.28, 2.2, 3800)
    layers["pulse"] = pulse.stereo(0.42)

    choir = Loop()
    for i, (root, notes) in enumerate(CHORDS):
        for j, note in enumerate((notes[1], notes[2], notes[3], notes[3] + 12)):
            seconds = 9.6 * BEAT
            x = t(seconds)
            voice = np.zeros_like(x)
            for singer in range(3):
                f = hz(note + rng.uniform(-0.09, 0.09))
                vibrato = np.cumsum(f * (1 + 0.0045 * np.sin(2 * np.pi * (4.6 + 0.4 * singer) * x + singer * 2))) / SR
                for k in range(1, 16):
                    fk = f * k
                    if fk > 6000:
                        break
                    # "Ah": three formants shape the harmonics.
                    shape = sum(g * np.exp(-((fk - c) / w) ** 2) for c, w, g in ((720, 190, 1.0), (1180, 200, 0.6), (2650, 380, 0.22))) + 0.05
                    voice += shape * np.sin(2 * np.pi * k * vibrato + singer + k) / k ** 0.35
            choir.add(i * 8 - 0.8, voice * np.sin(np.linspace(0, np.pi, len(x))) ** 0.7, 0.12 if j < 3 else 0.06, (-0.5, 0.0, 0.5, -0.2)[j])
    choir.reverb(0.8, 5.0, 3400)
    layers["choir"] = choir.stereo(0.46)
    return layers


def write_wav(path: Path, x: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1 if data.ndim == 1 else 2)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(data.tobytes())


def main() -> None:
    what = sys.argv[1:] or ["sfx", "music"]
    if "sfx" in what:
        for name, sound in sfx().items():
            write_wav(ROOT / f"assets/audio/sfx/{name}.wav", sound)
            print(f"{name:10s} {len(sound) / SR:5.2f} s")
    if "music" in what:
        for name, sound in music().items():
            target = ROOT / f"assets/audio/music/{name}.ogg"
            target.parent.mkdir(parents=True, exist_ok=True)
            with soundfile.SoundFile(target, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.55) as f:
                # libsndfile overflows its stack when handed the whole loop at once.
                for i in range(0, len(sound), SR):
                    f.write(sound[i:i + SR])
            print(f"{name:10s} {len(sound) / SR:5.2f} s  {target.stat().st_size // 1024} KB  rms {np.sqrt(np.mean(sound ** 2)):.3f}")


if __name__ == "__main__":
    main()
