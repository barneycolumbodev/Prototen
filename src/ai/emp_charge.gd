class_name EmpCharge
extends Node3D
## The grenade follows the same clear, solved arc as the warning ring.
## Check the player's feet at discharge, so leaving the ring always works.

var target: Vector3
var player: Player
var cfg: EnemyConfig
var speed: Vector3
var origin: Vector3
var time: float
var gravity: float
var elapsed: float = 0.0


static func lob(e: Enemy, p: Player) -> bool:
	var space := e.get_world_3d().direct_space_state
	var from: Vector3 = e.body.bone_position(&"hand.L")
	var at: Vector3 = GrenadierLob.ground(space, p.global_position)
	var gravity_m: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	var v: Vector3 = GrenadierLob.solve(space, from, at, e.config.lob_flight_time, gravity_m, e.ballistic_exclude())
	if v == Vector3.ZERO:
		return false
	var charge := EmpCharge.new()
	charge.player = p
	charge.cfg = e.config
	charge.origin = from
	charge.speed = v
	charge.target = at
	charge.gravity = gravity_m
	charge.time = Vector2(at.x - from.x, at.z - from.z).length() / maxf(Vector2(v.x, v.z).length(), 0.01)
	e.get_parent().add_child(charge)
	charge.global_position = from
	SmoothMotion.on(charge)
	return true


func _ready() -> void:
	add_to_group(&"emp_charges")
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.1
	sphere.height = 0.2
	sphere.radial_segments = 8
	sphere.rings = 4
	orb.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.15, 1.5, 3)
	orb.material_override = mat
	add_child(orb)
	GrenadierLob.mark(get_parent(), target, cfg.emp_radius, time, Color(FieldKit.BLUE, 0.94))
	Sfx.play_at(&"boss_charge", target)


func _physics_process(delta: float) -> void:
	elapsed += delta
	global_position = origin + speed * elapsed + Vector3.DOWN * 0.5 * gravity * elapsed * elapsed
	if elapsed >= time:
		Fx._emit(&"sparks", target, Vector3.UP, FieldKit.BLUE, 18, 1.6)
		Sfx.play_at(&"gx4_zap", target)
		if is_instance_valid(player) and player.global_position.distance_to(target) <= cfg.emp_radius:
			player.augments.emp(cfg.emp_stall, cfg.emp_drain_j)
		queue_free()
