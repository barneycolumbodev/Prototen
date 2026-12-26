class_name SnatchableWeapon
extends RigidBody3D
## A physical weapon knocked out of an enemy's hands (docs/design.md §5.7d).
## Subclasses RigidBody3D and joins both &"dropped_guns" (back-compat) and
## &"snatchable_weapons". When popped airborne (`popped = true`), gravity is
## lightened so the weapon arcs cleanly through the air with a subtle tactical
## optical highlight while RB can snatch it out of midair.

const HIGHLIGHT_SHADER: String = """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 rim_color : source_color = vec4(1.0, 0.76, 0.28, 1.0);
uniform float pulse = 1.0;
void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.4);
	ALBEDO = rim_color.rgb * fres * pulse;
	ALPHA = fres * 0.85 * pulse;
}
"""

## Weapon registry: scene basename -> weapon_id, and weapon_id -> HUD label.
const WEAPON_IDS: Dictionary[String, StringName] = {
	"type56": &"type56",
	"saiga12k": &"saiga12k",
	"smg": &"smg",
	"magnum44": &"magnum44",
	"m32": &"m32",
	"hatchet": &"hatchet",
	"cleaver": &"cleaver",
}
const WEAPON_LABELS: Dictionary[StringName, String] = {
	&"type56": "TYPE 56",
	&"saiga12k": "SAIGA-12K",
	&"smg": "UZI",
	&"magnum44": ".44 MAGNUM",
	&"m32": "M32A1",
	&"hatchet": "FIRE AXE",
	&"cleaver": "CLEAVER",
}

var weapon_id: StringName = &""
var display_name: String = ""
var is_melee: bool = false
## True when knocked into a catchable airborne arc (or stuck retrieve-able in a wall).
var snatchable: bool = false
## True if pinned in a wall/surface after a throw (retrievable with RB up close).
var pinned: bool = false
var popped: bool = false
var age: float = 0.0
var air_time: float = 0.0
var grounded_for: float = 0.0
var _touched_ground: bool = false
var _cfg: SnatchConfig
var _highlight_mat: ShaderMaterial
var _highlighted_meshes: Array[MeshInstance3D] = []
var _captured: bool = false
var _capture_t: float = 0.0
var _capture_dur: float = 0.095
var _capture_from: Transform3D
var _capture_cam: Camera3D


## Maps an enemy weapon scene path (e.g. "res://assets/weapons/enemy/hatchet.gltf")
## to its snatchable weapon_id, or &"" if not snatchable (e.g. aerosol can).
static func id_from_scene_path(path: String) -> StringName:
	if path.is_empty():
		return &""
	var base: String = path.get_file().get_basename().to_lower()
	return WEAPON_IDS.get(base, &"")


static func label_for(id: StringName) -> String:
	if WEAPON_LABELS.has(id):
		return WEAPON_LABELS[id]
	return String(id).to_upper()


static func is_melee_id(id: StringName) -> bool:
	return id == &"hatchet" or id == &"cleaver"


func configure(id: StringName, cfg: SnatchConfig, is_popped: bool, is_pinned: bool = false) -> void:
	weapon_id = id
	display_name = label_for(id)
	is_melee = is_melee_id(id)
	_cfg = cfg if cfg else preload("res://data/player/snatch_default.tres")
	popped = is_popped
	pinned = is_pinned
	snatchable = (weapon_id != &"") and (is_popped or is_pinned)
	contact_monitor = true
	max_contacts_reported = 4
	if popped and snatchable:
		gravity_scale = _cfg.pop_gravity_scale
	elif pinned:
		freeze = true
		gravity_scale = 0.0
	if snatchable:
		add_to_group(&"snatchable_weapons")
		_apply_highlight()


func _ready() -> void:
	add_to_group(&"dropped_guns")
	SmoothMotion.on(self)
	if body_entered.is_connected(_on_body_entered) == false:
		body_entered.connect(_on_body_entered)
	_enforce_cap()


