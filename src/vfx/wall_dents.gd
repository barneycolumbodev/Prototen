class_name WallDents
extends MultiMeshInstance3D
## The hollows men leave in walls (docs/design.md §5.7f): his head in the
## plaster, head and shoulders if he went in flat, split boards, a stove-in
## sheet. One draw call; the oldest goes when the pool is full. Under Fx.

const MAX: int = 28
const SHADER: Shader = preload("res://src/vfx/wall_dent.gdshader")
const SHAPE: Texture2D = preload("res://assets/gore/dent_shape.png")
const BROKEN: Texture2D = preload("res://assets/gore/dent_break.png")
## As in raw_assets/gore/build_dents.py.
const HEAD_M: float = 0.62
const BODY_M: float = 1.24
const HEAD_UP: float = 0.24
## What the brightest room makes of white plaster (linear).
const LIT: float = 0.4
const HEAD_CELLS: Dictionary[StringName, Array] = {&"plaster": [0, 1], &"wood": [4], &"metal": [6]}
const BODY_CELLS: Dictionary[StringName, Array] = {&"plaster": [2, 3], &"wood": [5], &"metal": [7]}
const KINDS: Array[StringName] = [&"plaster", &"wood", &"metal"]

## Where each one is (its middle), how hard and whether it's a whole body's.
var _at: PackedVector3Array = PackedVector3Array()
var _hard: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	name = "WallDents"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"shape", SHAPE)
	m.set_shader_parameter(&"broken", BROKEN)
	m.render_priority = -1  # blood lies on top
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


## A dent of `kind` where his head met the wall at `head`; `up` is from his
## chest to his head (a body's dent lies along it). `hard` 0..1, `lamp` the
## map's light there (Gore.lamp_light; this file can't name Gore: Fx loads it
## before the maps). False if the wall is too small for it.
func stamp(kind: StringName, head: Vector3, normal: Vector3, up: Vector3, body: bool, hard: float, lamp: Color) -> bool:
	if not HEAD_CELLS.has(kind) or absf(normal.y) > 0.6:
		return false
	var n: Vector3 = normal.normalized()
	# At speed the contact is reported a few centimetres off the face: onto it.
	var face: Dictionary = get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(head + n * 0.25, head - n * 0.2, Ballistics.LAYER_WORLD))
	if face.is_empty():
		return false
	var on: Vector3 = face["position"]
	head += n * (on - head).dot(n)
	var y: Vector3 = Vector3.UP - n * n.y
	y = y.normalized()
	if body and kind != &"wood":  # boards split along their own grain
		var lean: Vector3 = up - n * up.dot(n)
		if lean.length() > 0.2:
			y = lean.normalized()
	elif kind != &"wood":
		y = y.rotated(n, _rng.randf_range(-0.5, 0.5))
	var x: Vector3 = y.cross(n)
	hard = clampf(hard, 0.35, 1.0)
	var size: float = (BODY_M if body else HEAD_M) * lerpf(0.85, 1.06, hard)
	var at: Vector3 = head - y * (HEAD_UP * size) if body else head
	var fits: float = _fits(at, n, x, y, size * 0.36)
	if fits < 1.0 and body:
		return stamp(kind, head, normal, up, false, hard, lamp)
	if fits < 0.6:
		return false
	_lay(at, x, y, n, size * fits, BODY_CELLS[kind] if body else HEAD_CELLS[kind], kind, hard, lamp, 0.3 if body else 0.14)
	return true


func _lay(at: Vector3, x: Vector3, y: Vector3, n: Vector3, size: float, cells: Array, kind: StringName, hard: float, lamp: Color, same: float) -> void:
	# In the same hole again: deeper, not another on top of it.
	for i: int in MAX:
		if _hard[i] > 0.0 and _at[i].distance_to(at) < same:
			hard = minf(1.0, maxf(hard, _hard[i]) + 0.15)
			_drop(i)
	var k: int = _next
	_next = (_next + 1) % MAX
	var cell: int = cells[_rng.randi() % cells.size()]
	multimesh.set_instance_transform(k, Transform3D(Basis(x * size, y * size, n), at + n * 0.003))
	multimesh.set_instance_custom_data(k, Color(float(cell), hard, float(KINDS.find(kind)), 1.0))
	# Gore's light is set for blood, which is dark: pale plaster in the same
	# light burns out white. Never brighter than a lit wall.
	multimesh.set_instance_color(k, lamp * (LIT / (LIT + lamp.get_luminance())))
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, k + 1)
	_at[k] = at
	_hard[k] = hard


## Something heavy came down on boards or plate at `at`: the same split boards
## and dished sheet, lying flat along `grain`. False if there isn't the floor for it.
func stamp_floor(kind: StringName, at: Vector3, normal: Vector3, grain: Vector3, size: float, hard: float, lamp: Color) -> bool:
	if not BODY_CELLS.has(kind) or normal.y < 0.7:
		return false
	var n: Vector3 = normal.normalized()
	var y: Vector3 = grain.slide(n).normalized()
	if y.is_zero_approx():
		y = Vector3.FORWARD.slide(n).normalized()
	var x: Vector3 = y.cross(n)
	var fits: float = _fits(at, n, x, y, size * 0.36)
	if fits <= 0.0:
		return false
	_lay(at, x, y, n, size * fits, BODY_CELLS[kind], kind, clampf(hard, 0.35, 1.0), lamp, 0.4)
	return true


## How big a part of it (0.6..1, 0 = none) has flat wall under it all round.
func _fits(at: Vector3, n: Vector3, x: Vector3, y: Vector3, r: float) -> float:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for part: float in [1.0, 0.8, 0.6]:
		var whole: bool = true
		for way: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
			var p: Vector3 = at + (x * way.x + y * way.y) * r * part
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + n * 0.12, p - n * 0.05, Ballistics.LAYER_WORLD))
			if hit.is_empty():
				whole = false
				break
			var face: Vector3 = hit["normal"]
			var on: Vector3 = hit["position"]
			if face.dot(n) < 0.97 or absf((on - at).dot(n)) > 0.03:
				whole = false
				break
		if whole:
			return part
	return 0.0
