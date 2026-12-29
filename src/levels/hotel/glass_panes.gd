class_name GlassPanes
extends Node3D
## The hotel's breakable glass (owner, 2026-11-18): the gallery balustrade
## and the glass front. Panes come from layout.json "pane" markers (Blender
## centre, width, height, thickness, yaw). Tempered glass: the first round,
## bolt or blast through a pane bursts all of it into falling shards; the
## opening is left clear (a man knocked into it goes over the edge).
##
## All intact panes are one MultiMesh (one draw); each has its own thin
## static body on the world layer (surface "glass": rounds go through it,
## it stops people) that `on_ballistic_hit` breaks.

var map: ChinatownMap
var mm: MultiMesh
var bodies: Array[Pane] = []
var broken: int = 0
var _xforms: Array[Transform3D] = []
var _sizes: Array[Vector3] = []

static var _mat: StandardMaterial3D


class Pane:
	extends StaticBody3D
	var panes: GlassPanes
	var index: int = 0

	func on_ballistic_hit(hit: BallisticHit) -> void:
		panes.shatter(index, hit.direction, hit.point)


func _ready() -> void:
	add_to_group(&"glass_panes")
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_color = Color(0.62, 0.72, 0.74, 0.16)
		_mat.metallic = 0.4
		_mat.roughness = 0.04
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.render_priority = 3
	for m: Dictionary in map.layout["markers"]:
		if ChinatownMap.fstr(m, "kind") != "pane":
			continue
		var size: Vector3 = Vector3(ChinatownMap.fnum(m, "w"), ChinatownMap.fnum(m, "h"), ChinatownMap.fnum(m, "t", 0.02))
		# Blender yaw about +Z is the same turn about Godot's +Y.
		# `pitch` lays it over (a skylight).
		var b: Basis = Basis(Vector3.UP, deg_to_rad(ChinatownMap.fnum(m, "yaw"))) * Basis(Vector3.RIGHT, deg_to_rad(ChinatownMap.fnum(m, "pitch")))
		var xf: Transform3D = Transform3D(b, ChinatownMap.fpos(m))
		_xforms.append(xf)
		_sizes.append(size)
		var body: Pane = Pane.new()
		body.panes = self
		body.index = bodies.size()
		body.collision_layer = Ballistics.LAYER_WORLD
		body.collision_mask = 0
		body.set_meta(&"surface", &"glass")
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(size.x, size.y, maxf(size.z, 0.04))
		cs.shape = box
		body.add_child(cs)
		add_child(body)
		body.global_transform = xf
		bodies.append(body)
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3.ONE
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = _xforms.size()
	for i: int in _xforms.size():
		mm.set_instance_transform(i, _scaled(i))
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = "Glass"
	mi.multimesh = mm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _scaled(i: int) -> Transform3D:
	var xf: Transform3D = _xforms[i]
	return Transform3D(xf.basis.scaled_local(_sizes[i]), xf.origin)


func count() -> int:
	return bodies.size()


## Intact panes within `radius` m (flat) of `point` whose glass spans its
## height or lies below it (a balustrade under its handrail).
func panes_near(point: Vector3, radius: float) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in bodies.size():
		if is_broken(i):
			continue
		var c: Vector3 = _xforms[i].origin
		var half: Vector3 = _sizes[i] * 0.5
		var local: Vector3 = _xforms[i].affine_inverse() * point
		if absf(local.x) > half.x + radius or absf(local.z) > radius + 0.3 or absf(_xforms[i].basis.y.y) < 0.5:
			continue
		if point.y < c.y - half.y - 0.3 or point.y > c.y + half.y + 1.2:
			continue
		out.append(i)
	return out


## The pane a body with its middle at `from`, going `v` (m/s), is about to go
## through: straight through the glass, over a balustrade's top edge, not past
## the end of it into the wall. -1: none.
func pane_ahead(from: Vector3, v: Vector3, reach: float = 0.95) -> int:
	var speed: float = v.length()
	if speed < 0.1:
		return -1
	var to: Vector3 = from + v / speed * maxf(speed * 0.1, reach)
	for i: int in panes_near(from, 1.6):
		var inv: Transform3D = _xforms[i].affine_inverse()
		var a: Vector3 = inv * from
		var b: Vector3 = inv * to
		if a.z * b.z > 0.0 and absf(a.z) > 0.12:
			continue
		var k: float = clampf(a.z / (a.z - b.z), 0.0, 1.0) if absf(a.z - b.z) > 0.001 else 0.0
		var on: Vector3 = a.lerp(b, k)
		var half: Vector3 = _sizes[i] * 0.5
		if absf(on.x) > half.x + 0.05 or on.y < -half.y - 0.35 or on.y > half.y + 0.9:
			continue
		# Off the end or over the top: a wall there stops him, a handrail or a
		# post doesn't. The difference is at head height.
		if on.y > half.y + 0.05 or absf(on.x) > half.x - 0.15:
			var up: Vector3 = Vector3.UP * 0.45
			var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(
					PhysicsRayQueryParameters3D.create(from + up, _xforms[i] * on + v / speed * 0.25 + up, Ballistics.LAYER_WORLD))
			if not wall.is_empty() and not wall["collider"] is Pane:
				continue
		return i
	return -1


func is_broken(i: int) -> bool:
	return bodies[i].collision_layer == 0


## Bursts pane `i`: shards fall from all of it, pushed along `dir`.
func shatter(i: int, dir: Vector3, at: Vector3) -> void:
	if i < 0 or i >= bodies.size() or is_broken(i):
		return
	broken += 1
	bodies[i].collision_layer = 0
	mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), _xforms[i].origin))
	var c: Vector3 = _xforms[i].origin
	var size: Vector3 = _sizes[i]
	var across: Vector3 = _xforms[i].basis.x
	var push: Vector3 = dir.normalized() * 2.2
	var n: int = clampi(roundi(size.x * size.y * 7.0), 4, 12)
	for k: int in n:
		var p: Vector3 = c + across * randf_range(-0.45, 0.45) * size.x + _xforms[i].basis.y * randf_range(-0.45, 0.45) * size.y
		Fx.debris(p, push * randf_range(0.3, 1.0), Color(0.75, 0.85, 0.86), 0.05, 1, 0.5, &"glass")
	Fx._emit(&"sparks", at, dir, Color(0.85, 0.95, 1.0, 1.0), 14, 1.4)
	Sfx.play_at(&"glass_shatter", at, 0.0, 0.08)
