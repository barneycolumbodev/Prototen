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
## The nearest wall: the way to it (flat, unit), or zero, and how far.
var wall: Vector3 = Vector3.ZERO
var wall_distance: float = INF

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


## A drop and a wall, near enough to use. Looks away from the operative first.
func _look_round() -> void:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var at: Vector3 = victim.global_position
	var away: Vector3 = at - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else -player.global_basis.z
	var mask: int = CineStage.FLOOR_MASK
	for deg: float in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0]:
		var d: Vector3 = away.rotated(Vector3.UP, deg_to_rad(deg))
		if ledge == Vector3.ZERO:
			var out: Vector3 = at + d * 1.7
			var open: bool = true
			for h: float in [0.35, 0.8, 1.3]:
				var side: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * h, out + Vector3.UP * h, mask | Ballistics.LAYER_CLIP)
				open = open and space.intersect_ray(side).is_empty()
			if open:
				var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(out + Vector3.UP * 0.5, out + Vector3.DOWN * 1.9, mask))
				if down.is_empty():
					ledge = d
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.1, at + Vector3.UP * 1.1 + d * 1.6, mask))
		if hit.is_empty():
			continue
		var n: Vector3 = hit[&"normal"]
		var on: Vector3 = hit[&"position"]
		var far: float = at.distance_to(Vector3(on.x, at.y, on.z))
		if absf(n.y) < 0.3 and far < wall_distance:
			wall_distance = far
			wall = -n
