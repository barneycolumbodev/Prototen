"""The HK-50 Ravager's voice.

The roars mix a Sound reel of howler calls with three CC0 recordings
(raw_assets/audio/fetched/ravager/, CREDITS.md): an alpha gorilla's roar in a
German zoo, a chimpanzee's scream and a troop of baboons fighting. One copy of
the voice runs through the electronics in distort(). The separate huffs still
use the full vocoder in machine().

  the vocoder   the ape's mouth shapes drive reeds, a motor and ringing steel,
                not breath, and their pitch is set in steps by a controller
  the ring      the whole voice times a mains hum, so nothing in it is in tune
                with itself the way flesh is; a relay chops what is left
  the clock     sampled too slowly and with too few bits, and the clock drags
  the chassis   a steel duct with its own pitch, and plates that sing with it
  the horn      all of it through a driver pushed past its stops

Used by build_hk50_sfx.py.
"""

from pathlib import Path

import _real_gun as real
import numpy as np
from build_hk09_sfx import SR, band, noise, peak, time
from scipy import signal

AUDIO = Path(__file__).parent
SRC = AUDIO / "fetched/ravager"
_tape = {}

# Where each cry is in its recording, in seconds.
GORILLA = ("fs_397054_*.mp3", 0.135, 0.475)
GORILLA_HUFFS = ("fs_397054_*.mp3", 0.475, 0.80)
CHIMP = ("fs_675430_*.mp3", 0.98, 1.64)
CHIMP_AGAIN = ("fs_675430_*.mp3", 1.80, 2.50)
BABOONS = ("fs_675433_*.mp3", 1.48, 2.58)
BABOONS_AGAIN = ("fs_675433_*.mp3", 9.75, 10.95)


def cry(which, rate, seconds):
    """A cut of a recording, played at `rate` of its speed; `rate` may be a
    curve over the cut."""
    name, start, end = which
    if name not in _tape:
        _tape[name] = real.load(SRC, name, 1).reshape(-1)
    x = _tape[name][round(start * SR) : round(end * SR)]
    n = round(seconds * SR)
    if np.isscalar(rate):
        rate = [rate, rate]
    speed = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(rate)), rate)
    at = np.cumsum(speed)
    x = signal.resample(x, len(x) * 2)  # Read between the samples
    y = np.interp(at * 2, np.arange(len(x)), x, right=0.0)
    edge = 220
    y[:edge] *= np.linspace(0, 1, edge)
    last = int(np.searchsorted(at * 2, len(x)))
    fade = min(2600, last)
    y[last - fade : last] *= np.linspace(1, 0, fade)
    return peak(y)


def howl(start, rates, seconds):
    """Read the original Sound reel like tape. The playback speeds are evenly
    spaced over the output duration, so each call can bend into its own snarl."""
    reel = real.load(AUDIO / "sound", "howler.flac", 1).ravel()
    speed = np.interp(np.linspace(0, 1, round(SR * seconds)), np.linspace(0, 1, len(rates)), rates)
    y = np.interp(start * SR + np.cumsum(speed), np.arange(len(reel)), reel)
    return peak(real.fade(y[:, None], 0.012, 0.1).ravel())


def follow(x, hz):
    b, a = signal.butter(2, hz, fs=SR)
    return np.maximum(signal.filtfilt(b, a, np.abs(x)), 0)


def level(x, hz=9, much=0.75):
    """An even bellow: the quiet parts of the cry come up to the loud ones."""
    e = follow(x, hz)
    return peak(x / (e + 0.06 * e.max()) ** much)


def vocode(voice, carrier, count=30, low=95, high=8200, speed=75):
    """The ape opens and shuts the machine's bands. `speed`, in hertz: at 75
    the rattle of the throat comes through as it is, at 15 only the mouth."""
    edges = np.geomspace(low, high, count + 1)
    out = np.zeros_like(voice)
    for lo, hi in zip(edges[:-1], edges[1:]):
        shape = follow(band(voice, lo, hi), min(speed, lo * 0.55))
        part = band(carrier, lo, hi)
        part /= follow(part, 12) + 0.02
        out += part * shape * (lo / low) ** 0.12
    return peak(out)


