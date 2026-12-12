class_name FieldImpact
extends RefCounted
## Geometry and stagger shared by deployed hardware. Ignore other enemies
## for area effects, but never apply one through a wall or a solid prop.

const SOLID: int = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS


static func center(n: Node) -> Vector3:
	if n is Enemy:
		var e: Enemy = n as Enemy
		if e.alive and not e.clinched:
			return e.body.chest_position()
	elif n is AttackDog:
		var dog: AttackDog = n as AttackDog
		if dog.alive and not dog.clinched:
			return dog.chest_position()
	return Vector3.INF


static func clear_path(player: Player, a: Vector3, b: Vector3) -> bool:
	if a.distance_squared_to(b) < 0.0001:
		return true
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, b, SOLID)
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


static func hit(n: Node, player: Player, damage: float, push: Vector3, stun: float) -> void:
	if n is Enemy:
		var e: Enemy = n as Enemy
		e.knock_back(push, player, damage, 0.3)
		if not e.boss:
			e.disorient(stun)
	elif n is AttackDog:
		var dog: AttackDog = n as AttackDog
		dog.strike(damage, push, player)
		dog.disorient(stun)
