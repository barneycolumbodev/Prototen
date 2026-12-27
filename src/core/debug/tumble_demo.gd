class_name TumbleDemo
extends Node
## Filmstrips of men coming off their feet (docs/design.md §5.7f), test room,
## run with Godot's `--fixed-fps 60`:
##   `-- --demo=tumble:open`      a dropkick's launch in the open
##   `-- --demo=tumble:brick`     hurled into a brick-hard wall
##   `-- --demo=tumble:plaster`   the same into a plaster one
##   `-- --demo=tumble:smash`     face first into plaster from a step away
##   `-- --demo=tumble:group`     one man kicked into four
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
			_wall(Vector3(-2.6, 1.4, 6.0))
			_man(Vector3(0.4, 0, 6), -PI * 0.5, 31)
			_cam.look_at_from_position(Vector3(0.2, 1.5, 9.3), Vector3(-1.4, 0.95, 6.0))
		"smash":
			_wall(Vector3(-2.6, 1.4, 6.0))
			_man(Vector3(-1.7, 0, 6), -PI * 0.5, 31)
			_cam.look_at_from_position(Vector3(0.6, 1.5, 8.2), Vector3(-1.9, 0.95, 6.0))
		"group":
			_man(Vector3(0, 0, 3), 0.0, 31)
			var k: int = 0
			for at: Vector3 in [Vector3(0.35, 0, 0.2), Vector3(-0.5, 0, -0.3), Vector3(0.1, 0, -1.3), Vector3(-0.9, 0, -1.6)]:
				k += 1
				_man(at, 0.3 * k - 0.6, 40 + k * 7)
			_cam.look_at_from_position(Vector3(-5.2, 2.2, 0.6), Vector3(0.0, 0.7, -1.4))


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
func _wall(at: Vector3) -> void:
	var b: StaticBody3D = StaticBody3D.new()
	b.set_meta(&"surface", &"drywall")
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
	m.albedo_color = Color(0.74, 0.7, 0.62)
	m.roughness = 0.95
	mi.material_override = m
	b.add_child(mi)
	room.add_child(b)
	b.global_position = at - Vector3(0.07, 0, 0)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 1:
		for n: Node in room.find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).hide()
		_cam.make_current()
	if _frame == 10:
		var cfg: DropkickConfig = room.player.dropkick_config
		var c: ClinchConfig = room.player.clinch.cfg
		match shot:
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
		_sheet.save_png(_dir.path_join("tumble_%s.png" % shot))
		print("capture tumble_%s.png" % shot)
		get_tree().quit()
