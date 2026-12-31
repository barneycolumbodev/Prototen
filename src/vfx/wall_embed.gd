class_name WallEmbed
extends RefCounted
## What happens to walls, and to the men in them, when the HK-50 Ravager is
## about (docs/design.md §8.8l). Thrown at a wall fast enough a man goes into
## it: his own shape in the brick, cracks past his hands, blood out of his mouth
## a moment later, then he peels off it head first and slaps the ground.

const FACE: int = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
const DUST := Color(0.55, 0.52, 0.48)
const RED := Color(0.52, 0.30, 0.22)
## Chest and hips, from the wall's face: this deep in it.
const DEEP: float = 0.05


## The wall this body is about to be part of, or null.
static func worth(body: EnemyBody, hits: Array[RagdollImpacts.Hit], came_in: Vector3) -> RagdollImpacts.Hit:
	if body.crater_from <= 0.0 or body.embedded():
		return null
	var best: RagdollImpacts.Hit = null
	for h: RagdollImpacts.Hit in hits:
		if absf(h.normal.y) > 0.45 or h.collider is PhysicalBone3D or h.collider is RigidBody3D or h.collider is AnimatableBody3D:
			continue
		# The range is built of CSG, which stops a man as well as a body does.
		var solid: CollisionObject3D = h.collider as CollisionObject3D
		var csg: CSGShape3D = h.collider as CSGShape3D
		if (solid.collision_layer if solid else (csg.collision_layer if csg else 0)) & FACE == 0:
			continue
		if h.collider is GlassPanes.Pane:
			continue
		var into: float = maxf(-came_in.dot(h.normal), h.speed if h.bone in BodySlam.TRUNK else 0.0)
		if into >= body.crater_from and (best == null or h.speed > best.speed):
			best = h
	return best


static func kind_of(surface: SurfaceMaterial) -> StringName:
	if surface.dent != &"":
		return surface.dent
	return &"stone" if surface.body_hardness >= 0.95 else &""


## Puts him in it. False if the wall won't have him.
static func take(body: EnemyBody, h: RagdollImpacts.Hit, came_in: Vector3) -> bool:
	var surface: SurfaceMaterial = SurfaceLibrary.shared().for_body(h.collider, h.at, h.normal)
	var kind: StringName = kind_of(surface)
	if kind == &"" or (h.collider as Node).has_meta(&"dynamic_holes"):
		return false
	var n: Vector3 = h.normal.normalized()
	var at: Vector3 = h.at
	# Where his chest is going to meet it. A knee on a corner says nothing about
	# which way the wall faces, so ask the wall.
	var chest: Vector3 = body.bone_position(&"chest")
	var v: Vector3 = came_in if came_in.dot(n) < -1.0 else -n
	var face: Dictionary = _face(body, chest, v, n)
	if not face.is_empty():
		n = face["normal"]
		at = face["position"]
	var far: float = maxf((chest - at).dot(n), 0.0)
	var on: Vector3 = chest + v * (far / maxf(-v.dot(n), 0.1))
	on -= n * (on - at).dot(n)
	var floor_y: float = _floor_under(body, on + n * 0.4)
	on.y = maxf(on.y, floor_y + 1.05)
	var up: Vector3 = body.head_position() - body.bone_position(&"hips")
	up = (up.normalized() + Vector3.UP * 0.75).slide(n)
	up = up.normalized() if up.length() > 0.25 else Vector3.UP.slide(n).normalized()
	var speed: float = -came_in.dot(n)
	var hard: float = clampf(remap(speed, body.crater_from, 27.0, 0.72, 1.0), 0.7, 1.0)
	var room: float = 0.0
	# Too near a corner or an edge: a little further along is still him.
	var x: Vector3 = up.cross(n)
	for shift: Vector2 in [Vector2.ZERO, Vector2(0.45, 0), Vector2(-0.45, 0), Vector2(0, -0.4), Vector2(0, 0.4), Vector2(0.85, 0), Vector2(-0.85, 0)]:
		var there: Vector3 = on + x * shift.x + up * shift.y
		room = Fx.craters().man(kind, there, n, up, hard, Gore.lamp_light(there + n * 0.15))
		if room > 0.0:
			on = there
			break
	# A pillar: no room for the shape of him, but it still goes in.
	if room <= 0.0 and not (kind == &"stone" and Fx.craters().fist(on, n, 1.0, Gore.lamp_light(on + n * 0.15))):
		return false
	body.embed(on, n, up, body.chest_facing().dot(n) < 0.0)
	_break_wall(on, n, kind, surface.particle_color, hard)
	Sfx.play_at(&"clinch_crunch", on, 5.0, 0.06)
	return true


## The wall in front of his chest, if it's the one he's hitting.
static func _face(body: EnemyBody, chest: Vector3, v: Vector3, n: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	for way: Vector3 in [v.normalized(), v.slide(Vector3.UP).normalized(), -n]:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(chest - way * 0.3, chest + way * 1.6, FACE))
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if absf(normal.y) < 0.3 and normal.dot(n) > 0.4:
			return hit
	return {}


