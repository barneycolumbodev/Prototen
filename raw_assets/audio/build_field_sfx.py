"""Original W3 augment sounds. Deterministic mono layers, no samples required."""
from array import array
from math import exp, pi, sin, tanh
from pathlib import Path
from random import Random
import sys
import wave

OUT = Path(__file__).resolve().parents[2] / 'assets/audio/sfx'
SR = 24000


def render(bank, *layers):
    rng = Random(bank)
    mix = [0.0] * int((max(at + duration for at, duration, *_ in layers) + 0.025) * SR)
    for at, duration, gain, start, end, air, decay in layers:
        phase = last = low = 0.0
        for i in range(int(duration * SR)):
            t = i / (duration * SR)
            phase += 2*pi/SR * (end + (start-end)*(1-t)**3)
            last += 0.72 * (rng.uniform(-1, 1) - last)
            low += 0.08 * (last - low)
            envelope = min(1, i/52, (1-t)*28) * exp(-t*decay)
            tone = sin(phase) + 0.22 * sin(2.02*phase)
            mix[int(at*SR) + i] += gain * envelope * ((1-air)*tone + air*(last-low + low*start/190))
    samples = array('h', (int(29300*tanh(v)) for v in mix))
    if sys.byteorder == 'big':
        samples.byteswap()
    with wave.open(str(OUT / (bank + '_1.wav')), 'wb') as f:
        f.setparams((1, 2, SR, 0, 'NONE', 'NONE'))
        f.writeframes(samples.tobytes())


# Each layer sets onset, duration, level, start and end Hz, noise blend and decay.
latch = (0, .065, .84, 830, 310, .67, 4)
render('vj4_burn', latch, (0, .26, .8, 155, 44, .28, 3), (.012, .43, .77, 420, 90, .97, 2.8))
render('ps2_pop', latch, (.02, .19, .8, 380, 90, .4, 4), (.06, .28, .4, 1680, 650, .69, 3))
render('ps2_echo', *((t, .22, .85, 520, 81, .88, 6) for t in (0, .09, .17, .52, .68)),
       (.2, .87, .18, 1460, 310, .86, 4))
render('ps2_flash', (0, .24, 1, 310, 48, .5, 4), (0, .57, .8, 750, 90, .98, 4), (.08, .81, .11, 4400, 2900, .1, 3))
render('sr1_scan', (0, .29, .31, 650, 1160, .08, 3), (.095, .38, .22, 1800, 1750, 0, 4))
render('ad9_beat', (0, .15, .82, 132, 56, .06, 4), (.11, .16, .55, 125, 60, .1, 5))
render('tv6_vent', latch, (.01, .5, 1, 176, 38, .23, 4), (.018, 1.35, .65, 525, 140, 1, 3))
render('gl2_reel', latch, (.035, .52, .41, 270, 940, .34, 1.8),
       *((.06+i*.026, .03, .3, 1260, 720, .56, 3) for i in range(14)))
render('ej4_pulse', (0, .42, .71, 1290, 55, .18, 3), (.04, .75, .48, 660, 180, .89, 4),
       (.03, .56, .35, 670, 50, .05, 4))
render('ba2_clamp', latch, (.06, .24, .36, 270, 155, .6, 1.5), (.24, .14, .8, 480, 88, .49, 4),
       (.302, .24, .86, 195, 55, .4, 4))
