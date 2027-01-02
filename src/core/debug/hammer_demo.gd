class_name HammerDemo
extends Node
## Cloud filmstrips of a piloted HK-12's hammer (docs/design.md §8.8k):
## `-- --demo=hammer:<folder>`, or some of it:
## `-- --demo=hammer:<folder>:sweep,slam`. One picture a case: the scanner on
## the top row, from outside underneath, and over that what the blow had in
## mind: who it's for (red), the step it has left (white), the bearing (blue),
## the sweep's arc or the slam's centre and ring (yellow). What it meant to do
## and did goes to the log. Only the frames it saves are drawn.
##
## In the range it does its own cases. On a map (the same argument), the ones
## that need a real room: it looks for a wall, a pane or an edge to do them at.
##
## `--write-movie x.avi` before the scene and `--reel=1` after the `--` film the
## cases instead, with sound, each from the seat and then from outside. The log
## has the first and last frame of each (`reel <case> <view> <from> <to>`).

const SIZE := Vector2i(560, 315)
const START := Vector3(-12, 0, -12.5)
const YAW := PI * 0.5
## A man hit dead ahead goes this far round from there, radians (sweep_drag).
const THROW := 0.54
## The guide lines are for the outside camera.
const GUIDES := 1 << 18

## slam, the men (left, up, ahead), when to look, and anything else.
var _cases: Dictionary[String, Dictionary] = {
	"sweep": {"men": [Vector3(-1.7, 0, 3.6), Vector3(0, 0, 4.2), Vector3(1.5, 0, 3.8)], "at": [0.3, 0.5, 0.62, 0.7, 0.76, 0.86, 1.1]},
	"sweep_kill": {"men": [Vector3(-1.5, 0, 3.7), Vector3(0, 0, 4.2), Vector3(1.4, 0, 3.9)], "at": [0.5, 0.64, 0.7, 0.76, 0.84, 1.0, 1.4], "health": 90.0},
	"sweep_near": {"men": [Vector3(0, 0, 1.7)], "at": [0.3, 0.5, 0.62, 0.7, 0.76, 0.86, 1.1]},
	"sweep_air": {"men": [], "at": [0.3, 0.5, 0.62, 0.7, 0.76, 0.86, 1.1], "hold": &"move_forward"},
	"sweep_turn": {"men": [Vector3(-1.1, 0, 4.0)], "at": [0.1, 0.3, 0.5, 0.62, 0.7, 0.78, 1.0]},
	"sweep_wall": {"men": [Vector3(0, 0, 4.2)], "at": [0.5, 0.62, 0.7, 0.78, 0.9, 1.1, 1.4], "wall": Vector3(0.7, 1.5, 1.7)},
	"slam": {"men": [Vector3(0, 0, 4.1), Vector3(1.9, 0, 4.4), Vector3(-1.5, 0, 5.4)], "at": [0.4, 0.7, 0.86, 0.93, 0.97, 1.1, 1.4], "slam": true},
	"slam_kill": {"men": [Vector3(0, 0, 4.0), Vector3(1.7, 0, 4.6), Vector3(-1.5, 0, 5.2)], "at": [0.7, 0.9, 0.95, 0.99, 1.05, 1.2, 1.6], "slam": true, "health": 90.0},
	"slam_standard": {"men": [Vector3(0, 0, 4.0)], "at": [0.9, 0.95, 0.99, 1.05, 1.2, 1.6, 2.0], "slam": true, "health": 90.0, "gore": 1},
	"slam_off": {"men": [Vector3(0, 0, 4.0)], "at": [0.9, 0.95, 0.99, 1.05, 1.2, 1.6, 2.0], "slam": true, "health": 90.0, "gore": 0},
	"slam_still": {"men": [Vector3(0, 0, 4.1)], "at": [0.3, 0.6, 0.9, 0.95, 0.99, 1.1, 1.5], "slam": true, "motion": 0, "health": 90.0},
	"slam_wood": {"men": [Vector3(0, 0, 4.0)], "at": [0.9, 0.95, 0.99, 1.05, 1.2, 1.6, 2.0], "slam": true, "floor": &"wood"},
	"slam_metal": {"men": [Vector3(0, 0, 4.0)], "at": [0.9, 0.95, 0.99, 1.05, 1.2, 1.6, 2.0], "slam": true, "floor": &"sheet_metal"},
	"slam_wall": {"men": [Vector3(0, 0, 4.4)], "at": [0.7, 0.9, 0.95, 0.99, 1.05, 1.2, 1.6], "slam": true, "wall": Vector3(0, 1.5, 1.7), "hold": &"move_forward"},
	"wall_plaster": {"find": &"plaster", "men": [Vector3(0, 0, 3.9)], "at": [0.6, 0.7, 0.76, 0.84, 0.94, 1.1, 1.5], "health": 90.0},
	"wall_stone": {"find": &"stone", "men": [Vector3(0, 0, 3.9)], "at": [0.6, 0.7, 0.76, 0.84, 0.94, 1.1, 1.5], "health": 90.0},
	"wall_wood": {"find": &"wood", "men": [Vector3(0, 0, 3.9)], "at": [0.6, 0.7, 0.76, 0.84, 0.94, 1.1, 1.5], "health": 90.0},
	"wall_metal": {"find": &"metal", "men": [Vector3(0, 0, 3.9)], "at": [0.6, 0.7, 0.76, 0.84, 0.94, 1.1, 1.5]},
	"glass": {"find": &"glass", "men": [Vector3(0, 0, 3.9)], "at": [0.6, 0.7, 0.76, 0.84, 0.94, 1.1, 1.5], "health": 90.0},
	"glass_alive": {"find": &"glass", "men": [Vector3(0, 0, 3.9)], "at": [0.6, 0.7, 0.76, 0.84, 0.94, 1.1, 1.5]},
	"carpet": {"find": &"carpet", "men": [Vector3(0, 0, 4.0), Vector3(1.0, 0, 5.0)], "at": [0.9, 0.95, 0.99, 1.05, 1.2, 1.6, 2.0], "slam": true, "health": 90.0},
	"boards": {"find": &"boards", "men": [Vector3(0, 0, 4.0), Vector3(1.0, 0, 5.0)], "at": [0.9, 0.95, 0.99, 1.05, 1.2, 1.6, 2.0], "slam": true, "health": 90.0},
	"edge": {"find": &"edge", "men": [], "at": [0.1, 0.3, 0.5, 0.62, 0.72, 0.9, 1.1], "hold": &"move_forward"},
	"floor": {"find": &"open", "men": [Vector3(0, 0, 4.0), Vector3(1.6, 0, 4.4)], "at": [0.9, 0.95, 0.99, 1.05, 1.2, 1.6, 2.0], "slam": true, "health": 90.0},
}

