class_name AmmoPouch
extends Node3D
## In-wave glowing ammo pouch dropped by killed enemies in Survival 2.0 (Plan 2026 W2.3).
## Pulls magnetically toward the operative within 2.5 m, restores ~1.5 mags to
## the active (or most-depleted) owned weapon, and auto-cleans on wave clear.

const MAGNET_RADIUS: float = 2.5
const COLLECT_RADIUS: float = 1.05
const MAGNET_SPEED: float = 11.0
const MAGS_RESTORED: float = 1.5
const MAX_LIFETIME: float = 45.0

static var _body_mesh: BoxMesh
static var _strip_mesh: BoxMesh
static var _body_mat: StandardMaterial3D
static var _strip_mat: StandardMaterial3D

var player: Player
var mags: float = MAGS_RESTORED
var _age: float = 0.0
var _base_y: float = 0.0
var _collected: bool = false


func _ready() -> void:
	add_to_group(&"survival_pickups")
	_base_y = global_position.y
	SmoothMotion.on(self)
	_build_visual()


func _build_visual() -> void:
	if _body_mesh == null:
		_body_mesh = BoxMesh.new()
		_body_mesh.size = Vector3(0.24, 0.14, 0.16)
		_body_mat = StandardMaterial3D.new()
		_body_mat.albedo_color = Color(0.14, 0.17, 0.18)
		_body_mat.roughness = 0.55
		_body_mat.metallic = 0.35
		_strip_mesh = BoxMesh.new()
		_strip_mesh.size = Vector3(0.25, 0.035, 0.17)
		_strip_mat = StandardMaterial3D.new()
		_strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_strip_mat.albedo_color = Color(0.36, 0.92, 0.82)
	var body_mi: MeshInstance3D = MeshInstance3D.new()
	body_mi.mesh = _body_mesh
	body_mi.material_override = _body_mat
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body_mi)
	var strip_mi: MeshInstance3D = MeshInstance3D.new()
	strip_mi.mesh = _strip_mesh
	strip_mi.material_override = _strip_mat
	strip_mi.position = Vector3(0.0, 0.03, 0.0)
	strip_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip_mi)


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	if _age >= MAX_LIFETIME:
		queue_free()
		return
	rotate_y(delta * 2.1)
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.dead or player.piloting:
		return
	var target: Vector3 = player.global_position + Vector3.UP * 0.9
	var dist: float = global_position.distance_to(target)
	if dist <= COLLECT_RADIUS:
		_collect()
	elif dist <= MAGNET_RADIUS:
		global_position = global_position.move_toward(target, MAGNET_SPEED * delta)
	else:
		global_position.y = _base_y + 0.18 + sin(_age * 3.5) * 0.05


func _collect() -> void:
	_collected = true
	if player and player.weapon():
		var gained: int = player.weapon().add_ammo_mags(mags)
		if gained > 0:
			Sfx.play_ui(&"draw", -8.0, 0.06)
	queue_free()
