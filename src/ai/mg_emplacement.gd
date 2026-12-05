class_name MgEmplacement
extends Node3D
## Grounded MG42 tripod emplacement (docs/design.md §8.8f):
## - Folding steel kneeling tripod + open Patronenkasten ammo crate on the left
##   (mg42_tripod.gltf, flattened into 1 draw call).
## - Telescoping steel pintle post that rises cleanly to the kneeling Gunner's
##   MG42 underside so there is zero gap on slopes or ramps.
## - Live 36-round linked 7.62×51mm brass feed belt (one MultiMesh draw call)
##   curving from the open ammo box mouth into the MG42's left feed tray and
##   feeding/rattling dynamically while firing.
## - Abandoned MG42 mesh shown sitting on the tripod cradle whenever the Gunner
##   is killed or knocked off, ready for the Loader to scramble onto it.
## - Dedicated 3D shot/tail/mechanical AudioStreamPlayer3D voices so 1,100 rpm
##   bursts never starve Sfx's shared 3D voice pool (CLAUDE.md §8).
## Faces +Z (firing sector center), +X left (ammo crate side), +Y up (y = 0 ground).

const DEFAULT_TRIPOD: String = "res://assets/weapons/enemy/mg42_tripod.gltf"
const DEFAULT_GUN: String = "res://assets/weapons/enemy/mg42.gltf"
## Local mouth of the open Patronenkasten crate in mg42_tripod.gltf (Blender +X/+Y/+Z -> Godot +X/+Z/-Y).
const AMMO_MOUTH: Vector3 = Vector3(0.36, 0.175, -0.08)
const BELT_ROUNDS: int = 36
const MAX_ABANDONED: int = 4

static var _belt_mesh: ArrayMesh
static var _belt_mat: StandardMaterial3D
static var _post_mesh: CylinderMesh
static var _post_mat: StandardMaterial3D

var abandoned: bool = false
var belt_connected: bool = false
var last_gun_height: float = 1.18
var last_gun_yaw: float = 0.0
var last_gun_pitch: float = 0.0

var _tripod: Node3D
var _cradle_ext: MeshInstance3D
var _gun_pivot: Node3D
var _abandoned_gun: Node3D
var _belt: MultiMeshInstance3D
var _shot_a: AudioStreamPlayer3D
var _shot_b: AudioStreamPlayer3D
var _mech: AudioStreamPlayer3D
var _use_b: bool = false
var _belt_phase: float = 0.0
var _belt_jiggle: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(tripod_scene: PackedScene, gun_scene: PackedScene) -> void:
	_rng.randomize()
	add_to_group(&"mg_emplacements")
	_ensure_shared_meshes()
	var t_sc: PackedScene = tripod_scene if tripod_scene else load(DEFAULT_TRIPOD) as PackedScene
	if t_sc:
		_tripod = t_sc.instantiate() as Node3D
		_tripod.name = "Tripod"
		add_child(_tripod)
		GunFlatten.apply(_tripod)
	# Telescoping steel pintle post bridging the tripod hub top (~1.02 m) to the live gun underside.
	_cradle_ext = MeshInstance3D.new()
	_cradle_ext.name = "PintleExt"
	_cradle_ext.mesh = _post_mesh
	_cradle_ext.material_override = _post_mat
	_cradle_ext.position = Vector3(0.0, 1.04, 0.0)
	add_child(_cradle_ext)
	# Pivot for the abandoned MG42 when the Gunner drops off the emplacement.
	_gun_pivot = Node3D.new()
	_gun_pivot.name = "GunPivot"
	_gun_pivot.position = Vector3(0.0, last_gun_height, 0.0)
	_gun_pivot.visible = false
	add_child(_gun_pivot)
	var g_sc: PackedScene = gun_scene if gun_scene else load(DEFAULT_GUN) as PackedScene
	if g_sc:
		_abandoned_gun = g_sc.instantiate() as Node3D
		_abandoned_gun.name = "AbandonedMG42"
		# mg42.gltf: +X muzzle, +Y up, +Z right -> emplacement: +Z muzzle, +Y up, -X right.
		_abandoned_gun.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(0.0, -0.015, -0.34))
		_gun_pivot.add_child(_abandoned_gun)
	# Live brass feed belt (18 rounds, single MultiMesh draw call).
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _belt_mesh
	mm.instance_count = BELT_ROUNDS
	_belt = MultiMeshInstance3D.new()
	_belt.name = "AmmoBelt"
	_belt.multimesh = mm
	_belt.material_override = _belt_mat
	_belt.visible = false
	add_child(_belt)
	# Dedicated 3D audio voices for 1,100 rpm fire & mechanical clanks.
	_shot_a = _make_audio("ShotA", 12.0, 110.0)
	_shot_b = _make_audio("ShotB", 12.0, 110.0)
	_mech = _make_audio("Mech", 9.0, 80.0)
	_enforce_abandoned_cap()


