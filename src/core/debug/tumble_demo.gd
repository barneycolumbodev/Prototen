class_name TumbleDemo
extends Node
## Filmstrips of men coming off their feet (docs/design.md §5.7f), test room,
## run with Godot's `--fixed-fps 60`:
##   `-- --demo=tumble:open`      a dropkick's launch in the open
##   `-- --demo=tumble:brick`     hurled into a brick-hard wall
##   `-- --demo=tumble:plaster`   the same into a plaster one
##   `-- --demo=tumble:smash`     face first into plaster from a step away
##   `-- --demo=tumble:dents`     what they leave, side by side
##   `-- --demo=tumble:group`     one man kicked into four
## and, out of the Clinch, through the operative's eyes (`&side=1`: from the
## side; `&over=1`: overcharged; `&yaw=`, `&pitch=` move the aim, degrees):
##   `throw_level`, `throw_plaster`, `throw_smash`, `throw_brick` (a smash into
##   concrete), `throw_sling`, `throw_pack`, `throw_toss`, `throw_ledge`
## `&from=<frame>&every=<n>&cols=<n>&shots=<n>` after the name moves the strip.
## Saves tumble_<name>.png, one picture every `every` frames.

var room: TestRoom
var shot: String = "open"
var _dir: String = ""
var _cam: Camera3D
var _men: Array[Enemy] = []
var _frame: int = 0
var _from: int = 12
var _every: int = 6
var _cols: int = 5
var _shots: int = 20
var _sheet: Image
var _taken: int = 0
var _side: bool = false
var _over: bool = false
var _yaw: float = 0.0
var _pitch: float = -4.0
## When RB goes down for the throw.
const THROW_AT: int = 52


func _ready() -> void:
	add_to_group(&"capture_busy")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_dir = arg.trim_prefix("--capture-dir=")
	var parts: PackedStringArray = shot.split("&")
	shot = parts[0]
	for i: int in range(1, parts.size()):
		var kv: PackedStringArray = parts[i].split("=")
		var n: int = kv[1].to_int()
		match kv[0]:
			"from":
				_from = n
			"every":
				_every = n
			"cols":
				_cols = n
			"shots":
				_shots = n
			"side":
				_side = n > 0
			"over":
				_over = n > 0
			"yaw":
				_yaw = float(n)
			"pitch":
				_pitch = float(n)
	print("started ", shot)
	room.player.invulnerable = true
	room.player.global_position = Vector3(6.0, 0.0, 10.0)
	room.shooting_range.clear_targets()
	_cam = Camera3D.new()
	_cam.fov = 50.0
	room.add_child(_cam)
	match shot:
		"open":
			_man(Vector3(0, 0, 3), 0.0, 31)
			_cam.look_at_from_position(Vector3(-5.0, 1.3, -1.6), Vector3(0.0, 0.9, -1.8))
		"brick":
			_man(Vector3(-5.9, 0, 6), -PI * 0.5, 31)
			_cam.look_at_from_position(Vector3(-6.0, 1.4, 9.3), Vector3(-7.4, 0.9, 6.0))
		"plaster":
			_wall(Vector3(-2.6, 1.4, 3.0))
			_man(Vector3(0.4, 0, 3), -PI * 0.5, 31)
			_cam.look_at_from_position(Vector3(0.2, 1.5, 6.3), Vector3(-1.4, 0.95, 3.0))
		"smash":
			_wall(Vector3(-2.6, 1.4, 3.0))
			_man(Vector3(-1.7, 0, 3), -PI * 0.5, 31)
			_cam.look_at_from_position(Vector3(0.5, 1.5, 5.0), Vector3(-1.9, 1.05, 3.0))
		"dents":
			_wall(Vector3(-2.6, 1.4, 3.0))
			_cam.look_at_from_position(Vector3(-1.15, 1.6, 3.6), Vector3(-2.6, 1.5, 3.0))
		"group":
			_man(Vector3(0, 0, 3), 0.0, 31)
			var k: int = 0
			for at: Vector3 in [Vector3(0.35, 0, 0.2), Vector3(-0.5, 0, -0.3), Vector3(0.1, 0, -1.3), Vector3(-0.9, 0, -1.6)]:
				k += 1
				_man(at, 0.3 * k - 0.6, 40 + k * 7)
			_cam.look_at_from_position(Vector3(-5.2, 2.2, 0.6), Vector3(0.0, 0.7, -1.4))
	if shot.begins_with("throw_"):
		_set_up_throw()


## The operative at (2, 0, 3) looking down -X with a man in reach.
func _set_up_throw() -> void:
	var p: Player = room.player
	var from: Vector3 = Vector3(2.0, 0.0, 3.0)
	match shot:
		"throw_plaster":
			_wall(Vector3(-2.2, 1.4, 3.0))
		"throw_smash":
			_wall(Vector3(0.4, 1.4, 3.0))
		"throw_brick":
			_wall(Vector3(0.4, 1.4, 3.0), &"concrete", Color(0.42, 0.24, 0.19))
		"throw_sling", "throw_pack":
			var k: int = 0
			for off: Vector3 in [Vector3(-3.4, 0, 0.35), Vector3(-3.7, 0, -0.55), Vector3(-4.9, 0, 0.1)]:
				k += 1
				_man(from + off, PI * 0.5 + 0.3 * k - 0.6, 40 + k * 7)
		"throw_ledge":
			from = Vector3(from.x, 3.0, from.z)
			var b: StaticBody3D = StaticBody3D.new()
			var cs: CollisionShape3D = CollisionShape3D.new()
			var box: BoxShape3D = BoxShape3D.new()
			box.size = Vector3(4.0, 0.3, 4.0)
			cs.shape = box
			b.add_child(cs)
			var mi: MeshInstance3D = MeshInstance3D.new()
			var bm: BoxMesh = BoxMesh.new()
			bm.size = box.size
			mi.mesh = bm
			b.add_child(mi)
			room.add_child(b)
			b.global_position = from + Vector3(1.4, -0.15, 0.0)
	p.global_position = from
	p.set_view(PI * 0.5 + deg_to_rad(_yaw), deg_to_rad(_pitch))
	p.reset_camera_smoothing()
	_man(from + Vector3(-1.3, 0, 0), -PI * 0.5, 31)
	_cam.look_at_from_position(from + Vector3(-1.2, 1.6, 4.6), from + Vector3(-1.4, 1.0, 0.0))


