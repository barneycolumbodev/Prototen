class_name TrapHatch
extends Node3D
## The trap door among the rocks on the north-east shore (docs/design.md
## §7.4): two steel leaves over a stair and a tunnel where men come up. Like
## the hotel's lifts: somebody spawns in the tunnel, the leaves swing up, and
## they close again when it's empty, never on the operative. Shut, they hide
## the tunnel from him, so the spawner may use it.

enum State { SHUT, OPENING, OPEN, SHUTTING }

const OPEN_TIME: float = 0.7
const SHUT_TIME: float = 1.5
const HOLD: float = 4.0
const OPEN_DEG: float = 108.0
const THICK: float = 0.09

var width: float = 2.0
var length: float = 5.0
## The tunnel under it, down to its far end.
var shaft: AABB
var state: State = State.SHUT
var open_amount: float = 0.0
var openings: int = 0
var leaves: Array[AnimatableBody3D] = []
var _time: float = 0.0
var _look: float = 0.0


func setup(m: Dictionary) -> void:
	width = ChinatownMap.fnum(m, "width", 2.0)
	length = ChinatownMap.fnum(m, "length", 5.0)
	position = ChinatownMap.fpos(m)
	var end: Vector3 = ChinatownMap.fpos(m, "depth")
	shaft = AABB(position - Vector3(width * 0.5 + 0.4, 0.0, length * 0.5), Vector3.ZERO)
	shaft = shaft.expand(position + Vector3(width * 0.5 + 0.4, -0.5, length * 0.5)).expand(end + Vector3(0.0, -0.6, -1.8))
	shaft.size.y = position.y - 0.45 - shaft.position.y


func _ready() -> void:
	if leaves.is_empty():
		for s: float in [-1.0, 1.0]:
			_hang(s)
	_place()


func _hang(s: float) -> void:
	var b: AnimatableBody3D = AnimatableBody3D.new()
	b.name = "Leaf%s" % ("W" if s < 0.0 else "E")
	b.collision_layer = Ballistics.LAYER_WORLD
	b.collision_mask = 0
	b.sync_to_physics = false
	b.set_meta(&"surface", &"sheet_metal")
	SmoothMotion.on(b)
	var span: float = width * 0.5
	b.add_child(BreachDoor._box_shape(Vector3(span, THICK, length), Vector3.ZERO))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _leaf_mesh(span, s)
	mi.material_override = DoorMesh.material()
	mi.layers = ChinatownMap.MAP_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	mi.set_instance_shader_parameter(&"lit_front", Vector3(1.35, 1.25, 1.1))
	mi.set_instance_shader_parameter(&"lit_back", Vector3(1.35, 1.25, 1.1))
	b.add_child(mi)
	add_child(b)
	leaves.append(b)


## Chequer plate in a frame, ribs underneath, hazard paint along the split.
func _leaf_mesh(span: float, s: float) -> ArrayMesh:
	var b: DoorMesh.Builder = DoorMesh.Builder.new()
	b.begin()
	var hx: float = span * 0.5 - 0.006
	var hz: float = length * 0.5 - 0.01
	var t: float = THICK * 0.5
	b.use("paint_metal")
	b.box(Vector3(-hx, -t * 0.4, -hz), Vector3(hx, t * 0.7, hz), Vector3(0.3, 0.36, 0.36))
	b.use("galv")
	var g: Vector3 = Vector3(0.36, 0.36, 0.36)
	b.box(Vector3(-hx, -t, -hz), Vector3(-hx + 0.07, t, hz), g)
	b.box(Vector3(hx - 0.07, -t, -hz), Vector3(hx, t, hz), g)
	for k: int in 6:
		var z: float = lerpf(-hz + 0.04, hz - 0.04, k / 5.0)
		b.box(Vector3(-hx + 0.07, -t, z - 0.035), Vector3(hx - 0.07, t if k in [0, 5] else t * 0.2, z + 0.035), g * 0.9)
	b.use("plastic")
	var edge: float = -s * (hx - 0.13)
	for k: int in 12:
		var z0: float = lerpf(-hz + 0.12, hz - 0.12, k / 12.0)
		var z1: float = lerpf(-hz + 0.12, hz - 0.12, (k + 1) / 12.0)
		b.box(Vector3(edge - 0.045, t * 0.7, z0), Vector3(edge + 0.045, t * 0.78, z1), Vector3(0.95, 0.66, 0.05) if k % 2 == 0 else Vector3(0.05, 0.05, 0.05), "Y")
	return b.commit()


