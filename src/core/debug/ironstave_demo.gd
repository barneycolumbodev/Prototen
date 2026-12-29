class_name IronstaveDemo
extends Node
## Cloud screenshots of the WB-4 Ironstave (docs/design.md §4.19). Plays one
## scene on a fixed clock and saves a picture at each marked tick:
##   godot --fixed-fps 60 res://src/levels/test_room.tscn -- --demo=ironstave:<scene> --shots=<dir>
##   unfold   the staff opening out of the holster
##   draw     braced, half drawn, full draw at the hip, full draw on the sight, loosed
##   heads    the four heads on the string
##   pin      a man carried onto a wall, from the hands
##   side     the same from the side, then the Call
##   stuck    a living man bristling with arrows
##   nail     nailed to the wall alive
##   winch    hoisted
##   docks    (Chinatown) a man and his friends at night, from the start point

var room: TestRoom
var map: ChinatownMap
var shot: String = "draw"
var _out: String = "/tmp"
var _t: int = 0
var _marks: Dictionary[int, String] = {}
var _end: int = 200
var _men: Array[Enemy] = []
var _squad: Squad
var _ahead: Vector3 = Vector3.FORWARD
var _from: Vector3
var _cam: Camera3D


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
		_squad = Squad.new()
		room.add_child(_squad)
		_squad.set_player(p)
	match shot:
		"unfold":
			_marks = {44: "0", 49: "1", 54: "2", 59: "3", 66: "4", 76: "5"}
			_end = 78
		"draw":
			_marks = {90: "braced", 104: "half", 147: "full", 153: "loosed", 165: "reach", 171: "nock", 236: "aimed", 243: "aimed_loosed"}
			_end = 248
		"heads":
			_marks = {100: "razor", 130: "rhino", 160: "breaker", 190: "winch"}
			_end = 192
		"pin":
			_marks = {146: "aim", 156: "carried", 165: "slam", 200: "hung"}
			_end = 202
		"side":
			_marks = {155: "hit", 159: "carried", 166: "slam", 220: "hung", 246: "call", 252: "home", 290: "dropped"}
			_end = 292
			_watch(Vector3(2.5, 1.7, -3.7), Vector3(0.3, 1.15, -5.3))
		"stuck":
			_marks = {250: "bristling"}
			_end = 252
			_watch(Vector3(1.7, 1.5, 0.4), Vector3(0.5, 1.15, -1.6))
		"nail":
			_marks = {158: "hit", 200: "nailed"}
			_end = 202
			_watch(Vector3(2.4, 1.6, -2.4), Vector3(0.4, 1.2, -4.6))
		"winch":
			_marks = {164: "hook", 176: "reel", 210: "hung"}
			_end = 212
			_watch(Vector3(4.2, 1.6, 1.4), Vector3(0.6, 1.5, -3.0))
		"docks":
			_marks = {100: "ready", 146: "aim", 166: "pin", 205: "hung"}
			_end = 207
	RenderingServer.frame_post_draw.connect(_drawn)


func _watch(from: Vector3, at: Vector3) -> void:
	_cam = Camera3D.new()
	_cam.fov = 60.0
	add_child(_cam)
	_cam.look_at_from_position(from, at)
	_cam.make_current()


func _look_at(point: Vector3) -> void:
	var p: Player = _player()
	var d: Vector3 = (point - p.camera().global_position).normalized()
	p.set_view(atan2(-d.x, -d.z), asin(d.y))


func _wall(z: float, high: float = 3.4) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var b: BoxMesh = BoxMesh.new()
	b.size = Vector3(7.0, high, 0.3)
	m.mesh = b
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.41, 0.39)
	mat.roughness = 0.9
	b.material = mat
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"surface", &"concrete")
	body.collision_layer = Ballistics.LAYER_WORLD
	var s: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = b.size
	s.shape = box
	body.add_child(m)
	body.add_child(s)
	room.add_child(body)
	body.global_position = Vector3(0.5, high * 0.5, z - 0.15)


## Holds the string from `from` to `to`, on the sight when `aim`.
func _pull(from: int, to: int, aim: bool = true) -> void:
	var w: PlayerWeapon = _player().weapon()
	w.script_input(_t == from, aim and _t > from - 20)
	w.script_hold(_t >= from and _t < to)


