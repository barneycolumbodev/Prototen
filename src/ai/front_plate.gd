class_name FrontPlate
extends StaticBody3D
## The physical plate protects both its bearer and anyone behind him.
## Augment strikes and area damage still reach the wearer directly.

var target: Enemy
var raised: bool = true
var _height: float


static func fit(e: Enemy, heavy: bool) -> FrontPlate:
	var plate := FrontPlate.new()
	plate.target = e
	plate.name = "FrontPlate"
	plate.collision_layer = Ballistics.LAYER_HITBOX
	plate.collision_mask = 0
	plate.set_meta(&"surface", &"armor_plate")
	plate.set_meta(&"armor", true)
	plate.set_meta(&"return_penetration", e.config.return_penetration)
	var shape := BoxShape3D.new()
	var size := Vector3(0.88, 0.80, 1.0) if heavy else Vector3.ONE
	shape.size = Vector3(0.85, 1.48, e.config.plate_thickness) * size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	plate.add_child(cs)
	e.body.add_child(plate)
	plate.scale = Vector3.ONE * e.config.body_scale
	e.body.add_plate(plate)
	plate._height = 0.78 if heavy else 0.98
	plate.position = Vector3(0.21 if heavy else 0.12, plate._height, 0.72) * e.config.body_scale
	FieldKit.fit(plate, &"SiegePlate" if heavy else &"RiotShield").scale = size
	return plate


func set_raised(up: bool) -> void:
	if raised == up:
		return
	raised = up
	collision_layer = Ballistics.LAYER_HITBOX if up else 0
	rotation.x = 0.0 if up else -1.38
	position.y = (_height if up else 0.24) * target.config.body_scale


func on_ballistic_hit(hit: BallisticHit) -> void:
	# The whip catches the rim and pulls the riot shield aside.
	if target.config.riot_shield and hit.damage.type == DamageInfo.Type.BLADE:
		target.disorient(target.config.shield_open_time)
		set_raised(false)
		hide()
		EventBus.target_hit.emit(&"armor", hit)
		return
	target.on_plate_hit(self, hit)
