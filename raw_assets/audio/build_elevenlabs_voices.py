#!/usr/bin/env python3
"""Triad voices, screams and deaths from ElevenLabs (docs/design.md §8.13).

Paid. Ask the owner first and say how many calls (CLAUDE.md §1). Reads
elevenlabs/cast.json and writes, next to it:
  takes/<voice>_<callout|scream|death>.mp3   raw takes, exactly as returned
  takes/<voice>_preview_<n>.mp3              the three candidates of a designed voice
  takes/sfx_*.mp3
  ledger.json   every paid call: text hash, credits, request; the voice ids

A take whose text, voice, model and settings are unchanged is never bought
twice. --cap stops the run before the ledger's total passes that many credits.
The key is a network secret: the proxy adds the xi-api-key header.

  python3 raw_assets/audio/build_elevenlabs_voices.py --stage voices|takes|sfx --cap 10000
"""
import argparse
import base64
import concurrent.futures as cf
import hashlib
import json
import os
import re
import subprocess
import threading
import time
import urllib.error
import urllib.request

import voice_script as script

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "elevenlabs")
TAKES = os.path.join(HERE, "takes")
RAW = os.path.join(HERE, "lines")
LEDGER = os.path.join(HERE, "ledger.json")
ROOT = os.path.normpath(os.path.join(HERE, "../../.."))
API = "https://api.elevenlabs.io"
FORMAT = "mp3_44100_192"
LINE_FORMAT = "mp3_44100_128"
KINDS = ("callout", "scream", "death")
LOCK = threading.Lock()


class Cap(Exception):
    pass


def load(path, default):
    return json.load(open(path, encoding="utf-8")) if os.path.exists(path) else default


def save(ledger):
    tmp = LEDGER + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(ledger, f, ensure_ascii=False, indent=1, sort_keys=True)
    os.replace(tmp, LEDGER)


def call(method, path, body=None):
    """One request. Retries only refusals that cost nothing (429 and 5xx)."""
    data = None if body is None else json.dumps(body).encode()
    for attempt in range(4):
        req = urllib.request.Request(API + path, data=data, method=method, headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=90) as r:
                return r.read(), r.headers
        except urllib.error.HTTPError as e:
            text = e.read().decode(errors="replace")[:500]
            if (e.code == 429 or e.code >= 500) and attempt < 3:
                time.sleep(3 * (attempt + 1))
                continue
            raise RuntimeError(f"{e.code} {path}: {text}") from None


def paid(ledger, cap, key, path, body, estimate):
    """Buy one generation, or return None if the same one is already in the ledger."""
    digest = hashlib.sha256(json.dumps([path, body], sort_keys=True).encode()).hexdigest()
    with LOCK:
        old = ledger["calls"].get(key)
        if old and old["sha256"] == digest:
            return None
        if ledger["credits"] + ledger.get("held", 0) + estimate > cap:
            raise Cap(f"{key}: would pass the {cap} credit cap")
        ledger["held"] = ledger.get("held", 0) + estimate
    try:
        raw, headers = call("POST", path, body)
    except Exception:
        with LOCK:
            ledger["held"] -= estimate
        raise
    cost = headers.get("character-cost")
    with LOCK:
        ledger["held"] -= estimate
        credits = int(float(cost)) if cost else estimate
        ledger["credits"] += credits
        ledger["calls"][key] = {"sha256": digest, "credits": credits, "reported": bool(cost), "model": body.get("model_id")}
        if body.get("seed"):
            ledger["calls"][key]["seed"] = body["seed"]
        save(ledger)
    return raw


def write(name, raw):
    with open(os.path.join(TAKES, name + ".mp3"), "wb") as f:
        f.write(raw)


def add_voice(cast, ledger, cap, v):
    vid = v["id"]
    if vid in ledger["voices"]:
        return f"{vid}: have it"
    if "library" in v:
        raw, _ = call("POST", f"/v1/voices/add/{v['owner']}/{v['library']}", {"new_name": f"Triad {v['name']}", "bookmarked": False})
        entry = {"voice_id": json.loads(raw)["voice_id"], "source": "library"}
    else:
        raw = paid(ledger, cap, f"{vid}_design", f"/v1/text-to-voice/design?output_format={FORMAT}",
                   {"voice_description": v["design"], "text": v["sample"], "model_id": cast["design_model"], "guidance_scale": 5}, len(v["sample"]))
        previews = json.loads(raw)["previews"]
        for i, p in enumerate(previews):
            write(f"{vid}_preview_{i}", base64.b64decode(p["audio_base_64"]))
        entry = {"source": "designed", "previews": [p["generated_voice_id"] for p in previews]}
    with LOCK:
        ledger["voices"][vid] = entry
        save(ledger)
    return f"{vid}: {entry['source']}"


def keep_preview(ledger, v, index):
    """Turn one of a designed voice's previews into a saved voice (free, one slot)."""
    entry = ledger["voices"][v["id"]]
    if "voice_id" in entry:
        return
    raw, _ = call("POST", "/v1/text-to-voice", {"voice_name": f"Triad {v['name']}", "voice_description": v["design"][:900], "generated_voice_id": entry["previews"][index]})
    entry.update(voice_id=json.loads(raw)["voice_id"], preview=index)
    save(ledger)


def take(cast, ledger, cap, v, kind):
    key = f"{v['id']}_{kind}"
    raw = paid(ledger, cap, key, f"/v1/text-to-speech/{ledger['voices'][v['id']]['voice_id']}?output_format={FORMAT}",
               {"text": v[kind], "model_id": cast["model"], "voice_settings": cast["voice_settings"]}, len(v[kind]))
    if raw:
        write(key, raw)
    return f"{key}: {'bought' if raw else 'have it'}"


