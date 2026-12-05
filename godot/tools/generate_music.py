#!/usr/bin/env python3
"""Generate an original, seamless, quiet 16-bar game music loop using stdlib."""
from array import array
from math import sin, pi, exp
from pathlib import Path
import random
import sys
import wave

SR = 22050
BPM = 96
BEAT = 60.0 / BPM
BARS = 16
N = round(BARS * 4 * BEAT * SR)
TAU = 2 * pi

def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)

def build(path):
    left = array("f", [0.0]) * N
    right = array("f", [0.0]) * N
    rng = random.Random(1729)

    def note(at, beats, midi, level, pan, kind):
        start = round(at * BEAT * SR)
        duration = min(round(beats * BEAT * SR), N)
        freq = hz(midi)
        attack = 0.035 if kind == "pad" else 0.009
        release = 0.18 if kind == "pad" else 0.06
        for i in range(duration):
            t = i / SR
            env = min(1.0, t / attack, (duration - 1 - i) / (SR * release))
            p = TAU * freq * t
            if kind == "bass":
                v = (0.86 * sin(p) + 0.14 * sin(2 * p)) * exp(-1.9 * t)
            elif kind == "pluck":
                v = (0.74 * sin(p) + 0.17 * sin(2 * p) + 0.09 * sin(3 * p)) * exp(-4.2 * t)
            else:
                v = 0.58 * sin(p) + 0.23 * sin(2 * p + 0.1) + 0.19 * sin(p * 1.003)
                v *= 0.85 + 0.15 * sin(TAU * 0.6 * t)
            v *= env * level
            pos = (start + i) % N
            left[pos] += v * (1.0 - pan * 0.35)
            right[pos] += v * (1.0 + pan * 0.35)

    def drum(at, kind, level):
        start = round(at * BEAT * SR)
        duration = round((0.18 if kind == "kick" else 0.09) * SR)
        previous = 0.0
        for i in range(duration):
            t = i / SR
            env = min(1.0, t / 0.004) * exp(-t * (26 if kind == "kick" else 48))
            env *= min(1.0, (duration - i) / (SR * 0.015))
            if kind == "kick":
                signal = sin(TAU * (50 * t + 40 * (1 - exp(-t * 35)) / 35))
            else:
                raw = rng.uniform(-1, 1)
                previous = previous * 0.78 + raw * 0.22
                signal = previous
            pos = (start + i) % N
            v = level * env * signal
            left[pos] += v
            right[pos] += v

    # Am - F - C - G, with a second 8-bar phrase and gentle harmonic variation.
    chords = [(45, (57, 60, 64, 69)), (41, (57, 60, 65, 69)),
              (48, (55, 60, 64, 67)), (43, (55, 59, 62, 67))]
    for bar in range(BARS):
        root, chord = chords[(bar // 2) % 4]
        beat = bar * 4
        for j, pitch in enumerate(chord[:3]):
            note(beat, 4.0, pitch, 0.028, (-0.65, 0, 0.65)[j], "pad")
        for off, pitch in ((0, root-12), (1.5, root-12), (2, root-5), (3.25, root-12)):
            note(beat + off, 0.85, pitch, 0.20, 0, "bass")
        pattern = (0, 2, 1, 3, 2, 1, 3, 2) if bar < 8 else (0, 1, 3, 2, 1, 2, 3, 1)
        for j, index in enumerate(pattern):
            note(beat + j*0.5, 0.9, chord[index], 0.09 if j%2==0 else 0.058,
                 -0.5 if j%2==0 else 0.5, "pluck")
        for off in (0, 2):
            drum(beat + off, "kick", 0.13)
        for off in (1, 3):
            drum(beat + off, "soft", 0.10)
        for off in (0.5, 1.5, 2.5, 3.5):
            drum(beat + off, "soft", 0.035)

    peak = max(max(abs(v) for v in left), max(abs(v) for v in right), 0.001)
    gain = min(1.0, 0.78 / peak)
    pcm = array("h")
    for l, r in zip(left, right):
        pcm.append(round(max(-1, min(1, l*gain))*32767))
        pcm.append(round(max(-1, min(1, r*gain))*32767))
    if sys.byteorder != "little":
        pcm.byteswap()
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    with wave.open(str(path), "rb") as w:
        assert w.getnframes() == N and w.getnchannels() == 2 and w.getsampwidth() == 2
    print(f"Generated {path}: {N/SR:.1f}s stereo, peak {peak*gain:.3f}")

if __name__ == "__main__":
    build(Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/"music.wav")
