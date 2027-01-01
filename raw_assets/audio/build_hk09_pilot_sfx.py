"""The HK-09 with a person in it: the right cross and the quick step (docs/design.md 8.8j).

Run from the project root: python3 raw_assets/audio/build_hk09_pilot_sfx.py
"""
import numpy as np

from build_hk09_sfx import SR, add, motor, noise, plate, sample, save, time


def swing():
    """The arm let off its latch: a clack, then the air it pushes."""
    t = time(.30)
    x = .55 * noise(t, 260, 3600) * np.exp(-((t - .105) / .038) ** 2)
    add(x, 0, motor(.16, [(0, .9), (.5, 2.5), (1, 1.2)], 330), .30)
    add(x, 0, plate(1.5), .8)
    add(x, .012, sample("fenrir_slam", 2.1), .4)
    save("punch_swing", 1, x, .8)


def punch(k):
    """Three hundred kilos behind a steel fist, stopped by a man."""
    t = time(.62)
    x = 1.5 * noise(t, 900, 9000) * np.exp(-t / .006)
    x += 1.15 * np.sin(2 * np.pi * np.cumsum(46 + 92 * np.exp(-t / .024)) / SR) * np.exp(-t / .10)
    x += .8 * noise(t, 120, 900) * np.exp(-t / .045)
    add(x, 0, sample("exec_punch", .78 + .05 * k, k), 1.25)
    add(x, .004, sample("slam_wood", 1.25 + .06 * k, k), .55)  # ribs
    add(x, .009, plate(.72 + .05 * k), .85)
    add(x, .05, plate(.45), .3)
    save("punch", k, x, .97)


def step():
    """The quick step: both ram valves dumped at once, then the blade digs in."""
    t = time(.42)
    x = .8 * noise(t, 700, 7800) * np.interp(t, [0, .012, .07, .2, .42], [0, 1, .5, .12, 0])
    x += .5 * noise(t, 60, 420) * np.exp(-t / .07)
    add(x, 0, motor(.3, [(0, 1.6), (.3, 2.6), (1, .7)], 260), .34)
    add(x, .0, sample("fenrir_slam", 1.15), .7)
    add(x, .25, plate(.6), .5)
    save("quickstep", 1, x, .85)


swing()
for k in (1, 2, 3):
    punch(k)
step()