def shift(x, hz):
    """Every partial by the same number of hertz (`hz` may be a curve)."""
    hz = np.broadcast_to(np.asarray(hz, float), x.shape)
    return np.real(signal.hilbert(x) * np.exp(2j * np.pi * np.cumsum(hz) / SR))


def clock(x, rate, bits):
    """Held between the ticks of a slow clock, on too few steps."""
    rate = np.broadcast_to(np.asarray(rate, float), x.shape)
    tick = np.floor(np.cumsum(rate) / SR).astype(int)
    first = np.concatenate([[True], tick[1:] != tick[:-1]])
    held = x[np.maximum.accumulate(np.where(first, np.arange(len(x)), 0))]
    steps = 2.0 ** (bits - 1)
    return np.round(held * steps) / steps


def fold(x, drive):
    """Past the top it comes back down: what a circuit does, not a throat."""
    return np.sin(np.pi / 2 * drive * x + 0.12 * drive)


def duct(x, hz, back, wobble=0.0, turn=0.0):
    """A steel pipe with a pitch of its own."""
    n = len(x)
    delay = SR / hz * (1 + wobble * np.sin(2 * np.pi * turn * np.arange(n) / SR))
    y = x.copy()
    whole = delay.astype(int)
    part = delay - whole
    block = int(delay.min()) - 2
    for i in range(0, n, block):  # Shorter than the delay, so each block only reads what is done
        j = np.arange(i, min(n, i + block))
        a = j - whole[j]
        got = np.where(a >= 0, y[np.maximum(a, 0)], 0) * (1 - part[j]) + np.where(a >= 1, y[np.maximum(a - 1, 0)], 0) * part[j]
        y[j] += back * got
    return peak(y)


def octave_under(x, low=60, high=190):
    """A divider: a flip-flop that turns over at every other swing."""
    y = band(x, low, high)
    up = (y[1:] > 0) & (y[:-1] <= 0)
    state = np.concatenate([[0], np.cumsum(up)]) % 2 * 2.0 - 1
    return peak(band(state * follow(y, 14), 34, 150))


def sweep(x, start, end, back=0.55):
    """A flanger in a steel throat: the comb runs down it as the jaw opens.
    `start`, `end`: its pitch, in hertz."""
    n = len(x)
    delay = SR / np.geomspace(start, end, n)
    j = np.arange(n) - delay
    y = x + 0.85 * np.interp(j, np.arange(n), x, left=0.0)
    return peak(y + back * np.interp(j, np.arange(n), y, left=0.0))


