class_name JetHardware
extends Node3D
## What a jet trooper wears (docs/design.md §8.8g): the pack and the leg frame
## (one skinned mesh on his own skeleton, assets/characters/jet_rig), the two
## exhaust flames, the pack's hitboxes, the engine sound, the dust the jets
## kick up near the ground and, on the Hornet, the second Glock in his left
## hand. JetBrain sets the thrust.

const RIG: PackedScene = preload("res://assets/characters/jet_rig/jet_rig.gltf")
const RIG_SHADER: Shader = preload("res://src/ai/jet/jet_rig.gdshader")
const FLAME_SHADER: Shader = preload("res://src/ai/jet/jet_flame.gdshader")
const TEX_DIR: String = "res://assets/characters/jet_rig/textures/"
## Rest positions in the skeleton's space (raw_assets/characters/jet_rig/build.py
## prints them in Blender's: (x, y, z) here is (x, z, -y) there). The man faces
## +Z, his left is +X; the pack is on his back (-Z).
const ENGINE_CENTRE: Vector3 = Vector3(0.1828, 1.2187, -0.2373)
const ENGINE_AXIS: Vector3 = Vector3(-0.087, 0.995, 0.0499)
const NOZZLE: Vector3 = Vector3(0.205, 0.965, -0.25)
const TANK_CENTRE: Vector3 = Vector3(0.0, 1.225, -0.262)
## The control box, taped to the frame's bottom crossbar under the bottle.
const CONTROL_CENTRE: Vector3 = Vector3(0.0, 0.93, -0.218)
## The left pistol follows the left hand: the right one's place in the right
## hand, mirrored through the hand (hand.L = M hand.R M, M = flip X), and the
## gun's own side axis (+Z) flipped back so it stays a right-handed transform.
const FLIP_X: Basis = Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
const FLIP_Z: Basis = Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))
## Parts of the rig by limb segment (EnemyBody.SEGMENTS) for hiding a cut-off
## leg, or the helmet and its hose with the head.
const PART_BITS: Dictionary[StringName, int] = {
	&"head": 1 << 8,
	&"thigh_L": (1 << 2) | (1 << 3) | (1 << 4), &"shin_L": (1 << 3) | (1 << 4),
	&"thigh_R": (1 << 5) | (1 << 6) | (1 << 7), &"shin_R": (1 << 6) | (1 << 7),
}

static var _textures: Dictionary[StringName, Texture2D] = {}

var e: Enemy
var cfg: JetConfig
var mesh: MeshInstance3D
var material: ShaderMaterial
var flames: Array[Node3D] = []
var flame_mats: Array[ShaderMaterial] = []
var hitboxes: Array[JetPackHitbox] = []
var left_gun: Node3D
var audio: AudioStreamPlayer3D
## 0 = engines off, 1 = hovering, above 1 = burning hard (lift-off, braking).
var thrust: float = 0.0
var _thrust_shown: float = -1.0
var _heat: float = 0.0
var _heat_shown: float = 0.0
var _rim_shown: float = 1.0
var _char_shown: float = 0.0
var _dust_t: float = 0.0
var _hand_r: BoneAttachment3D
var _hand_l: BoneAttachment3D
var _hidden: int = 0
var _severed_seen: int = -1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _dead_flame: int = -1


