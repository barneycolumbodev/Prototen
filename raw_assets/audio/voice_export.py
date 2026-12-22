"""Raw ElevenLabs takes -> the game's clips (docs/design.md §8.13).

Trims, shapes and levels every take in elevenlabs/lines/ into 24 kHz mono
Ogg, and writes src/ai/voice_lines.gd from voice_script.py. Offline and free.
Used by build_elevenlabs_voices.py --stage export.
"""
import concurrent.futures as cf
import json
import os
import shutil
import subprocess

import numpy as np

import voice_script as script

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "../.."))
RAW = os.path.join(HERE, "elevenlabs", "lines")
TAKES = os.path.join(HERE, "elevenlabs", "takes")
VOICE = os.path.join(ROOT, "assets/audio/voice")
RADIO = os.path.join(ROOT, "assets/audio/radio")
SR = 24000

# A shout: no chest boom on a phone speaker, presence to cut through gunfire,
# a soft clip and a compressor.
SHOUT = "highpass=f=140,equalizer=f=2500:t=q:w=1.0:g=4,asoftclip=type=tanh:threshold=0.8,acompressor=threshold=0.18:ratio=3:attack=3:release=90"
HELMET = {
    # The pilots shout through a helmet radio, the Vanguard from inside his armour.
    "pilot": SHOUT + ",highpass=f=380,lowpass=f=4300,asoftclip=type=tanh:threshold=0.6",
    "vanguard": SHOUT + ",lowpass=f=5200,aecho=0.9:0.7:11|19:0.32|0.2",
}
HANDLER = "highpass=f=300,highpass=f=300,lowpass=f=3400,lowpass=f=3400,asoftclip=type=tanh:threshold=0.55,acompressor=threshold=0.15:ratio=2.5:attack=5:release=160"
# Loudness of the voiced part, dB below full scale, by what it is: level with
# the clips these replaced.
LEVEL = {"line": -14.0, "enemy_pain": -17.5, "death_scream": -15.0, "burn_scream": -15.0, "death_choke": -18.0,
         "death_groan": -18.0, "death_breath": -23.0, "boss_roar": -12.0, "handler": -15.0}
# Longest a cry may run, seconds; it fades out there.
LONGEST = {"enemy_pain": 1.6, "death_scream": 2.8, "burn_scream": 3.4, "death_choke": 3.0, "death_groan": 3.2, "death_breath": 2.4}