def catch(x, at, slice_s, times, shrink=0.86):
    """The buffer sticks: the same slice again and again, each a bit shorter.
    What it covers is lost; the voice goes on after it."""
    y = x.copy()
    i = round(at * SR)
    size = slice_s
    start = i
    for r in range(times):
        n = round(size * SR)
        piece = x[start : start + n].copy()
        if i + n >= len(x):
            break
        edge = min(90, n // 4)
        piece[:edge] *= np.linspace(0, 1, edge)
        piece[-edge:] *= np.linspace(1, 0, edge)
        y[i : i + n] = piece * (1.0 - 0.08 * r)
        i += n
        size *= shrink
    return y


def chest(ape, carrier, low=62, high=360):
    """What a cry has none of once it's a scream: the box it stands in. The
    reeds' own low end, shaken by the rattle in the ape's throat."""
    shake = follow(band(ape, 200, 5000), 55)
    x = band(carrier, low, high) * (shake / shake.max()) ** 1.15
    return peak(np.tanh(2.4 * peak(x)) + 0.35 * duct(peak(x), 96, 0.6))


def rattle(x, much):
    """The flutter in the throat, 18 to 70 a second, made deeper."""
    fast, slow = follow(x, 70), follow(x, 11)
    return peak(x * np.clip(fast / (slow + 0.03 * slow.max()), 0.12, 2.2) ** much)


def reeds(t, pitch, rng, growl=1.0):
    """What it bellows with: saws that don't quite agree, a growl an octave
    under them that bends its own pitch, and a motor's whine wound up by the
    effort."""
    x = np.zeros_like(t)
    for detune, gain in [(1.0, 1.0), (1.009, 0.7), (1.498, 0.35)]:
        drift = np.interp(t, np.linspace(0, t[-1], 40), rng.normal(0, 0.004, 40))
        ph = np.cumsum(pitch * detune * (1 + drift)) / SR + rng.random()
        x += gain * (2 * (ph % 1) - 1)
    ph = 2 * np.pi * np.cumsum(pitch) / SR
    bend = np.interp(t / t[-1], [0, 0.12, 0.35, 0.6, 1], [1, 5, 2.5, 6, 1.5])
    x += growl * 1.3 * np.tanh(3 * np.sin(0.5 * ph + bend * np.sin(ph * 0.5 + 0.8 * np.sin(ph * 0.25))))
    x += 0.5 * np.sign(np.sin(7.02 * ph + 2.2 * np.sin(1.762 * ph)))
    return peak(x) + 0.12 * noise(t, 2600, 9000)


STEEL = [311, 467, 702, 958, 1287, 1733, 2291, 3067, 3911, 5203, 6640]


def steel(t, pitch, rng):
    """A second mouthful: partials that belong to a girder, not to a note."""
    bend = pitch / pitch.max()
    x = np.zeros_like(t)
    for f in STEEL:
        f *= rng.uniform(0.98, 1.02)
        ph = 2 * np.pi * np.cumsum(f * (0.72 + 0.28 * bend)) / SR
        x += np.sin(ph + 1.4 * np.sin(ph * 0.0713) + rng.random() * 6) * (f / 311) ** -0.15
    return peak(x)


def horn(x, drive=1.5, bright=1.0):
    """The driver and its housing. Low and high are pushed apart from each
    other: one driver would let the chest swallow the edge."""
    low = np.tanh(peak(band(x, 48, 420)) * drive * 1.1)
    mid = np.tanh(peak(band(x, 380, 2600)) * drive * 1.5 + 0.2) - np.tanh(0.2)
    top = np.tanh(peak(band(x, 2300, 11000)) * drive * 1.6)
    y = 0.8 * low + 1.0 * mid + 0.42 * bright * top
    for delay, gain in [(0.0041, 0.24), (0.0097, -0.17), (0.0163, 0.14), (0.031, 0.1), (0.047, 0.07)]:
        i = round(delay * SR)
        y[i:] += gain * y[:-i]
    return peak(y)


# How much of each. A listening model (CLAP) scored some 220 mixes against
# descriptions of animals and of machines, 2026-12-31. What held in both
# searches: ring the whole voice, let little of the ape itself through, and move its
# pitch in steps.
MIX = {"voice": 0.06, "bite": 0.2, "vocoder": 1.0, "bands": 20, "speed": 42, "growl": 0.3, "steel": 1.0, "shifter": 0.12,
       "clock": 0.5, "duct": 0.7, "chest": 0.95, "under": 0.4, "ring": 0.5, "chop": 0.5, "edge": 0.5, "steps": 1.0}


def stepped(pitch, much, every=0.055):
    """A pitch set by a controller: it moves in jumps, not in a glide."""
    n = round(every * SR)
    held = pitch[(np.arange(len(pitch)) // n) * n]
    held = 2 ** (np.round(np.log2(held / 55) * 12 / 1.5) * 1.5 / 12) * 55
    b, a = signal.butter(1, 60, fs=SR)
    return signal.filtfilt(b, a, pitch ** (1 - much) * held**much)


def distort(voice, u, k, rng):
    """Parallel distortion. Leave the breath and vowel changes in the dry path."""
    pitch = np.interp(u, [0, 0.2, 0.6, 0.7, 1], [63, 148, 131, 187, 48]) * k
    metal = duct(shift(voice, stepped(pitch, 1)), 133 * k, 0.76, 0.033, 5.6)
    # Change the sample clock every 16–20 ms so the grit breaks up into grains.
    rates = rng.choice([4200, 5100, 6900, 7400, 8100, 9300], 120)
    grit = clock(fold(metal + voice, 1.5), rates[(len(rates) * u).astype(int)], 4)
    return metal + 0.5 * peak(band(grit, 680, 7200))


def edge(x, ape, k):
    """What the driver's own electronics add on top: a hard, dry rasp, open
    only while the mouth is."""
    y = np.sign(x) * np.abs(x) ** 0.4
    y = band(clock(y, 11500 * k, 4), 2300, 9500)
    open_ = follow(band(ape, 300, 5000), 60)
    return peak(y * open_ / open_.max())


def machine(ape, pitch, rng, k=1.0, amounts=None, sag=0.72):
    """The ape's cry as the machine says it: the vocoder and the steel are the
    voice, the clock is heard as it starts and as the power goes (`sag`), the
    ape itself only in the bite at the front."""
    a = MIX | (amounts or {})
    n = len(ape)
    t = np.arange(n) / SR
    u = t / t[-1]
    drag = np.interp(u, [0, sag, 1], [1, 1, 0.4])
    size = follow(ape, 14)
    size /= size.max()
    pitch = stepped(pitch, a["steps"])
    source = reeds(t, pitch * drag, rng, a["growl"])
    said = vocode(ape, source, a["bands"], speed=a["speed"])
    said = sweep(fold(said, 1.35), 260 * k, 900 * k)
    out = a["vocoder"] * said
    out += a["steel"] * np.tanh(1.8 * vocode(ape, steel(t, pitch * drag, rng), a["bands"], 240, speed=a["speed"]))
    out += a["voice"] * fold(ape, 1.2) * np.interp(u, [0, 0.12, 0.3, 1], [1, 1, a["bite"], a["bite"]])
    # High up, the partials slide against each other like sheet steel.
    moved = shift(ape, np.interp(u, [0, 0.2, 1], [40, 260, 90]) * k) * (1 - 0.6 * (np.sin(2 * np.pi * np.cumsum(43 * k * drag) / SR) > 0.1))
    out += a["shifter"] * band(moved, 900, 9000)
    ticks = clock(fold(ape + 0.6 * said, 1.5), np.interp(u, [0, 0.09, 0.2, sag, 1], [900, 5200, 7600, 5200, 1100]), 5)
    out += a["clock"] * band(ticks, 140, 11000) * np.interp(u, [0, 0.05, 0.16, sag - 0.1, sag + 0.1, 1], [1, 1, 0.3, 0.3, 1, 1])
    out += a["duct"] * duct(np.tanh(1.6 * said), 131 * k, 0.78, 0.03, 4.1) * np.interp(u, [0, 0.3, 1], [0.4, 1, 1])
    out = peak(peak(out) + a["edge"] * edge(said, ape, k))
    # The ring of a mains-fed amplifier, and a relay that can't hold.
    out *= 1 - a["ring"] + a["ring"] * np.sqrt(2) * np.sin(2 * np.pi * np.cumsum(np.interp(u, [0, 0.3, sag, 1], [90, 152, 118, 33]) * k) / SR)
    gate = np.sin(2 * np.pi * np.cumsum(np.interp(u, [0, 0.2, 0.6, 1], [31, 17, 26, 8]) * k) / SR)
    out *= 1 - a["chop"] * np.interp(u, [0, 0.14, 0.24, 1], [0, 0, 1, 1]) * (0.5 - 0.5 * np.tanh(6 * gate + 2))
    out += a["chest"] * chest(ape, source) + a["under"] * octave_under(ape) * size
    return peak(out)