static func fit(enemy: Enemy, config: JetConfig, brain: JetBrain) -> JetHardware:
	var hw: JetHardware = JetHardware.new()
	hw.name = "JetHardware"
	hw.e = enemy
	hw.cfg = config
	hw._rng.randomize()
	var body: EnemyBody = enemy.body
	var sk: Skeleton3D = body.skeleton
	# The rig's mesh onto his skeleton: its skin binds by bone name, and the
	# rig was built on the same rest pose.
	var root: Node3D = RIG.instantiate() as Node3D
	var src: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	hw.mesh = MeshInstance3D.new()
	hw.mesh.name = "JetRig"
	hw.mesh.mesh = src.mesh
	hw.mesh.skin = src.skin
	root.free()
	sk.add_child(hw.mesh)
	hw.mesh.skeleton = NodePath("..")
	hw.material = ShaderMaterial.new()
	hw.material.shader = RIG_SHADER
	hw.material.render_priority = EnemyBody.RENDER_PRIORITY
	hw.material.set_shader_parameter(&"base_tex", _tex(&"basecolor"))
	hw.material.set_shader_parameter(&"orm_tex", _tex(&"orm"))
	hw.material.set_shader_parameter(&"normal_tex", _tex(&"normal"))
	hw.material.set_shader_parameter(&"emit_tex", _tex(&"emission"))
	hw.material.set_shader_parameter(&"rim_color", enemy.config.rim_color)
	hw.material.set_shader_parameter(&"rim_strength", enemy.config.rim_strength)
	hw.material.set_shader_parameter(&"fill_light", enemy.config.fill_light)
	hw.material.set_shader_parameter(&"paint_color", config.helmet_color)
	hw.material.set_shader_parameter(&"accent_color", config.helmet_accent)
	hw.material.set_shader_parameter(&"paint_metallic", config.helmet_metallic)
	hw.material.set_shader_parameter(&"paint_rough", config.helmet_roughness)
	hw.material.set_shader_parameter(&"visor_tint", config.visor_tint)
	hw.mesh.material_override = hw.material
	# The pack rides the chest bone.
	var chest: BoneAttachment3D = body.bone_attachment(&"chest")
	var chest_rest: Transform3D = sk.get_bone_global_rest(sk.find_bone(&"chest"))
	var to_chest: Transform3D = chest_rest.affine_inverse()
	for s: float in [1.0, -1.0]:
		var mirror: Vector3 = Vector3(s, 1.0, 1.0)
		var axis: Vector3 = to_chest.basis * (ENGINE_AXIS * mirror).normalized()
		hw._add_flame(chest, to_chest * (NOZZLE * mirror), -axis.normalized(), s)
		var piece: StringName = &"engine_l" if s > 0.0 else &"engine_r"
		hw._add_hitbox(chest, to_chest * (ENGINE_CENTRE * mirror), axis, 0.075, 0.52, piece, brain)
	hw._add_hitbox(chest, to_chest * CONTROL_CENTRE, to_chest.basis * Vector3.RIGHT, 0.05, 0.14, &"control", brain)
	hw._add_hitbox(chest, to_chest * TANK_CENTRE, to_chest.basis * Vector3.UP, 0.088, 0.42, &"tank", brain)
	hw.audio = AudioStreamPlayer3D.new()
	hw.audio.name = "Thrust"
	hw.audio.bus = &"SFX"
	hw.audio.unit_size = 9.0
	hw.audio.max_distance = 70.0
	hw.audio.volume_db = -80.0
	var loop: Array = Sfx.bank(&"jet_thrust")
	if not loop.is_empty():
		var stream: AudioStream = loop[0]
		hw.audio.stream = stream
	chest.add_child(hw.audio)
	if config.akimbo and config.left_gun_scene:
		hw._hand_r = body.bone_attachment(&"hand.R")
		hw._hand_l = body.bone_attachment(&"hand.L")
		hw.left_gun = config.left_gun_scene.instantiate() as Node3D
		hw.left_gun.name = "LeftGun"
		hw._hand_l.add_child(hw.left_gun)
		GunFlatten.apply(hw.left_gun)
	enemy.add_child(hw)
	return hw


static func _tex(kind: StringName) -> Texture2D:
	if not _textures.has(kind):
		_textures[kind] = load(TEX_DIR + "jet_rig_" + String(kind) + ".png") as Texture2D
	return _textures[kind]


func _add_flame(parent: Node3D, at: Vector3, dir: Vector3, s: float) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "Flame" + ("L" if s > 0.0 else "R")
	# The holder's -Y runs down the exhaust; the cone hangs below it.
	var y: Vector3 = -dir
	var x: Vector3 = y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	holder.transform = Transform3D(Basis(x, y, x.cross(y)), at)
	var cone: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.042
	cm.bottom_radius = 0.012
	cm.height = 1.0
	cm.radial_segments = 10
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	cone.position = Vector3(0, -0.5, 0)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FLAME_SHADER
	mat.set_shader_parameter(&"seed", _rng.randf() * 10.0)
	cone.material_override = mat
	holder.add_child(cone)
	holder.visible = false
	parent.add_child(holder)
	flames.append(holder)
	flame_mats.append(mat)


func _add_hitbox(parent: Node3D, at: Vector3, axis: Vector3, radius: float, height: float, piece: StringName,
		brain: JetBrain) -> void:
	var hb: JetPackHitbox = JetPackHitbox.new()
	hb.name = "Pack_" + String(piece) + str(hitboxes.size())
	hb.brain = brain
	hb.piece = piece
	hb.collision_layer = Ballistics.LAYER_HITBOX
	hb.collision_mask = 0
	hb.set_meta(&"surface", &"sheet_metal")
	hb.set_meta(&"stops_rounds", true)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = radius
	cap.height = height
	cs.shape = cap
	hb.add_child(cs)
	var y: Vector3 = axis.normalized()
	var x: Vector3 = y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.UP).normalized()
	hb.transform = Transform3D(Basis(x, y, x.cross(y)), at)
	parent.add_child(hb)
	e.body.add_plate(hb)
	hitboxes.append(hb)


## Pack destroyed or he's dead: the hitboxes stop catching rounds.
func disable_hitboxes() -> void:
	for hb: JetPackHitbox in hitboxes:
		hb.collision_layer = 0


## Where a piece is now (&"tank": the blast's middle).
func piece_position(piece: StringName) -> Vector3:
	for hb: JetPackHitbox in hitboxes:
		if hb.piece == piece:
			return hb.global_position
	return e.body.chest_position()


func tank_position() -> Vector3:
	return piece_position(&"tank")


## One engine out (the runaway): its flame goes, the other burns on.
func kill_flame(i: int) -> void:
	if i >= 0 and i < flames.size():
		flame_mats[i].set_shader_parameter(&"thrust", 0.0)
		flames[i].visible = false
		_dead_flame = i