func _physics_process(_delta: float) -> void:
	_t += 1
	var p: Player = _player()
	var w: PlayerWeapon = p.weapon()
	if _t == 5 and shot != "unfold":
		w.select_now(w.index_of("WB-4 Ironstave"))
	if _t == 6 and shot == "unfold":
		w.select_now(0)
	if _t == 36 and shot == "unfold":
		w.select_now(w.index_of("WB-4 Ironstave"))
	if _t == 38 and room:
		room.shooting_range.clear_targets()  # nobody of its own in the picture
	if _t < 40:
		return
	match shot:
		"unfold":
			w.script_input(false, false)
		"draw":
			if _t < 170:
				_pull(95, 151, false)
			else:
				_pull(195, 241)
		"heads":
			w.script_input(false, false)
			if _t in [102, 132, 162]:
				w.select_ammo(1)
		"pin", "side":
			if _t == 40:
				_wall(-6.0)
				for at: Vector3 in [Vector3(0.5, 0.0, -3.2), Vector3(-0.9, 0.0, -4.0), Vector3(-2.4, 0.0, -3.4)]:
					_men.append(_man(at))
			if _t < 160:
				_look_at(_men[0].body.chest_position())
			_pull(100, 152)
			if _t == 240 and shot == "side":
				w.bow.on_x()
		"stuck":
			if _t == 40:
				_men.append(_man(Vector3(0.5, 0.0, -1.6)))
				_men[0].health = 5000.0
			var zones: Array[StringName] = [&"chest", &"l_thigh", &"r_upper_arm", &"stomach"]
			for i: int in 4:
				var z: StringName = zones[i]
				if _t >= 70 + i * 40 and _t < 110 + i * 40:
					_look_at(_men[0].parts[z].global_position)
					_pull(82 + i * 40, 92 + i * 40)
		"nail":
			if _t == 40:
				_wall(-4.9)
				_men.append(_man(Vector3(0.5, 0.0, -4.2)))
				_men[0].health = 900.0
			_look_at(_men[0].parts[&"r_upper_arm"].global_position if _t < 158 else Vector3(0.5, 1.2, -4.6))
			_pull(100, 152)
		"winch":
			if _t == 40:
				_wall(-6.0)
				_men.append(_man(Vector3(0.5, 0.0, -2.6)))
				for k: int in 3:
					w.select_ammo(1)
			if _t < 160:
				_look_at(_men[0].body.chest_position())
			_pull(100, 152)
		"docks":
			if _t == 40:
				_find_wall(p)
				var side: Vector3 = _ahead.cross(Vector3.UP)
				p.global_position = _from
				p.reset_camera_smoothing()
				for at: Vector3 in [_ahead * 6.0, _ahead * 4.9 + side * 1.7, _ahead * 5.3 - side * 1.9]:
					_men.append(_man(_from + at))
			if _t < 160:
				_look_at(_men[0].body.chest_position())
			_pull(100, 152, _t < 160)
	if _t >= _end:
		get_tree().quit()


## A bare stretch of wall with room before it, near where he starts.
func _find_wall(p: Player) -> void:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var best: float = INF
	for i: int in 48:
		var dir: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 48.0)
		var eye: Vector3 = p.global_position + Vector3.UP * 1.4
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + dir * 40.0, Ballistics.LAYER_WORLD))
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		var at: Vector3 = hit["position"]
		if absf(n.y) > 0.1 or eye.distance_to(at) >= best:
			continue
		var side: Vector3 = n.cross(Vector3.UP).normalized()
		var bare: bool = true
		for x: float in [-2.2, -1.1, 0.0, 1.1, 2.2]:
			for y: float in [-1.0, -0.4, 0.5, 1.0]:
				var to: Vector3 = at + side * x + Vector3.UP * y
				var r: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(to + n * 8.0, to - n * 0.3, Ballistics.LAYER_WORLD))
				var met: Vector3 = r["position"] if not r.is_empty() else Vector3.INF
				if met.distance_to(to) > 0.35:
					bare = false
		if bare:
			best = eye.distance_to(at)
			_ahead = -n
			_from = at + n * 7.4
			_from.y = p.global_position.y
	print("ironstave demo: wall %s %s" % [_from, _ahead])


func _man(at: Vector3) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/gunman.tres") as EnemyConfig
	e.passive = room != null
	(room if room else map).add_child(e)
	if _squad:
		_squad.add(e)
	e.global_position = at
	e.face(0.0)
	return e


func _drawn() -> void:
	var due: int = _marks.keys().min() if not _marks.is_empty() else _end + 1
	if due <= _t:
		var name_: String = _marks[due]
		_marks.erase(due)
		var path: String = "%s/%s_%s.png" % [_out, shot, name_]
		get_viewport().get_texture().get_image().save_png(path)
		var w: PlayerWeapon = _player().weapon()
		for a: ArrowFlight.Arrow in w.bow.flight().arrows:
			if is_instance_valid(a.node):
				print("ironstave demo:   arrow %s nock %s tip %s seen %s %s pin %s" % [ArrowFlight.State.keys()[a.state], a.node.global_position,
						a.pos, a.node.is_visible_in_tree(), a.zone, ArrowPin.Phase.keys()[a.pin.phase] if a.pin else "no"])
				if a.pin:
					print("ironstave demo:   bone %s at %s wall %s chest %s head %s" % [a.pin.bone.name, a.pin.bone.global_position, a.pin.anchor,
							a.enemy.body.chest_position(), a.enemy.body.bone_position(&"head")])
		print("ironstave demo: %s tick %d draw %.2f fold %.2f out %d draws %d" % [path, _t, w.bow.amount, w.bow.fold, w.bow.waiting(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
