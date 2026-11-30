class_name ClinchDemo
extends Node
## Cloud screenshots of the Clinch (docs/design.md §5.7c), run with Godot's
## `--fixed-fps 60`:
##   `-- --demo=clinch` (test room): RB takes a Gunman as a shield (the
##   sidearm comes up over his shoulder; a shot from the hip, then the
##   sights), RB throws him into the wall-run wall (the wind-up, the heave
##   with the arm out after him; he tumbles and breaks on it; you stay on
##   your feet); then A on a second man (the knee, the boot on his back, up and back
##   into the dive stance, shooting down at him); then X on a third (the M32
##   into his back, the kick, the burst among two men behind him).
##   `-- --demo=clinch_shield`: the shield part only (the grab, the shots).
##   `-- --demo=clinch_glass` (the hotel, `--map=hotel`): on the mezzanine, a
##   man is thrown through the glass balustrade into the atrium.
## Saves cl_<name>.png (first person) and cl_side_<name>.png (side view).

var room: TestRoom
var map: ChinatownMap
var mode: String = "clinch"
var _frame: int = 0
var _dir: String = ""
var _side: Camera3D
var _player: Player
var _men: Array[Enemy] = []
var _oop: Enemy
var _kicked: bool = false
var _top: float = -99.0
var _air: float = 0.0
var _air_from: int = -1
var _air_frames: int = 0
var _report: PackedStringArray = PackedStringArray()


func _ready() -> void:
	add_to_group(&"capture_busy")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_dir = arg.trim_prefix("--capture-dir=")
	_player = room.player if room else map.player
	_player.invulnerable = true
	if room:
		room.shooting_range.clear_targets()
	_side = Camera3D.new()
	_side.fov = 56.0
	(room if room else map).add_child(_side)
	if mode == "clinch_glass":
		_setup_glass()
	else:
		_setup_room()


func _man(at: Vector3, seed_value: int) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/gunman.tres") as EnemyConfig
	e.passive = true
	e.look_seed = seed_value
	(room if room else map).add_child(e)
	e.global_position = at
	var to: Vector3 = _player.global_position - at
	e.face(atan2(to.x, to.z))
	_men.append(e)
	return e


func _setup_room() -> void:
	# Facing west at the wall-run wall (its face at x = -8.75), 4.25 m off it.
	_player.global_position = Vector3(-4.5, 0.0, 6.0)
	_player.set_view(PI * 0.5, -0.04)
	_player.reset_camera_smoothing()
	_man(Vector3(-6.1, 0.0, 6.0), 31)
	_side.look_at_from_position(Vector3(-5.2, 1.7, 10.2), Vector3(-7.2, 1.1, 6.0))


## A man `ahead` m in front of the operative and `side` m to his right.
func _man_ahead(ahead: float, side: float, seed_value: int) -> Enemy:
	var fwd: Vector3 = -_player.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
	return _man(_player.global_position + fwd * ahead + right * side, seed_value)


func _setup_glass() -> void:
	# The south gallery on the mezzanine (floor 4.5 m), looking north over the balustrade.
	var at: Vector3 = ChinatownMap.b2g([-1.7, -6.6, 4.5])
	_player.global_position = at
	_player.set_view(0.0, -0.08)
	_player.reset_camera_smoothing()
	_man(at + Vector3(0.0, 0.0, -1.5), 41)
	# Down in the atrium, off to the side, looking up at the balustrade.
	_side.look_at_from_position(at + Vector3(6.0, -2.8, -9.0), at + Vector3(0.0, -0.8, -3.6))


func _press(action: StringName) -> void:
	Input.action_press(action)


func _release(action: StringName) -> void:
	Input.action_release(action)


func _process(_delta: float) -> void:
	_frame += 1
	if mode == "clinch_glass":
		_glass_script()
	else:
		_room_script()