## The exhaust: world position of a nozzle and the way the flame points.
func nozzle(i: int) -> Transform3D:
	return flames[i].global_transform


## The left pistol's muzzle (the Hornet).
func left_muzzle_transform() -> Transform3D:
	if left_gun == null:
		return e.body.muzzle_transform()
	var t: Transform3D = left_gun.global_transform
	return Transform3D(t.basis, t * e.config.muzzle)


## Throws the left pistol (dead, grabbed): it falls where his hand was.
func drop_left_gun() -> void:
	if left_gun == null:
		return
	var xf: Transform3D = left_gun.global_transform
	var rb: RigidBody3D = RigidBody3D.new()
	rb.collision_layer = Ballistics.LAYER_DEBRIS
	rb.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_DEBRIS
	rb.mass = 0.9
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.2, 0.13, 0.035)
	cs.shape = box
	cs.position = Vector3(0.06, 0.0, 0.0)
	rb.add_child(cs)
	left_gun.get_parent().remove_child(left_gun)
	rb.add_child(left_gun)
	left_gun.transform = Transform3D.IDENTITY
	var level: Node = e.get_parent() if e.get_parent() else e
	level.add_child(rb)
	rb.global_transform = xf
	rb.linear_velocity = e.velocity * 0.6 + Vector3(_rng.randf_range(-1, 1), 1.5, _rng.randf_range(-1, 1))
	rb.angular_velocity = Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-3, 3), _rng.randf_range(-6, 6))
	left_gun = null
	SmoothMotion.on(rb)
	# The level clears debris; this one goes after a while on its own too.
	var t: SceneTreeTimer = rb.get_tree().create_timer(30.0)
	t.timeout.connect(rb.queue_free)


func _process(delta: float) -> void:
	if not is_instance_valid(e) or e.body == null:
		return
	var body: EnemyBody = e.body
	# Follows the man's own material (rim fades when he dies, char when he burns).
	if _rim_shown != body.rim_alive:
		_rim_shown = body.rim_alive
		material.set_shader_parameter(&"rim_alive", _rim_shown)
	if _char_shown != body.char_amount:
		_char_shown = body.char_amount
		material.set_shader_parameter(&"char_amount", _char_shown)
	# Severed segments only accumulate. A burst also hides the pack itself.
	if _severed_seen != body.severed.size() or (body.gibbed and _hidden != 0x1FF):
		_severed_seen = body.severed.size()
		var mask: int = 0x1FF if body.gibbed else 0
		for seg: StringName in PART_BITS:
			if body.severed.has(seg):
				mask |= PART_BITS[seg]
		if mask != _hidden:
			_hidden = mask
			material.set_shader_parameter(&"hidden_mask", mask)
	# Engines: flame length and the glow of the nozzles follow the thrust.
	_heat = move_toward(_heat, clampf(thrust, 0.0, 1.4), delta * (1.6 if thrust > _heat else 0.35))
	var glow: float = _heat * cfg.nozzle_heat
	if glow != _heat_shown:
		_heat_shown = glow
		material.set_shader_parameter(&"heat", glow)
	if absf(thrust - _thrust_shown) > 0.01:
		_thrust_shown = thrust
		var on: bool = thrust > 0.02
		for i: int in flames.size():
			if i == _dead_flame:
				continue
			flames[i].visible = on
			flames[i].scale = Vector3(1.0, cfg.flame_length * clampf(thrust, 0.2, 1.6), 1.0)
			flame_mats[i].set_shader_parameter(&"thrust", thrust)
		if on and audio.stream and not audio.playing:
			audio.play(_rng.randf() * 0.5)
		elif not on and audio.playing:
			audio.stop()
	if audio.playing:
		audio.volume_db = cfg.thrust_db + linear_to_db(clampf(thrust, 0.05, 1.5))
		audio.pitch_scale = Sfx.world_pitch(0.0) * (0.85 + 0.2 * clampf(thrust, 0.0, 1.5))
	# Dust and grit blown off the ground under him.
	if thrust > 0.3 and Fx.enabled:
		_dust_t -= delta
		if _dust_t <= 0.0:
			_dust_t = 0.14
			var from: Vector3 = flames[0].global_position if not flames.is_empty() else e.global_position
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.5, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
			var r: Dictionary = e.get_world_3d().direct_space_state.intersect_ray(q)
			if not r.is_empty():
				var at: Vector3 = r["position"]
				var k: float = 1.0 - from.distance_to(at) / 4.5
				Fx._emit(&"dust", at + Vector3.UP * 0.05, Vector3.UP, Color(0.42, 0.39, 0.34, 0.5), int(4 + 8 * k), 0.8 + 1.6 * k)
	if left_gun:
		# Mirror of the right gun's place in the right hand (see FLIP_X).
		var gun: Node3D = body.gun
		if gun and _hand_r:
			var rel: Transform3D = _hand_r.global_transform.affine_inverse() * gun.global_transform
			left_gun.transform = Transform3D(FLIP_X, Vector3.ZERO) * rel * Transform3D(FLIP_Z, Vector3.ZERO)