## Is `p` down in the tunnel?
func contains(p: Vector3) -> bool:
	return shaft.has_point(p + Vector3.UP * 0.1)


## Somebody appeared. If it was down there, up it goes.
func arrived(who: Node3D) -> void:
	if contains(who.global_position):
		call_up()


func call_up() -> void:
	_time = 0.0
	if state == State.OPEN or state == State.OPENING:
		return
	if state == State.SHUT:
		openings += 1
		Sfx.play_at(&"hatch_open", global_position, 2.0, 0.04)
		if Fx.enabled:
			Fx._emit(&"dust", global_position + Vector3.UP * 0.1, Vector3.UP, Color(0.78, 0.72, 0.6, 0.6), 22, 1.4)
		_toss()
	state = State.OPENING
	for b: AnimatableBody3D in leaves:
		b.collision_layer = Ballistics.LAYER_DEBRIS


## Standing on it when it goes is a bad idea.
func _toss() -> void:
	var p: Player = get_tree().get_first_node_in_group(&"player") as Player
	if p == null:
		return
	var l: Vector3 = p.global_position - global_position
	if absf(l.x) < width * 0.5 and absf(l.z) < length * 0.5 and l.y > -0.2 and l.y < 1.0:
		p.velocity += Vector3(signf(l.x if l.x != 0.0 else 1.0) * 6.0, 6.5, 0.0)


func _occupied() -> bool:
	for n: Node in get_tree().get_nodes_in_group(&"enemies") + get_tree().get_nodes_in_group(&"player"):
		var b: Node3D = n as Node3D
		if b == null:
			continue
		if contains(b.global_position):
			return true
		var l: Vector3 = b.global_position - global_position
		if absf(l.x) < width * 0.5 + 0.3 and absf(l.z) < length * 0.5 + 0.3 and absf(l.y) < 1.2:
			return true
	return false


func _physics_process(delta: float) -> void:
	_time += delta
	match state:
		State.SHUT:
			return
		State.OPENING:
			open_amount = minf(open_amount + delta / OPEN_TIME, 1.0)
			if open_amount >= 1.0:
				state = State.OPEN
				_time = 0.0
		State.OPEN:
			_look -= delta
			if _time >= HOLD and _look <= 0.0:
				_look = 0.3
				if not _occupied():
					state = State.SHUTTING
					Sfx.play_at(&"hatch_shut", global_position, -2.0, 0.04)
			return
		State.SHUTTING:
			if _occupied():
				state = State.OPENING
			else:
				open_amount = maxf(open_amount - delta / SHUT_TIME, 0.0)
				if open_amount <= 0.0:
					state = State.SHUT
					for b: AnimatableBody3D in leaves:
						b.collision_layer = Ballistics.LAYER_WORLD
	_place()


func _place() -> void:
	var k: float = open_amount * open_amount * (3.0 - 2.0 * open_amount)
	for i: int in leaves.size():
		var s: float = -1.0 if i == 0 else 1.0
		var b: Basis = Basis(Vector3.BACK, -s * deg_to_rad(OPEN_DEG) * k)
		var post: Vector3 = Vector3(s * width * 0.5, 0.0, 0.0)
		leaves[i].transform = Transform3D(b, post + b * Vector3(-s * width * 0.25, 0.0, 0.0))
