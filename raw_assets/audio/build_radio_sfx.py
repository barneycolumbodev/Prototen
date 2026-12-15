#!/usr/bin/env python3
"""Offline W4 placeholders, mono 24 kHz PCM. No voice renderer or network."""
import math
import random
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "assets/audio/radio"
SR = 24000


def build(name, duration, pitch, end_pitch):
    rng = random.Random(421)
    samples = bytearray()
    count = round(SR * duration)
    phase = low = high = 0.0
    for i in range(count):
        t = i / SR
        # Band-limited receiver noise, with a brief mechanical contact transient.
        noise = rng.uniform(-1, 1)
        low += 0.55 * (noise - low)
        high += 0.12 * (low - high)
        hiss = low - high
        phase += math.tau * (pitch if i < count // 2 else end_pitch) / SR
        if name == "carrier":
            # Whole periods in the loop. Keep the carrier well below the PTT.
            level = 0.013 * math.sin(phase) + 0.008 * hiss
        else:
            click = 0.55 * noise * math.exp(-310 * t)
            squelch = 0.34 * hiss * math.exp(-22 * t)
            tone = 0.14 * math.sin(phase) * math.sin(math.pi * i / count) ** 2
            level = (click + squelch + tone) * min(1, (count - i) / 120)
        samples.extend(struct.pack("<h", round(32767 * level)))
    with wave.open(str(OUT / (name + ".wav")), "wb") as f:
        f.setparams((1, 2, SR, 0, "NONE", ""))
        f.writeframes(samples)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    build("radio_open", 0.12, 880, 1320)
    build("radio_close", 0.12, 1100, 660)
    build("carrier", 1.0, 180, 180)
    build("enemy_chirp", 0.085, 630, 480)
