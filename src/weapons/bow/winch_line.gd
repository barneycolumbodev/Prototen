class_name WinchLine
extends Node3D
## The Winch head's cable (docs/design.md §4.19). The arrow is one end; when
## it bites, a second hook fires out of its tail and the drum in the shaft
## reels the two together. In a man: it finds another man, or the ceiling, or
## the nearest wall, and takes him there. In a wall or a ceiling: it waits,
## and takes the first man who comes in reach.

enum Phase { SEEK, REEL, DONE }

const WAIT: float = 9.0
const MAX_REEL: float = 2.2

var flight: ArrowFlight
var arrow: ArrowFlight.Arrow
var phase: Phase = Phase.SEEK
## Who's being pulled, the other man if there is one, and where to.
var caught: Enemy
var other: Enemy
var anchor: Vector3
var anchor_normal: Vector3 = Vector3.DOWN

var _time: float = 0.0
var _mesh: ImmediateMesh
var _node: MeshInstance3D
var _mat: StandardMaterial3D
var _hook: Vector3
var _reel: AudioStreamPlayer3D


static func start(f: ArrowFlight, a: ArrowFlight.Arrow) -> WinchLine:
	var w: WinchLine = WinchLine.new()
	w.flight = f
	w.arrow = a
	w._hook = a.pos
	f.add_child(w)
	return w


func _ready() -> void:
	_mesh = ImmediateMesh.new()
	_node = MeshInstance3D.new()
	_node.mesh = _mesh
	_node.top_level = true
	_node.extra_cull_margin = 100.0
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_node)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(0.09, 0.1, 0.1)
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_reel = AudioStreamPlayer3D.new()
	_reel.bus = &"SFX"
	_reel.max_distance = 45.0
	add_child(_reel)


func _physics_process(delta: float) -> void:
	_time += delta
	if arrow.state != ArrowFlight.State.STUCK and phase == Phase.SEEK:
		_end()
		return
	match phase:
		Phase.SEEK:
			var man: Enemy = arrow.enemy if is_instance_valid(arrow.enemy) else null
			if man:
				_from_man(man)
			elif arrow.part != null:
				_end()  # a dog or a machine: nothing it can lift
			else:
				_from_wall()
		Phase.REEL:
			_pull(delta)


## It's in a man: another man first, then something overhead, then a wall.
func _from_man(man: Enemy) -> void:
	if man.boss or man.body.gibbed or (man.alive and not man.can_be_melee_embedded()) or (not man.alive and man.body.frozen):
		_end()
		return
	var at: Vector3 = man.body.chest_position()
	var mate: Enemy = _nearest_man(at, arrow.head.winch_range * 0.75, man)
	if mate:
		other = mate
	elif not _nearest_surface(at):
		_end()
		return
	_take(man)


func _from_wall() -> void:
	var man: Enemy = _nearest_man(arrow.pos - arrow.axis * 0.3, arrow.head.winch_range, null)
	if man == null:
		if _time > WAIT:
			_end()
		return
	anchor = arrow.pos
	anchor_normal = -arrow.axis
	var res: Dictionary = ArrowFlight._ray(get_world_3d().direct_space_state, arrow.pos - arrow.axis * 0.5, arrow.pos + arrow.axis * 0.1,
			ArrowFlight.SOLID, [])
	if not res.is_empty():
		anchor = res["position"]
		anchor_normal = res["normal"]
	_take(man)


func _take(man: Enemy) -> void:
	var by: Node = arrow.shooter if is_instance_valid(arrow.shooter) else null
	if man.alive and not man.seize(by):
		_end()
		return
	man.body.hold_awake = true
	caught = man
	if other and not other.seize(by):
		other = null
		if not _nearest_surface(man.body.chest_position()):
			man.release(Vector3.UP * 2.0, by)
			_end()
			return
	phase = Phase.REEL
	_time = 0.0
	var at: Vector3 = man.body.chest_position()
	Sfx.play_at(&"arrow_winch_fire", arrow.pos, 3.0, 0.05)
	Gore.spray(at, (_goal() - at).normalized(), 1.2, 8)
	_reel.stream = FuelHose.looped(Sfx.next_take(&"arrow_winch_reel"))
	if _reel.stream:
		_reel.play()


func _goal() -> Vector3:
	if other and is_instance_valid(other):
		return other.body.chest_position()
	return anchor + anchor_normal * 0.16


func _pull(delta: float) -> void:
	if not is_instance_valid(caught) or caught.body.gibbed or not caught.body.ragdolling:
		_end()
		return
	var speed: float = arrow.head.winch_speed * clampf(0.35 + _time * 2.4, 0.35, 1.0)
	var at: Vector3 = caught.body.chest_position()
	var goal: Vector3 = _goal()
	_reel.global_position = at
	caught.body.drag_to(goal, 14.0, speed)
	var near: float = 0.3
	if other and is_instance_valid(other):
		other.body.drag_to(at, 14.0, speed)
		near = 0.55
	if at.distance_to(goal) <= near + speed * delta or _time > MAX_REEL:
		_slam(at.distance_to(goal) < 0.9)