func _run_throw() -> void:
	var p: Player = room.player
	match _frame:
		10, THROW_AT:
			Input.action_press(&"clinch")
		12:
			Input.action_release(&"clinch")
		44:
			if shot == "throw_toss":
				p.set_view(p.rotation.y, deg_to_rad(38.0))
			elif shot == "throw_ledge":
				p.set_view(p.rotation.y, deg_to_rad(-38.0))
	if _frame == THROW_AT + (30 if _over else 2):
		Input.action_release(&"clinch")
	if shot == "throw_sling" and _frame > THROW_AT - 4 and _frame < THROW_AT + 14:
		p.set_view(p.rotation.y + deg_to_rad(-4.0), p.pitch)  # a quick turn to the right
	if _frame == THROW_AT + 1:
		print("move: ", p.clinch.throw_label())
	if _frame > THROW_AT and _frame % 30 == 0:
		var e: Enemy = _men[_men.size() - 1]
		print("%d %s last=%s alive=%s hp=%.0f phase=%s worst=%.0f walls=%d" % [_frame, PlayerClinch.Phase.keys()[p.clinch.phase], p.clinch.last_move,
				e.alive, e.health, Tumble.Phase.keys()[e.tumble.phase], e.tumble.worst, e.tumble.walls_hit])


func _man(at: Vector3, yaw: float, seed_value: int) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/gunman.tres") as EnemyConfig
	e.passive = true
	e.look_seed = seed_value
	room.add_child(e)
	e.global_position = at
	e.face(yaw)
	_men.append(e)
	return e


## A plaster partition, its face toward +X at `at`.x.
func _wall(at: Vector3, surface: StringName = &"drywall", tint: Color = Color(0.74, 0.7, 0.62)) -> void:
	var b: StaticBody3D = StaticBody3D.new()
	b.set_meta(&"surface", surface)
	b.collision_layer = Ballistics.LAYER_WORLD
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.14, 2.8, 5.0)
	cs.shape = box
	b.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = box.size
	mi.mesh = bm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.95
	mi.material_override = m
	b.add_child(mi)
	room.add_child(b)
	b.global_position = at - Vector3(0.07, 0, 0)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if shot.begins_with("throw_"):
		if _frame == 1 and _side:
			_cam.make_current()
		_run_throw()
		return
	if _frame == 1:
		for n: Node in room.find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).hide()
		_cam.make_current()
	if _frame == 10:
		var cfg: DropkickConfig = room.player.dropkick_config
		var c: ClinchConfig = room.player.clinch.cfg
		match shot:
			"dents":
				var k: int = 0
				for kind: StringName in [&"wood", &"plaster", &"metal"]:
					Fx.dents().stamp(kind, Vector3(-2.6, 2.1, 1.9 + k * 1.1), Vector3.RIGHT, Vector3.UP, false, 1.0, Color.BLACK)
					Fx.dents().stamp(kind, Vector3(-2.6, 1.35, 1.9 + k * 1.1), Vector3.RIGHT, Vector3.UP, true, 1.0, Color.BLACK)
					k += 1
			"open", "group":
				_men[0].launch(Vector3(0, 5.6, -7.2), room.player, 0.3, cfg.launch_gravity, cfg.launch_tumble_deg, cfg.launch_stun,
						cfg.damage, cfg.launch_max_speed, cfg.wall_slam_damage, cfg)
			"brick", "plaster":
				_men[0].send_flying(Vector3(-c.throw_speed, c.throw_up, 0), Vector3(0, 0, 1) * 3.4, room.player, 0.3, c.throw_gravity, c.throw_stun)
			"smash":
				_men[0].send_flying(Vector3(-7.0, 0.5, 0), Vector3(0, 0, 1) * 1.0, room.player, 0.3, c.throw_gravity, c.throw_stun)


func _process(_delta: float) -> void:
	if _frame < _from or _taken >= _shots or (_frame - _from) / _every < _taken:
		return
	_grab()


func _grab() -> void:
	_taken += 1
	var n: int = _taken - 1
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	if _sheet == null:
		_sheet = Image.create(w * _cols, h * int(ceilf(float(_shots) / _cols)), false, Image.FORMAT_RGB8)
	_sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i((n % _cols) * w, (n / _cols) * h))
	if n == _shots - 1:
		var called: String = "tumble_%s%s%s.png" % [shot, "_side" if _side else "", "_over" if _over else ""]
		_sheet.save_png(_dir.path_join(called))
		print("capture ", called)
		get_tree().quit()