var map: Node3D
var player: Player
var folder := ""
var _start := START
var _yaw := YAW
var _home := Vector3.ZERO
var _reel := false
var _robot: HeavyDestroyer
var _eye: Camera3D
var _lines: MeshInstance3D
var _strip: Image


func _ready() -> void:
	add_to_group(&"capture_busy")
	DebugOverlay.visible = false
	Settings.adaptive.held = true
	_run.call_deferred()


func _run() -> void:
	player.invulnerable = true
	_home = player.global_position
	_reel = "--reel=1" in OS.get_cmdline_user_args()
	if _reel:
		MusicDirector.disarm()
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
	else:
		get_window().size = SIZE
	for i: int in 10:
		await get_tree().physics_frame
	RenderingServer.render_loop_enabled = false
	var in_range := map is TestRoom
	if in_range:
		(map as TestRoom).shooting_range.clear_targets()
	_eye = Camera3D.new()
	_eye.fov = 68
	map.add_child(_eye)
	_lines = MeshInstance3D.new()
	_lines.mesh = ImmediateMesh.new()
	_lines.layers = GUIDES
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.no_depth_test = true
	_lines.material_override = ink
	map.add_child(_lines)
	var only := folder.get_slice(":", 1) if ":" in folder else ""
	folder = folder.get_slice(":", 0)
	for what: String in _cases:
		var how: Dictionary = _cases[what]
		if (only.is_empty() and how.has("find") != in_range) or what in only.split(","):
			if how.has("find"):
				var kind: StringName = how["find"]
				if not _find(kind):
					print("capture: hammer %s: none here" % what)
					continue
			await _take(what, how)
			if _reel:
				await _take(what, how, true)
	print("capture: hammer demo done")
	if _reel:
		get_tree().quit()  # the movie has to be closed properly
	else:
		OS.kill(OS.get_process_id())


