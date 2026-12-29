class_name HatiDemo
extends Node
## Cloud screenshots of the Hati, all in one run: `-- --demo=hati:<folder>`,
## or some of them: `-- --demo=hati:<folder>:hip,aim`
## (tools/screenshot.sh does the display). Only the frames it saves are drawn,
## because the software renderer needs about a second for each.
##   hip  fire  sprint  swap (put away, the Fenrir's arm up)  aim  aim_fire
##   aim_low (four rounds left)  reload

const STEPS: Array[String] = ["hip", "fire", "sprint", "aim", "aim_fire", "aim_low", "reload", "swap"]

var room: TestRoom
var folder: String = ""


func _ready() -> void:
	add_to_group(&"capture_busy")
	DebugOverlay.visible = false
	Settings.adaptive.held = true
	_run.call_deferred()


func _run() -> void:
	var p: Player = room.player
	var w: PlayerWeapon = p.weapon()
	p.invulnerable = true
	await _ticks(10)
	RenderingServer.render_loop_enabled = false
	w.select_named("SCAR-UH Hati")
	var only: String = folder.get_slice(":", 1) if ":" in folder else ""
	folder = folder.get_slice(":", 0)
	for step: String in STEPS:
		if not only.is_empty() and step not in only.split(","):
			continue
		w.end_script_input()
		w.refill_all_ammo()
		p.global_position = Vector3(0.5, 0.0, 6.0)
		p.velocity = Vector3.ZERO
		p.set_view(0.0, deg_to_rad(-2.0))
		p.reset_camera_smoothing()
		w.script_input(false, false)
		await _ticks(60)
		match step:
			"fire", "aim_fire":
				w.script_input(false, step == "aim_fire")
				await _ticks(25)
				w.script_hold(true)
				await _ticks(22)
				w.script_hold(false)
				while w.motion.slide < 0.3:
					await _ticks(1)
			"sprint":
				Input.action_press(&"move_forward")
				Input.action_press(&"sprint")
				await _ticks(40)
			"aim", "aim_low":
				if step == "aim_low":
					w.mechanism.magazine = 4
				w.script_input(false, true)
				await _ticks(35)
			"reload":
				w.mechanism.magazine = 3
				w.script_input(false, false, true)
				await _ticks(28)
			"swap":
				w.swap_build()
				await _ticks(22)
		await _shot(step)
		Input.action_release(&"move_forward")
		Input.action_release(&"sprint")
	print("capture: hati demo done")
	OS.kill(OS.get_process_id())


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(step: String) -> void:
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join("hati_%s.png" % step))
	RenderingServer.render_loop_enabled = false
	get_tree().paused = false