func _room_script() -> void:
	var c: PlayerClinch = _player.clinch
	var w: PlayerWeapon = _player.weapon()
	match _frame:
		4:
			w.select_now(w.index_of("AUG A1"))
		10:
			_press(&"clinch")
		12:
			_release(&"clinch")
		22:
			_shoot("grab")
		44:
			_report.append("grab: phase=%s gun=%s hold=%.1fs facing_away=%s" % [PlayerClinch.Phase.keys()[c.phase],
					w.data.display_name, c.hold_fraction(), str(_men[0].global_basis.z.dot(-_player.global_basis.z) > 0.8)])
			_shoot("shield")
		48:
			w.script_input(true, false)
		50:
			_shoot("shield_fire")
		56:
			w.end_script_input()
		58:
			w.script_hold(false)
			w.script_input(false, true)
		60, 62, 64, 66, 68, 70, 72, 74:
			w.script_input(false, true)
		76:
			_shoot("shield_ads")
			w.end_script_input()
			if mode == "clinch_shield":
				_finish()
		90:
			_press(&"clinch")
		92:
			_release(&"clinch")
		97:
			_shoot("coil")
		102:
			_shoot("heave")
		106:
			_shoot("throw")
		114:
			_shoot("tumble")
		128:
			_shoot("tumble2")
		140:
			_shoot("crunch")
		170:
			_report.append("throw: move=%s alive=%s crunches=%d man x=%.2f dive=%s on_floor=%s" % [c.last_move, _men[0].alive,
					Enemy.crunches, _men[0].body.chest_position().x, _player.in_dive_stance(), _player.is_on_floor()])
			_shoot("after")
		200:
			_player.global_position = Vector3(-2.0, 0.0, 4.0)
			_player.velocity = Vector3.ZERO
			_player.set_view(PI * 0.5, -0.04)
			_player.reset_camera_smoothing()
			_oop = _man_ahead(1.5, 0.0, 34)
			_side.look_at_from_position(Vector3(-1.5, 1.8, 9.5), Vector3(-2.6, 1.6, 4.0))
		212:
			_press(&"clinch")
		214:
			_release(&"clinch")
		246:
			_press(&"jump")
		248:
			_release(&"jump")
		252:
			_shoot("knee")
		261:
			_shoot("push")
		272:
			_shoot("leap")
	if _frame >= 261 and _frame < 460:
		# The arc: the top and the time in the air (real frames at --fixed-fps 60).
		_top = maxf(_top, _player.global_position.y)
		_air = maxf(_air, _player.dive_air_time())
		if _player.in_dive_stance() and not _player.is_on_floor():
			if _air_from < 0:
				_air_from = _frame
			_air_frames = _frame - _air_from
	if _frame >= 276 and _frame < 420 and _oop and is_instance_valid(_oop) and _player.in_dive_stance() and not _player.is_on_floor():
		# Down at him from the air, firing.
		var to: Vector3 = _oop.body.chest_position() - _player.camera().global_position
		var want: float = atan2(to.y, Vector2(to.x, to.z).length())
		_player.set_view(_player.yaw, lerpf(_player.pitch, want, 0.35))
		if _frame >= 288 and _frame % 6 == 0:
			w.script_input(true, false)
	match _frame:
		282:
			_shoot("air_aim")
		300:
			_shoot("air_fire")
		330:
			_shoot("air_apex")
		370:
			_shoot("air_late")
		420:
			w.end_script_input()
		455:
			_report.append("launch: source=%s top=%.2f m air=%.2f s (game) %.2f s (real) man alive=%s down=%s" % [
					_player.dive_source(), _top, _air, _air_frames / 60.0, _oop.alive, _oop.launched])
		460:
			_player.global_position = Vector3(2.0, 0.0, -4.0)
			_player.velocity = Vector3.ZERO
			_player.set_view(PI * 0.5, -0.04)
			_player.reset_camera_smoothing()
			_kicked = false
			_men.append(_man_ahead(1.5, 0.0, 36))
			_men.append(_man_ahead(7.5, 0.5, 37))
			_men.append(_man_ahead(8.0, -0.7, 38))
			_side.look_at_from_position(Vector3(-1.0, 2.6, 2.5), Vector3(-3.5, 0.9, -4.0))
		472:
			_press(&"clinch")
		474:
			_release(&"clinch")
		504:
			_press(&"reload")
		506:
			_release(&"reload")
		514:
			_shoot("jam")
		530:
			_shoot("kick")
		546:
			_shoot("kicked")
		570:
			_shoot("blast")
		620:
			_report.append("grenade: bursts=%d men down=%d/%d gun=%s" % [StuffedShell.bursts, int(_down(_men[_men.size() - 2])),
					int(_down(_men[_men.size() - 1])), w.data.display_name])
			_finish()


func _glass_script() -> void:
	match _frame:
		20:
			_shoot("glass_before")
		24:
			_press(&"clinch")
		26:
			_release(&"clinch")
		40:
			_shoot("glass_grab")
		64:
			_press(&"clinch")
		66:
			_release(&"clinch")
		72:
			_shoot("glass_through")
		84:
			_shoot("glass_over")
		110:
			_shoot("glass_fall")
		150:
			_shoot("glass_landed")
		170:
			var hotel: HotelMap = map as HotelMap
			_report.append("glass: broken=%d his chest y=%.2f alive=%s" % [hotel.glass.broken if hotel else -1,
					_men[0].body.chest_position().y if is_instance_valid(_men[0]) else -99.0, _men[0].alive])
			_finish()


func _down(e: Enemy) -> bool:
	return is_instance_valid(e) and (e.launched or not e.alive)


func _finish() -> void:
	for a: StringName in [&"clinch", &"jump", &"move_forward", &"reload"]:
		Input.action_release(a)
	for line: String in _report:
		print("clinch demo: ", line)
	set_process(false)
	remove_from_group(&"capture_busy")


func _shoot(tag: String) -> void:
	if _dir.is_empty():
		return
	_save.call_deferred(tag)


func _save(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join("cl_%s.png" % tag))
	_side.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join("cl_side_%s.png" % tag))
	_player.camera().make_current()
