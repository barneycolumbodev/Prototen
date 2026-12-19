"""Render the Fenrir's stereo cues from GRAFT's sound banks.
The MG42 and .44 layers use CC BY recordings. See CREDITS.md and the
credits in src/audio/sound_credits.gd for sources and attribution.
Run python3 raw_assets/audio/build_fenrir_sfx.py from the project root.
The rear stop and closing slam play off the animated travel in PlayerWeapon.
"""
import numpy as np
from scipy.io import wavfile
from scipy import signal

import _real_gun as rg

OUT = "assets/audio/sfx"
SR = rg.SR


def take(name, speed=1., k=1, start=0.):
    sr, x = wavfile.read(f"{OUT}/{name}_{k}.wav")
    x = x.astype(float) / 32768
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    if sr != SR:
        x = signal.resample_poly(x, SR, sr, axis=0)
    return rg.pitch(x[round(start*SR):], speed)


def mix(seconds, *layers):
    out = np.zeros((round(seconds*SR), 2))
    for x, gain, delay in layers:
        a = round(SR*delay)
        n = min(len(x), len(out)-a)
        out[a:a+n] += rg.normalize(x[:n], 0.) * gain
    return rg.fade(out, .00035, min(.08, seconds*.25))


def save(name, x, peak=-2., level=None):
    rg.save(OUT, "fenrir"+name, x, peak, level=level)


for i in range(1,4):
    ratio = 1.12 + .023*i
    crack = rg.highpass(take("mg42_shot", .99, i), 1400)
    body = rg.decay(take("m14_shot", ratio, i), .042, .075)
    punch = rg.lowpass(take("magnum44_shot", 1.19, i), 510)
    shot = mix(.44, (crack,.47,0), (body,.95,.001), (rg.decay(punch,.052,.047),.62,.004))
    shot = rg.weight(shot, body_hz=173, body_db=3.5, low_gain=.32, thump_gain=.31, thump_hz=61)
    save(f"_shot_{i}", shot, -.8, (-9.,.095))
    blast = take("spas12_shot", ratio, i)
    snap = rg.highpass(take("aug_shot", 1., i), 2100)
    sub = mix(.95, (rg.decay(blast,.13,.22),1.,0), (snap,.45,.0015), (punch,.79,.008),
              (rg.lowpass(blast,1500),.16,.066))
    sub = rg.weight(sub, body_hz=140, body_db=4, low_gain=.56, thump_gain=.48, thump_hz=44, thump_tau=.082)
    save(f"10_shot_{i}", sub, -.5, (-8.,.105))
save("_tail_1", rg.fade(rg.lowpass(take("m14_tail",1.17),3200),.03,.3), -8.)
save("10_tail_1", rg.fade(take("spas12_tail",1.08),.04,.36), -6.)


def steel(first, second, duration, pitch, hz):
    # Cut to the transient so the hit lands on the same frame as the animation.
    a,b = (take(name, pitch, start=t) for name,t in (first,second))
    x = mix(duration, (a,1.,0.), (b,.60,.007))
    return rg.weight(rg.highpass(x, 92), body_hz=hz, body_db=5., low_gain=.34, thump_gain=.13, thump_hz=107)


back = ("spas12_pump_back",.099)
front = ("spas12_pump_forward",.106)
snap = ("mp40_slide_release",.067)
lock = ("governor_lever_close",.058)
save("_back_1",steel(back,lock,.105,1.23,340),-4.)
save("_slam_1",steel(snap,front,.145,1.08,460),-3.)
save("_cant_1",steel(lock,back,.092,.86,650),-6.)
save("_ready_1",steel(front,snap,.19,.94,480),-6.)
save("_slide_release_1",steel(back,snap,.152,1.19,360),-5.)
for name in ("dry_fire","mag_out","mag_in","reload_start","reload_cancel"):
    save(f"_{name}_1",rg.fade(take("m14_"+name,1.16),.0004,.028),-4.)
