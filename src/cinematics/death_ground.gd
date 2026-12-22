class_name DeathGround
extends RefCounted
## Reads the place he dies in (docs/design.md §5.11): which way there's room
## for somebody to come and finish him, and what's behind him.

const AHEAD: float = 4.5
const BEHIND: float = 2.1


## The way the stage faces: at the killer if there's floor to come over,
## else at the clearest side near that.
static func towards(c: DeathContext, origin: Vector3) -> Vector3:
	var want: Vector3 = -c.hurt.direction
	if c.killer:
		want = c.killer.global_position - origin
	want.y = 0.0
	want = want.normalized() if want.length_squared() > 0.01 else -c.player.global_basis.z
	var best: Vector3 = want
	var best_score: float = -INF
	for deg: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 115.0, -115.0, 150.0, -150.0, 180.0]:
		var d: Vector3 = want.rotated(Vector3.UP, deg_to_rad(deg))
		var score: float = clear(c.player, origin, d, AHEAD) + 0.9 * clear(c.player, origin, -d, BEHIND) - absf(deg) * 0.014
		if score > best_score + 0.05:
			best_score = score
			best = d
	return best


static func read(c: DeathContext) -> void:
	var at: Vector3 = c.stage.xf.origin
	c.way_in = clear(c.player, at, c.stage.xf.basis.z, AHEAD)
	c.behind = clear(c.player, at, -c.stage.xf.basis.z, BEHIND)
	# A drop within a step or two of his back.
	c.edge = _drop(c.player, at - c.stage.xf.basis.z * 0.9) or _drop(c.player, at - c.stage.xf.basis.z * 1.5)


## Metres of open, level floor from `from` along `d`.
static func clear(p: Player, from: Vector3, d: Vector3, reach: float) -> float:
	var open: float = reach
	for h: float in [0.3, 1.0, 1.6]:
		var hit: Dictionary = _ray(p, from + Vector3.UP * h, from + Vector3.UP * h + d * reach)
		if not hit.is_empty():
			var at: Vector3 = hit[&"position"]
			open = minf(open, Vector2(at.x - from.x, at.z - from.z).length() - 0.3)
	var y: float = from.y
	var x: float = 0.5
	while x <= open:
		var f: Dictionary = _ray(p, Vector3(from.x + d.x * x, y + 0.7, from.z + d.z * x), Vector3(from.x + d.x * x, y - 0.6, from.z + d.z * x))
		if f.is_empty():
			return maxf(x - 0.5, 0.0)
		var on: Vector3 = f[&"position"]
		if absf(on.y - y) > 0.35:
			return maxf(x - 0.5, 0.0)
		y = on.y
		x += 0.5
	return maxf(open, 0.0)


static func _drop(p: Player, at: Vector3) -> bool:
	return _ray(p, at + Vector3.UP * 0.6, at + Vector3.DOWN * 1.1).is_empty() and _ray(p, at + Vector3.UP * 0.6 + Vector3.UP * 0.3, at + Vector3.UP * 0.6).is_empty()


static func _ray(p: Player, from: Vector3, to: Vector3) -> Dictionary:
	return p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, CineStage.FLOOR_MASK))
