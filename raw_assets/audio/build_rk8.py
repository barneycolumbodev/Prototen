"""RK-8 switch detent, brief loss of carrier and sync pulse. Run from the project root."""
import numpy as np
from build_hk09_sfx import SR, add, noise, plate, save, time

t = time(.46)
# The switch bottoms out, the transponder starts up, then the receiver opens.
x = .14 * np.sin(2*np.pi*1640*t) * np.exp(-t/.045)
add(x, 0, plate(1.84), .88)
add(x, .023, plate(.82), .66)
envelope = np.interp(t, [0, .06, .093, .22, .28, .33, .40, .43], [0, 0, .8, .55, .06, .64, .26, 0])
x += (.52 * noise(t, 450, 5200) + .25 * noise(t, 1600, 11100)) * envelope
phase = 2*np.pi*np.cumsum(230 + 1550*np.square(t/.46))/SR
x += .11 * np.sin(phase) * envelope
add(x, .393, np.sin(2*np.pi*1100*t)*np.exp(-t/.024), .17)
save("transfer", 1, x, .86)