func _spot(off: Vector3) -> Vector3:
	return _start + Basis(Vector3.UP, _yaw) * off


func _take(what: String, how: Dictionary, outside := false) -> void:
	var slam: bool = how.get("slam", false)
	var level: int = how.get("gore", 2)
	Settings.gore_level = level
	var motion: int = how.get("motion", 2)
	Settings.camera_motion = motion
	player.global_position = Vector3(-14, 0, 14) if map is TestRoom else _start + Vector3.UP * 12.0
	player.input_enabled = true
	var team := Squad.new()
	map.add_child(team)
	team.set_player(player)
	_robot = HunterKiller.spawn(map, team, _start, HunterKiller.HEAVY_ROLE) as HeavyDestroyer
	_robot.rotation.y = _yaw
	_robot.hack(3, 60.0)
	_robot.pilot._yaw = _yaw + PI
	_robot.pilot._pitch = -0.1
	var extra: Array[Node] = [team, _robot]
	var men: Array = how["men"]
	for off: Vector3 in men:
		var man := Enemy.new()
		man.config = preload("res://data/enemies/gunman.tres")
		team.add(man)
		map.add_child(man)
		man.global_position = _spot(off)
		man.rotation.y = _yaw + PI
		var health: float = how.get("health", 2000.0)
		man.health = health
		# He stands there until it gets to him.
		man.set_physics_process(false)
		extra.append(man)
	if how.has("wall"):
		var wall: Vector3 = how["wall"]
		extra.append(_block(Vector3(1.6, 3.0, 0.3), wall, &"concrete"))
	if how.has("floor"):
		var made_of: StringName = how["floor"]
		extra.append(_block(Vector3(6, 0.1, 9), Vector3(0, -0.03, 4), made_of))
	for i: int in 34:
		await get_tree().physics_frame
	var first := 0
	if _reel:
		_lines.visible = false
		if outside:
			_robot.pilot.view.visible = false
			_robot.pilot._optics.visible = false
			_robot.pilot._optics._clear_signatures()
			_robot.pilot._optics.process_mode = Node.PROCESS_MODE_DISABLED
			_eye.look_at_from_position(_seat(), _spot(Vector3(0, 1.1, 2.6)))
			_eye.make_current()
		first = Engine.get_process_frames()
		RenderingServer.render_loop_enabled = true
		for i: int in 20:
			await get_tree().physics_frame
	var action := &"aim" if slam else &"clinch"
	var hold: StringName = how.get("hold", &"")
	if hold != &"":
		Input.action_press(hold)
	Input.action_press(action)
	for i: int in 2:
		await get_tree().physics_frame
	Input.action_release(action)
	var times: Array = how["at"]
	_strip = Image.create(SIZE.x * times.size(), SIZE.y * 2, false, Image.FORMAT_RGB8)
	var blow := _robot.blow
	var clock := blow.clock
	for i: int in times.size():
		var when: float = times[i]
		while clock < when:
			await get_tree().physics_frame
			for n: Node in extra:
				var man := n as Enemy
				if man and (man.tumble.is_loose() or not man.alive):
					man.set_physics_process(true)
			clock = blow.clock if _robot.blow == blow else clock + 1.0 / 60.0
		if not _reel:
			await _shoot(i, blow)
	if _reel:
		for i: int in 50:
			await get_tree().physics_frame
		RenderingServer.render_loop_enabled = false
		player.camera().make_current()
		print("reel %s %s %d %d" % [what, "outside" if outside else "seat", first, Engine.get_process_frames()])
	var panes := 0
	for g: Node in get_tree().get_nodes_in_group(&"glass_panes"):
		panes += (g as GlassPanes).broken
	print("capture: hammer %s %s panes broken %d" % [what, JSON.stringify(blow.report()), panes])
	if not _reel:
		_strip.save_png(folder.path_join("hammer_%s.png" % what))
	Input.action_release(action)
	if hold != &"":
		Input.action_release(hold)
	_robot.end_hack()
	for n: Node in extra:
		n.queue_free()
	Ballistics.clear()
	TimeControl.reset()
	for i: int in 4:
		await get_tree().physics_frame


