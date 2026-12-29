class_name ExecContext
extends RefCounted
## What an execution has to work with (docs/design.md §5.10): the man, what's
## in the operative's hands and body, and what's around them. Moves read it to
## say whether they fit, then to write their keys.

enum Profile { LIGHT, STANDARD, HEAVY }
enum Approach { FRONT, FLANK, REAR }

var profile: Profile = Profile.STANDARD
var approach: Approach = Approach.FRONT
var state: Enemy.State = Enemy.State.SURRENDER
## Signed yaw of the target in the stage, useful for a flank approach.
var facing: float = 180.0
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
	c.profile = physical_profile(p.body, p.execution.cfg)
	c.state = e.state
	c.prone = c.state == Enemy.State.CRAWL
	var to_me: Vector3 = p.global_position - e.global_position
	to_me.y = 0.0
	var forward: Vector3 = -to_me.normalized() if to_me.length() > 0.05 else -p.global_basis.z
	c.facing = rad_to_deg(forward.signed_angle_to(e.global_basis.z, Vector3.UP))
	var dot: float = -e.global_basis.z.dot(forward)
	c.approach = Approach.REAR if dot < -0.5 else (Approach.FRONT if dot > 0.5 else Approach.FLANK)
	# Keep the original 2.0 cutoff for the older weapon moves.
	c.behind = dot < -0.25
	if p.melee_weapon and p.melee_weapon.is_active():
		c.blade = p.melee_weapon.data.weapon_id
	elif p.weapon() and not (p.weapon().slots.is_empty() and not p.weapon().is_snatched_active()):
		var slot: PlayerWeapon.Slot = p.weapon().active_slot()
		c.gun = slot.data
		# Survival's finite reserve lives on a duplicate without a file
		# name. Use the original build for matching and cinematic effects.
		if c.gun.resource_path.is_empty() and slot.source_data:
			c.gun = slot.source_data
			if c.gun.variant and slot.data.display_name == c.gun.variant.display_name:
				c.gun = c.gun.variant
	for part: ActivePart in p.augments.parts.values():
		if part.data.id != &"rx9_reflex_overclock":
			c.parts[part.data.id] = part
	c._look_round()
	return c


static func physical_profile(body: BodyModel, cfg: ExecutionConfig) -> Profile:
	var strength: float = body.usable_strength()
	if body.mass_kg >= cfg.heavy_min_kg and strength >= cfg.heavy_min_strength:
		return Profile.HEAVY
	if body.mass_kg <= cfg.light_max_kg and strength <= cfg.light_max_strength:
		return Profile.LIGHT
	return Profile.STANDARD


func has_part(id: StringName) -> bool:
	return parts.has(id)


func gun_is(k: WeaponData.WeaponClass) -> bool:
	return gun != null and gun.weapon_class == k


## Sweep the volume the actors will occupy, in stage metres. An aerial
## exchange also needs a floor under both ends. Only moves which would use
## this space ask for it, after matching the weapon and installed part.
func room(from_z: float, to_z: float, height: float, width: float = 1.25) -> bool:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var at: Vector3 = victim.global_position
	var forward: Vector3 = at - player.global_position
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.05 else -player.global_basis.z
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(width, height - 0.22, to_z - from_z)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = CineStage.FLOOR_MASK | Ballistics.LAYER_CLIP
	var centre: Vector3 = at + forward * ((from_z + to_z) * 0.5) + Vector3.UP * (height + 0.22) * 0.5
	query.transform = Transform3D(Basis.looking_at(forward), centre)
	if not space.intersect_shape(query, 1).is_empty():
		return false
	for z: float in [from_z + 0.3, to_z - 0.3]:
		var end: Vector3 = at + forward * z
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			end + Vector3.UP * 0.26, end + Vector3.DOWN * 0.32, CineStage.FLOOR_MASK)
		if space.intersect_ray(ray).is_empty():
			return false
	return true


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
