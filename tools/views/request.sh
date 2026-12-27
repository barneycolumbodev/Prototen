#!/bin/bash
# Run via Views on an isolated recording branch. Game files are unchanged.
set -euo pipefail
export GRAFT_FIXED_FPS=24
w=$(mktemp -d)
if command -v ffmpeg >/dev/null; then
    ff=ffmpeg
else
    pip install -q --break-system-packages imageio-ffmpeg
    ff=$(python3 -c 'import imageio_ffmpeg;print(imageio_ffmpeg.get_ffmpeg_exe())')
fi

cat > edge.tscn <<'SCENE'
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://edge.gd" id="1"]

[node name="Replay" type="Node"]
script = ExtResource("1")
SCENE
cat > edge.gd <<'SCRIPT'
extends Node

var scene: FreighterMap
var enemy: Enemy
var frame := 0
var active := false

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	seed(3712)
	scene = (load("res://src/levels/freighter/freighter.tscn") as PackedScene).instantiate() as FreighterMap
	scene.autostart_spawns = false
	add_child(scene)
	Settings.music_level = 0
	var p := scene.player
	p.invulnerable = true
	p.global_position = Vector3(14.1, 0.04, 3.4)
	p.set_view(-0.45, -0.06)
	p.reset_camera_smoothing()
	enemy = Enemy.new()
	enemy.passive = true
	enemy.look_seed = 41
	enemy.position = p.global_position + Vector3(sin(0.45), 0, -cos(0.45)) * 1.42
	scene.add_child(enemy)
	enemy.face(-0.45)
	scene.overboard.connect(func(_e: Enemy) -> void: print("CLEAR ", frame, " voice pitch ", _e.mouth.pitch_scale, " alive ", _e.alive, " ms ", TimeControl.now_ms()))
	scene.splash.connect(func(at: Vector3) -> void: print("SPLASH ", frame, " ", at, " ms ", TimeControl.now_ms()))
	if scene._report:
		scene._report.hide()
	active = true

func _process(_delta: float) -> void:
	if not active:
		return
	frame += 1
	var p := scene.player
	if frame in [14, 83]:
		Input.action_press(&"clinch")
	if frame in [16, 85]:
		Input.action_release(&"clinch")
	if frame == 41:
		Input.action_press(&"move_forward", 0.5)
	if (frame > 41 and p.global_position.x >= 15.15) or frame == 67:
		Input.action_release(&"move_forward")
	var yaw := lerpf(-0.45, -PI * 0.5, smoothstep(28, 44, frame))
	var pitch := lerpf(-0.06, -0.54, smoothstep(47, 61, frame))
	p.set_view(yaw, lerpf(pitch, -0.92, smoothstep(90, 121, frame)))
	if frame % 5 == 0:
		print(frame, " ", p.global_position, " ", p.clinch.last_move, " ", p.clinch.throw_label() if p.clinch.is_holding() else "", " ", enemy.body.chest_position() if is_instance_valid(enemy) else Vector3.ZERO, " kills ", p.clinch.kills)
	if frame >= 150:
		get_tree().quit()
SCRIPT

# Validate the inputs at the film frame rate, including the actual move id and water contact.
check_shot() {
    timeout 120 godot --headless --fixed-fps 24 --quit-after 165 res://edge.tscn -- --nospawn --god > "$OUT/dry.log" 2>&1
    tail -38 "$OUT/dry.log"
    grep -q 'spike_ledge' "$OUT/dry.log" && grep -q SPLASH "$OUT/dry.log" && grep -q "kills 1" "$OUT/dry.log"
}
if ! check_shot; then
    # Fallback to the placement in test_freighter's over-the-edge regression.
    cp "$OUT/dry.log" "$OUT/first.log"
    sed -i -e 's/forward", 0.5/forward", 1.0/' -e 's/>= 15.15/>= 15.55/' -e 's/14.1, 0.04, 3.4/14.1, 0.04, -7.0/' -e 's/-0.45/-1.5707963/g' -e 's/sin(0.45)/1.0/' -e 's/-cos(0.45)/0.0/' -e 's/-0.54/-0.69/' edge.gd
    check_shot
fi

for icd in /usr/share/vulkan/icd.d/lvp_icd*.json; do
    if [ -f "$icd" ]; then export VK_ICD_FILENAMES="$icd"; break; fi
done
timeout 1700 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-method mobile --rendering-driver vulkan \
    --resolution 1280x720 --write-movie "$w/p.png" --fixed-fps 24 --quit-after 165 res://edge.tscn -- --nospawn --god >"$OUT/film.log" 2>&1
tail -48 "$OUT/film.log"
"$ff" -hide_banner -loglevel error -framerate 24 -i "$w/p%08d.png" -i "$w/p.wav" \
    -c:v libx264 -pix_fmt yuv420p -crf 15 -c:a aac -b:a 160k -movflags +faststart -metadata title="GRAFT | Deadweight - Over the Edge" "$OUT/Deadweight-over-the-edge.mp4"
"$ff" -hide_banner -i "$OUT/Deadweight-over-the-edge.mp4" -af volumedetect -f null - 2>&1 | tail -28
"$ff" -loglevel error -i "$OUT/Deadweight-over-the-edge.mp4" -ac 1 -ar 16000 "$w/audio.wav"
python3 - "$w" "$OUT" <<'PY'
from PIL import Image
import sys, glob, io, os, base64
w,out = sys.argv[1:]
frames = sorted(glob.glob(w+"/p*.png"))
for n in [9,25,49,73,89,94,98,102,106,110,115,120,125,130,139,147]:
    im = Image.open(frames[n]).convert("RGB")
    im.thumbnail((768,432))
    buf = io.BytesIO()
    im.save(buf,"JPEG",quality=86)
    with open(f"{out}/f{n}.txt","w") as f:
        print(base64.b64encode(buf.getvalue()).decode(),file=f)
with open(out+"/audio.txt","w") as f:
    print(base64.b64encode(open(w+"/audio.wav","rb").read()).decode(),file=f)
PY
"$ff" -loglevel error -ss 3.25 -i "$OUT/Deadweight-over-the-edge.mp4" -vf 'setpts=2*PTS' -an -c:v libx264 -crf 17 -pix_fmt yuv420p -movflags +faststart "$OUT/Release-half-speed.mp4"
ls -lh "$OUT"/*.mp4