static func _floor_under(body: EnemyBody, from: Vector3) -> float:
	var hit: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, FACE))
	if hit.is_empty():
		return -INF
	var on: Vector3 = hit["position"]
	return on.y


static func _break_wall(at: Vector3, n: Vector3, kind: StringName, color: Color, hard: float) -> void:
	Sfx.play_at(&"hk50_crater", at, lerpf(2.0, 7.0, hard), 0.05)
	Sfx.play_at(StringName("slam_" + ("brick" if kind == &"stone" else String(kind))), at, 3.0, 0.06)
	if not Fx.enabled:
		return
	Fx.explosion_fx().wall_ring(at, n, 1.5)
	match kind:
		&"wood":
			Fx.puff(&"splinters", at, n, color, 26, 1.1)
			Fx.puff(&"dust", at, n, color, 12, 0.8)
			Fx.debris(at + n * 0.1, n * 3.6, color, 0.05, 10, 3.0, &"wood")
		&"metal":
			Fx.puff(&"dust", at, n, Color(0.42, 0.40, 0.38), 12, 0.7)
			Fx.puff(&"sparks", at, n, Color(1, 0.75, 0.45), 14, 1.0)
		&"plaster":
			Fx.puff(&"chalk", at, n, Color(0.86, 0.84, 0.79), 34, 1.0)
			Fx.debris(at + n * 0.1, n * 3.0, Color(0.83, 0.81, 0.76), 0.045, 14, 3.4, &"drywall")
		_:
			if BrickWalls.under(Fx, at):
				color = RED
			Fx.puff(&"dust", at, n, DUST.lerp(color, 0.35), 30, 1.1)
			Fx.debris(at + n * 0.1, n * 3.4 + Vector3.UP, color, 0.055, 14, 3.4)
			Fx.debris(at + n * 0.1 - Vector3.UP * 0.4, n * 1.8, Color(0.5, 0.46, 0.42), 0.03, 10, 3.0)


## He comes off it: rubble after him.
static func let_out(at: Vector3, n: Vector3) -> void:
	if Fx.enabled:
		Fx.debris(at + n * 0.1, n * 0.9, Color(0.5, 0.46, 0.42), 0.035, 7, 1.2)
		Fx.puff(&"dust", at, n, DUST, 7, 0.4)
	Sfx.play_at(&"hk50_rubble", at, -3.0, 0.08)


## A fist, a shoulder or a held man into a wall. `hard`: 0..1.
static func crack(on: Object, at: Vector3, n: Vector3, hard: float) -> void:
	var node: Node = on as Node
	if node == null:
		return
	var pane: GlassPanes.Pane = on as GlassPanes.Pane
	if pane:
		pane.panes.shatter(pane.index, -n, at)
		return
	var wall: DestructibleWall = node.get_parent() as DestructibleWall
	if wall:
		wall.stove_in(at, 0.2 + 0.2 * hard, -n * 8.0)
		return
	var surface: SurfaceMaterial = SurfaceLibrary.shared().for_body(on, at, n)
	var kind: StringName = kind_of(surface)
	Sfx.play_at(StringName("slam_" + ("brick" if kind == &"stone" or kind == &"" else String(kind))), at, lerpf(-2.0, 5.0, hard), 0.08)
	Fx.puff(&"splinters" if kind == &"wood" else &"dust", at, n, surface.particle_color, 6 + int(12.0 * hard), 0.7)
	if on is RigidBody3D or on is AnimatableBody3D or node.has_meta(&"dynamic_holes"):
		return
	Fx.debris(at + n * 0.08, n * (1.5 + 2.0 * hard), surface.particle_color, 0.03, 4 + int(6.0 * hard), 2.4)
	var lamp: Color = Gore.lamp_light(at + n * 0.12)
	if kind == &"stone":
		Fx.craters().fist(at, n, hard, lamp)
	elif kind != &"":
		Fx.dents().stamp(kind, at, n, Vector3.UP, false, clampf(0.5 + hard * 0.5, 0.0, 1.0), lamp)


## Both fists into the ground.
static func crack_floor(at: Vector3, n: Vector3, radius: float) -> void:
	var space: PhysicsDirectSpaceState3D = Fx.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + n * 0.5, at - n * 0.6, Ballistics.LAYER_WORLD))
	if hit.is_empty():
		return
	var on: Vector3 = hit["position"]
	var face: Vector3 = hit["normal"]
	var what: Object = hit["collider"]
	var surface: SurfaceMaterial = SurfaceLibrary.shared().for_body(what, on, face)
	if kind_of(surface) == &"stone":
		Fx.craters().ground(on, face, radius, Vector3.FORWARD.rotated(Vector3.UP, on.x * 3.1 + on.z), Gore.lamp_light(on + face * 0.2))