func _slam(arrived: bool) -> void:
	var by: Node = arrow.shooter if is_instance_valid(arrow.shooter) else null
	var at: Vector3 = caught.body.chest_position()
	Sfx.play_at(&"arrow_winch_slam", at, 2.0, 0.06)
	for e: Enemy in [caught, other]:
		if e == null or not is_instance_valid(e):
			continue
		e.body.hold_awake = false
		if e.alive:
			e.held = false
			e.die(null, &"chest", &"impact", by)
		Gore.spray(e.body.chest_position(), Vector3.UP, 1.6, 12)
	if other == null and arrived:
		if Gore.is_on():
			Gore.splat(anchor + anchor_normal * 0.015, anchor_normal, 0.7)
		var pin: ArrowPin = ArrowPin.new()
		flight.add_child(pin)
		if pin.begin_hung(flight, caught, &"chest", anchor, anchor_normal, arrow.bow):
			flight.last_pin = pin
			flight.pinned.emit(caught, anchor)
			if caught.squad:
				caught.squad.on_pinned(caught, at, arrow.bow)
		else:
			pin.queue_free()
	elif caught.squad:
		caught.squad.on_pinned(caught, at, arrow.bow)
	var p: Player = by as Player
	if p and not p.dead:
		var far: float = p.camera().global_position.distance_to(at)
		TimeControl.hitstop(arrow.bow.hitstop_pin, 0.15)
		p.add_shake(arrow.bow.shake_pin * clampf(1.0 - far / 35.0, 0.1, 1.0))
	_end()


func _nearest_man(at: Vector3, reach: float, not_him: Enemy) -> Enemy:
	var best: Enemy
	var best_d: float = reach
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = n as Enemy
		if e == null or e == not_him or not e.can_be_melee_embedded():
			continue
		var d: float = e.body.chest_position().distance_to(at)
		if d < best_d and Squad._can_see(e, at):
			best_d = d
			best = e
	return best


## Overhead if there's anything overhead, else the nearest thing that isn't the floor.
func _nearest_surface(at: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var reach: float = arrow.head.winch_range
	var best: float = INF
	for i: int in 17:
		var d: Vector3 = Vector3.UP
		if i > 0:
			var a: float = TAU * float(i - 1) / 8.0
			d = Vector3(cos(a), 0.0 if i <= 8 else 0.9, sin(a)).normalized()
		var res: Dictionary = ArrowFlight._ray(space, at, at + d * reach, Ballistics.LAYER_WORLD, [])
		if res.is_empty():
			continue
		var p: Vector3 = res["position"]
		var far: float = at.distance_to(p)
		# Worth it only if he gets somewhere on the way.
		var score: float = far * (0.35 if i == 0 else (0.75 if i > 8 else 1.0)) + (6.0 if far < 1.2 else 0.0)
		if score < best:
			best = score
			anchor = p
			anchor_normal = res["normal"]
	return best < INF


## The previous life ends mid-pull. Let go without an impact or a slam.
func cancel() -> void:
	if phase == Phase.REEL:
		for e: Enemy in [caught, other]:
			if is_instance_valid(e):
				e.body.hold_awake = false
				if e.alive:
					e.release(Vector3.ZERO, arrow.shooter if is_instance_valid(arrow.shooter) else null)
	_end()


func _end() -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	_reel.stop()
	if arrow.state == ArrowFlight.State.STUCK and arrow.fuse < 0.0:
		# Spent: the line's out of it, the shaft is no use again.
		arrow.delay = 0.0
	var t: Tween = create_tween()
	t.tween_interval(0.05)
	t.tween_callback(queue_free)


func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	if phase != Phase.REEL or not is_instance_valid(caught):
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var a: Vector3 = SmoothMotion.drawn_point(caught.body, caught.body.chest_position())
	var b: Vector3 = _goal()
	# The hook runs out first, then the cable comes taut.
	var run: float = clampf(_time / 0.07, 0.0, 1.0)
	b = a.lerp(b, run)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
	for i: int in 9:
		var t: float = float(i) / 8.0
		var sag: float = sin(t * PI) * 0.25 * maxf(0.0, 1.0 - _time * 5.0)
		var p: Vector3 = a.lerp(b, t) + Vector3.DOWN * sag
		# Never thinner than about a pixel and a half: a cable you can't see pulls nobody.
		var wide: float = maxf(0.006, p.distance_to(cam.global_position) * 0.0016)
		var side: Vector3 = (b - a).cross(cam.global_position - p).normalized() * wide
		_mesh.surface_add_vertex(p - side)
		_mesh.surface_add_vertex(p + side)
	_mesh.surface_end()
