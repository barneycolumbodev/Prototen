"""Build the saw drive, order signal and coil train with the HK-09 Foley library."""
import numpy as np
from build_hk09_sfx import SR, add, motor, noise, plate, sample, save, time

t = time(3.0)
# An accelerating spindle and gear chatter above broadband, modulated air noise.
speed = np.interp(t, [0, .08, .29, 2.7, 3], [35, 90, 213, 217, 90])
phase = np.cumsum(speed + 1.8 * np.sin(t * 79)) * 2 * np.pi / SR
blade = sum(np.sin(i * phase) / i ** .62 for i in (1, 3, 5, 8, 13))
x = .22 * blade + .49 * noise(t, 880, 9850) * (1.1 + .38*np.cos(phase))
x *= np.interp(t, [0, .08, .32, 2.77, 3], [0, .44, .91, 1, 0])
add(x, 0, plate(1.19), .75)
add(x, .17, sample("fenrir_slam", 1.33), .5)
save("saw", 1, x, .85)

t = time(1.4)
x = motor(1.4, [(0, .45), (.24, .57), (.79, 1.7), (1, 2.25)], 212)
for i in range(6):
    add(x, i*.23, plate(.6 + i*.16), .54)
save("coil", 1, x, .85)
x = np.zeros_like(time(1.7))
add(x, 0, sample("rail_shot", .71), .85)
add(x, .018, sample("fenrir_slam", .58), .69)
add(x, .13, plate(.49), .45)
save("cannon", 1, x, .98)
t = time(.48)
x = np.zeros_like(t)
for i, k in enumerate((1, .71, .48)):
    add(x, i*.11, motor(.12, [(0, 1), (.7, .9), (1, .5)], 515*k), .65)
add(x, 0, plate(.92), .32)
save("order", 1, x, .83)

# A short draw across the starter pawl, ten accelerating ratchet teeth,
# then the freewheel spins down while the chassis drive catches.
t = time(.72)
x = .38 * motor(.72, [(0, .15), (.38, 1.5), (.6, 1.06), (1, .31)], 245)
x += .29 * noise(t, 480, 7200) * np.interp(t, [0, .045, .28, .42, .72], [0, .7, 1, .08, 0])
for i in range(10):
    add(x, .3 * (i / 10) ** .71, plate(1.3 + .066 * i), .32)
add(x, .34, plate(.57), .75)
add(x, .445, sample("fenrir_slam", 1.36), .56)
save("ripcord", 1, x, .93)
