"""HK-09K lock, ejection, incoming motor and blast. Same setup as build_hk09_sfx."""
import numpy as np
from build_hk09_sfx import SR, add, motor, noise, plate, sample, save, time

# A distinctive two-note acquisition tone with the HK motor underneath.
t = time(.45)
x = .28 * motor(.45, [(0, .45), (.7, .91), (1, .96)], 312)
for at, freq in [(0, 990), (.135, 1485)]:
    a = 2 * np.pi * freq * t
    env = np.interp(t, [0, .006, .047, .064, .15], [0, .9, .68, .15, 0])
    add(x, at, (.7*np.sin(a) + .3*np.sin(2*a)) * env, .82)
save("lock", 1, x, .76)

# Explosive bolt and mechanical stop under a hot, receding jet blast.
t = time(.89)
x = (noise(t, 68, 390) + .5*noise(t, 650, 7000)) * np.exp(-t*6)
x += np.sin(2*np.pi*(54*t - 2*np.exp(-55*t))) * np.exp(-t*12) * .64
x += noise(t, 360, 4100) * np.interp(t, [0, .06, .16, .8], [0, 1, .64, 0])
add(x, .012, plate(.72), .73)
add(x, .087, plate(1.18), .51)
save("salvo", 1, x, .97)

# Doppler whistle grows to a tearing hiss. Playback follows the shot duration.
t = time(.82)
p = np.cumsum(np.interp(t, [0, .38, .74, .82], [490, 827, 1350, 1180])) * 2*np.pi/SR
x = noise(t, 240, 3100) + .45*noise(t, 94, 411)
x += .2*np.sin(p) + .085*np.sin(2.017*p) + .1*np.sin(.51*p)
save("incoming", 1, x*np.interp(t, [0, .21, .6, .8, .82], [0, .28, .61, 1, .55]), .86)

# One premixed pressure wave. Leave headroom near the listener when the
# preceding missile's tail, engine and the next incoming motor overlap.
t = time(2.05)
x = noise(t, 63, 260)*np.exp(-3.5*t)
x += .5*np.sin(2*np.pi*(39*t - 2.6*np.exp(-28*t))) * np.exp(-4.4*t)
add(x, 0, sample("grenade_blast", 1.12), .8)
add(x, .034, sample("explosion", .75), .9)
add(x, .18, noise(t, 280, 1620) * np.exp(-t*2.3), .29)
save("burst", 1, x, .91)