func _make_audio(node_name: String, unit_sz: float, max_d: float) -> AudioStreamPlayer3D:
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.name = node_name
	p.bus = &"SFX"
	p.unit_size = unit_sz
	p.max_distance = max_d
	p.attenuation_filter_cutoff_hz = 11000.0
	p.position = Vector3(0.0, 1.15, 0.25)
	add_child(p)
	return p


## Animates tripod unfolding during setup (`deploy_frac` 0..1), keeps the pintle
## post flush under the MG42, and updates the live curving brass feed belt.
func update_visuals(delta: float, deploy_frac: float, feed_world: Vector3, gun_fwd: Vector3, gun_y_world: float, firing: bool) -> void:
	if _tripod:
		var u: float = clampf(deploy_frac, 0.05, 1.0)
		var ease_u: float = u * u * (3.0 - 2.0 * u)
		# Legs splay outward & rise into place smoothly as the crew plants the tripod.
		_tripod.scale = Vector3(lerpf(0.35, 1.0, ease_u), lerpf(0.55, 1.0, ease_u), lerpf(0.35, 1.0, ease_u))
	var local_gun_y: float = clampf(gun_y_world - global_position.y, 0.85, 1.48)
	last_gun_height = local_gun_y
	if _cradle_ext:
		var base_y: float = 0.96
		var span: float = maxf(local_gun_y - 0.02 - base_y, 0.02)
		_cradle_ext.scale = Vector3(1.0, span, 1.0)
		_cradle_ext.position = Vector3(0.0, base_y + span * 0.5, 0.0)
		_cradle_ext.visible = deploy_frac > 0.35 and local_gun_y > 1.02
	if _belt == null:
		return
	_belt.visible = belt_connected
	if not belt_connected:
		return
	_belt_jiggle = move_toward(_belt_jiggle, 1.0 if firing else 0.0, delta * (12.0 if firing else 4.0))
	_belt_phase += delta * (16.0 if firing else 0.0)
	var p0: Vector3 = AMMO_MOUTH
	var p1: Vector3 = to_local(feed_world)
	var local_fwd: Vector3 = (global_basis.inverse() * gun_fwd).normalized()
	if local_fwd.length_squared() < 0.01:
		local_fwd = Vector3.BACK
	var mm: MultiMesh = _belt.multimesh
	for i: int in BELT_ROUNDS:
		var t: float = (float(i) + fposmod(_belt_phase, 1.0)) / float(BELT_ROUNDS)
		t = clampf(t, 0.02, 0.98)
		var pos: Vector3 = p0.lerp(p1, t)
		# Natural gravity catenary sag + live mechanical feed rattle while firing.
		var sag: float = 4.0 * t * (1.0 - t)
		pos.y -= 0.14 * sag
		if _belt_jiggle > 0.01:
			var vib: float = sin(_belt_phase * 2.3 + float(i) * 0.85) * 0.014 * sag * _belt_jiggle
			pos.x += vib
			pos.y += absf(vib) * 0.65
		# Cartridge axis aligns parallel to the barrel (+Z of cartridge = gun forward).
		var tangent: Vector3 = (p1 - p0).normalized()
		var up: Vector3 = local_fwd.cross(tangent).normalized()
		if up.length_squared() < 0.01:
			up = Vector3.UP
		var right: Vector3 = up.cross(local_fwd).normalized()
		var b: Basis = Basis(right, up, local_fwd).orthonormalized()
		mm.set_instance_transform(i, Transform3D(b, pos))


