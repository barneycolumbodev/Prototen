class_name Mp40Demo
extends Node
## Cloud screenshots of the MP40 (`-- --demo=mp40:<shot>`, tools/screenshot.sh
## with `--capture-only=Camera3D`). Freezes the game for the shot:
##   hip      at the hip, 32 in the magazine, the bolt back on the sear
##   fire     a burst at the hip, the frame the bolt is home: the flash, the knob forward
##   aim      on the irons (the rear leaf's notch, the front post in its hood)
##   burst    aimed, eight rounds into a burst
##   reload   the magazine out
##   dry      run dry: the bolt home on the empty chamber
##   recock   the empty reload's end: the cocking handle pulled back
## The capture waits (group capture_busy) until it has frozen.

var room: TestRoom
var shot: String = "hip"
var _frames: int = 0
var _done: bool = false


func _ready() -> void:
	add_to_group(&"capture_busy")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p: Player = room.player
	p.invulnerable = true
	p.global_position = Vector3(0.5, 0.0, 6.0)
	p.set_view(0.0, deg_to_rad(-3.0))


func _physics_process(_delta: float) -> void:
	if _done:
		return
	_frames += 1
	var w: PlayerWeapon = room.player.weapon()
	if _frames == 10:
		w.select_now(w.index_of("MP40"))
	if _frames < 50:
		return
	match shot:
		"hip":
			if _frames > 60:
				_freeze()
		"fire":
			w.script_input(_frames < 90, false)
			if _frames > 62 and w.motion.slide > 0.6:
				_freeze()
		"aim":
			w.script_input(false, true)
			if _frames > 100:
				_freeze()
		"burst":
			w.script_input(_frames > 90, true)
			if _frames > 90 and w.mechanism.loaded() <= 24 and w.motion.slide > 0.6:
				_freeze()
		"reload":
			if _frames == 50:
				w.script_input(true, false)
			if _frames == 56:
				w.script_input(false, false, true)
			if _frames > 56 and w.mechanism.reload_progress() > w.data.mag_out_point + 0.12:
				_freeze()
		"dry", "recock":
			if w.mechanism.loaded() > 0 and _frames < 400:
				w.script_input(true, false)
			elif shot == "dry":
				w.script_input(false, false)
				if w.motion.slide_locked():
					_freeze()
			else:
				w.script_input(false, false, w.mechanism.state != GunMechanism.State.RELOADING)
				if w.mechanism.state == GunMechanism.State.RELOADING and w.mechanism.reload_progress() > 0.9:
					_freeze()


func _freeze() -> void:
	_done = true
	get_tree().paused = true
	remove_from_group(&"capture_busy")