func _block(size: Vector3, off: Vector3, made_of: StringName) -> StaticBody3D:
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	block.add_child(shape)
	var mesh := MeshInstance3D.new()
	var look := BoxMesh.new()
	look.size = size
	mesh.mesh = look
	block.add_child(mesh)
	block.collision_layer = Ballistics.LAYER_WORLD
	block.set_meta(&"surface", made_of)
	map.add_child(block)
	block.transform = Transform3D(Basis(Vector3.UP, _yaw), _spot(off))
	return block


## The scanner, then the same moment from outside.
func _shoot(column: int, blow: HammerBlow) -> void:
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	_lines.visible = false
	var mine := player.camera()
	await _grab(Vector2i(column, 0))
	_robot.pilot.view.visible = false
	_robot.pilot._optics.visible = false
	_robot.pilot._optics._clear_signatures()
	_lines.visible = true
	_guide(blow)
	_eye.look_at_from_position(_seat(), _spot(Vector3(0, 1.1, 2.6)))
	_eye.make_current()
	await _grab(Vector2i(column, 1))
	mine.make_current()
	_robot.pilot.view.visible = true
	_robot.pilot._optics.visible = true
	RenderingServer.render_loop_enabled = false
	get_tree().paused = false


## Somewhere outside with nothing between it and the two of them.
func _seat() -> Vector3:
	for off: Vector3 in [Vector3(-3.1, 1.9, 5.6), Vector3(-3.6, 2.0, 0.6), Vector3(3.6, 2.0, 0.6), Vector3(3.1, 1.9, 5.6), Vector3(-2.2, 2.3, -2.6), Vector3(2.2, 2.3, -2.6)]:
		if _clear(_spot(off), _spot(Vector3(0, 1.3, 1.2))) and _clear(_spot(off), _spot(Vector3(0, 1.0, 3.9))):
			return _spot(off)
	return _spot(Vector3(0.9, 2.7, -3.0))


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, HunterKiller.COVER | Ballistics.LAYER_CLIP))


func _clear(from: Vector3, to: Vector3) -> bool:
	return _ray(from, to).is_empty()


func _floor_at(at: Vector3, deep := 0.15) -> bool:
	return not _ray(at + Vector3.UP * 0.5, at + Vector3.DOWN * deep).is_empty()


## Room for the chassis, and floor, from `at` for `far` metres along `way`.
func _room_for(at: Vector3, way: Vector3, far: float) -> bool:
	var hull := CapsuleShape3D.new()
	hull.radius = 0.5
	hull.height = 2.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = hull
	q.collision_mask = HunterKiller.COVER | Ballistics.LAYER_CLIP
	var gone := 0.0
	while gone <= far:
		q.transform.origin = at + way * gone + Vector3.UP * 1.6
		if not _floor_at(at + way * gone) or not map.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return false
		gone += 0.5
	return true


## Puts the machine where a clean hit sends a man into `kind`.
func _find(kind: StringName) -> bool:
	for ring: int in range(0, 34):
		for i: int in maxi(1, ring * 8):
			var a := TAU * i / maxf(1.0, ring * 8.0)
			var at := _home + Vector3(sin(a), 0, cos(a)) * ring
			var under := _ray(at + Vector3.UP * 1.2, at + Vector3.DOWN * 1.2)
			if under.is_empty():
				continue
			at = under["position"]
			for d: int in 8:
				var dir := Vector3.BACK.rotated(Vector3.UP, TAU * d / 8.0)
				if _suits(kind, at, dir):
					return true
	return false


