class_name ClinchDemo
extends Node
## Cloud screenshots of the Clinch (docs/design.md §5.7c), run with Godot's
## `--fixed-fps 60`:
##   `-- --demo=clinch` (test room): RB takes a Gunman by the collar, RB again
##   launches him into the two men behind him (they go over like pins) and the
##   operative goes up and back into the dive stance; then a second man is
##   tossed up with the Alley-oop and dropkicked out of the air.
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
var _t_release: int = -1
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
	_player.global_position = Vector3(0.0, 0.0, 8.0)
	_player.set_view(0.0, -0.06)
	_player.reset_camera_smoothing()
	_man(Vector3(0.0, 0.0, 6.4), 31)
	_man(Vector3(0.0, 0.0, 2.6), 32)
	_man(Vector3(0.45, 0.0, 0.6), 33)
	_side.look_at_from_position(Vector3(7.5, 2.2, 4.6), Vector3(0.0, 1.2, 3.8))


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
	match _frame:
		10:
			_press(&"clinch")
		12:
			_release(&"clinch")
		24:
			_shoot("grab")
		56:
			_press(&"clinch")
		58:
			_release(&"clinch")
			_t_release = _frame
		62:
			_shoot("launch")
		74:
			_shoot("dive")
		90:
			_shoot("pins")
		170:
			_report.append("launch: move=%s dive=%s pins=%d/%d" % [c.last_move, _player.dive_source(),
					int(_down(_men[1])), int(_down(_men[2]))])
			var fwd: Vector3 = -_player.global_basis.z
			fwd.y = 0.0
			_oop = _man(_player.global_position + fwd.normalized() * 1.6, 34)
			_men.append(_man(_player.global_position + fwd.normalized() * 7.5 + Vector3(0.4, 0.0, 0.0), 35))
		180:
			_press(&"clinch")
		182:
			_release(&"clinch")
		196:
			_player.set_view(_player.yaw, deg_to_rad(38.0))
		200:
			_press(&"move_forward")
			_press(&"clinch")
		202:
			_release(&"clinch")
		206:
			_shoot("alley_oop")
	if _frame > 206 and _frame < 300 and _oop and is_instance_valid(_oop):
		# Watch him up there, and kick him out of the air as he comes back down.
		var to: Vector3 = _oop.global_position + Vector3.UP * 1.0 - _player.camera().global_position
		var want: float = atan2(to.y, Vector2(to.x, to.z).length())
		_player.set_view(_player.yaw, lerpf(_player.pitch, want, 0.3))
		if not _kicked and _player.in_dive_stance() and _frame > 214:
			_kicked = true
			_press(&"jump")
		elif _kicked and _frame == 222:
			_release(&"jump")
			_release(&"move_forward")
	if _frame == 226:
		_shoot("alley_kick")
	if _frame == 244:
		_shoot("alley_after")
	if _frame == 300:
		_report.append("alley-oop: kicked=%s oop launched=%s alive=%s" % [_kicked, _oop.launched if _oop else false, _oop.alive if _oop else false])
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
		170:
			var hotel: HotelMap = map as HotelMap
			_report.append("glass: broken=%d man y=%.2f alive=%s" % [hotel.glass.broken if hotel else -1,
					_men[0].global_position.y if is_instance_valid(_men[0]) else -99.0, _men[0].alive])
			_finish()


func _down(e: Enemy) -> bool:
	return is_instance_valid(e) and (e.launched or not e.alive)


func _finish() -> void:
	for a: StringName in [&"clinch", &"jump", &"move_forward"]:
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
