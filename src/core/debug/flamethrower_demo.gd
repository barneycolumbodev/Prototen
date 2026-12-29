class_name FlamethrowerDemo
extends Node
## Cloud screenshots of the Type 1-1 flamethrower (docs/design.md §4.18). Plays
## one scene on a fixed clock and saves a picture at each marked tick:
##   godot --fixed-fps 60 res://src/levels/test_room.tscn -- --demo=flamethrower:<scene> --shots=<dir>
##   hold     at the hip, then braced
##   stream   a burst down the range, at the hip and braced
##   side     the jet seen from the side
##   men      fuel on three men; they burn and run
##   pool     a strip of fire across the range, then what is left of it
##   wet      the igniter shut: a strip and a man poured on, then lit
##   docks    (Chinatown, --demo=flamethrower:docks) the same at night, from the start point
##   bank     fuel skidding along a wall
##   reload   the hose changed over, the ignition cylinder still hot

var room: TestRoom
var map: ChinatownMap
var shot: String = "stream"
var _out: String = "/tmp"
var _t: int = 0
var _marks: Dictionary[int, String] = {}
var _end: int = 200
var _men: Array[Enemy] = []
var _ahead: Vector3 = Vector3.FORWARD
var _from: Vector3


func _player() -> Player:
	return room.player if room else map.player


func _ready() -> void:
	DebugOverlay.visible = false
	Settings.adaptive.held = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out = a.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(_out)
	var p: Player = _player()
	p.invulnerable = true
	if room:
		p.global_position = Vector3(0.5, 0.0, 6.0)
		p.set_view(0.0, deg_to_rad(-3.0))
		p.reset_camera_smoothing()
	match shot:
		"hold":
			_marks = {60: "hip", 92: "braced"}
			_end = 94
		"stream":
			_marks = {56: "start", 90: "full", 128: "braced"}
			_end = 130
		"side":
			_marks = {76: "jet", 100: "splash"}
			_end = 102
			_watch(Vector3(8.5, 2.0, -1.0), Vector3(0.0, 1.0, -2.0))
		"men":
			_marks = {72: "hit", 92: "burning", 125: "running"}
			_end = 127
		"docks":
			_marks = {84: "stream", 112: "men", 170: "fire"}
			_end = 172
		"pool":
			_marks = {100: "strip", 150: "standing"}
			_end = 152
		"wet":
			_marks = {80: "pour", 90: "pour2", 118: "soaked", 146: "front", 166: "lit"}
			_end = 168
		"bank":
			_marks = {84: "bank"}
			_end = 86
		"reload":
			_marks = {66: "hot", 116: "out", 160: "carry", 190: "in"}
			_end = 192
	RenderingServer.frame_post_draw.connect(_drawn)


## Watches from the side instead of from the hands.
func _watch(from: Vector3, at: Vector3) -> void:
	var c: Camera3D = Camera3D.new()
	c.fov = 65.0
	add_child(c)
	c.look_at_from_position(from, at)
	c.make_current()


func _look_at(point: Vector3) -> void:
	var p: Player = _player()
	var d: Vector3 = (point - p.camera().global_position).normalized()
	p.set_view(atan2(-d.x, -d.z), asin(d.y))


func _physics_process(_delta: float) -> void:
	_t += 1
	var p: Player = _player()
	var w: PlayerWeapon = p.weapon()
	if _t == 5:
		w.select_now(w.index_of("Type 1-1 Flamethrower"))
	if _t < 40:
		return
	match shot:
		"hold":
			w.script_input(false, _t > 62)
		"stream":
			_look_at(Vector3(0.0, 1.2, -10.0))
			w.script_input(false, _t > 95)
			w.script_hold(_t > 48)
		"side":
			_look_at(Vector3(0.0, 1.6, -8.4))
			w.script_input(false, false)
			w.script_hold(_t > 48)
		"men":
			if _t == 40:
				for i: int in 3:
					_men.append(_man(Vector3(-1.6 + 1.6 * i, 0.0, -2.0 - 0.9 * i)))
			var aim: Vector3 = Vector3(-1.8 + clampf((_t - 56) / 40.0, 0.0, 1.0) * 3.8, 1.2, -2.6)
			_look_at(aim)
			w.script_input(false, false)
			w.script_hold(_t > 54 and _t < 98)
		"docks":
			if _t == 40:
				_ahead = -p.global_basis.z
				_from = p.global_position
				for i: int in 3:
					_men.append(_man(_from + _ahead * (7.0 + i) + _ahead.cross(Vector3.UP) * (-1.8 + 1.8 * i)))
			var sweep: float = clampf((_t - 60) / 44.0, 0.0, 1.0)
			_look_at(_from + _ahead * 7.5 + _ahead.cross(Vector3.UP) * (-2.6 + 5.0 * sweep) + Vector3.UP * (1.1 if _t < 90 else 0.4))
			w.script_input(false, false)
			w.script_hold(_t > 54 and _t < 116)
		"pool":
			var x: float = -4.5 + clampf((_t - 50) / 55.0, 0.0, 1.0) * 9.0
			_look_at(Vector3(x, 0.0, -3.0))
			w.script_input(false, false)
			w.script_hold(_t > 48 and _t < 106)
		"wet":
			if _t == 40:
				w.igniter_shut = true
				_men.append(_man(Vector3(1.2, 0.0, -4.0)))
			var u: float = clampf((_t - 50) / 40.0, 0.0, 1.0)
			_look_at(Vector3(-3.0 + 3.6 * u, 0.0, -1.0 - 2.6 * u) if _t < 94 else Vector3(1.2, 1.1, -4.0))
			w.script_input(false, _t > 122)
			w.script_hold(_t > 48 and _t < 116 or _t > 128 and _t < 134)
			if _t > 120:
				_look_at(Vector3(-3.0, 0.0, -1.0))
		"bank":
			_look_at(Vector3(0.8, 1.2, -8.0))
			w.script_input(false, false)
			w.script_hold(_t > 48)
		"reload":
			w.script_input(false, false, _t == 70)
			w.script_hold(_t > 48 and _t < 60)
			if w._hose and _t < 66:
				w._hose.heat = 1.0
	if _t >= _end:
		get_tree().quit()


func _man(at: Vector3) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/gunman.tres") as EnemyConfig
	(room if room else map).add_child(e)
	e.global_position = at
	e.face(0.0)
	return e


func _drawn() -> void:
	# Fewer frames than ticks (--fixed-fps 20) still catch every mark.
	var due: int = _marks.keys().min() if not _marks.is_empty() else _end + 1
	if due <= _t:
		var name_: String = _marks[due]
		_marks.erase(due)
		var path: String = "%s/%s_%s.png" % [_out, shot, name_]
		get_viewport().get_texture().get_image().save_png(path)
		var f: FuelFire = FuelFire.current()
		print("flamethrower demo: %s tick %d gobs %d pools %d lit %d wet, quads %d, coats %d, skids %d, draws %d" % [path, _t,
				f.live_gobs() if f else 0, f.lit_pools() if f else 0, f.wet_pools() if f else 0, f.fx.live() if f else 0,
				f.coats.size() if f else 0, f.skids if f else 0,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