func _suits(kind: StringName, at: Vector3, dir: Vector3) -> bool:
	if kind == &"edge" or kind == &"open":
		if kind == &"edge" and (_floor_at(at + dir * 1.3, 2.5) or _floor_at(at + dir * 2.0, 2.5) or not _clear(at + Vector3.UP, at + dir * 3.0 + Vector3.UP)):
			return false
		_yaw = atan2(dir.x, dir.z)
		_start = at
		return _room_for(at, dir, 0.0 if kind == &"edge" else 5.0)
	if kind == &"carpet" or kind == &"boards":
		var laid: StringName = SurfaceLibrary.laid.call(at + dir * 4.0) if SurfaceLibrary.laid.is_valid() else &""
		if laid != (&"carpet" if kind == &"carpet" else &"wood"):
			return false
		_yaw = atan2(dir.x, dir.z)
		_start = at
		return _room_for(at, dir, 5.0)
	var high := at + Vector3.UP * 1.3
	var hit := map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(high, high + dir * 1.5, Ballistics.LAYER_WORLD))
	if hit.is_empty():
		return false
	var solid: Object = hit["collider"]
	var on: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	if n.dot(dir) > -0.95 or on.distance_to(at + Vector3.UP * 1.3) < 0.8:
		return false
	var is_glass := solid is GlassPanes.Pane
	if is_glass != (kind == &"glass") or (not is_glass and WallEmbed.kind_of(SurfaceLibrary.shared().for_body(solid, on, n)) != kind):
		return false
	if kind == &"glass":
		if not _clear(on + dir * 0.3, on + dir * 3.0):
			return false
	else:
		for side: float in [-0.9, 0.9]:
			var off := dir.cross(Vector3.UP) * side + Vector3.UP * 1.3
			if _clear(at + off, at + off + dir * 1.6):
				return false
	_yaw = atan2(dir.x, dir.z) - THROW
	var way := Vector3(sin(_yaw), 0, cos(_yaw))
	_start = at - way * 3.9
	return _room_for(_start, way, 3.5)


func _grab(cell: Vector2i) -> void:
	for i: int in 2:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if image.get_size() != SIZE:
		image.resize(SIZE.x, SIZE.y)
	_strip.blit_rect(image, Rect2i(Vector2i.ZERO, SIZE), cell * SIZE)


func _guide(blow: HammerBlow) -> void:
	var ink := _lines.mesh as ImmediateMesh
	ink.clear_surfaces()
	ink.surface_begin(Mesh.PRIMITIVE_LINES)
	var feet := _robot.global_position + Vector3.UP * 0.05
	var ahead := _robot.global_basis.z
	_line(ink, feet, feet + ahead * 4.5, Color(0.3, 0.6, 1))
	var left := minf(blow.due, blow.cfg.lunge_step)
	_line(ink, feet + Vector3.UP * 0.02, feet + Vector3.UP * 0.02 + ahead * left, Color.WHITE)
	_line(ink, feet + ahead * left + ahead.cross(Vector3.UP) * 0.5, feet + ahead * left - ahead.cross(Vector3.UP) * 0.5, Color.WHITE)
	if blow.slam:
		var centre := feet + ahead * _robot.ground.cfg.stomp_ahead
		_ring(ink, centre, blow.cfg.slam_core, 0, TAU)
		_ring(ink, centre, _robot.ground.cfg.stomp_radius, 0, TAU)
	else:
		var half := deg_to_rad(_robot.ground.cfg.saw_arc_deg * 0.5)
		_ring(ink, feet, _robot.config.reach, -half, half)
	if is_instance_valid(blow.target):
		_line(ink, blow.target.global_position, blow.target.global_position + Vector3.UP * 2.3, Color.RED if blow.released == &"" else Color.DARK_RED)
	ink.surface_end()


func _line(ink: ImmediateMesh, a: Vector3, b: Vector3, color: Color) -> void:
	for p: Vector3 in [a, b]:
		ink.surface_set_color(color)
		ink.surface_add_vertex(p)


func _ring(ink: ImmediateMesh, at: Vector3, r: float, from: float, to: float) -> void:
	for i: int in 32:
		var a := lerpf(from, to, i / 32.0)
		var b := lerpf(from, to, (i + 1) / 32.0)
		var basis := _robot.global_basis
		_line(ink, at + basis * Vector3(sin(a), 0, cos(a)) * r, at + basis * Vector3(sin(b), 0, cos(b)) * r, Color(1, 0.85, 0.2))
