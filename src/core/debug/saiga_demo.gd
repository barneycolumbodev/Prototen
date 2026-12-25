class_name SaigaDemo
extends Node
## Cloud screenshots of the Saiga-12K working, all in one run:
## `-- --demo=saiga:<folder>`, or some of them: `-- --demo=saiga:<folder>:hip,fire`
## (tools/screenshot.sh does the display). Only the frames it saves are drawn,
## because the software renderer needs about a second for each.
##   hip  fire  aim  aim_fire  slug_fire (the scope on)  sprint  reload  empty (bolt back)
## The firing steps save one picture at each of FRAMES physics ticks after the
## shot, the reload one at each of RELOAD. Run Godot with `--fixed-fps 60`, or
## the ticks bunch up while a picture is drawn. `clip`, only when named: every
## tick of four shots from the hip, for a video.

const STEPS: Array[String] = ["hip", "fire", "aim", "aim_fire", "slug_fire", "sprint", "reload", "empty", "clip"]
const FRAMES: Array[int] = [1, 2, 3, 5, 7, 9, 12, 16]
const RELOAD: Array[int] = [15, 40, 65, 90, 115, 140]

## The whole tick (physics and process) is over.
signal ticked

var room: TestRoom
var folder: String = ""


func _ready() -> void:
	add_to_group(&"capture_busy")
	process_priority = 1000  # after everything else has moved
	DebugOverlay.visible = false
	Settings.adaptive.held = true
	_run.call_deferred()


func _process(_delta: float) -> void:
	ticked.emit()


func _run() -> void:
	var p: Player = room.player
	var w: PlayerWeapon = p.weapon()
	p.invulnerable = true
	await _ticks(10)
	RenderingServer.render_loop_enabled = false
	w.select_named("Saiga-12K")
	var only: String = folder.get_slice(":", 1) if ":" in folder else ""
	folder = folder.get_slice(":", 0)
	for step: String in STEPS:
		if (only.is_empty() and step != "clip") or step in only.split(","):
			await _step(p, w, step)
	print("capture: saiga demo done")
	OS.kill(OS.get_process_id())


func _step(p: Player, w: PlayerWeapon, step: String) -> void:
	w.end_script_input()
	w.refill_all_ammo()
	p.global_position = Vector3(0.5, 0.0, 6.0)
	p.velocity = Vector3.ZERO
	p.set_view(0.0, deg_to_rad(-2.0))
	p.reset_camera_smoothing()
	var aim: bool = step.begins_with("aim")
	w.select_ammo_now(1 if step == "slug_fire" else 0)
	w.script_input(false, aim)
	await _ticks(60)
	match step:
		"fire", "aim_fire", "slug_fire":
			w.script_input(true, aim)
			await _ticks(1)
			var at: int = 0
			for f: int in FRAMES:
				await _ticks(f - at)
				at = f
				await _shot("%s_%02d" % [step, f])
			return
		"clip":
			for f: int in 72:
				w.script_input(f in [4, 26, 37, 48], false)
				await _ticks(1)
				await _shot("clip_%03d" % f)
			return
		"reload":
			w.mechanism.magazine = 3
			w.script_input(false, false, true)
			var since: int = 0
			for f: int in RELOAD:
				await _ticks(f - since)
				since = f
				await _shot("reload_%03d" % f)
			return
		"sprint":
			w.end_script_input()
			Input.action_press(&"move_forward")
			Input.action_press(&"sprint")
			await _ticks(40)
		"empty":
			w.mechanism.magazine = 0
			w.script_input(true, false)
			await _ticks(40)
	await _shot(step)
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")


func _ticks(n: int) -> void:
	for i: int in n:
		await ticked


func _shot(step: String) -> void:
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join("saiga_%s.png" % step))
	RenderingServer.render_loop_enabled = false
	get_tree().paused = false
