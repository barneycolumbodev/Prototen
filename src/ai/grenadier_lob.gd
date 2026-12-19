class_name GrenadierLob
extends RefCounted
## The Grenadier's 40 mm lob (docs/design.md §8.8d): a ballistic arc from his
## muzzle to a point on the ground, high enough to go over cover, flat enough
## to stay under a ceiling, and a red ring where it will come down.
##
## The round is a real Grenades round (blast, fragments, friendly fire), on
## GrenadeData with no drag, so the arc solved here is the arc it flies.

## Points along a candidate arc checked against the world (one ray each span).
const SAMPLES: int = 10
## The last part of the arc may touch the world: that's where it lands.
const LAND_SHARE: float = 0.88
## Ring radius as a share of the blast radius (the deadly middle).
const RING_SHARE: float = 0.7

static var _ring_mesh: TorusMesh
static var _ring_mat: StandardMaterial3D


## Launch velocity that lands a round on `to` from `from`, trying flight
## times from `t_range.y` (highest) down to `t_range.x`; ZERO if no arc in
## that range is clear of the world.
static func solve(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, t_range: Vector2, gravity: float,
		exclude: Array[RID], speed_cap: float = 76.0) -> Vector3:
	var g: Vector3 = Vector3.DOWN * gravity
	for k: int in 5:
		var t: float = lerpf(t_range.y, t_range.x, float(k) / 4.0)
		var v: Vector3 = (to - from - 0.5 * g * t * t) / t
		if v.length() > speed_cap:
			continue
		if clear(space, from, v, g, t, exclude):
			return v
	return Vector3.ZERO


## True if the arc from `from` at `v` stays clear of the world until it is
## nearly there.
static func clear(space: PhysicsDirectSpaceState3D, from: Vector3, v: Vector3, g: Vector3, t: float,
		exclude: Array[RID]) -> bool:
	var prev: Vector3 = from
	for i: int in range(1, SAMPLES + 1):
		var s: float = t * LAND_SHARE * float(i) / float(SAMPLES)
		var p: Vector3 = from + v * s + 0.5 * g * s * s
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(prev, p, Ballistics.LAYER_WORLD, exclude)
		if not space.intersect_ray(q).is_empty():
			return false
		prev = p
	return true


## The ground under `at` (within 3 m), or `at` itself.
static func ground(space: PhysicsDirectSpaceState3D, at: Vector3) -> Vector3:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 3.0,
			Ballistics.LAYER_WORLD)
	var hit: Dictionary = space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else at


## A red ring on the ground at `at` that pulses until the round is due.
static func mark(parent: Node, at: Vector3, radius: float, seconds: float, color: Color = Color.TRANSPARENT) -> MeshInstance3D:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.9
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 24
		_ring_mesh.ring_segments = 4
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring_mat.albedo_color = Color(1.0, 0.18, 0.08, 0.75)
		_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ring_mat.no_depth_test = false
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "LobMarker"
	ring.mesh = _ring_mesh
	ring.material_override = _ring_mat
	if color.a > 0.0:
		var custom := _ring_mat.duplicate() as StandardMaterial3D
		custom.albedo_color = color
		ring.material_override = custom
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Warning checks use the full footprint throughout the pulse.
	ring.set_meta(&"radius_squared", radius * radius)
	ring.add_to_group(&"lob_markers")
	parent.add_child(ring)
	ring.global_position = at + Vector3.UP * 0.04
	ring.scale = Vector3(radius, 0.02, radius)
	var tw: Tween = ring.create_tween()
	tw.set_loops(maxi(int(seconds / 0.3), 1))
	tw.tween_property(ring, ^"scale", Vector3(radius * 0.8, 0.02, radius * 0.8), 0.15)
	tw.tween_property(ring, ^"scale", Vector3(radius, 0.02, radius), 0.15)
	ring.get_tree().create_timer(seconds + 0.15, false).timeout.connect(ring.queue_free)
	return ring
