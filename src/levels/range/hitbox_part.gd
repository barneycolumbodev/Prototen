class_name HitboxPart
extends StaticBody3D
## One damage zone of a target (head, chest, left shin...). Forwards bullet
## contacts to its target, which owns health and reactions.
## Carries metadata `zone` and `surface` for Ballistics.

var target: Node


func on_ballistic_hit(hit: BallisticHit) -> void:
	if target and target.has_method(&"on_part_hit"):
		target.call(&"on_part_hit", self, hit)


## Embers (Dragon's Breath) set this zone alight.
func on_burn(hit: BallisticHit) -> void:
	if target and target.has_method(&"on_part_burn"):
		target.call(&"on_part_burn", self, hit)


## Open tracks move with this hitbox. Only measured through-shots have
## two known mouths. A shot grazing the torn rim still catches tissue.
class Channel:
	extends RefCounted
	var part: HitboxPart
	var entry: Vector3
	var exit: Vector3
	var radius: float
	var volley: int

	func _init(owner_part: HitboxPart, hit: BallisticHit, r: float) -> void:
		part = owner_part
		entry = part.to_local(hit.point)
		exit = part.to_local(hit.exit_point)
		radius = r
		volley = hit.volley_id
		part.channels.append(self)


var channels: Array[Channel] = []


func clears_channel(point: Vector3, direction: Vector3, volley: int) -> bool:
	if channels.is_empty():
		return false
	var inv := global_transform.affine_inverse()
	var p := inv * point
	var d := (inv.basis * direction).normalized()
	for c: Channel in channels:
		if volley == c.volley:
			continue
		var a := c.entry - p
		var b := c.exit - p
		# The smaller entry and wider exit must both clear the projectile
		# from either direction. Use the inner core of the ragged shader cut.
		if minf(a.length_squared(), b.length_squared()) > c.radius * c.radius:
			continue
		if a.slide(d).length_squared() < (c.radius * 0.55) ** 2 and b.slide(d).length_squared() < (c.radius * 0.9) ** 2:
			return true
	return false
