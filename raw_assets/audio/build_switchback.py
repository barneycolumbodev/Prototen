"""XS-4. Two coil sweeps cross over a relay strike and a short pressure tail.
Run with Python 3 in the repo root. No samples.
"""
import math
import random
import struct
import wave

rate = 44100
rng = random.Random(4)
phase = [0.0] * 4
air = 0.0
pcm = bytearray()
for frame in range(int(rate * 0.64)):
    t = frame / rate
    noise = rng.uniform(-1, 1)
    air += (noise - air) * (0.07 + 0.5 * math.exp(-18 * t))
    a, b, c, d = [math.exp(-k * t) for k in (26, 14, 8, 32)]
    for i, hz in enumerate((78 + 420*a, 220 + 2750*b, 1220 - 1070*c, 95 + 2100*d)):
        phase[i] += math.tau * hz / rate
    x, y, z, w = map(math.sin, phase)
    strike = max(t - 0.155, 0.0)
    latch = math.exp(-strike * 120) * (noise + 0.32*math.sin(11000*strike)) if strike else 0
    mix = 0.65*x*c + 0.21*y*b + 0.14*z*c + 0.25*w*d + 1.3*air*math.exp(-7*t) + 0.44*latch
    pcm += struct.pack('<h', int(29200 * math.tanh(mix * 1.32) * min(1, t/0.002, (0.64-t)/0.045)))
with wave.open('assets/audio/sfx/xs4_swap_1.wav', 'wb') as out:
    out.setparams((1, 2, rate, 0, 'NONE', ''))
    out.writeframes(pcm)
