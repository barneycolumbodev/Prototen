#!/usr/bin/env python3
"""What the slowest frames of a fight were doing, one by one.

usage: tools/perf_spikes.py <map> [seconds] [--top=12] [-- probe args]
Plays the performance probe's fight headless and listens on the debugger
connection as the editor does, which sends every frame's script costs. Prints
the costs added up over the slowest frames, then the slowest frames themselves.
"""
import collections
import os
import socket
import struct
import subprocess
import sys
import threading

args = sys.argv[1:]
extra = args[args.index("--") + 1:] if "--" in args else []
args = args[:args.index("--")] if "--" in args else args
top = next((int(a[6:]) for a in args if a.startswith("--top=")), 12)
rest = [a for a in args if not a.startswith("--")]
level = rest[0]
seconds = rest[1] if len(rest) > 1 else "30"
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def pad(n):
    return (n + 3) & ~3


def encode(v):
    if isinstance(v, bool):
        return struct.pack("<II", 1, int(v))
    if isinstance(v, int):
        return struct.pack("<Ii", 2, v)
    if isinstance(v, str):
        b = v.encode()
        return struct.pack("<II", 4, len(b)) + b + b"\0" * (pad(len(b)) - len(b))
    return struct.pack("<II", 28, len(v)) + b"".join(encode(x) for x in v)


def decode(b, o):
    head, = struct.unpack_from("<I", b, o)
    kind, wide = head & 0xFF, head & 0x10000
    o += 4
    if kind == 0:
        return None, o
    if kind == 1:
        return bool(struct.unpack_from("<I", b, o)[0]), o + 4
    if kind == 2:
        return struct.unpack_from("<q" if wide else "<i", b, o)[0], o + (8 if wide else 4)
    if kind == 3:
        return struct.unpack_from("<d" if wide else "<f", b, o)[0], o + (8 if wide else 4)
    if kind in (4, 21):
        n, = struct.unpack_from("<I", b, o)
        return b[o + 4:o + 4 + n].decode(errors="replace"), o + 4 + pad(n)
    if kind == 28:
        n, = struct.unpack_from("<I", b, o)
        n &= 0x7FFFFFFF
        o += 4
        out = []
        for _ in range(n):
            v, o = decode(b, o)
            out.append(v)
        return out, o
    raise ValueError("variant type %d" % kind)


server = socket.create_server(("127.0.0.1", 0))
port = server.getsockname()[1]
game = subprocess.Popen(
    [os.environ.get("GODOT", "godot"), "--headless", "--fixed-fps", "60", "--path", root,
     "--remote-debug", "tcp://127.0.0.1:%d" % port, "res://src/levels/%s/%s.tscn" % (level, level),
     "--", "--perf=" + seconds] + extra,
    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
server.settimeout(60)
peer, _ = server.accept()
names, frames, buf = {}, [], b""
peer.settimeout(60)
seen, said = collections.Counter(), []


def listen():
    for line in game.stdout:
        said.append(line)
        if line.startswith("perf: measuring"):
            # Only now: profiling the engine's own calls crashes Godot while threads load.
            order = encode(["profiler:servers", 1, [True, [512, True]]])
            peer.sendall(struct.pack("<I", len(order)) + order)


threading.Thread(target=listen, daemon=True).start()
while True:
    try:
        data = peer.recv(1 << 20)
    except (socket.timeout, ConnectionError):
        break
    if not data:
        break
    buf += data
    while len(buf) >= 4:
        size, = struct.unpack_from("<I", buf)
        if len(buf) < 4 + size:
            break
        try:
            msg, _ = decode(buf, 4)
        except ValueError:
            msg = None
        buf = buf[4 + size:]
        if not msg:
            continue
        seen[msg[0]] += 1
        if msg[0] == "servers:function_signature":
            names[msg[2][1]] = msg[2][0]
        elif msg[0] == "servers:profile_frame":
            d = msg[2]
            at = 7
            for _ in range(d[6]):
                at += 2 + d[at + 1]
            calls = d[at + 1:at + 1 + d[at]]
            frames.append((d[0], d[1] * 1000, d[4] * 1000, d[3] * 1000, d[5] * 1000,
                           [(calls[i], calls[i + 1], calls[i + 2] * 1000, calls[i + 3] * 1000) for i in range(0, len(calls), 5)]))
game.wait(10)


def short(i):
    n = names.get(i, "?%s" % i).replace("res://", "")
    parts = n.split("::")
    return "%s:%s %s" % (parts[0].split("/")[-1], parts[1], parts[2]) if len(parts) > 2 else n


fight = frames[5:-3]
if not fight:
    sys.exit("no frames in %s; the game said:\n" % dict(seen) + "".join(said)[-800:])
order = sorted(fight, key=lambda f: -f[1])
times = sorted(f[1] for f in fight)
print("%d frames: p50 %.2f ms, p95 %.2f, p99 %.2f, worst %.2f" % (
    len(times), times[len(times) // 2], times[int(len(times) * 0.95)], times[int(len(times) * 0.99)], times[-1]))
usual = collections.Counter()
for f in fight:
    for i, _, own, _ in f[5]:
        usual[i] += own / len(fight)
slow = order[:max(len(order) // 50, 5)]
more, runs, whole = collections.Counter(), collections.Counter(), collections.Counter()
for f in slow:
    for i, n, own, total in f[5]:
        more[i] += (own - usual[i]) / len(slow)
        whole[i] += total / len(slow)
        runs[i] += n / len(slow)
print("\nThe slowest 2 %% (%d frames, %.1f ms on average) spend this much more than usual:" % (len(slow), sum(f[1] for f in slow) / len(slow)))
for i, ms in more.most_common(40):
    print("  %+6.2f ms own  %6.2f total  %6.2f calls  %s" % (ms, whole[i], runs[i], short(i)))
once = {}
for f in fight:
    for i, n, own, total in f[5]:
        if total > once.get(i, (0,))[0]:
            once[i] = (total, own, n, f[0])
print("\nWorst frame of each function (over 1 ms):")
for i, (total, own, n, at) in sorted(once.items(), key=lambda c: -c[1][0])[:45]:
    if total > 1.0:
        print("  %6.2f total %6.2f own %3d calls  frame %d  %s" % (total, own, n, at, short(i)))
if "--full" in args:
    print("\nEvery call over 0.05 ms in the slowest frames (total, then its own):")
    for f in slow[:top]:
        print("frame %d: %.1f ms" % (f[0], f[1]))
        for i, n, own, total in sorted(f[5], key=lambda c: -c[3]):
            if total > 0.05:
                print("      %6.2f total %5.2f own %3d x %s" % (total, own, n, short(i)))
    sys.exit()
print("\nThe slowest frames:")
for f in slow[:top]:
    print("frame %d: %.1f ms, physics tick %.1f, scripts %.1f" % (f[0], f[1], f[2], f[4]))
    for i, n, own, total in sorted(f[5], key=lambda c: -c[2])[:9]:
        print("      %5.2f own %6.2f total %3d x %s" % (own, total, n, short(i)))
