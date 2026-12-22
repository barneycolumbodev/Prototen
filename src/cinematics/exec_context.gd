class_name ExecContext
extends RefCounted
## What an execution has to work with (docs/design.md §5.10): the man, what's
## in the operative's hands and body, and what's around them. Moves read it to
## say whether they fit, then to write their keys.

var player: Player
var victim: Enemy
## The gun in his hands (null: none, or a blade).
var gun: WeaponData
## &"hatchet", &"cleaver", or &"" with a gun.
var blade: StringName = &""
## Installed actives by id, without the RX-9.
var parts: Dictionary[StringName, ActivePart] = {}
## Flat on the floor (crawling), not on his knees.
var prone: bool = false
## The operative came up behind him.
var behind: bool = false
## A drop beside him: the way over it (flat, unit), or zero. `ledge_water`:
## there's water at the bottom.
var ledge: Vector3 = Vector3.ZERO
var ledge_water: bool = false
## How far the edge is, and how high the water stands (world).
var ledge_distance: float = 0.0
var water_level: float = -INF
## The nearest wall: the way to it (flat, unit), or zero, and how far.
var wall: Vector3 = Vector3.ZERO
var wall_distance: float = INF
## It goes up past a standing man's head.
var wall_tall: bool = false
## The top edge of something waist-high (a crate, a table, a low wall): the
## way to it, how far, and how high.
var edge: Vector3 = Vector3.ZERO
var edge_distance: float = INF
var edge_height: float = 0.0
## A campfire in reach (world), or INF.
var fire: Vector3 = Vector3.INF

## While a move writes its keys.
var stage: CineStage
## The operative and the man.
var a: Puppet
var v: Puppet


static func read(p: Player, e: Enemy) -> ExecContext:
	var c: ExecContext = ExecContext.new()
	c.player = p
	c.victim = e
	c.prone = e.state == Enemy.State.CRAWL
	var to_me: Vector3 = p.global_position - e.global_position
	to_me.y = 0.0
	c.behind = to_me.length() > 0.05 and e.global_basis.z.dot(to_me.normalized()) < -0.25
	if p.melee_weapon and p.melee_weapon.is_active():
		c.blade = p.melee_weapon.data.weapon_id
	elif p.weapon() and not (p.weapon().slots.is_empty() and not p.weapon().is_snatched_active()):
		c.gun = p.weapon().data
	for part: ActivePart in p.augments.parts.values():
		if part.data.id != &"rx9_reflex_overclock":
			c.parts[part.data.id] = part
	c._look_round()
	return c


func has_part(id: StringName) -> bool:
	return parts.has(id)


func gun_is(k: WeaponData.WeaponClass) -> bool:
	return gun != null and gun.weapon_class == k


## A drop, a wall, an edge or a fire near enough to use. Looks away from the
## operative first. The invisible walls that keep the player on the map don't
## count: a body goes through them.
func _look_round() -> void:
	var at: Vector3 = victim.global_position
	var away: Vector3 = at - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else -player.global_basis.z
	for deg: float in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0]:
		var d: Vector3 = away.rotated(Vector3.UP, deg_to_rad(deg))
		if ledge == Vector3.ZERO and _open(at, d, 1.9):
			_find_ledge(at, d)
		_find_wall(at, d)
		_find_edge(at, d)
	_read_map(at)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, CineStage.FLOOR_MASK))


func _open(at: Vector3, d: Vector3, reach: float) -> bool:
	for h: float in [0.35, 0.8, 1.3]:
		if not _ray(at + Vector3.UP * h, at + Vector3.UP * h + d * reach).is_empty():
			return false
	return true


## The floor under `p` within `drop` metres, or -INF.
func _floor_below(p: Vector3, drop: float) -> float:
	var hit: Dictionary = _ray(p + Vector3.UP * 0.5, p + Vector3.DOWN * drop)
	if hit.is_empty():
		return -INF
	var on: Vector3 = hit[&"position"]
	return on.y