def _pcm(path, chain):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-af", "volume=6dB," + chain, "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def _voiced(x):
    """Per 10 ms: is someone making a sound? And the mean level of those parts, dB."""
    n = SR // 100
    frames = x[:len(x) // n * n].reshape(-1, n)
    db = 10 * np.log10((frames ** 2).mean(1) + 1e-10)
    on = db > max(db.max() - 34, -58)
    return on, 10 * np.log10((frames[on] ** 2).mean() + 1e-10)


def shape(path, voice, bank, kind):
    handler = voice == script.HANDLER
    x = _pcm(path, HANDLER if handler else HELMET.get(voice, SHOUT))
    on, level = _voiced(x)
    at = np.nonzero(on)[0]
    n = SR // 100
    x = x[max(0, at[0] - 1) * n:(at[-1] + 9) * n]
    if bank in LONGEST:
        x = x[:int(LONGEST[bank] * SR)]
    gain = 10 ** ((LEVEL["handler" if handler else "line" if kind == "line" else bank] - level) / 20)
    x = 0.93 * np.tanh(x * gain / 0.93)  # a soft ceiling
    if handler:
        rng = np.random.default_rng(len(x))
        f = np.fft.rfft(rng.standard_normal(len(x)))
        hz = np.fft.rfftfreq(len(x), 1 / SR)
        f *= np.where((hz > 300) & (hz < 3400), 1 / np.sqrt(np.maximum(hz, 1)), 0)
        noise = np.fft.irfft(f, len(x))
        x += noise / (np.abs(noise).max() + 1e-9) * 10 ** (-28 / 20)
    a, z = min(len(x), SR // 250), min(len(x), SR // 14)
    x[:a] *= np.linspace(0, 1, a)
    x[-z:] *= np.linspace(1, 0, z) ** 1.5
    return x.astype(np.float32)


def _gurgle(x, turn):
    """A wet layer under a man choking, following his own throat."""
    path = os.path.join(TAKES, f"layer_gurgle_{turn % 3 + 1}.mp3")
    if not os.path.exists(path):
        return x
    wet = _pcm(path, "highpass=f=180,lowpass=f=5000")
    wet = np.resize(wet / (np.sqrt((wet ** 2).mean()) + 1e-9), len(x))
    k = SR // 20
    voice = np.sqrt(np.convolve(x ** 2, np.ones(k) / k, "same"))
    return x + wet * (voice * 0.45 + 0.012)


def _one(job):
    src, dst, voice, bank, kind = job
    x = shape(src, voice, bank, kind)
    if bank == "death_choke":
        x = _gurgle(x, script.voices().index(voice)).astype(np.float32)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", dst], input=x.tobytes(), check=True)
    return len(x) / SR


def falls():
    """body_fall_4..6: recorded-sounding drops beside the three synthesized ones."""
    for n in (1, 2, 3):
        src = os.path.join(TAKES, f"fall_{n}.mp3")
        if not os.path.exists(src):
            continue
        x = _pcm(src, "highpass=f=45")
        on, level = _voiced(x)
        at = np.nonzero(on)[0]
        x = x[at[0] * SR // 100:][:int(1.1 * SR)] * 10 ** ((-22.0 - level) / 20)
        x = 0.8 * np.tanh(x / 0.8)
        z = SR // 6
        x[-z:] *= np.linspace(1, 0, z) ** 1.5
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "pcm_s16le",
                        os.path.join(ROOT, f"assets/audio/sfx/body_fall_{n + 3}.wav")], input=x.astype(np.float32).tobytes(), check=True)


def export(handler_rows, only=None):
    jobs, missing = [], []
    for voice, rows in script.pick().items():
        for kind, bank, i, _, _ in rows:
            jobs.append((f"{voice}/{bank}_{i}", os.path.join(VOICE, voice, f"{bank}_{i}.ogg"), voice, bank, kind))
    count = {}
    for _, key, _, _ in handler_rows:
        count[key] = count.get(key, 0) + 1
    for _, key, i, _ in handler_rows:
        name = key if count[key] == 1 else f"{key}_{i}"  # RadioLines.clip_id
        jobs.append((f"{script.HANDLER}/{key}_{i}", os.path.join(RADIO, name + ".ogg"), script.HANDLER, key, "line"))
    ready = []
    for key, *rest in jobs:
        src = os.path.join(RAW, key + ".opus")
        if not os.path.exists(src):
            missing.append(key)
        elif not only or rest[1] in only or key.split("/")[0] in only or key in only:
            ready.append((src, *rest))
    with cf.ProcessPoolExecutor(4) as pool:
        seconds = sum(pool.map(_one, ready, chunksize=8))
    # A clip nobody says any more would still ship.
    wanted = {j[1] for j in jobs}
    for voice in script.voices():
        folder = os.path.join(VOICE, voice)
        for f in os.listdir(folder) if os.path.isdir(folder) else []:
            if f.endswith(".ogg") and os.path.join(folder, f) not in wanted:
                os.remove(os.path.join(folder, f))
    falls()
    write_gd()
    print(f"{len(ready)} clips, {seconds / 60:.1f} minutes; {len(missing)} takes missing {missing[:8]}")


def _names(names):
    return "[" + ", ".join(f'&"{n}"' for n in names) + "]"


def _bank(rows):
    return "[" + ", ".join(json.dumps(r[0], ensure_ascii=False) for r in rows) + "]"


def write_gd():
    routine = list(script.LINES)[:19]
    lines = "\n".join(f'\t&"{k}": {_bank(v[1])},' for k, v in script.LINES.items())
    vocals = "\n".join(f'\t&"{k}": {_bank(v)},' for k, v in script.VOCALS.items())
    yue = "\n".join(f'\t&"{k}": {[i for i, l in enumerate(v[1]) if script.is_cantonese(l[1])]},' for k, v in script.LINES.items())
    with open(os.path.join(ROOT, "src/ai/voice_lines.gd"), "w", encoding="utf-8") as f:
        f.write(f'''class_name VoiceLines
extends RefCounted
## Generated by raw_assets/audio/build_elevenlabs_voices.py from
## voice_script.py: don't edit by hand. What the enemies say, as subtitles
## (English, whatever is spoken), and who speaks.
## Clip: res://assets/audio/voice/<voice>/<situation>_<n>.ogg, n = the line's
## number. A voice has only some of a situation's lines (VoiceBank.recorded).

const DIR: String = "res://assets/audio/voice/"
## The everyday gunmen: whoever has no voice_pool of his own.
const VOICES: Array[StringName] = {_names(script.POOL)}
## Everyone.
const CAST: Array[StringName] = {_names(script.voices())}
## Everyday shouts; the rest are reactions to the operative's hardware, or a role's own.
const LEGACY: Array[StringName] = {_names(routine)}
const LINES: Dictionary[StringName, Array] = {{
{lines}
}}
## Which of them are spoken in Cantonese, at least in part.
const CANTONESE: Dictionary[StringName, Array] = {{
{yue}
}}
## Cries. The banks are Sfx's; words, all Cantonese, only where there's a subtitle.
const VOCALS: Dictionary[StringName, Array] = {{
{vocals}
}}


static func path(voice: StringName, situation: StringName, index: int) -> String:
	return "%s%s/%s_%d.ogg" % [DIR, voice, situation, index]


static func is_cantonese(situation: StringName, index: int) -> bool:
	return index in CANTONESE.get(situation, [])
''')


if __name__ == "__main__":
    shutil.which("ffmpeg") or exit("needs ffmpeg")
    write_gd()
