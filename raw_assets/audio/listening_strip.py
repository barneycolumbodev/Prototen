"""Lay sounds out on a line to listen to: an OGG under 700 KB and a text file
saying what plays when. Used for docs/previews; the game never loads these.

    strip = Strip()
    strip.say("Dry fire, before")          # a heading, no sound
    strip.add("Five-seveN", "assets/audio/sfx/dry_fire_1.wav", gap=0.5)
    strip.write("docs/previews/polish2/hands")
"""
from pathlib import Path
import subprocess

import numpy as np

import _real_gun as g

SR = g.SR


class Strip:
    def __init__(self, lead=0.3):
        self.parts, self.lines, self.at = [], [], lead

    def say(self, text):
        self.lines.append(f"\n{text}")

    def add(self, label, sound, gap=0.4, db=0.0):
        """`sound`: a WAV path or samples (n, channels). `gap` s of quiet after it."""
        self.at = self.lay(label, sound, self.at, db) + gap

    def lay(self, label, sound, at, db=0.0):
        """The same at a given time, over what is there. Returns where it ends."""
        x = sound if isinstance(sound, np.ndarray) else g.load(str(Path(sound).parent), Path(sound).name)
        if x.shape[1] == 1:
            x = np.repeat(x, 2, axis=1)
        self.parts.append((round(at * SR), x * 10 ** (db / 20)))
        if label:
            self.lines.append(f"{at:6.1f} s  {label}")
        return at + len(x) / SR

    def write(self, path, peak_db=-1.0, quality=4, limit_kb=700):
        out = np.zeros((max(a + len(x) for a, x in self.parts) + SR // 5, 2))
        for a, x in self.parts:
            out[a:a + len(x)] += x
        out = g.limit(out, peak_db)
        ogg = Path(str(path) + ".ogg")
        ogg.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run([g.ffmpeg(), "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", str(quality), str(ogg)],
                       input=out.astype(np.float32).tobytes(), check=True)
        Path(str(path) + ".txt").write_text("\n".join(self.lines).strip() + "\n")
        kb = ogg.stat().st_size / 1024
        if kb > limit_kb:
            raise SystemExit(f"{ogg} is {kb:.0f} KB, over {limit_kb}")
        print(f"{ogg}: {len(out) / SR:.1f} s, {kb:.0f} KB")
