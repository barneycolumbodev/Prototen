class_name ExecutionerArms
extends HK09Armament
## The hooded HK-09's arms (docs/design.md §8.8h): the shard gun on the left,
## carried up at the shoulder with the lens looking down it, the saw folded on
## the right, and the right fist.

const SHARD_GUN := preload("res://assets/characters/hk09/splinter_arm.glb")
const RACK := preload("res://assets/characters/hk09/splinter_arm_blades.glb")
## The bore, from the elbow: out to the side and up. The sights are another
## 118 mm over it.
const BORE := Vector2(0.072, 0.146)
const SIGHT := 0.264
## The whole gun slides in its cradle, and the two dogs over the breech snatch
## the next blade down.
const SLIDE := 0.024
const SNATCH := 0.020

## Share of the rack that's left: the panes under the sight.
var blades := 1.0:
	set(value):
		blades = value
		coil.set_shader_parameter(&"blades", value)
var carbine: Node3D
var _cheek: Basis
var dogs: Node3D


func _fit() -> void:
	_cheek = Basis(Vector3.BACK, -0.30) * Basis(Vector3.RIGHT, 0.20) * skeleton.get_bone_global_rest(_scanner).basis.orthonormalized()
	rail = SHARD_GUN.instantiate() as Node3D
	cassette = SAW.instantiate() as Node3D
	left = Arm.new(skeleton, ".L", rail)
	right = Arm.new(skeleton, ".R", cassette)
	hinge = cassette.find_child("Hinge", true, false) as Node3D
	disc = hinge.get_node("Disc")
	hinge.visible = false
	coil.shader = preload("res://src/ai/hk09/shard_lamps.gdshader")
	(rail.find_child("Induction", true, false) as MeshInstance3D).material_override = coil
	carbine = rail.find_child("Carbine", true, false) as Node3D
	dogs = rail.find_child("Dogs", true, false) as Node3D
	var rack := RACK.instantiate() as Node3D
	rack.name = "Rack"
	carbine.add_child(rack)
	rack_mesh(rack).material_override = rack_material()


static func rack_mesh(rack: Node3D) -> MeshInstance3D:
	return rack.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D


static func rack_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/weapons/mag_rounds.gdshader")
	m.set_shader_parameter(&"rounds", 40.0)
	m.set_shader_parameter(&"brass", Color(0.42, 0.43, 0.46))
	m.set_shader_parameter(&"copper", Color(0.20, 0.21, 0.23))
	return m


## How far back the gun and its dogs are, for this copy or the pilot's.
static func work(gun: Node3D, catches: Node3D, kick: float) -> void:
	gun.position.z = -SLIDE * kick * kick
	catches.position.z = -SNATCH * sin(PI * clampf(kick * 1.15, 0.0, 1.0))


func _pose_gun() -> void:
	# The elbow comes in and up in front of the chest, so the sights sit before
	# the lens the way a rifle's do.
	var upper := Vector3(-0.50, -0.15, 0.84 - _kick * 0.10).normalized()
	var elbow := skeleton.get_bone_global_pose(left.upper).origin + upper * left.upper_length
	var axes := Basis.looking_at((_aim - elbow).normalized(), Vector3.UP, true)
	var bore := elbow + axes.x * BORE.x + axes.y * BORE.y
	left.pose(upper, (_aim - bore).normalized() + Vector3.UP * _kick * 0.035, _raise)
	work(carbine, dogs, _kick)
	# His cheek goes down on it. Not while he's looking at someone by his feet.
	if _look <= 0.0:
		var head := skeleton.get_bone_global_pose(_scanner)
		head.basis = _rotate(head.basis, _cheek, _raise)
		skeleton.set_bone_global_pose(_scanner, head)


## The punch as everyone else sees it.
func swing(robot: Executioner) -> void:
	var t := robot.punch_phase()
	if t < 0.0:
		return
	var out := smoothstep(0.45, 1.0, t) * (1.0 - smoothstep(1.35, 2.0, t))
	var back := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(0.45, 0.9, t))
	var upper := Vector3(-0.35, -0.75, 0.1).lerp(Vector3(0.18, -0.02, 1.0), out) + Vector3(-0.2, 0.25, -0.9) * back
	var fore := Vector3(0.1, -0.2, 1.0).lerp(Vector3(0.16, 0.06, 1.0), out)
	right.pose(upper, fore.normalized(), smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(1.6, 2.0, t)))
