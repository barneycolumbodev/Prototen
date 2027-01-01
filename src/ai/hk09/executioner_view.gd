class_name ExecutionerView
extends PilotView
## The hooded HK-09 from inside the hood (docs/design.md §8.8j): its own left
## forearm with the shard gun strapped along it, held up like a rifle, and its
## right fist when there's something to hit. LT lays the gun under the lens.

const ARMS := preload("res://assets/characters/hk09/pilot_arms.glb")
## The gun elbow from the eye: at the ready, and run with.
const READY := Vector3(-0.185, -0.335, -0.185)
const RUNNING := Vector3(-0.24, -0.37, -0.20)
## The glass stands 0.15 m ahead of the elbow. Its distance from the eye.
const RELIEF := 0.34
const GLASS := Vector3(ExecutionerArms.BORE.x, ExecutionerArms.SIGHT + 0.004, 0.150)
const GLASS_SIZE := Vector2(0.082, 0.066)
## The right elbow: out of the frame, drawn back, and behind the knuckles as
## they land.
const AWAY := Vector3(0.34, -0.66, 0.10)
const COCKED := Vector3(0.33, -0.40, 0.14)
const LANDED := Vector3(0.27, -0.27, -0.17)

var exec: Executioner
var _elbow := Node3D.new()
var _right := Node3D.new()
var _hand: MeshInstance3D
var _fist: MeshInstance3D
var _carbine: Node3D
var _dogs: Node3D
var _rack: ShaderMaterial
var _glass: ShaderMaterial
var _count: ShaderMaterial
var _run := 0.0
var _hop := 0.0


func _build() -> void:
	exec = robot as Executioner
	add_child(_elbow)
	add_child(_right)
	_gun = _copy(robot.kit.rail)
	_saw = _copy(robot.kit.cassette)
	_hinge = _saw.find_child("Hinge", true, false) as Node3D
	_disc = _hinge.get_node("Disc")
	_carbine = _gun.find_child("Carbine", true, false) as Node3D
	_dogs = _gun.find_child("Dogs", true, false) as Node3D
	_rack = ExecutionerArms.rack_material()
	ExecutionerArms.rack_mesh(_carbine.get_node("Rack") as Node3D).material_override = _rack
	_gun.reparent(_elbow, false)
	_gun.transform = Transform3D.IDENTITY
	_saw.reparent(_right, false)
	_saw.transform = Transform3D.IDENTITY
	var bare := ARMS.instantiate() as Node3D
	var plate := robot.rig.shell().get_active_material(0)
	for side: String in ["L", "R"]:
		var arm := bare.find_child("Forearm_" + side, true, false) as MeshInstance3D
		var hand := arm.find_child("Hand_" + side, true, false) as MeshInstance3D
		arm.owner = null
		hand.owner = null
		arm.reparent(_elbow if side == "L" else _right, false)
		for mesh: MeshInstance3D in [arm, hand]:
			mesh.set_surface_override_material(0, plate)
			_draw_held(mesh)
	bare.free()
	_hand = _elbow.find_child("Hand_L", true, false) as MeshInstance3D
	_fist = _right.find_child("Hand_R", true, false) as MeshInstance3D
	_fist.set_blend_shape_value(0, 1.0)
	_hand.set_blend_shape_value(0, 0.55)
	_mount_glass()


## The pane between the two blades of the sight, with the dot on it.
func _mount_glass() -> void:
	var pane := QuadMesh.new()
	pane.size = GLASS_SIZE
	_glass = ShaderMaterial.new()
	_glass.shader = preload("res://src/ai/hk09/shard_glass.gdshader")
	_glass.set_shader_parameter(&"half_size", GLASS_SIZE * 0.5)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	glass.mesh = pane
	glass.material_override = _glass
	glass.position = GLASS - _carbine.position
	glass.rotation.y = PI
	_draw_held(glass)
	_carbine.add_child(glass)
	var bars := QuadMesh.new()
	bars.size = Vector2(0.044, 0.0042)
	_count = ShaderMaterial.new()
	_count.shader = preload("res://src/ai/hk09/shard_count.gdshader")
	var count := MeshInstance3D.new()
	count.name = "Count"
	count.mesh = bars
	count.material_override = _count
	count.position = Vector3(ExecutionerArms.BORE.x, ExecutionerArms.BORE.y + 0.1000, 0.086) - _carbine.position
	count.rotation = Vector3(0.25, PI, 0)
	_draw_held(count)
	_carbine.add_child(count)