## Switches between live manned gun (gun in operator's hands) and abandoned gun
## resting on the tripod cradle (waiting for Loader takeover or left behind).
func set_abandoned(is_abandoned: bool, gun_yaw_world: float = 0.0, gun_pitch: float = 0.0) -> void:
	abandoned = is_abandoned
	last_gun_yaw = gun_yaw_world
	last_gun_pitch = gun_pitch
	if _gun_pivot == null:
		return
	_gun_pivot.visible = is_abandoned
	if is_abandoned:
		_gun_pivot.position = Vector3(0.0, last_gun_height, 0.0)
		var rel_yaw: float = wrapf(gun_yaw_world - rotation.y, -PI, PI)
		_gun_pivot.rotation = Vector3(-clampf(gun_pitch, -0.45, 0.45), clampf(rel_yaw, -1.1, 1.1), 0.0)
		# Update belt to connect cleanly to the abandoned gun's left feed opening.
		var feed_world: Vector3 = _gun_pivot.global_transform * Vector3(0.03, 0.015, -0.10)
		var fwd_world: Vector3 = _gun_pivot.global_basis.z.normalized()
		update_visuals(0.0, 1.0, feed_world, fwd_world, _gun_pivot.global_position.y, false)
		_enforce_abandoned_cap()


func play_shot(at: Vector3, volume_db: float = 1.0) -> void:
	var streams: Array = Sfx.bank(&"mg42_shot")
	if streams.is_empty():
		streams = Sfx.bank(&"shot")
	if streams.is_empty():
		return
	var p: AudioStreamPlayer3D = _shot_b if _use_b else _shot_a
	_use_b = not _use_b
	if p == null or not p.is_inside_tree():
		return
	p.global_position = at
	p.stream = streams[_rng.randi() % streams.size()]
	p.volume_db = volume_db
	p.pitch_scale = Sfx.world_pitch(0.04)
	p.play()


func play_tail(at: Vector3, volume_db: float = -3.0) -> void:
	play_mech(&"mg42_tail", at, volume_db, 0.05)


func play_mech(bank_name: StringName, at: Vector3, volume_db: float = -1.0, pitch_rand: float = 0.06) -> void:
	var streams: Array = Sfx.bank(bank_name)
	if streams.is_empty() or _mech == null or not _mech.is_inside_tree():
		return
	_mech.global_position = at
	_mech.stream = streams[_rng.randi() % streams.size()]
	_mech.volume_db = volume_db
	_mech.pitch_scale = Sfx.world_pitch(pitch_rand)
	_mech.play()


func _enforce_abandoned_cap() -> void:
	if not is_inside_tree():
		return
	var old_list: Array[MgEmplacement] = []
	for n: Node in get_tree().get_nodes_in_group(&"mg_emplacements"):
		var emp: MgEmplacement = n as MgEmplacement
		if emp and is_instance_valid(emp) and emp != self and emp.abandoned:
			old_list.append(emp)
	while old_list.size() > MAX_ABANDONED:
		var drop: MgEmplacement = old_list.pop_front()
		drop.queue_free()


static func _ensure_shared_meshes() -> void:
	if _belt_mesh == null:
		# One 7.62×51mm belted cartridge along +Z (71 mm long) with brass body & copper tip.
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.0052
		cyl.bottom_radius = 0.0062
		cyl.height = 0.052
		cyl.radial_segments = 6
		cyl.rings = 1
		st.append_from(cyl, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.006)))
		var tip: CylinderMesh = CylinderMesh.new()
		tip.top_radius = 0.0012
		tip.bottom_radius = 0.0042
		tip.height = 0.022
		tip.radial_segments = 6
		tip.rings = 1
		st.append_from(tip, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.030)))
		var link: BoxMesh = BoxMesh.new()
		link.size = Vector3(0.026, 0.011, 0.015)
		st.append_from(link, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.004)))
		st.generate_normals()
		_belt_mesh = st.commit()
		_belt_mat = StandardMaterial3D.new()
		_belt_mat.albedo_color = Color(0.84, 0.62, 0.22)
		_belt_mat.metallic = 0.92
		_belt_mat.roughness = 0.26
	if _post_mesh == null:
		_post_mesh = CylinderMesh.new()
		_post_mesh.top_radius = 0.017
		_post_mesh.bottom_radius = 0.019
		_post_mesh.height = 1.0
		_post_mesh.radial_segments = 8
		_post_mesh.rings = 1
		_post_mat = StandardMaterial3D.new()
		_post_mat.albedo_color = Color(0.14, 0.145, 0.155)
		_post_mat.metallic = 0.85
		_post_mat.roughness = 0.38