def spoken(cast, ledger, cap, voice, bank, index, text, redo=0):
    """One line or cry of the game's script. `redo` asks for another reading."""
    key = f"{voice}/{bank}_{index}"
    body = {"text": text, "model_id": cast["model"], "voice_settings": cast["voice_settings"]}
    # Without a language, a line that is all Cantonese may be read with an English mouth.
    if script.is_cantonese(text) and not re.search("[A-Za-z]{2}", re.sub(r"\[[^\]]*\]", "", text)):
        body["language_code"] = "yue"
    if redo:
        body["seed"] = redo
    raw = paid(ledger, cap, key, f"/v1/text-to-speech/{ledger['voices'][voice]['voice_id']}?output_format={LINE_FORMAT}", body, len(text) // 2)
    if raw:
        store(key, raw)
    return f"{key}: {'bought' if raw else 'have it'}"


def store(key, raw):
    """Keep a raw take small enough for the repository: mono Opus, 64 kbit/s."""
    out = os.path.join(RAW, key + ".opus")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "-", "-ac", "1", "-c:a", "libopus", "-b:a", "64k", out], input=raw, check=True)


def handler_lines():
    """The Handler's script is radio_lines.gd itself, so subtitle and voice can't drift."""
    gd = open(os.path.join(ROOT, "src/audio/radio_lines.gd"), encoding="utf-8").read()
    rows = []
    for key, block in re.findall(r'&"(\w+)": \[(.*?)\n\t\]', gd, re.S):
        for i, line in enumerate(re.findall(r'^\t\t"(.*)",$', block, re.M)):
            tag = next(t for k, t in script.HANDLER_TAGS.items() if key.startswith(k))
            text = script.HANDLER_SPOKEN.get(f"{key}_{i}", line).replace("—", "... ")
            assert "%" not in text, text
            rows.append((script.HANDLER, key, i, f"{tag} {text}"))
    return rows


def effect(cast, ledger, cap, s):
    raw = paid(ledger, cap, s["id"], f"/v1/sound-generation?output_format={FORMAT}",
               {"text": s["text"], "duration_seconds": s["seconds"], "prompt_influence": 0.5, "model_id": cast["sfx_model"]}, int(40 * s["seconds"]))
    if raw:
        write(s["id"], raw)
    return f"{s['id']}: {'bought' if raw else 'have it'}"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--stage", choices=("voices", "keep", "takes", "sfx", "lines", "export"), required=True)
    ap.add_argument("--cap", type=int, default=0, help="most credits the ledger may reach")
    ap.add_argument("--only", nargs="*", help="voice or effect ids")
    ap.add_argument("--keys", nargs="*", help="stage lines: only these takes, e.g. ming/contact_2")
    ap.add_argument("--redo", type=int, default=0, help="stage lines: buy the --keys again with this seed")
    ap.add_argument("--pick", nargs="*", default=[], help="stage keep: voice=preview index")
    a = ap.parse_args()
    if a.stage == "export":
        import voice_export
        voice_export.export(handler_lines(), set((a.only or []) + (a.keys or [])))
        return
    os.makedirs(TAKES, exist_ok=True)
    cast = load(os.path.join(HERE, "cast.json"), None)
    ledger = load(LEDGER, {"credits": 0, "calls": {}, "voices": {}})
    ledger["held"] = 0
    voices = [v for v in cast["voices"] if not a.only or v["id"] in a.only]
    if a.stage == "keep":
        picks = dict(p.split("=") for p in a.pick)
        for v in voices:
            if v["id"] in picks:
                keep_preview(ledger, v, int(picks[v["id"]]))
        return
    if a.stage == "voices":
        jobs = [(add_voice, v) for v in voices]
    elif a.stage == "takes":
        jobs = [(take, v, k) for v in voices for k in KINDS if k in v]
    elif a.stage == "lines":
        rows = [(v, r[1], r[2], r[4]) for v, takes in script.pick().items() for r in takes] + handler_lines()
        wanted = set(a.keys or [])
        jobs = [(spoken, *r, a.redo) for r in rows if (not a.only or r[0] in a.only) and (not wanted or f"{r[0]}/{r[1]}_{r[2]}" in wanted)]
        if not a.redo:  # takes already bought again keep their seed
            jobs = [(*j[:-1], ledger["calls"].get(f"{j[1]}/{j[2]}_{j[3]}", {}).get("seed", 0)) for j in jobs]
        if len(wanted) > len(jobs) and wanted:
            print("no such take:", wanted - {f"{j[1]}/{j[2]}_{j[3]}" for j in jobs})
    else:
        jobs = [(effect, s) for s in cast["sfx"] if not a.only or s["id"] in a.only]
    failed = 0
    with cf.ThreadPoolExecutor(5) as pool:  # Creator allows five at once
        futures = [pool.submit(j[0], cast, ledger, a.cap, *j[1:]) for j in jobs]
        for f in futures:
            try:
                said = f.result()
                if a.stage != "lines" or len(jobs) < 60:
                    print(said)
            except Exception as e:
                failed += 1
                print("FAILED", e)
    ledger.pop("held", None)
    save(ledger)
    print(f"{ledger['credits']} credits so far, {len(ledger['calls'])} paid calls, {failed} failed")


if __name__ == "__main__":
    main()
