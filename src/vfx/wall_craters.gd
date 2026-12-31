class_name WallCraters
extends MultiMeshInstance3D
## The holes the HK-50 Ravager makes with other people (docs/design.md §8.8l):
## a man-sized crater in brick, boards or sheet steel, the mark of its fist,
## and the ground broken under both of them. The dents' shader (WallDents) on
## its own, deeper maps: raw_assets/gore/build_craters.py. One draw call; the
## oldest goes when the pool is full. Under Fx.

const MAX: int = 20
const SHADER: Shader = preload("res://src/vfx/wall_dent.gdshader")
const SHAPE: Texture2D = preload("res://assets/gore/crater_shape.png")
const BROKEN: Texture2D = preload("res://assets/gore/crater_break.png")
## As in build_craters.py.
const MAN_M: float = 2.7
const FIST_M: float = 1.1
const GROUND_M: float = 3.0
const DEPTH_M: float = 0.24
const CHEST_UP: float = 0.06
const LIT: float = 0.4
const PLACE_GAIN: float = 4.0
const MAN_CELLS: Dictionary[StringName, Array] = {&"stone": [0, 1], &"brick": [0, 1], &"plaster": [2], &"wood": [3], &"metal": [4]}
const FIST_CELL: int = 5
const GROUND_CELLS: Array[int] = [6, 7]
const KINDS: Dictionary[StringName, float] = {&"plaster": 0.0, &"wood": 1.0, &"metal": 2.0, &"stone": 3.0, &"brick": 4.0}

var _at: PackedVector3Array = PackedVector3Array()
var _hard: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	name = "WallCraters"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"shape", SHAPE)
	m.set_shader_parameter(&"broken", BROKEN)
	m.set_shader_parameter(&"depth_m", DEPTH_M)
	m.set_shader_parameter(&"march", 14.0)
	m.render_priority = -2  # under the dents and the blood
	var q: QuadMesh = QuadMesh.new()
	q.material = m
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = MAX
	multimesh = mm
	custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 100, 400))
	_at.resize(MAX)
	_hard.resize(MAX)
	clear()


func clear() -> void:
	for i: int in MAX:
		_drop(i)
	_next = 0
	multimesh.visible_instance_count = 0


func count() -> int:
	var n: int = 0
	for h: float in _hard:
		n += int(h > 0.0)
	return n


## The one nearest `p`, m away (tests).
func nearest(p: Vector3) -> float:
	var best: float = INF
	for i: int in MAX:
		if _hard[i] > 0.0:
			best = minf(best, _at[i].distance_to(p))
	return best


func _drop(i: int) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	_at[i] = Vector3(0, -1000, 0)
	_hard[i] = 0.0


## A man's own shape in the wall, his chest at `chest`, lying the way `up` points.
## 0 if there's no room for it, else how big a part of it there was (0.62..1).
func man(kind: StringName, chest: Vector3, n: Vector3, up: Vector3, hard: float, lamp: Color) -> float:
	var y: Vector3 = (up - n * up.dot(n)).normalized()
	var x: Vector3 = y.cross(n)
	var size: float = MAN_M * lerpf(0.88, 1.0, hard)
	var at: Vector3 = chest - y * CHEST_UP * size
	var fits: float = _fits(at, n, x, y, size * 0.36)
	if fits <= 0.0:
		return 0.0
	size *= fits
	var cells: Array = MAN_CELLS[kind]
	var cell: int = cells[_rng.randi() % cells.size()]
	_put(chest - y * CHEST_UP * size, x, y, n, size, cell, hard, kind, lamp, 0.55)
	return fits


## Its fist in masonry.
func fist(at: Vector3, n: Vector3, hard: float, lamp: Color) -> bool:
	var y: Vector3 = (Vector3.UP - n * n.y).normalized().rotated(n, _rng.randf_range(-3.1, 3.1))
	var x: Vector3 = y.cross(n)
	var size: float = FIST_M * lerpf(0.7, 1.15, hard)
	var fits: float = _fits(at, n, x, y, size * 0.3)
	if fits <= 0.0:
		return false
	_put(at, x, y, n, size * fits, FIST_CELL, clampf(hard, 0.45, 1.0), &"stone", lamp, 0.25)
	return true


## Broken ground, `radius` metres of it.
func ground(at: Vector3, n: Vector3, radius: float, facing: Vector3, lamp: Color) -> bool:
	var y: Vector3 = (facing - n * facing.dot(n)).normalized()
	if not y.is_normalized():
		y = Vector3.FORWARD.slide(n).normalized()
	var x: Vector3 = y.cross(n)
	var size: float = radius * 2.0
	var fits: float = _fits(at, n, x, y, size * 0.33)
	if fits <= 0.0:
		return false
	_put(at, x, y, n, size * fits, GROUND_CELLS[_rng.randi() % 2], clampf(radius / 2.4, 0.5, 1.0), &"stone", lamp, 0.5)
	return true


func _put(at: Vector3, x: Vector3, y: Vector3, n: Vector3, size: float, cell: int, hard: float, kind: StringName, lamp: Color, same: float) -> void:
	if kind == &"stone" and absf(n.y) < 0.4 and BrickWalls.under(self, at):
		kind = &"brick"
	# The wall's own light where the map knows it: the lamps alone are too cool.
	var place: PeopleLight = get_tree().get_first_node_in_group(&"people_light") as PeopleLight
	if place:
		var falls: Color = place.on_face(at + n * 0.35, n) * PLACE_GAIN
		if falls.get_luminance() > 0.02:
			lamp = falls
	# In the same hole again: deeper, not another on top of it.
	for i: int in MAX:
		if _hard[i] > 0.0 and _at[i].distance_to(at) < same:
			hard = minf(1.0, maxf(hard, _hard[i]) + 0.12)
			_drop(i)
	var k: int = _next
	_next = (_next + 1) % MAX
	multimesh.set_instance_transform(k, Transform3D(Basis(x * size, y * size, n), at + n * 0.0025))
	multimesh.set_instance_custom_data(k, Color(float(cell), hard, KINDS[kind], 1.0))
	multimesh.set_instance_color(k, lamp * (LIT / (LIT + lamp.get_luminance())))
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, k + 1)
	_at[k] = at
	_hard[k] = hard


## How big a part of it (0.62..1, 0 = none) has flat wall under it all round.
func _fits(at: Vector3, n: Vector3, x: Vector3, y: Vector3, r: float) -> float:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for part: float in [1.0, 0.8, 0.62]:
		var whole: bool = true
		for way: Vector2 in [Vector2.ZERO, Vector2(0.8, 0), Vector2(-0.8, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, 0.75), Vector2(-0.7, 0.75), Vector2(0.55, -0.8), Vector2(-0.55, -0.8)]:
			var p: Vector3 = at + (x * way.x + y * way.y) * r * part
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + n * 0.16, p - n * 0.06, Ballistics.LAYER_WORLD))
			if hit.is_empty():
				whole = false
				break
			var face: Vector3 = hit["normal"]
			var on: Vector3 = hit["position"]
			if face.dot(n) < 0.97 or absf((on - at).dot(n)) > 0.035:
				whole = false
				break
		if whole:
			return part
	return 0.0