func _find_ledge(at: Vector3, d: Vector3) -> void:
	for k: int in 7:
		var far: float = 0.5 + 0.2 * k
		if _floor_below(at + d * far, 1.9) == -INF:
			# Room to fall past the edge, not a crack.
			if _floor_below(at + d * (far + 0.35), 1.9) == -INF:
				ledge = d
				ledge_distance = far
			return


## The flat face `d` runs into at height `h`: how far it is square on, or INF.
func _face_at(at: Vector3, d: Vector3, h: float, out: Array[Vector3]) -> float:
	var hit: Dictionary = _ray(at + Vector3.UP * h, at + Vector3.UP * h + d * 1.6)
	if hit.is_empty():
		return INF
	var n: Vector3 = hit[&"normal"]
	var on: Vector3 = hit[&"position"]
	if absf(n.y) > 0.3:
		return INF
	n = Vector3(n.x, 0.0, n.z).normalized()
	out.append(-n)
	return absf((on - at).dot(n))


func _find_wall(at: Vector3, d: Vector3) -> void:
	var way: Array[Vector3] = []
	var far: float = _face_at(at, d, 1.1, way)
	if far >= wall_distance or _ray(at + Vector3.UP * 0.5, at + Vector3.UP * 0.5 + way[0] * (far + 0.15)).is_empty():
		return
	wall_distance = far
	wall = way[0]
	wall_tall = not _ray(at + Vector3.UP * 1.75, at + Vector3.UP * 1.75 + way[0] * (far + 0.15)).is_empty()


func _find_edge(at: Vector3, d: Vector3) -> void:
	var way: Array[Vector3] = []
	var far: float = _face_at(at, d, 0.45, way)
	if far >= edge_distance:
		return
	# Nothing over it, and a flat top to come down on.
	if not _ray(at + Vector3.UP * 1.25, at + Vector3.UP * 1.25 + way[0] * (far + 0.45)).is_empty():
		return
	var over: Vector3 = at + way[0] * (far + 0.1)
	var top: Dictionary = _ray(over + Vector3.UP * 1.25, over + Vector3.UP * 0.45)
	if top.is_empty():
		return
	var n: Vector3 = top[&"normal"]
	var on: Vector3 = top[&"position"]
	if n.y < 0.9 or on.y - at.y < 0.5:
		return
	edge = way[0]
	edge_distance = far
	edge_height = on.y - at.y


## What the map's own layout knows: how high the water stands (one sea round
## the docks, a level for every paddy in the jungle) and where the campfire is.
func _read_map(at: Vector3) -> void:
	var map: Dictionary = {}
	var n: Node = player
	while n:
		var layout: Variant = n.get(&"layout")
		if layout is Dictionary:
			map = layout
			break
		n = n.get_parent()
	if map.is_empty():
		return
	for m: Dictionary in map.get("markers", []):
		if str(m.get("kind", "")) == "smoke":
			var p: Array = m["p"]
			var spot: Vector3 = Vector3(float(str(p[0])), float(str(p[2])), -float(str(p[1])))
			if Vector2(spot.x - at.x, spot.z - at.z).length() < 2.2 and absf(spot.y - at.y) < 1.2:
				fire = spot
	if ledge == Vector3.ZERO:
		return
	var over: Vector3 = at + ledge * (ledge_distance + 0.6)
	var bottom: float = _floor_below(over, 12.0)
	var levels: Array[float] = []
	if map.has("water_z"):
		levels.append(float(str(map["water_z"])))
	for pond: Dictionary in map.get("water", []):
		# A paddy's bed lies just under it.
		var level: float = float(str(pond["z"]))
		if bottom > level - 0.6:
			levels.append(level)
	for level: float in levels:
		if level < over.y - 0.8 and bottom < level + 0.05:
			ledge_water = true
			water_level = maxf(water_level, level)