func _enforce_cap() -> void:
	var cap: int = _cfg.max_dropped_weapons if _cfg else 12
	var list: Array[Node] = get_tree().get_nodes_in_group(&"dropped_guns")
	if list.size() <= cap:
		return
	for n: Node in list:
		if n == self or not is_instance_valid(n):
			continue
		var sw: SnatchableWeapon = n as SnatchableWeapon
		if sw and sw.snatchable and not sw.pinned:
			continue
		n.queue_free()
		if get_tree().get_nodes_in_group(&"dropped_guns").size() <= cap:
			break


func _on_body_entered(_other: Node) -> void:
	if popped and not _touched_ground and air_time > 0.08:
		_touched_ground = true
		gravity_scale = 1.0
		if linear_velocity.length() > 1.5:
			Sfx.play_at(&"impact_metal" if not is_melee else &"melee_stick_world", global_position, -10.0, 0.12)


func _physics_process(delta: float) -> void:
	if _captured:
		_tick_capture(delta * TimeControl.player_boost())
		return
	age += delta
	if not snatchable:
		if age > 28.0:
			queue_free()
		return
	if pinned:
		if _highlight_mat:
			_highlight_mat.set_shader_parameter(&"pulse", 0.55 + 0.25 * sin(age * 6.0))
		if age > 35.0:
			_expire_snatchable()
		return
	air_time += delta
	if _touched_ground:
		grounded_for += delta
		if grounded_for >= (_cfg.ground_grace_time if _cfg else 0.4):
			_expire_snatchable()
			return
	elif air_time >= (_cfg.max_air_window if _cfg else 3.0):
		_expire_snatchable()
		return
	if _highlight_mat:
		_highlight_mat.set_shader_parameter(&"pulse", 0.75 + 0.35 * sin(air_time * 14.0))


func _expire_snatchable() -> void:
	snatchable = false
	popped = false
	gravity_scale = 1.0
	if is_in_group(&"snatchable_weapons"):
		remove_from_group(&"snatchable_weapons")
	_clear_highlight()


## Captures the airborne weapon and visually whips it straight into the operative's right hand.
func capture_to_hand(cam: Camera3D, duration: float) -> void:
	if _captured:
		return
	_captured = true
	snatchable = false
	popped = false
	pinned = false
	if is_in_group(&"snatchable_weapons"):
		remove_from_group(&"snatchable_weapons")
	if is_in_group(&"dropped_guns"):
		remove_from_group(&"dropped_guns")
	freeze = true
	collision_layer = 0
	collision_mask = 0
	_capture_cam = cam
	_capture_from = global_transform
	_capture_dur = maxf(duration, 0.02)
	_capture_t = 0.0


func _tick_capture(dt: float) -> void:
	_capture_t += dt
	var k: float = clampf(_capture_t / _capture_dur, 0.0, 1.0)
	var e: float = k * k * (3.0 - 2.0 * k)
	if _capture_cam and is_instance_valid(_capture_cam):
		var goal_pos: Vector3 = _capture_cam.global_transform * Vector3(0.24, -0.18, -0.34)
		var goal_basis: Basis = _capture_cam.global_basis * Basis(Vector3.UP, PI * 0.5)
		global_position = _capture_from.origin.lerp(goal_pos, e)
		global_basis = _capture_from.basis.orthonormalized().slerp(goal_basis.orthonormalized(), e)
		scale = Vector3.ONE * lerpf(1.0, 0.72, e)
	if k >= 1.0:
		queue_free()


func _apply_highlight() -> void:
	if _highlight_mat == null:
		_highlight_mat = ShaderMaterial.new()
		var sh: Shader = Shader.new()
		sh.code = HIGHLIGHT_SHADER
		_highlight_mat.shader = sh
		_highlight_mat.render_priority = 2
		var col: Color = Color(1.0, 0.74, 0.25) if not is_melee else Color(1.0, 0.42, 0.18)
		_highlight_mat.set_shader_parameter(&"rim_color", col)
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		mi.material_overlay = _highlight_mat
		_highlighted_meshes.append(mi)


func _clear_highlight() -> void:
	for mi: MeshInstance3D in _highlighted_meshes:
		if not is_instance_valid(mi):
			continue
		if mi.material_overlay == _highlight_mat:
			mi.material_overlay = null
	_highlighted_meshes.clear()