func swung() -> void:
	_hop = 1.0


func _place(aim: Vector3) -> void:
	var up := smoothstep(0.0, 1.0, (robot.pilot as ExecutionerPilot).sights)
	var running := robot.state == HunterKiller.State.PURSUIT
	_run = lerpf(_run, float(running), 0.16)
	_hop *= 0.86
	# At the ready the gun turns in to the point under the sight. Up at the
	# lens it looks straight down it, whatever it's pointed at.
	var ready := READY.lerp(RUNNING, _run)
	var beat := robot.rig._elapsed / maxf(robot.rig._interval, 0.01) * PI
	var stride := clampf(robot.get_real_velocity().length() / 12.0, 0.0, 1.0) * float(robot.rig.mode == HK09.Mode.SPRINT)
	var sway := Vector3(sin(beat) * 0.012, -absf(cos(beat)) * 0.014, 0.0) * stride * (1.0 + 1.6 * _run) * Settings.motion_scale()
	ready = _hung(ready + sway)
	if robot.state not in [HunterKiller.State.SUPPORT, HunterKiller.State.PURSUIT]:
		_hop = maxf(_hop, 0.8)
	ready += Vector3(-0.05, -0.17, 0.10) * _hop
	var raised := Vector3(GLASS.x, -GLASS.y, GLASS.z - RELIEF)
	raised += (_hung(Vector3.ZERO) + sway) * 0.12
	var at := ready.lerp(raised, up)
	at.z += _kick * _kick * lerpf(0.030, 0.016, up)
	var bore := at + Vector3(-ExecutionerArms.BORE.x, ExecutionerArms.BORE.y, 0)
	var canted := Basis(Vector3.BACK, lerpf(0.10, 0.34, _run)) * Basis(Vector3.RIGHT, -0.32 * _run) * Basis(Vector3.UP, -0.30 * _run)
	var hip := (_toward(bore, aim) * canted).get_rotation_quaternion()
	var eye := Basis.looking_at(Vector3.FORWARD, Vector3.UP, true).get_rotation_quaternion()
	var turn := Basis(hip.slerp(eye, up)) * Basis(Vector3.RIGHT, -_kick * lerpf(0.030, 0.006, up))
	_elbow.global_transform = _cam.global_transform * Transform3D(turn, at)
	ExecutionerArms.work(_carbine, _dogs, _kick)
	_rack.set_shader_parameter(&"rounds", exec.rack)
	_glass.set_shader_parameter(&"aim", up)
	_count.set_shader_parameter(&"blades", exec.rack / exec.hood.rack_rounds)
	_place_right()


func _place_right() -> void:
	var kit := robot.kit
	var t := exec.punch_phase()
	_right.visible = t >= 0.0 or kit.hinge.visible
	if not _right.visible:
		return
	_hinge.visible = kit.hinge.visible
	if kit.hinge.visible and t < 0.0:
		_hinge.transform = kit.hinge.transform
		_disc.transform = kit.disc.transform
		_right.global_transform = carried(SAW_LIFT) * kit.right.mount_pose()
		return
	# Back, out in three frames, held there as long as it takes to see, and away.
	var back := smoothstep(0.0, 0.55, t)
	var out := smoothstep(0.55, 1.0, t)
	var home := smoothstep(1.34, 2.0, t)
	var at := AWAY.lerp(COCKED, back).lerp(LANDED, out).lerp(AWAY, home)
	at.z -= 0.05 * sin(PI * clampf((t - 1.0) / 0.34, 0.0, 1.0))
	var point := Vector3(0.10, 0.25, -1.0).lerp(Vector3(-0.19, 0.11, -1.0), out).lerp(Vector3(-0.1, -0.3, -1.0), home)
	# Thumb up, so the folded saw hangs under the arm and not over the fist.
	var roll := lerpf(0.6, 1.3, out)
	_right.global_transform = _cam.global_transform * Transform3D(Basis.looking_at(point, Vector3.UP, true) * Basis(Vector3.BACK, roll), at)


## The gun comes back six times a second, so it's home again in between.
func frame(delta: float, look: Vector2, aim: Vector3) -> void:
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	super(delta, look, aim)
