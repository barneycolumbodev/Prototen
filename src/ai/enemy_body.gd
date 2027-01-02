class_name EnemyBody
extends Node3D
## The visible, hittable body of a triad enemy (assets/characters/triad):
## - the skinned model dressed from the wardrobe (TriadLook: garments,
##   colours, prints, tattoos, facial hair picked per man from his role's
##   outfits), all merged into one mesh with one per-enemy material (painted
##   wounds, char), the gun in the right hand, the plate carrier for Enforcers;
## - 19 damage zones on bones (docs/design.md §5.1) that forward hits to the
##   owner (`on_part_hit`), plus steel plates in the carrier;
## - the animation tree (stance clips, walk blend space, reload and stumble
##   one-shots) and the procedural aim/flinch layer (EnemyPose);
## - a ragdoll (PhysicalBoneSimulator3D) for death, frozen after a few seconds;
## - dismemberment (docs/design.md §5.5): a cut at every joint (neck, upper
##   arms, forearms, wrists, thighs, below the knees; pre-cut in the glTF with
##   flesh caps; every garment is pre-cut at the same places). On the first
##   cut the intact mesh is swapped for all the pieces, body and clothes,
##   merged into one mesh (one draw call); the shader hides severed pieces by
##   a bitmask. A severed piece and everything still on it (sleeve, shoe,
##   hair, cap) fly as one gib; a destroyed piece goes to chunks; burst()
##   blows the whole body apart (Gore).
## Faces +Z; its left is +X.

signal ragdoll_frozen

const MODEL: PackedScene = preload("res://assets/characters/triad/triad.gltf")
const WARDROBE_PATH: String = "res://assets/characters/triad/triad_wardrobe.gltf"
const SHADER: Shader = preload("res://src/ai/triad.gdshader")
const SHADER_HOLED: Shader = preload("res://src/ai/triad_holed.gdshader")
const SHADER_TRIPO: Shader = preload("res://src/ai/triad_tripo.gdshader")
const SHADER_TRIPO_HOLED: Shader = preload("res://src/ai/triad_tripo_holed.gdshader")
## Opaque draw order (optimization overhaul R-01): the Mobile renderer draws
## lower priorities first, and has no depth pre-pass. The gun and arms stay
## at 0, the men come next, the map last, so whatever is nearer and covers
## more of the screen rejects the pixels behind it before they are shaded.
const RENDER_PRIORITY: int = 1
## How soon a loose body stops turning (1/s) once it isn't flying.
const BONE_DAMP: float = 1.2
## Seconds after which a wound's blood stops spreading (triad.gdshader).
const WOUND_GROW_TIME: float = 5.0
## Legacy wardrobe maps: loaded lazily only if a non-Tripo wardrobe look spawns.
const LEGACY_TEX_PATHS: Dictionary[StringName, String] = {
	&"base": "res://assets/characters/triad/textures/triad_basecolor.png",
	&"orm": "res://assets/characters/triad/textures/triad_orm.png",
	&"normal": "res://assets/characters/triad/textures/triad_normal.png",
	&"mask": "res://assets/characters/triad/textures/triad_mask.png",
	&"skin": "res://assets/characters/triad/textures/triad_skin.png",
	&"prints": "res://assets/characters/triad/textures/triad_prints.png",
}
## Merged meshes kept for outfits not in use any more (spawning the same look again is free).
const CACHE_MAX: int = 24
const MAX_WOUNDS: int = 8

## zone -> [bone, shape ("sphere" r | "capsule" r,h | "box" size), offset in bone space]
const ZONES: Dictionary[StringName, Array] = {
	&"head": [&"head", "sphere", Vector3(0.1, 0, 0), Vector3(0, 0.093, 0.012)],
	&"neck": [&"neck", "capsule", Vector3(0.052, 0.13, 0), Vector3(0, 0.05, 0)],
	&"chest": [&"chest", "box", Vector3(0.36, 0.23, 0.25), Vector3(0, 0.1, 0.01)],
	&"stomach": [&"spine", "box", Vector3(0.32, 0.17, 0.23), Vector3(0, 0.085, 0)],
	&"pelvis": [&"hips", "box", Vector3(0.34, 0.19, 0.23), Vector3(0, -0.005, 0)],
	&"l_upper_arm": [&"upper_arm.L", "capsule", Vector3(0.056, 0.32, 0), Vector3(0, 0.15, 0)],
	&"r_upper_arm": [&"upper_arm.R", "capsule", Vector3(0.056, 0.32, 0), Vector3(0, 0.15, 0)],
	&"l_forearm": [&"forearm.L", "capsule", Vector3(0.046, 0.29, 0), Vector3(0, 0.13, 0)],
	&"r_forearm": [&"forearm.R", "capsule", Vector3(0.046, 0.29, 0), Vector3(0, 0.13, 0)],
	&"l_hand": [&"hand.L", "capsule", Vector3(0.04, 0.17, 0), Vector3(0, 0.07, 0)],
	&"r_hand": [&"hand.R", "capsule", Vector3(0.04, 0.17, 0), Vector3(0, 0.07, 0)],
	&"l_thigh": [&"thigh.L", "capsule", Vector3(0.083, 0.46, 0), Vector3(0, 0.21, 0)],
	&"r_thigh": [&"thigh.R", "capsule", Vector3(0.083, 0.46, 0), Vector3(0, 0.21, 0)],
	&"l_shin": [&"shin.L", "capsule", Vector3(0.06, 0.44, 0), Vector3(0, 0.21, 0)],
	&"r_shin": [&"shin.R", "capsule", Vector3(0.06, 0.44, 0), Vector3(0, 0.21, 0)],
	&"l_foot": [&"foot.L", "capsule", Vector3(0.045, 0.22, 0), Vector3(0, 0.04, 0)],
	&"r_foot": [&"foot.R", "capsule", Vector3(0.045, 0.22, 0), Vector3(0, 0.04, 0)],
}

## Ragdoll bodies: bone -> [radius, length, joint, swing/upper deg, twist/lower deg, mass kg]
const RAGDOLL: Dictionary[StringName, Array] = {
	&"hips": [0.13, 0.2, "none", 0.0, 0.0, 11.0],
	&"spine": [0.12, 0.17, "cone", 22.0, 12.0, 7.0],
	&"chest": [0.14, 0.22, "cone", 18.0, 12.0, 11.0],
	&"head": [0.1, 0.2, "cone", 40.0, 35.0, 5.0],
	&"upper_arm.L": [0.055, 0.3, "cone", 75.0, 40.0, 2.4],
	&"upper_arm.R": [0.055, 0.3, "cone", 75.0, 40.0, 2.4],
	&"forearm.L": [0.045, 0.26, "hinge", 140.0, -2.0, 1.6],
	&"forearm.R": [0.045, 0.26, "hinge", 140.0, -2.0, 1.6],
	&"thigh.L": [0.08, 0.43, "cone", 55.0, 20.0, 8.5],
	&"thigh.R": [0.08, 0.43, "cone", 55.0, 20.0, 8.5],
	&"shin.L": [0.06, 0.42, "hinge", 2.0, -140.0, 4.0],
	&"shin.R": [0.06, 0.42, "hinge", 2.0, -140.0, 4.0],
}

const SEGMENTS := TriadGeometry.SEGMENTS
const SEGMENT_ORDER := TriadGeometry.SEGMENT_ORDER

const STANCES: Array[StringName] = [&"loco", &"run", &"idle", &"cover", &"crouch_aim", &"blind_fire",
		&"gut", &"crawl", &"surrender", &"flee", &"cower", &"choked", &"melee_ready", &"melee_run", &"melee_crouch",
		&"brute_ready", &"brute_walk", &"brute_run", &"cannon", &"kneel_down"]
## &"choked": held as a shield in the Clinch (on his toes, hands at his throat).
const GUN_STANCES: Array[StringName] = [&"loco", &"run", &"idle", &"cover", &"crouch_aim", &"blind_fire",
		&"gut", &"crawl", &"surrender", &"flee", &"cower", &"choked",
		&"air", &"getup_back", &"getup_front", &"reel", &"slump", &"daze"]
const MELEE_TREE_STANCES: Array[StringName] = [&"melee_ready", &"melee_run", &"melee_crouch",
		&"gut", &"crawl", &"surrender", &"flee", &"cower", &"choked",
		&"air", &"getup_back", &"getup_front", &"reel", &"slump", &"daze"]
## Off his feet (Tumble, docs/design.md §5.7f): flailing, getting up off his
## back and his front, staggering back off a wall, sat against it, on all fours.
## The three with a clock of their own (`play_speed`):
const TIMED_STANCES: Array[StringName] = [&"getup_back", &"getup_front", &"reel"]
const BOSS_TREE_STANCES: Array[StringName] = [&"brute_ready", &"brute_walk", &"brute_run", &"cannon", &"kneel_down",
		&"gut", &"crawl", &"surrender", &"flee", &"cower"]
const LOOPS: Array[StringName] = [&"aim", &"idle", &"walk_f", &"walk_b", &"walk_l", &"walk_r", &"run", &"cover",
		&"crouch_aim", &"blind_fire", &"gut", &"crawl", &"surrender", &"flee", &"cower", &"choked", &"melee_ready", &"melee_run", &"melee_crouch",
		&"brute_ready", &"brute_walk", &"brute_run", &"cannon", &"kneel_down", &"jet_hover", &"jet_akimbo", &"jet_kick",
		&"air", &"slump", &"daze"]
## A jet trooper's air stances (EnemyConfig.jet, docs/design.md §8.8g), added to the gun stances.
const JET_STANCES: Array[StringName] = [&"jet_hover", &"jet_akimbo", &"jet_kick"]
const UPPER_BONES: Array[StringName] = [&"spine", &"chest", &"neck", &"head", &"clavicle.L", &"clavicle.R",
		&"upper_arm.L", &"upper_arm.R", &"forearm.L", &"forearm.R", &"hand.L", &"hand.R", &"fingers.L", &"fingers.R", &"weapon"]
## Clip speeds (raw_assets/characters/triad/build.py): run 4.6 m/s, flee 5.2, crawl 0.45.
## Walks share one phase and scale by their individual step lengths.
## The melee sprint (melee_run) is cut like flee.
## The chop: 1.0 s long, the blow lands at 0.46 s (CHOP_T, CHOP_HIT there). Vault: 0.6 s.
const CHOP_CLIP_TIME: float = 1.0
const CHOP_CLIP_HIT: float = 0.46
const VAULT_CLIP_TIME: float = 0.6
## The boss's clips (raw_assets/characters/triad/build.py, "brute"): walk and
## run speeds in rig metres (× body_scale in the world), the pound and the
## haymaker with the moment the blow lands, the entrance.
const BRUTE_WALK_SPEED: float = 1.3
const BRUTE_RUN_SPEED: float = 4.0
const POUND_CLIP_HIT: float = 1.0
const SWING_CLIP_HIT: float = 0.52
const INTRO_CLIP_TIME: float = 2.8
# Travel of one planted boot in rig metres and the planted fraction
# of a cycle. Keep in step with walk_clip in the Blender generator.
const WALK_FORWARD: float = 0.74
const WALK_BACK: float = 0.62
const WALK_SIDE: float = 0.34
const WALK_DUTY: float = 0.6
const RUN_CLIP_SPEED: float = 4.6
const FLEE_CLIP_SPEED: float = 5.2
const CRAWL_CLIP_SPEED: float = 0.45

## Source meshes with CUSTOM0 (rest position, segment + 16 * slot) and
## CUSTOM1 (rest normal), by "name|segment|slot".
static var _prepared: Dictionary[String, ArrayMesh] = {}
## The wardrobe's meshes by node name (w_<id>, w_<id>__<part>), loaded once.
static var _wardrobe: Dictionary[StringName, Mesh] = {}
static var _wardrobe_loaded: bool = false
static var _legacy_tex_cache: Dictionary[StringName, Texture2D] = {}
## Merged meshes by look: the intact man, and every piece for after a cut.
static var _intact: Dictionary[String, ArrayMesh] = {}
static var _split_cache: Dictionary[String, ArrayMesh] = {}
## Gib meshes: a segment with whatever is still on it, in the rest pose.
static var _gib_meshes: Dictionary[String, ArrayMesh] = {}
## Where each gib mesh's middle was in the rest pose (it's stored centred).
static var _gib_centres: Dictionary[String, Vector3] = {}
## The model's own meshes by node name (triad, part_body, part_head, vest...), read once.
static var _sources: Dictionary[StringName, Mesh] = {}
## The same rig, without the eleven source pieces that are never drawn individually.
static var _rig: PackedScene
## Shared collision shapes across all enemy instances (identical dimensions).
static var _zone_shapes: Dictionary[StringName, Shape3D] = {}
static var _plate_shape: BoxShape3D
static var _ragdoll_shapes: Dictionary[StringName, CapsuleShape3D] = {}
static var _crossfade: Curve

## The enemy that owns this body (gets on_part_hit / on_part_burn).
var owner_node: Node
var config: EnemyConfig
## What he wears (picked in setup from config.outfits, or given).
var look: TriadLook
var skeleton: Skeleton3D
var pose: EnemyPose
## What's drawn of the pose, between physics steps (never what's hit).
var drawn: DrawnPose
var hitboxes: Dictionary[StringName, HitboxPart] = {}
var material: ShaderMaterial
## The jet rig follows the skin without querying the renderer every frame.
var rim_alive: float = 1.0
var char_amount: float = 0.0
var gun: Node3D
## Snatchable weapon identifier derived from the equipped weapon glTF path (e.g. &"type56", &"hatchet").
var weapon_id: StringName = &""
var stance: StringName = &"idle"
var ragdolling: bool = false
var frozen: bool = false
var severed: Dictionary[StringName, bool] = {}
## Blown apart (burst): nothing left to show or hit.
var gibbed: bool = false
## How far the swarm has stripped him (set_flay).
var flay: float = 0.0
var _severed_mask: int = 0
## Held by the mesh arm (NT-5): the ragdoll never freezes while this is set.
var hold_awake: bool = false
## The ragdoll is a living man's (Tumble, docs/design.md §5.7f): it flexes
## toward the clip underneath (`flex`), never freezes, and he can stand up
## out of it.
var tumbling: bool = false
## What the ragdoll ran into, step by step.
var impacts: RagdollImpacts = RagdollImpacts.new()
var _blend: PoseBlend
## The bones with muscles: [body, the body it hangs on, their bone indices].
var _muscles: Array[Array] = []

var _model: Node3D
var _tree: AnimationTree
var _sim: PhysicalBoneSimulator3D
var _bones: Dictionary[StringName, PhysicalBone3D] = {}
## ghost_world(): seconds left, and each bone's own collision mask.
var _ghost_left: float = 0.0
var _ghost_masks: Dictionary[PhysicalBone3D, int] = {}
var _meshes: Dictionary[StringName, MeshInstance3D] = {}
var _gun_socket: BoneAttachment3D
var _wounds: PackedVector4Array = PackedVector4Array()
## Rest channels: centre + radius, axis + glow (or negative half-length), age.
var _holes: PackedVector4Array = PackedVector4Array()
var _hole_dirs: PackedVector4Array = PackedVector4Array()
var _channels: Array[HitboxPart.Channel] = []
var _cooling: bool = false
var _hole_age: PackedFloat32Array = PackedFloat32Array()
const MAX_HOLES: int = 4
## Added to a slit's half length so the shader paints it instead of cutting through.
const GASH: float = 10.0
## Added to a stain's radius when a blade made it (wound_surface.gdshaderinc).
const CUT: float = 1.0
const HOLE_COOL_TIME: float = 7.0
var _wound_flow := PackedVector4Array()
var _wounds_growing: bool = false
var _ragdoll_time: float = 0.0
var _split: bool = false
## Showing the synchronous merge (no LODs) until TriadMeshBaker's arrives.
var _lod_wait: bool = false
var _plates: Array[StaticBody3D] = []
var _own_shapes: Array[RID] = []
## Bone attachments by bone name. Their transforms include the ragdoll and
## the aim layer (Skeleton3D.get_bone_global_pose() doesn't, outside modifiers).
var _attach: Dictionary[StringName, BoneAttachment3D] = {}
var _has_walk: bool = false
var _has_reload: bool = false
var _has_melee_oneshots: bool = false
var _has_boss_oneshots: bool = false
var _has_jet_oneshots: bool = false
var _last_walk_blend: Vector2 = Vector2.INF
var _last_walk_scale: float = -1.0
var _last_walk_weight: float = -1.0
var _last_run_scale: float = -1.0
var _last_flee_scale: float = -1.0
var _last_melee_run_scale: float = -1.0
var _last_crawl_scale: float = -1.0
var _last_brute_walk_scale: float = -1.0
var _last_brute_run_scale: float = -1.0


## `p_look`: what he wears; null picks one from the role's outfits (`seed` < 0: random).
func setup(p_owner: Node, p_config: EnemyConfig, p_look: TriadLook = null, seed: int = -1) -> void:
	owner_node = p_owner
	config = p_config
	look = p_look
	if look == null:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		if seed >= 0:
			rng.seed = seed
		else:
			rng.randomize()
		look = TriadLook.pick(config.outfits, rng)


func _ready() -> void:
	set_physics_process(false)
	while build_step():
		pass
	for key: StringName in [&"triad", &"part_body"]:
		if _meshes.has(key):
			Settings.adaptive.track(_meshes[key], AdaptiveResolution.ACTORS)


## A man is put together in six jobs of up to a millisecond each. A spawner
## runs them one a frame ahead of time (RollingSpawner); whatever is left when
## he enters the tree is done then. Returns whether there's more to do.
var _built: int = 0


func build_step() -> bool:
	_built += 1
	match _built:
		1:
			if _rig == null:
				_load_rig()
			_model = _rig.instantiate() as Node3D
			# Uniform scale: the skinned mesh, hitboxes, gun and ragdoll joints follow
			# it (test_enemies_are_bigger_and_ragdoll_keeps_proportions).
			_model.scale = Vector3.ONE * config.body_scale
			add_child(_model)
			skeleton = _model.find_child("Skeleton3D", true, false) as Skeleton3D
		2:
			_setup_meshes()
		3:
			_setup_hitboxes()
		4:
			_setup_gun()
		5:
			_setup_animation()
		6:
			_tree.active = true
			_tree.set(&"parameters/stance/transition_request", String(stance))
			pose = EnemyPose.new()
			pose.name = "EnemyPose"
			skeleton.add_child(pose)
			drawn = DrawnPose.new(self)
	return not is_built()


func is_built() -> bool:
	return _built >= 6


## His pieces for the first cut, asked for while there's time (each look's are kept).
func ready_pieces() -> void:
	split_mesh()


## Built ahead of the man himself (`setup` with no owner): this is him.
func adopt(p_owner: Node) -> void:
	owner_node = p_owner
	for part: HitboxPart in hitboxes.values():
		part.target = p_owner
	for plate: StaticBody3D in _plates:
		plate.set(&"target", p_owner)


## Nothing left to wait for: his mesh is baked and his maps are loaded.
static func can_build(p_look: TriadLook) -> bool:
	if not TriadMeshBaker.is_settled(p_look):
		return false
	var whole: Garment = p_look.whole_body()
	if whole == null or _body_tex.has(_body_map_id(whole.mesh)):
		return true
	var id: String = String(_body_map_id(whole.mesh)).trim_prefix("tp_")
	for suffix: String in ["_basecolor.png", "_orm.png", "_normal.png"]:
		if ResourceLoader.load_threaded_get_status(BODY_DIR % [id, id + suffix]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return true


func _notification(what: int) -> void:
	# Keep the small fixed bank of Tripo whole-body meshes baked so repeat
	# spawns and dismemberment never re-bake on the main thread.
	if what == NOTIFICATION_PREDELETE and look != null and look.whole_body() == null:
		TriadMeshBaker.release(look)


# ------------------------------------------------------------------ public

## A man with a blade (EnemyConfig.melee) has his own clips for the gun
## stances: standing or moving (loco, run) he's in the fighting stance or
## the sprint, chosen by his speed in set_motion; behind cover he kneels
## with the blade up.
const MELEE_STANCES: Dictionary[StringName, StringName] = {
	&"idle": &"melee_ready", &"loco": &"melee_ready", &"run": &"melee_run",
	&"cover": &"melee_crouch", &"crouch_aim": &"melee_crouch", &"blind_fire": &"melee_crouch",
}
## Melee man: the stance asked for was loco or run (set_motion picks ready or sprint).
var _melee_loco: bool = false
## A boss (EnemyConfig.boss) has no gun: standing he's in the brute stance,
## moving he walks or charges (set_motion picks by speed); his own stances
## (cannon, kneel_down) pass through.
const BRUTE_STANCES: Dictionary[StringName, StringName] = {
	&"idle": &"brute_ready", &"loco": &"brute_ready", &"run": &"brute_run",
	&"cover": &"brute_ready", &"crouch_aim": &"brute_ready", &"blind_fire": &"brute_ready",
}
var _brute_loco: bool = false


func injury_pose() -> InjuryPose:
	if not pose.injury:
		pose.injury = InjuryPose.new()
		pose.injury.stance = stance
	return pose.injury


func set_stance(s: StringName) -> void:
	if config and config.boss and config.boss.style == BossConfig.Style.BRAWLER:
		_brute_loco = s == &"loco" or s == &"run"
		s = BRUTE_STANCES.get(s, s)
		if _brute_loco and (stance == &"brute_walk" or stance == &"brute_run"):
			return  # set_motion decides
		_set_stance(s)
		return
	if config and config.melee:
		_melee_loco = s == &"loco" or s == &"run"
		s = MELEE_STANCES.get(s, s)
		if _melee_loco and stance == &"melee_run" and s == &"melee_ready":
			return  # set_motion decides between these two
	_set_stance(s)


func _set_stance(s: StringName) -> void:
	if ragdolling or (s == stance and _tree.get(&"parameters/stance/current_state") == String(s)):
		return
	stance = s
	if pose.injury:
		pose.injury.stance = stance
	_tree.set(&"parameters/stance/transition_request", String(s))


## Movement in the body's space (x = his left, z = forward), m/s.
func set_motion(local_velocity: Vector3) -> void:
	if ragdolling:
		return
	var flat := Vector2(local_velocity.x, local_velocity.z)
	var speed: float = flat.length()
	var rig_speed := speed / config.body_scale
	if pose.injury:
		pose.injury.speed = speed
	if _brute_loco:
		var running: bool = speed > (2.6 if stance == &"brute_run" else 3.2)
		_set_stance(&"brute_run" if running else (&"brute_walk" if speed > (0.35 if stance == &"brute_walk" else 0.6) else &"brute_ready"))
		if stance == &"brute_walk":
			var ws: float = clampf(rig_speed / BRUTE_WALK_SPEED, 0.5, 1.8)
			if absf(ws - _last_brute_walk_scale) > 0.005:
				_last_brute_walk_scale = ws
				_tree.set(&"parameters/brute_walk_speed/scale", ws)
		elif stance == &"brute_run":
			var rs: float = clampf(rig_speed / BRUTE_RUN_SPEED, 0.6, 1.6)
			if absf(rs - _last_brute_run_scale) > 0.005:
				_last_brute_run_scale = rs
				_tree.set(&"parameters/brute_run_speed/scale", rs)
		return
	if _melee_loco:
		_set_stance(&"melee_run" if speed > (1.6 if stance == &"melee_run" else 2.2) else &"melee_ready")
	if stance == &"loco" and _has_walk:
		_walk(flat / config.body_scale)
	elif stance == &"run" and _has_walk:
		var rs: float = clampf(rig_speed / RUN_CLIP_SPEED, 0.5, 1.4)
		if absf(rs - _last_run_scale) > 0.005:
			_last_run_scale = rs
			_tree.set(&"parameters/run_speed/scale", rs)
	elif stance == &"flee":
		var fs: float = clampf(rig_speed / FLEE_CLIP_SPEED, 0.5, 1.4)
		if absf(fs - _last_flee_scale) > 0.005:
			_last_flee_scale = fs
			_tree.set(&"parameters/run_speed_flee/scale", fs)
	elif stance == &"melee_run" and _has_melee_oneshots:
		var ms: float = clampf(rig_speed / FLEE_CLIP_SPEED, 0.5, 1.6)
		if absf(ms - _last_melee_run_scale) > 0.005:
			_last_melee_run_scale = ms
			_tree.set(&"parameters/melee_run_speed/scale", ms)
	elif stance == &"crawl":
		var cs: float = clampf(speed / CRAWL_CLIP_SPEED, 0.2, 1.6) if speed > 0.05 else 0.25
		if absf(cs - _last_crawl_scale) > 0.005:
			_last_crawl_scale = cs
			_tree.set(&"parameters/crawl_speed/scale", cs)


## Not walking (his feet can stay down while he turns: EnemyLife).
func stands_still() -> bool:
	return stance != &"loco" or not _has_walk or _last_walk_weight <= 0.05


func _walk(v: Vector2) -> void:
	# Blend on the diamond's edge by distance per step. Mixing independent
	# clip clocks makes feet pass each other twice during diagonal walks.
	var steps := Vector2(v.x / WALK_SIDE, v.y / (WALK_FORWARD if v.y >= 0.0 else WALK_BACK))
	var total := absf(steps.x) + absf(steps.y)
	var rate := total * WALK_DUTY
	# At a creep, shorten the stride without slowing the standing breath.
	var weight := minf(rate / 1.15, 1.0)
	if absf(weight - _last_walk_weight) > 0.002 or (weight == 0.0 and _last_walk_weight != 0.0):
		_last_walk_weight = weight
		_tree.set(&"parameters/step/blend_amount", weight)
	if total < 0.001:
		return
	var blend := steps / total
	if blend.distance_squared_to(_last_walk_blend) > 0.0001:
		_last_walk_blend = blend
		_tree.set(&"parameters/walk/blend_position", blend)
	var scale_now := clampf(rate, 1.15, 2.6)
	if absf(scale_now - _last_walk_scale) > 0.005:
		_last_walk_scale = scale_now
		_tree.set(&"parameters/walk_speed/scale", scale_now)


func play_reload() -> void:
	if _has_reload:
		_tree.set(&"parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func play_stumble() -> void:
	_tree.set(&"parameters/react/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## The melee chop (whole body), timed so the blow lands `hit_in` s from now.
func play_chop(hit_in: float) -> void:
	if not _has_melee_oneshots:
		return
	_tree.set(&"parameters/chop_speed/scale", CHOP_CLIP_HIT / maxf(hit_in, 0.05))
	_tree.set(&"parameters/chop/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Breaks off a chop (he was staggered or knocked down).
func cancel_chop() -> void:
	if not _has_melee_oneshots:
		return
	_tree.set(&"parameters/chop/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


## The boss's ground pound, timed so the fist lands `hit_in` s from now.
func play_pound(hit_in: float) -> void:
	if not _has_boss_oneshots:
		return
	_tree.set(&"parameters/pound_speed/scale", POUND_CLIP_HIT / maxf(hit_in, 0.05))
	_tree.set(&"parameters/pound/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## The boss's haymaker, timed so the fist lands `hit_in` s from now.
func play_swing(hit_in: float) -> void:
	if not _has_boss_oneshots:
		return
	_tree.set(&"parameters/swing_speed/scale", SWING_CLIP_HIT / maxf(hit_in, 0.05))
	_tree.set(&"parameters/swing/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Breaks off the pound or the haymaker (staggered, downed).
func cancel_boss_moves() -> void:
	if not _has_boss_oneshots:
		return
	_tree.set(&"parameters/pound/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	_tree.set(&"parameters/swing/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	_tree.set(&"parameters/intro/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


## The entrance: starts on its first frame (the landing crouch) and holds it
## at `speed` 0 while he falls; set_intro_speed(1) plays the rest.
func play_intro() -> void:
	if not _has_boss_oneshots:
		return
	_tree.set(&"parameters/intro_speed/scale", 0.0)
	_tree.set(&"parameters/intro/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func set_intro_speed(scale_now: float) -> void:
	if not _has_boss_oneshots:
		return
	_tree.set(&"parameters/intro_speed/scale", scale_now)


## The jet trooper's superhero landing (raw_assets/characters/triad/build.py, jet_land, 1.4 s).
func play_jet_land() -> void:
	if not _has_jet_oneshots:
		return
	_tree.set(&"parameters/jet_land_speed/scale", 1.0)
	_tree.set(&"parameters/jet_land/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func cancel_jet_land() -> void:
	if not _has_jet_oneshots:
		return
	_tree.set(&"parameters/jet_land/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


## A vault lasting `seconds`.
func play_vault(seconds: float) -> void:
	if not _has_melee_oneshots:
		return
	_tree.set(&"parameters/vault_speed/scale", VAULT_CLIP_TIME / maxf(seconds, 0.1))
	_tree.set(&"parameters/vault/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func set_aim(yaw: float, pitch: float, weight: float = 1.0) -> void:
	pose.aim_yaw = clampf(yaw, -1.2, 1.2)
	pose.aim_pitch = clampf(pitch, -0.9, 0.9)
	pose.aim_weight = weight
	drawn.aim(pose.aim_yaw * weight)


## Global transform of the muzzle (gun forward = +X of the model).
func muzzle_transform() -> Transform3D:
	if gun == null:
		return global_transform
	var t: Transform3D = gun.global_transform
	return Transform3D(t.basis, t * config.muzzle)


func muzzle_direction() -> Vector3:
	return gun.global_basis.x.normalized() if gun else global_basis.z


func bone_position(bone: StringName) -> Vector3:
	return bone_global(bone).origin


## The bone's world transform as shown (animation, aim layer and ragdoll included).
func bone_global(bone: StringName) -> Transform3D:
	if _attach.has(bone):
		return _attach[bone].global_transform
	var i: int = skeleton.find_bone(bone)
	var parent: int = skeleton.get_bone_parent(i)
	if parent >= 0:
		return bone_global(skeleton.get_bone_name(parent)) * skeleton.get_bone_pose(i)
	return skeleton.global_transform * skeleton.get_bone_global_pose(i)


## Follows the head bone (animation, aim layer and ragdoll): where his voice comes from.
func head_anchor() -> Node3D:
	return _attach[&"head"]


func head_position() -> Vector3:
	return hitboxes[&"head"].global_position


func chest_position() -> Vector3:
	return hitboxes[&"chest"].global_position


## Bullets of this enemy's own gun must not hit his own body.
func ballistic_exclude() -> Array[RID]:
	# Grenades and arrows add their own contacts to the returned list.
	return _own_shapes.duplicate()


func set_char(amount: float) -> void:
	char_amount = clampf(amount, 0.0, 1.0)
	material.set_shader_parameter(&"char_amount", char_amount)


## 1 = rim light on (alive), 0 = off. Tweened by the enemy when he dies.
func set_rim(amount: float) -> void:
	rim_alive = clampf(amount, 0.0, 1.0)
	material.set_shader_parameter(&"rim_alive", rim_alive)
	if amount < 1.0:
		var lit: Color = Gore.lamp_light(bone_position(&"chest"))
		material.set_shader_parameter(&"body_light", Vector3(lit.r, lit.g, lit.b))


func set_bloodied(amount: float) -> void:
	material.set_shader_parameter(&"bloodied", clampf(amount, 0.0, 1.0))


## Paints a wound where `hit_point` is on zone `zone` (radius m; exit = torn open).
func add_wound(zone: StringName, hit_point: Vector3, radius: float, exit_wound: bool) -> void:
	if not Gore.is_on():
		return
	var spec: Array = ZONES.get(zone, [])
	if spec.is_empty():
		return
	if drawn and drawn.life:
		drawn.life.hurt(zone)
	if drawn and drawn.face:
		drawn.face.hurt()
	var zone_bone: StringName = spec[0]
	_mark_wound(zone_bone, hit_point, radius, exit_wound)


func _mark_wound(bone: StringName, hit_point: Vector3, radius: float, exit_wound: bool) -> void:
	set_process(true)  # a sleeping corpse ages its new wound again
	var rest := _to_rest(bone)
	var p := rest * hit_point
	var down := (rest.basis * Vector3.DOWN).normalized()
	var flow := Vector4(down.x, down.y, down.z, 0.0)
	var w: Vector4 = Vector4(p.x, p.y, p.z, -radius if exit_wound else radius)
	if _wounds.size() >= MAX_WOUNDS:
		# Merge nearby hits. A distant hit replaces the oldest stain instead
		# of refreshing an unrelated body part.
		var best: int = 0
		var best_d: float = INF
		var oldest := 0
		for i: int in _wounds.size():
			if _wound_flow[i].w > _wound_flow[oldest].w:
				oldest = i
			var d: float = Vector3(_wounds[i].x, _wounds[i].y, _wounds[i].z).distance_to(p)
			if d < best_d:
				best_d = d
				best = i
		var old: Vector4 = _wounds[best]
		var cut := old.w > 0.5
		var size := old.w - CUT if cut else absf(old.w)
		var more := radius - CUT if radius > 0.5 else radius
		if best_d < size + more:
			size = minf(size * 1.15 + more * 0.3, 0.075)
			_wounds[best] = Vector4(old.x, old.y, old.z, CUT + size if cut else signf(old.w) * size)
			_wound_flow[best] = flow
		else:
			_wounds[oldest] = w
			_wound_flow[oldest] = flow
	else:
		_wounds.append(w)
		_wound_flow[_wounds.size() - 1] = flow
	_wounds_growing = true
	_push_wounds()


func wound_count() -> int:
	return _wounds.size()


## Use the actual chord. This also bounds oblique cuts through adjacent limbs.
func add_channel(zone: StringName, hit: BallisticHit, radius: float) -> void:
	if not Gore.is_on() or hit.result != BallisticHit.Result.PENETRATED or not hitboxes.has(zone):
		return
	var axis := hit.exit_point - hit.point
	if axis.length_squared() < 0.000001:
		return
	add_hole(zone, hit.point.lerp(hit.exit_point, 0.5), axis.normalized(), radius, true, axis.length() * 0.5)
	_channels[-1] = HitboxPart.Channel.new(hitboxes[zone], hit, radius)


## A plasma bolt burned clean through: a tunnel of `radius` along `dir`
## through `hit_point` (on zone `zone`), drawn as nothing (you see through
## him), ringed with char and embers that cool over HOLE_COOL_TIME.
## Negative radii in the shader mark cold, torn edges instead of plasma.
func add_hole(zone: StringName, hit_point: Vector3, dir: Vector3, radius: float, torn: bool = false, half_path: float = 0.0) -> void:
	if not Gore.is_on():
		return
	var spec: Array = ZONES.get(zone, [])
	if spec.is_empty():
		return
	set_process(true)
	if _holes.is_empty() and material.shader != SHADER_TRIPO_HOLED and material.shader != SHADER_HOLED:
		material.shader = SHADER_TRIPO_HOLED if look.whole_body() != null else SHADER_HOLED
	var zone_bone: StringName = spec[0]
	var to_rest: Transform3D = _to_rest(zone_bone)
	var p: Vector3 = to_rest * hit_point
	var a: Vector3 = (to_rest.basis * dir).normalized()
	if _holes.size() >= MAX_HOLES:
		_holes.remove_at(0)
		_hole_dirs.remove_at(0)
		_hole_age.remove_at(0)
		var old: HitboxPart.Channel = _channels.pop_front()
		if old:
			old.part.channels.erase(old)
	_channels.append(null)
	# Cold channels are static. Only hot plasma needs per-frame uploads.
	var glow := -half_path * (to_rest.basis * dir).length() if torn else 1.0
	_holes.append(Vector4(p.x, p.y, p.z, -radius if torn else radius))
	_hole_dirs.append(Vector4(a.x, a.y, a.z, glow))
	_hole_age.append(HOLE_COOL_TIME if torn else 0.0)
	_cooling = _cooling or not torn
	_push_holes()


## What a cut loses into the cloth round it, `radius` m: it spreads and runs
## like any wound's blood, with no hole drawn in the middle.
func add_soak(zone: StringName, at: Vector3, radius: float) -> void:
	add_wound(zone, at, CUT + radius, false)


## A blade went across him: an open slit `length` long lying in the skin along
## `along` (world), tapering to both ends, dark at the bottom with wet lips.
## Takes one of the channels; the shader knows it by GASH on the length.
func add_gash(zone: StringName, at: Vector3, along: Vector3, length: float, width: float) -> void:
	var before := _holes.size()
	add_hole(zone, at, along, width, true, length * 0.5)
	if Gore.is_on() and (_holes.size() != before or before == MAX_HOLES):
		_hole_dirs[-1].w -= GASH
		_push_holes()


## World space to rest space (the shaders' CUSTOM0) through `bone`'s current pose.
func _to_rest(bone: StringName) -> Transform3D:
	var bi: int = skeleton.find_bone(bone)
	return skeleton.get_bone_global_rest(bi) * bone_global(bone).affine_inverse()


## Flayed by the HV-3 swarm (docs/design.md §3.4e): 0 = untouched, 1 =
## stripped to the muscle. The first call moves this one body onto its
## special shader (the one plasma holes use: it carries the flaying), so the
## shader every other man wears pays nothing for it. `bitten_at` (world): where
## the swarm bit first; the eating spreads out from there.
func set_flay(amount: float, bitten_at: Vector3 = Vector3.INF) -> void:
	if material.shader != SHADER_TRIPO_HOLED and material.shader != SHADER_HOLED:
		material.shader = SHADER_TRIPO_HOLED if look.whole_body() != null else SHADER_HOLED
	if bitten_at != Vector3.INF:
		material.set_shader_parameter(&"flay_origin", _to_rest(&"chest") * bitten_at)
	flay = clampf(amount, 0.0, 1.0)
	material.set_shader_parameter(&"flay_amount", flay)


func hole_count() -> int:
	return _holes.size()


func _push_holes() -> void:
	var h: PackedVector4Array = _holes.duplicate()
	var d: PackedVector4Array = _hole_dirs.duplicate()
	h.resize(MAX_HOLES)
	d.resize(MAX_HOLES)
	material.set_shader_parameter(&"holes", h)
	material.set_shader_parameter(&"hole_dirs", d)
	material.set_shader_parameter(&"hole_count", _holes.size())


func flinch(dir: Vector3, strength: float, head: bool, at: Vector3 = Vector3.INF) -> void:
	var local_dir: Vector3 = skeleton.global_basis.inverse() * dir
	var twist := 0.0
	if at.is_finite():
		twist = clampf((at - chest_position()).cross(dir).y * 4.0, -0.95, 0.95)
	pose.flinch(local_dir, (0.12 if head else 0.2) * strength, (0.35 if head else 0.1) * strength, twist)


# ------------------------------------------------------------------ ragdoll

## A scene poses him bone by bone (docs/design.md §5.9): the clips let go, and
## dying doesn't drop him until the scene does.
var puppet: bool = false


func set_puppet(on: bool) -> void:
	if puppet == on:
		return
	puppet = on
	if ragdolling:
		return
	_tree.active = not on
	pose.active = not on


## The scene lets him fall from the pose it left him in. The clips stay off,
## or his hands, feet and neck would snap back to theirs.
func drop_puppet() -> void:
	puppet = false
	ragdoll(Vector3.ZERO, chest_position(), &"chest")


## Goes limp. `impulse` (N·s, world) is applied at `point` on the bone nearest `zone`.
func ragdoll(impulse: Vector3, point: Vector3, zone: StringName) -> void:
	if ragdolling or puppet:
		return
	_ensure_ragdoll()
	ragdolling = true
	frozen = false
	_ragdoll_time = 0.0
	# Only a live tumble needs the clips as muscle targets. The simulator
	# owns the fall, including a seized man and a dropped puppet.
	_tree.active = tumbling
	pose.active = false
	_sim.active = true
	_sim.influence = 1.0
	_sim.physical_bones_start_simulation()
	add_to_group(&"ragdolls_active")
	RagdollBudget.started(self)
	# Whatever hangs on his bones (a pack, a prosthetic) now moves on physics steps too.
	for att: BoneAttachment3D in _attach.values():
		SmoothMotion.on(att)
	drawn.start_fall(_bones)
	push_bone(zone, impulse, point)
	_watch_impacts()


## Pushes the ragdoll (a corpse being shot). Wakes it if it was frozen.
func push_bone(zone: StringName, impulse: Vector3, point: Vector3) -> void:
	if not ragdolling or gibbed:
		return
	if frozen:
		unfreeze()
	var pb: PhysicalBone3D = _nearest_body(zone, point)
	if pb:
		pb.apply_impulse(impulse, point - pb.global_position)


## The ragdoll's chest (what the mesh arm holds), or null.
func chest_body() -> PhysicalBone3D:
	return _bones.get(&"chest", _bones.get(&"spine"))


## One body of the ragdoll, or null (DeathStart).
func ragdoll_part(bone: StringName) -> PhysicalBone3D:
	return _bones.get(bone)


## Pulls the ragdoll's chest toward `target`; the limbs trail behind.
func drag_to(target: Vector3, rate: float, max_speed: float) -> void:
	var pb: PhysicalBone3D = chest_body()
	if pb == null or not ragdolling:
		return
	if frozen:
		unfreeze()
	pb.linear_velocity = ((target - pb.global_position) * rate).limit_length(max_speed)
	pb.angular_velocity *= 0.9


## Throws the whole ragdoll.
func fling(velocity: Vector3) -> void:
	if not ragdolling:
		return
	if frozen:
		unfreeze()
	for pb: PhysicalBone3D in _bones.values():
		pb.linear_velocity = velocity


## Throws the whole ragdoll turning over: every bone moves as one body
## spinning at `spin` (rad/s, world) about the chest, then the joints take over.
func fling_spin(velocity: Vector3, spin: Vector3) -> void:
	if not ragdolling:
		return
	if frozen:
		unfreeze()
	var pb_c: PhysicalBone3D = chest_body()
	var c: Vector3 = pb_c.global_position if pb_c else global_position
	for pb: PhysicalBone3D in _bones.values():
		pb.linear_velocity = velocity + spin.cross(pb.global_position - c)
		pb.angular_velocity = spin


## Let the rear boot slip back while the other catches. Rotate the shin
## about the knee so its joint still moves with the thigh at release.
func buckle_knee(back: Vector3, rate: float) -> void:
	if not ragdolling or rate <= 0.0:
		return
	var left := _bones[&"shin.L"]
	var right := _bones[&"shin.R"]
	if left.collision_layer == 0 or right.collision_layer == 0:
		return  # No two-footed stance after a leg cut.
	var shin := left if back.dot(left.global_position - right.global_position) > 0.0 else right
	var bend := back.cross(Vector3.UP) * rate
	shin.linear_velocity += bend.cross(shin.global_basis * shin.body_offset.origin)
	shin.angular_velocity += bend


## The ragdoll passes through the world for `seconds` (a thrown man going
## over a balustrade's handrail once its glass has burst).
func ghost_world(seconds: float) -> void:
	if not ragdolling:
		return
	_ghost_left = seconds
	for pb: PhysicalBone3D in _bones.values():
		if not _ghost_masks.has(pb):
			_ghost_masks[pb] = pb.collision_mask
		pb.collision_mask = _ghost_masks[pb] & ~Ballistics.LAYER_WORLD


## Adds `v` (m/s, world) to every bone of the ragdoll.
func add_velocity(v: Vector3) -> void:
	if not ragdolling:
		return
	for pb: PhysicalBone3D in _bones.values():
		pb.linear_velocity += v


func chest_velocity() -> Vector3:
	var pb: PhysicalBone3D = chest_body()
	return pb.linear_velocity if pb and ragdolling else Vector3.ZERO


func is_simulating() -> bool:
	return ragdolling and not frozen


## Stops simulating but keeps the pose (cheap from here on).
func freeze() -> void:
	if not ragdolling or frozen or hold_awake or tumbling or embedded():
		return
	# Local poses from what's shown (the simulated bones), parents first.
	var inv: Transform3D = skeleton.global_transform.affine_inverse()
	var globals: Array[Transform3D] = []
	var poses: Array[Transform3D] = []
	for i: int in skeleton.get_bone_count():
		var name_i: StringName = skeleton.get_bone_name(i)
		var parent: int = skeleton.get_bone_parent(i)
		var g: Transform3D
		if _attach.has(name_i):
			g = inv * _attach[name_i].global_transform
		elif parent >= 0:
			g = globals[parent] * skeleton.get_bone_pose(i)
		else:
			g = skeleton.get_bone_global_pose(i)
		globals.append(g)
		poses.append(globals[parent].affine_inverse() * g if parent >= 0 else g)
	_sim.physical_bones_stop_simulation()
	_sim.active = false
	_tree.active = false
	for i: int in skeleton.get_bone_count():
		skeleton.set_bone_pose(i, poses[i])
	# Even inactive modifiers make Skeleton3D save every bone every frame.
	# Leave the last pose update queued, then sleep until the next impact.
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	frozen = true
	set_physics_process(false)
	drawn.end_fall()
	remove_from_group(&"ragdolls_active")
	RagdollBudget.stopped(self)
	ragdoll_frozen.emit()


func unfreeze() -> void:
	if not frozen:
		return
	frozen = false
	set_process(true)
	_ragdoll_time = 0.0
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
	_sim.active = true
	_sim.physical_bones_start_simulation()
	drawn.start_fall(_bones)
	add_to_group(&"ragdolls_active")
	RagdollBudget.started(self)
	_watch_impacts()


func _process(delta: float) -> void:
	if _ghost_left > 0.0:
		_ghost_left -= delta
		if _ghost_left <= 0.0:
			for pb: PhysicalBone3D in _ghost_masks.keys():
				if is_instance_valid(pb):
					pb.collision_mask = _ghost_masks[pb]
			_ghost_masks.clear()
	if puppet:
		pass
	elif not ragdolling:
		pose.step_springs(delta)
		if _blend:
			_blend.step(delta)
	elif tumbling:
		pass  # his own Tumble says when it's over
	elif not frozen:
		if not _tree.active:
			# Something has to touch the skeleton for the fall to show.
			var i_touch: int = skeleton.find_bone(&"fingers.R")
			skeleton.set_bone_pose_rotation(i_touch, skeleton.get_bone_pose_rotation(i_touch))
		_ragdoll_time += delta
		if _ragdoll_time > RagdollBudget.FREEZE_AFTER and _settled():
			freeze()
		elif _ragdoll_time > RagdollBudget.FREEZE_AFTER * 2.0:
			freeze()
	if _lod_wait and TriadMeshBaker.is_settled(look):
		_lod_wait = false
		_swap_in_baked()
	if _wounds_growing:
		var still_growing: bool = false
		for i: int in _wounds.size():
			if _wound_flow[i].w < WOUND_GROW_TIME:
				_wound_flow[i].w += delta
				if _wound_flow[i].w < WOUND_GROW_TIME:
					still_growing = true
		_wounds_growing = still_growing
		material.set_shader_parameter(&"wound_flow", _wound_flow)
	if _cooling:
		_cooling = false
		for i: int in _hole_age.size():
			if _hole_age[i] >= HOLE_COOL_TIME:
				continue
			_hole_age[i] += delta
			_cooling = _cooling or _hole_age[i] < HOLE_COOL_TIME
			var d: Vector4 = _hole_dirs[i]
			d.w = clampf(1.0 - _hole_age[i] / HOLE_COOL_TIME, 0.0, 1.0)
			_hole_dirs[i] = d
		_push_holes()
	if frozen and _can_sleep():
		# A frozen corpse whose blood has stopped spreading has nothing left
		# to do until it's hit or moved (optimization overhaul F-15).
		set_process(false)


## Frozen, the baked mesh in, and every wound past the age where the shader
## stops growing it (triad.gdshader: soak over 4 s, run over 5 s).
func _can_sleep() -> bool:
	return not (_lod_wait or _wounds_growing or _cooling)


func _settled() -> bool:
	for pb: PhysicalBone3D in _bones.values():
		if pb.linear_velocity.length() > 0.35:
			return false
	return true


## The bone an arrow through `zone` holds him by.
func pin_bone(zone: StringName, point: Vector3) -> PhysicalBone3D:
	_ensure_ragdoll()
	return _nearest_body(zone, point)


func _nearest_body(zone: StringName, point: Vector3) -> PhysicalBone3D:
	var spec: Array = ZONES.get(zone, [])
	var bone: StringName = spec[0] if not spec.is_empty() else &"chest"
	var chain: StringName = bone
	while not _bones.has(chain):
		var i: int = skeleton.find_bone(chain)
		var parent: int = skeleton.get_bone_parent(i) if i >= 0 else -1
		if parent < 0:
			break
		chain = skeleton.get_bone_name(parent)
	if _bones.has(chain):
		return _bones[chain]
	var best: PhysicalBone3D
	var best_d: float = INF
	for pb: PhysicalBone3D in _bones.values():
		var d: float = pb.global_position.distance_to(point)
		if d < best_d:
			best_d = d
			best = pb
	return best


# ------------------------------------------------------------------ off his feet, alive (Tumble, docs/design.md §5.7f)

func _watch_impacts() -> void:
	impacts.watch(_bones)
	set_physics_process(true)


## After everything else has had its say this step: what the last one brought.
func _physics_process(_delta: float) -> void:
	if not ragdolling or frozen or gibbed:
		_free_head()
		if not _in_masks.is_empty():
			_out_of_it()
		set_physics_process(false)
		return
	if _in_left > 0.0:
		_hold_in(_delta)
		impacts.remember()
		return
	if _in_out > 0.0:
		_step_out(_delta)
	var man: Enemy = owner_node as Enemy
	if man:
		var hits: Array[RagdollImpacts.Hit] = impacts.read(TumbleConfig.shared().slam_min)
		if not hits.is_empty():
			man.on_body_slam(hits)
	_slam_wait -= _delta
	if _stuck_left > 0.0:
		_hold_head(_delta)
	impacts.remember()


var _slam_wait: float = 0.0
## His head in the wall: how long yet, and how far it still has to go in.
var _stuck_left: float = 0.0
var _stuck_deep: float = 0.0
var _stuck_n: Vector3 = Vector3.ZERO
var _stuck_masks: Dictionary[PhysicalBone3D, int] = {}


## Once every quarter second a corpse's slams make a noise and a mark.
func slam_ready() -> bool:
	if _slam_wait > 0.0:
		return false
	_slam_wait = 0.25
	return true


## Head into the plaster: it goes in `depth` metres, stays there for `seconds`
## while the rest of him swings in after it, and comes out.
func stick_head(n: Vector3, seconds: float, depth: float) -> void:
	if not ragdolling or _stuck_left > 0.0 or severed.has(&"head"):
		return
	_stuck_left = seconds
	_stuck_deep = depth
	_stuck_n = n
	for bone: StringName in [&"head", &"neck"]:
		var pb: PhysicalBone3D = ragdoll_body(bone)
		if pb:
			_stuck_masks[pb] = pb.collision_mask
			pb.collision_mask &= ~(Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)


func is_head_stuck() -> bool:
	return _stuck_left > 0.0


func _hold_head(delta: float) -> void:
	_stuck_left -= delta
	var head: PhysicalBone3D = ragdoll_body(&"head")
	if _stuck_left <= 0.0 or head == null:
		_free_head()
		if head:
			head.linear_velocity += _stuck_n * 0.8
		return
	var into: float = minf(_stuck_deep / maxf(delta, 0.001), 3.2)
	_stuck_deep = maxf(0.0, _stuck_deep - into * delta)
	head.linear_velocity = -_stuck_n * into
	head.angular_velocity *= 0.3


# ------------------------------------------------------------------ in the wall (docs/design.md §8.8l)

## Into a wall at this speed he makes a hole and stays in it (0: he doesn't).
## Set by the HK-50 Ravager when it sends him, spent on the first wall.
var crater_from: float = 0.0
## How long, seconds: at least and at most.
var crater_hold: Vector2 = Vector2(0.95, 1.45)
const EMBED: Array[StringName] = [&"chest", &"spine", &"hips", &"head", &"upper_arm.L", &"upper_arm.R", &"thigh.L", &"thigh.R"]
var _in_left: float = 0.0
var _in_age: float = 0.0
var _in_at: Vector3 = Vector3.ZERO
var _in_n: Vector3 = Vector3.ZERO
var _in_basis: Basis = Basis.IDENTITY
var _in_masks: Dictionary[PhysicalBone3D, int] = {}
var _in_bled: bool = false


func embedded() -> bool:
	return _in_left > 0.0


## His chest goes to `at` on the wall and stays there, `up` along his spine, his
## back or his front (`back_first`) to it.
func embed(at: Vector3, n: Vector3, up: Vector3, front_first: bool) -> void:
	if not ragdolling or gibbed or embedded():
		return
	if frozen:
		unfreeze()
	_free_head()
	crater_from = 0.0
	_in_left = randf_range(crater_hold.x, crater_hold.y)
	_in_age = 0.0
	_in_bled = false
	_in_n = n
	_in_at = at + n * WallEmbed.DEEP
	var face: Vector3 = -n if front_first else n
	_in_basis = Basis(up.cross(face).normalized(), up, face).orthonormalized()
	for bone: StringName in EMBED:
		var pb: PhysicalBone3D = ragdoll_body(bone)
		if pb and pb.collision_layer != 0:
			_in_masks[pb] = pb.collision_mask
			pb.collision_mask &= ~(Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
	set_physics_process(true)


## Hit again while he's in it.
func drive_deeper(seconds: float) -> void:
	if embedded():
		_in_left = maxf(_in_left, seconds)
		_in_at -= _in_n * 0.035
		_in_bled = false
		_in_age = 0.08


## The wall has his trunk. His arms and legs go on for a moment, then hang.
func _hold_in(delta: float) -> void:
	_in_left -= delta
	_in_age += delta
	var chest: PhysicalBone3D = chest_body()
	if chest == null or gibbed:
		_out_of_it()
		return
	if _in_left <= 0.0:
		_peel(chest)
		return
	if not _in_bled and _in_age >= 0.13:
		_in_bled = true
		_cough(1.0)
	for bone: StringName in [&"chest", &"spine", &"hips"]:
		var pb: PhysicalBone3D = ragdoll_body(bone)
		if pb == null or pb.collision_layer == 0:
			continue
		var down: float = 0.0 if bone == &"chest" else (0.2 if bone == &"spine" else 0.4)
		var want: Vector3 = _in_at - _in_basis.y * down
		pb.linear_velocity = ((want - pb.global_position) / maxf(delta, 0.001) * 0.6).limit_length(24.0)
		var rest: Basis = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).basis.orthonormalized()
		var turn: Quaternion = (_in_basis * rest * pb.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
		if turn.w < 0.0:
			turn = -turn
		pb.angular_velocity = turn.get_axis() * turn.get_angle() / maxf(delta, 0.001) * 0.35 if turn.get_angle() > 0.001 else Vector3.ZERO
	var head: PhysicalBone3D = ragdoll_body(&"head")
	if head and head.collision_layer != 0:
		# Back against the brick with it first, then it drops on his chest.
		var into: float = (head.global_position - _in_at).dot(_in_n)
		if _in_age < 0.12:
			head.linear_velocity -= _in_n * (6.0 if into > 0.02 else 0.0)
		elif into < 0.03:
			head.linear_velocity += _in_n * 0.5


## Out of his mouth, down his chin and on to the floor.
func _cough(much: float) -> void:
	if severed.has(&"head"):
		return
	var facing: Vector3 = chest_facing()
	var mouth: Vector3 = head_position() + facing * 0.10 - Vector3.UP * 0.04
	var out: Vector3 = (facing + _in_n * 0.6 + Vector3.UP * 0.25).normalized()
	Gore.spurt(mouth, out, 3.4 * much, 14, 4)
	Gore.spray(mouth, out, 0.9 * much, 8)
	Gore.mist(mouth, out, 0.8 * much)
	for i: int in 3:
		Gore.drip(mouth - Vector3.UP * 0.05 * i, 0.016)
	add_wound(&"head", mouth, 0.028, false)
	Gore.smear(_in_at + _in_n * 0.01 + _in_basis.y * 0.28, _in_n, Vector3.DOWN * 3.0, 0.5, 0.13)


## The wall lets go of him, top first.
func _peel(chest: PhysicalBone3D) -> void:
	var tip: Vector3 = _in_basis.y.cross(_in_n) * 2.6
	for pb: PhysicalBone3D in _bones.values():
		if pb.collision_layer == 0:
			continue
		pb.linear_velocity = _in_n * 1.7 + tip.cross(pb.global_position - (chest.global_position - _in_basis.y * 0.5))
		pb.angular_velocity = tip * 0.6
	WallEmbed.let_out(chest.global_position, _in_n)
	_ragdoll_time = 0.0
	_in_left = 0.0
	_in_out = 0.16


## Still inside it for a few steps more: the wall is solid again once he's clear.
var _in_out: float = 0.0


func _step_out(delta: float) -> void:
	_in_out -= delta
	var chest: PhysicalBone3D = chest_body()
	if _in_out <= 0.0 or chest == null or (chest.global_position - _in_at).dot(_in_n) > 0.17:
		_out_of_it()


func _out_of_it() -> void:
	_in_left = 0.0
	_in_out = 0.0
	for pb: PhysicalBone3D in _in_masks:
		if is_instance_valid(pb) and pb.collision_layer != 0:
			pb.collision_mask = _in_masks[pb]
	_in_masks.clear()


func _free_head() -> void:
	_stuck_left = 0.0
	for pb: PhysicalBone3D in _stuck_masks:
		if is_instance_valid(pb):
			pb.collision_mask = _stuck_masks[pb]
	_stuck_masks.clear()


## Off his feet but alive. From here on the body is loose in the world: his
## Enemy follows it, not the other way round. `gravity` in m/s².
func begin_tumble(gravity: float) -> void:
	if _blend:
		_blend.stop()
	tumbling = true
	top_level = true
	if not ragdolling:
		ragdoll(Vector3.ZERO, chest_position(), &"chest")
	elif frozen:
		unfreeze()
	_tree.active = true  # also when thrown from a limp grip
	for pb: PhysicalBone3D in _bones.values():
		pb.gravity_scale = gravity / 9.8
		pb.can_sleep = false
		pb.angular_damp = 0.1
	if _muscles.is_empty():
		for bone: StringName in _bones:
			var up: int = skeleton.get_bone_parent(skeleton.find_bone(bone))
			while up >= 0 and not _bones.has(skeleton.get_bone_name(up)):
				up = skeleton.get_bone_parent(up)
			if up >= 0:
				_muscles.append([_bones[bone], _bones[StringName(skeleton.get_bone_name(up))], skeleton.find_bone(bone), up])


## He died in the middle of it: a corpse from here, wherever it's flying.
func let_tumble_go() -> void:
	if not tumbling:
		return
	tumbling = false
	_tree.active = false
	damp_turn(BONE_DAMP)
	_ragdoll_time = 0.0
	for pb: PhysicalBone3D in _bones.values():
		pb.can_sleep = true
	RagdollBudget.started(self)


## His muscles: every joint turns toward the pose the clips underneath are
## in, `tone` (0..1) of the way there each step at `rate` (1/s). It never
## holds him up, it only keeps him from being a sack.
func flex(tone: float, rate: float, delta: float) -> void:
	if not tumbling or tone <= 0.0:
		return
	# The same strength in slow motion, where a step is a sliver of a second.
	tone = 1.0 - pow(1.0 - tone, delta * 60.0)
	# What a muscle turns one way it turns the rest of him the other way:
	# nobody swims in the air, and nobody stops turning by going stiff.
	var gained: Vector3 = Vector3.ZERO
	var kg: float = 0.0
	for m: Array in _muscles:
		var pb: PhysicalBone3D = m[0]
		if pb.collision_layer == 0:
			continue
		var on: PhysicalBone3D = m[1]
		var bone: int = m[2]
		var up: int = m[3]
		var want: Basis = skeleton.get_bone_global_pose(up).basis.orthonormalized().inverse() * skeleton.get_bone_global_pose(bone).basis.orthonormalized()
		var turn: Quaternion = (on.global_basis.orthonormalized() * want * pb.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
		if turn.w < 0.0:
			turn = -turn
		var angle: float = turn.get_angle()
		var err: Vector3 = turn.get_axis() * angle if angle > 0.001 else Vector3.ZERO
		var was: Vector3 = pb.angular_velocity
		var now: Vector3 = was.lerp(on.angular_velocity + err * rate, tone)
		pb.angular_velocity = now
		gained += (now - was) * pb.mass
	for pb: PhysicalBone3D in _bones.values():
		kg += pb.mass
	gained /= maxf(kg, 0.01)
	for pb: PhysicalBone3D in _bones.values():
		pb.angular_velocity -= gained


## How quickly his turning dies down (in the air hardly, on the floor soon).
func damp_turn(amount: float) -> void:
	for pb: PhysicalBone3D in _bones.values():
		pb.angular_damp = amount


## Every bone where it is this step, in the world, parents first.
func shown_bones() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in skeleton.get_bone_count():
		var parent: int = skeleton.get_bone_parent(i)
		var pb: PhysicalBone3D = _bones.get(StringName(skeleton.get_bone_name(i))) if ragdolling else null
		if pb and pb.collision_layer != 0:
			out.append(pb.global_transform * pb.body_offset.affine_inverse())
		elif parent >= 0:
			out.append(out[parent] * skeleton.get_bone_pose(i))
		else:
			out.append(skeleton.global_transform * skeleton.get_bone_pose(i))
	return out


## The clips have him again: the ragdoll stops, the body hangs on his Enemy
## as before. Put the Enemy where he should be, then `blend_from` what
## `shown_bones` said before this.
func end_tumble() -> void:
	tumbling = false
	damp_turn(BONE_DAMP)
	_free_head()
	_out_of_it()
	if ragdolling:
		_sim.physical_bones_stop_simulation()
		_sim.active = false
		ragdolling = false
		frozen = false
		drawn.end_fall()
		remove_from_group(&"ragdolls_active")
		RagdollBudget.stopped(self)
		for att: BoneAttachment3D in _attach.values():
			att.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	set_physics_process(false)
	_tree.active = true
	pose.active = true
	top_level = false
	transform = Transform3D.IDENTITY


func blend_from(world: Array[Transform3D], seconds: float) -> void:
	if _blend == null:
		_blend = PoseBlend.new()
		_blend.name = "PoseBlend"
		skeleton.add_child(_blend)
		drawn.go_last()
	_blend.start(skeleton, world, seconds)


## The pose his muscles pull toward, or the clip he gets up with, while the
## stances everybody else asks for are ignored.
func tumble_stance(s: StringName, speed: float = 1.0) -> void:
	stance = s
	_tree.set(&"parameters/stance/transition_request", String(s))
	if s in TIMED_STANCES:
		_tree.set(StringName("parameters/%s_speed/scale" % s), speed)


## Which way the front of his chest faces.
func chest_facing() -> Vector3:
	var pb: PhysicalBone3D = chest_body()
	if pb == null or not ragdolling:
		return global_basis.z
	var i: int = skeleton.find_bone(&"chest" if _bones.has(&"chest") else &"spine")
	return (pb.global_basis.orthonormalized() * skeleton.get_bone_global_rest(i).basis.orthonormalized().inverse() * Vector3.BACK).normalized()


## The ragdoll's own middle and how it moves (mass by mass).
func mass_centre() -> Vector3:
	var at: Vector3 = Vector3.ZERO
	var kg: float = 0.0
	for pb: PhysicalBone3D in _bones.values():
		at += pb.global_position * pb.mass
		kg += pb.mass
	return at / kg if kg > 0.0 else chest_position()


func mass_velocity() -> Vector3:
	var v: Vector3 = Vector3.ZERO
	var kg: float = 0.0
	for pb: PhysicalBone3D in _bones.values():
		v += pb.linear_velocity * pb.mass
		kg += pb.mass
	return v / kg if kg > 0.0 else Vector3.ZERO


## The whole body moving at `v`, turning at `spin` (rad/s, world) about its middle.
func fly(v: Vector3, spin: Vector3) -> void:
	var c: Vector3 = mass_centre()
	for pb: PhysicalBone3D in _bones.values():
		pb.linear_velocity = v + spin.cross(pb.global_position - c)
		pb.angular_velocity = spin


func ragdoll_body(bone: StringName) -> PhysicalBone3D:
	return _bones.get(bone)


# ------------------------------------------------------------------ dismemberment

## What the last cut threw (RavagerKills keeps hold of it).
var last_piece: RigidBody3D


## Cuts `segment` off with everything still on it (an arm off at the upper
## arm takes the forearm and hand). `destroy`: blown to pieces (chunks and
## mist, no limb). Returns false if it was already gone.
## `cauterize`: burned off (plasma): no blood thrown, the pieces char.
func sever(segment: StringName, velocity: Vector3, destroy: bool = false, cauterize: bool = false) -> bool:
	if gibbed or severed.has(segment) or not SEGMENTS.has(segment):
		return false
	_split_mesh()
	var group: Array[StringName] = attached(segment)
	var spec: Array = SEGMENTS[segment]
	var bone: StringName = spec[1]
	var bi: int = skeleton.find_bone(bone)
	var shown: Transform3D = bone_global(bone)
	var xform: Transform3D = shown * skeleton.get_bone_global_rest(bi).affine_inverse()
	var at: Vector3 = cut_point(segment)
	if not cauterize and Gore.is_on():
		# Wet the cut edge on the retained sleeve or trouser leg even
		# when the projectile struck the piece that just came off.
		var cut_r := 0.032 if segment.begins_with("hand") else 0.046
		var cut_bone: StringName = spec[3]
		_mark_wound(cut_bone, at, cut_r, true)
	for seg: StringName in group:
		severed[seg] = true
		_severed_mask |= 1 << SEGMENT_ORDER.find(seg)
		var sp: Array = SEGMENTS[seg]
		for z: StringName in sp[6]:
			if hitboxes.has(z):
				hitboxes[z].collision_layer = 0
		for rb: StringName in sp[7]:
			if _bones.has(rb):
				_bones[rb].collision_layer = 0
				_bones[rb].collision_mask = 0
	material.set_shader_parameter(&"severed_mask", _severed_mask)
	var mid: Vector3 = (at + _segment_end(group)) * 0.5
	if destroy:
		var n: int = 3 + 2 * group.size()
		if cauterize:
			pass  # burned to pieces: the caller throws charred chunks (Gore.charred_chunks)
		elif segment == &"head":
			Gore.burst_head(at + Vector3.UP * 0.08, velocity)
		else:
			Gore.burst_chunks(mid, velocity.normalized() + Vector3.UP * 0.3, n, velocity.length() * 0.8 + 2.0)
			Gore.mist(mid, velocity.normalized(), 1.6)
			Gore.spray(mid, velocity.normalized() + Vector3.UP * 0.3, 1.8, 26)
	else:
		var radius: float = 0.11 if segment == &"head" else (0.05 + 0.03 * group.size())
		var spin: Vector3 = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		var mesh: ArrayMesh = gib_mesh(group)
		# The mesh is centred on its middle: the body goes there.
		var centre: Vector3 = _gib_centres[look.key() + "|" + ",".join(PackedStringArray(group))]
		var g: RigidBody3D = Gore.throw_gib(mesh, xform * Transform3D(Basis(), centre), velocity, spin, radius, material)
		last_piece = g
		if cauterize and g:
			# The limb goes off burning.
			Fx.burn_at(g, g.global_position, Vector3.UP, 6.0, true)
	if gun and (&"hand_R" in group):
		drop_gun(velocity * 0.3)
	return true


## The boss's prosthetic (BossHardware): his own right arm from the middle
## of the upper arm down is hidden, as if cut there but without the gore,
## and counts as gone (it can't be cut off again, its hitboxes are off).
func replace_right_arm() -> void:
	_split_mesh()
	for seg: StringName in [&"upper_arm_R", &"forearm_R", &"hand_R"]:
		severed[seg] = true
		_severed_mask |= 1 << SEGMENT_ORDER.find(seg)
		var sp: Array = SEGMENTS[seg]
		for z: StringName in sp[6]:
			if hitboxes.has(z):
				hitboxes[z].collision_layer = 0
	material.set_shader_parameter(&"severed_mask", _severed_mask)


## The node that follows `bone` as shown (animation, aim layer, ragdoll); made if there isn't one.
func bone_attachment(bone: StringName) -> BoneAttachment3D:
	if _attach.has(bone):
		return _attach[bone]
	var att: BoneAttachment3D = BoneAttachment3D.new()
	att.name = "Att_" + String(bone).replace(".", "_")
	att.bone_name = bone
	skeleton.add_child(att)
	_attach[bone] = att
	if drawn:
		drawn.go_last()
	return att


## Plates that stop rounds (the boss's prosthetic) count as his own body for his own shots.
func add_plate(plate: StaticBody3D) -> void:
	_plates.append(plate)
	_own_shapes.append(plate.get_rid())


## `segment` and the segments still on it, outermost last.
func attached(segment: StringName) -> Array[StringName]:
	var out: Array[StringName] = [segment]
	var i: int = 0
	while i < out.size():
		for seg: StringName in SEGMENT_ORDER:
			var sp: Array = SEGMENTS[seg]
			if sp[2] == out[i] and not severed.has(seg):
				out.append(seg)
		i += 1
	return out


func is_severed(segment: StringName) -> bool:
	return severed.has(segment)


## Where the cut for `segment` is right now (world).
func cut_point(segment: StringName) -> Vector3:
	var sp: Array = SEGMENTS[segment]
	var from_bone: StringName = sp[3]
	var to_bone: StringName = sp[4]
	var t: float = sp[5]
	return bone_global(from_bone).origin.lerp(bone_global(to_bone).origin, t)


## Cuts still present, optionally only those reachable from the hit zone.
func cut_points(zone: StringName = &"") -> Dictionary[StringName, Vector3]:
	var out: Dictionary[StringName, Vector3] = {}
	var candidates: Array = SEGMENT_ORDER if zone == &"" else Dismemberment.ZONE_CUTS.get(zone, [])
	for seg: StringName in candidates:
		if not severed.has(seg):
			out[seg] = cut_point(seg)
	return out


## The far end of a group of segments (the hand of an arm, the foot of a leg).
func _segment_end(group: Array[StringName]) -> Vector3:
	var last: Array = SEGMENTS[group[-1]]
	var end_bone: StringName = last[4]
	return bone_global(end_bone).origin


## Where the stump of `segment` is, its Y axis pointing out of the body (for bleeding).
func stump(segment: StringName) -> Transform3D:
	var sp: Array = SEGMENTS[segment]
	var from_bone: StringName = sp[3]
	var to_bone: StringName = sp[4]
	var t: float = sp[5]
	var a: Vector3 = bone_global(from_bone).origin
	var b: Vector3 = bone_global(to_bone).origin
	var y: Vector3 = (b - a).normalized() if b.distance_to(a) > 0.001 else Vector3.UP
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), a.lerp(b, t))


## Blows the whole body apart: every limb and the head fly off (some in
## pieces), the torso bursts into ribs, spine, organs and meat, blood
## everywhere. `velocity`: the push of what did it.
## `under`: something came down on him there, on the floor. Then it all goes out
## flat, and none of it up.
func burst(velocity: Vector3, track: BallisticHit = null, under: Vector3 = Vector3.INF) -> void:
	if gibbed:
		return
	var centre: Vector3 = chest_position()
	var speed: float = Gore.config.gib_speed
	for seg: StringName in [&"head", &"upper_arm_L", &"upper_arm_R", &"thigh_L", &"thigh_R"]:
		if severed.has(seg):
			continue
		var out: Vector3 = (cut_point(seg) - centre).normalized()
		var v: Vector3 = velocity * 0.6 + (out + Vector3.UP * 0.4).normalized() * speed * randf_range(0.6, 1.2)
		if under.is_finite():
			out = (cut_point(seg) - under).slide(Vector3.UP)
			out = out.normalized() if out.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
			v = velocity + out * speed * randf_range(0.35, 0.75)
		sever(seg, v, seg != &"head" and randf() < 0.25)
	gibbed = true
	if gun:
		drop_gun(velocity * 0.4 + Vector3.UP * (1.2 if under.is_finite() else 3.0))
	for h: HitboxPart in hitboxes.values():
		h.collision_layer = 0
	for pl: StaticBody3D in _plates:
		pl.collision_layer = 0
	if ragdolling and not frozen and _sim != null:
		_sim.physical_bones_stop_simulation()
		_sim.active = false
		frozen = true
		remove_from_group(&"ragdolls_active")
		RagdollBudget.stopped(self)
	drawn.end_fall()
	_tree.active = false
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	set_physics_process(false)
	_model.visible = false
	if under.is_finite():
		Gore.burst_torso(under + Vector3.UP * 0.3, Vector3.ZERO, track, 0.16)
	else:
		Gore.burst_torso(centre, velocity, track)


# ------------------------------------------------------------------ split mesh

## First cut: the intact mesh goes, the merged pieces come in.
func _split_mesh() -> void:
	if _split:
		return
	_split = true
	var body: MeshInstance3D = _meshes.get(&"part_body")
	if body == null:
		return
	body.mesh = split_mesh()
	body.visible = true
	_meshes[&"triad"].visible = false


## The man and everything he wears, intact (before any cut). One mesh.
## From TriadMeshBaker (with LODs) when it's ready; otherwise merged here
## and swapped for the baked one when that arrives.
func intact_mesh() -> ArrayMesh:
	var key: String = look.key()
	if _intact.has(key):
		return _intact[key]
	var baked: ArrayMesh = TriadMeshBaker.take(look, "I")
	if baked:
		_store(_intact, key, baked)
		return baked
	if TriadMeshBaker.enabled:
		TriadMeshBaker.prefetch(look, source_meshes())
		_lod_wait = true
	var srcs: Array[Array] = []
	if look.whole_body() == null:
		srcs.append([&"triad", _meshes[&"triad"].mesh, 0, 0])
	for g: Garment in look.garments:
		var name: StringName = StringName("w_" + String(g.mesh))
		var wm: Mesh = wardrobe_mesh(name)
		if wm:
			srcs.append([name, wm, 0, int(g.slot)])
	# Not cached: the next man in these clothes gets the baked one.
	return _merge(srcs)


func _swap_in_baked() -> void:
	if _split or gibbed:
		return
	var key: String = look.key()
	var m: ArrayMesh = _intact.get(key)
	if m == null:
		m = TriadMeshBaker.take(look, "I")
		if m == null:
			return
		_store(_intact, key, m)
	_meshes[&"triad"].mesh = m


## The model's source meshes by node name (main thread; read once).
static func source_meshes() -> Dictionary[StringName, Mesh]:
	if _rig == null:
		_load_rig()
	return _sources


static func _load_rig() -> void:
	var root: Node = MODEL.instantiate()
	var sk: Skeleton3D = root.find_child("Skeleton3D", true, false) as Skeleton3D
	for c: Node in sk.get_children():
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi and mi.mesh:
			_sources[mi.name] = mi.mesh
			# Cuts swap in a single merged mesh on part_body. Both the worker
			# and the synchronous merge only need the other pieces' resources.
			if mi.name != &"part_body" and mi.name.begins_with("part_"):
				mi.free()
	_rig = PackedScene.new()
	if _rig.pack(root) != OK:
		_rig = MODEL
	root.free()


## `segment` and everything below it, with nothing cut yet (the first cut's piece).
static func intact_group(segment: StringName) -> Array[StringName]:
	return TriadGeometry.intact_group(segment)


## Every piece of the body and of what he wears, merged; CUSTOM0.w tells
## the shader each vertex's segment (index + 1, 0 = the body) for the mask.
func split_mesh() -> ArrayMesh:
	var key: String = look.key()
	if _split_cache.has(key):
		return _split_cache[key]
	var baked: ArrayMesh = TriadMeshBaker.take(look, "S")
	if baked:
		_store(_split_cache, key, baked)
		return baked
	var srcs: Array[Array] = []
	for i: int in SEGMENT_ORDER.size() + 1:
		var part: String = "body" if i == 0 else String(SEGMENT_ORDER[i - 1])
		var pn: StringName = StringName("part_" + part)
		if look.whole_body() == null and _sources.has(pn):
			srcs.append([pn, _sources[pn], i, 0])
		for g: Garment in look.garments:
			var name: StringName = StringName("w_%s__%s" % [g.mesh, part])
			var wm: Mesh = wardrobe_mesh(name)
			if wm:
				srcs.append([name, wm, i, int(g.slot)])
	var m: ArrayMesh = _merge(srcs)
	_store(_split_cache, key, m)
	return m


## A gib mesh for a group of segments and what he wears on them (rest pose, one draw call).
func gib_mesh(group: Array[StringName]) -> ArrayMesh:
	var key: String = look.key() + "|" + ",".join(PackedStringArray(group))
	if _gib_meshes.has(key):
		return _gib_meshes[key]
	var centre_out: Array[Vector3] = []
	var baked: ArrayMesh = TriadMeshBaker.take(look, "G|" + ",".join(PackedStringArray(group)), centre_out)
	if baked and not centre_out.is_empty():
		_store(_gib_meshes, key, baked)
		_gib_centres[key] = centre_out[0]
		return baked
	var srcs: Array[Array] = []
	for seg: StringName in group:
		var pn: StringName = SEGMENTS[seg][0]
		if look.whole_body() == null and _sources.has(pn):
			srcs.append([pn, _sources[pn], 0, 0])  # segment 0: never masked, it's the flying piece
		for g: Garment in look.garments:
			var name: StringName = StringName("w_%s__%s" % [g.mesh, seg])
			var wm: Mesh = wardrobe_mesh(name)
			if wm:
				srcs.append([name, wm, 0, int(g.slot)])
	var first: Mesh = srcs[0][1]
	var whole: AABB = first.get_aabb()
	for src: Array in srcs:
		var sm: Mesh = src[1]
		whole = whole.merge(sm.get_aabb())
	var centre: Vector3 = whole.get_center()
	var m: ArrayMesh = _merge(srcs, -centre)
	_store(_gib_meshes, key, m)
	_gib_centres[key] = centre
	return m


static func _store(cache: Dictionary[String, ArrayMesh], key: String, m: ArrayMesh) -> void:
	if cache.size() >= CACHE_MAX:
		var oldest: String = cache.keys()[0]
		cache.erase(oldest)
		if is_same(cache, _gib_meshes):
			_gib_centres.erase(oldest)
	cache[key] = m


## Merges [name, mesh, segment, slot] sources into one skinned mesh
## (SurfaceTool, native). `shift` moves the vertices, not their rest positions.
static func _merge(srcs: Array[Array], shift: Vector3 = Vector3.ZERO) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	var fmt: int = 0
	for src: Array in srcs:
		var nm: StringName = src[0]
		var sm: Mesh = src[1]
		var seg: int = src[2]
		var slot: int = src[3]
		var p: ArrayMesh = prepared(nm, sm, seg, slot)
		if fmt == 0:
			fmt = p.surface_get_format(0)
			if fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS:
				st.set_skin_weight_count(SurfaceTool.SKIN_8_WEIGHTS)
		st.append_from(p, 0, Transform3D(Basis(), shift))
	return st.commit(null, fmt)


## `mesh` with every vertex's rest position, segment and slot in CUSTOM0 and
## its rest normal in CUSTOM1 (the shader paints wounds and prints in rest
## space). Built once per source mesh, segment and slot, and shared.
static func prepared(name: StringName, mesh: Mesh, seg: int, slot: int) -> ArrayMesh:
	var key: String = "%s|%d|%d" % [name, seg, slot]
	if _prepared.has(key):
		return _prepared[key]
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var rest: PackedVector4Array = PackedVector4Array()
	TriadMeshBaker.append_rest(rest, verts, float(seg + 16 * slot))
	arrays[Mesh.ARRAY_CUSTOM0] = rest.to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_CUSTOM1] = normals.to_byte_array().to_float32_array()
	var flags: int = TriadMeshBaker.FLAGS_CUSTOM
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] is PackedInt32Array else PackedInt32Array()
	if bones.size() == verts.size() * 8:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var out: ArrayMesh = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	_prepared[key] = out
	return out


## A wardrobe mesh by node name (w_<id> intact, w_<id>__<part> a piece), or null.
## A whole body's (w_tp_<id>...) is loaded from its own glTF the first time,
## without touching the legacy wardrobe glTF.
static func wardrobe_mesh(name: StringName) -> Mesh:
	if String(name).begins_with("w_tp_"):
		if not _wardrobe.has(name):
			var base := String(name).get_slice("__", 0)
			_load_body(base.trim_prefix("w_"))
			if not _wardrobe.has(name) and _wardrobe.has(StringName(base)):
				var whole := _wardrobe[StringName(base)] as ArrayMesh
				var piece := TriadGeometry.source_piece(whole, name)
				if piece:
					_wardrobe[name] = piece
		return _wardrobe.get(name)
	_load_wardrobe()
	return _wardrobe.get(name)


const BODY_DIR: String = "res://assets/characters/triad_tripo/%s/%s"
## Whole bodies whose glTF has been read (by mesh id, tp_<id>).
static var _bodies_loaded: Dictionary[String, bool] = {}
## A whole body's textures by mesh id: [base, orm, normal].
static var _body_tex: Dictionary[StringName, Array] = {}
## Outstanding threaded requests owned by this map. Several looks can share
## a texture while it's still loading, before has_cached() becomes true.
static var _body_requests: Dictionary[String, bool] = {}


## Reads the complete bank (or individual parts on older imports). Main thread.
static func _load_body(mesh_id: String) -> void:
	if _bodies_loaded.has(mesh_id):
		return
	_bodies_loaded[mesh_id] = true
	var id: String = mesh_id.trim_prefix("tp_")
	var path: String = BODY_DIR % [id, id + ".gltf"]
	if not ResourceLoader.exists(path):
		push_warning("EnemyBody: no whole body at %s" % path)
		return
	var root: Node = (load(path) as PackedScene).instantiate()
	for mi: Node in root.find_children("*", "MeshInstance3D", true, false):
		_wardrobe[StringName(mi.name)] = (mi as MeshInstance3D).mesh
	root.free()


## The pilot is a separate cuttable mesh fitted from the bomber master.
## Share its three maps in the cache, including on the threaded load path.
static func _body_map_id(mesh_id: StringName) -> StringName:
	return &"tp_gun_bomber" if mesh_id == &"tp_jet_pilot" else mesh_id


## Starts loading a whole body's textures off the main thread (the spawner
## picks a man's look a spawn or two early: TriadMeshBaker.prefetch).
static func request_body_textures(mesh_id: StringName) -> void:
	mesh_id = _body_map_id(mesh_id)
	if _body_tex.has(mesh_id):
		return
	var id: String = String(mesh_id).trim_prefix("tp_")
	for suffix: String in ["_basecolor.png", "_orm.png", "_normal.png"]:
		var path: String = BODY_DIR % [id, id + suffix]
		if _body_requests.has(path):
			continue
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_body_requests[path] = true  # reclaim an in-flight request from the previous map
		elif not ResourceLoader.has_cached(path) and ResourceLoader.load_threaded_request(path) == OK:
			_body_requests[path] = true


## A whole body's textures [base, orm, normal] (loaded once, kept; waits for
## a load request_body_textures started).
static func body_textures(mesh_id: StringName) -> Array:
	mesh_id = _body_map_id(mesh_id)
	if not _body_tex.has(mesh_id):
		var id: String = String(mesh_id).trim_prefix("tp_")
		var out: Array = []
		for suffix: String in ["_basecolor.png", "_orm.png", "_normal.png"]:
			var path: String = BODY_DIR % [id, id + suffix]
			_body_requests.erase(path)
			if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				out.append(ResourceLoader.load_threaded_get(path) as Texture2D)
			else:
				out.append(load(path) as Texture2D)
		_body_tex[mesh_id] = out
	return _body_tex[mesh_id]


## A round can end before the prefetched enemy spawns. Pair the request
## with a get without blocking the new map or stealing a reused texture.
static func _discard_body_request(path: String) -> void:
	while not _body_requests.has(path):
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				ResourceLoader.load_threaded_get(path)
			return
		await (Engine.get_main_loop() as SceneTree).process_frame


## Drops static texture and merged-mesh caches between maps so a 4 GB phone
## doesn't keep every Tripo body from the previous map resident in VRAM.
## Resources still referenced by live enemies in the new scene stay alive via RefCount.
static func clear_caches() -> void:
	_body_tex.clear()
	var old_paths: Array[String] = _body_requests.keys()
	_body_requests.clear()
	for path: String in old_paths:
		_discard_body_request(path)
	_intact.clear()
	_split_cache.clear()
	_gib_meshes.clear()
	_gib_centres.clear()
	_prepared.clear()
	TriadMeshBaker.clear_ready()


## The wardrobe glTF's meshes by node name (loaded once; the scene is freed).
static func _load_wardrobe() -> void:
	if _wardrobe_loaded:
		return
	_wardrobe_loaded = true
	var ps: PackedScene = load(WARDROBE_PATH) as PackedScene
	var root: Node = ps.instantiate()
	for mi: Node in root.find_children("*", "MeshInstance3D", true, false):
		_wardrobe[StringName(mi.name)] = (mi as MeshInstance3D).mesh
	root.free()


static func _legacy_tex(key: StringName) -> Texture2D:
	if not _legacy_tex_cache.has(key):
		_legacy_tex_cache[key] = load(LEGACY_TEX_PATHS[key]) as Texture2D
	return _legacy_tex_cache[key]


# ------------------------------------------------------------------ gun

func drop_gun(velocity: Vector3, popped: bool = false, cfg: SnatchConfig = null) -> RigidBody3D:
	if gun == null:
		return null
	drawn.let_go()
	var xform: Transform3D = gun.global_transform
	var body: SnatchableWeapon = SnatchableWeapon.new()
	body.collision_layer = Ballistics.LAYER_DEBRIS
	body.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_DEBRIS
	var is_blade: bool = SnatchableWeapon.is_melee_id(weapon_id)
	body.mass = 1.4 if is_blade else 3.5
	body.set_meta(&"surface", &"sheet_metal")
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.38, 0.12, 0.04) if is_blade else Vector3(0.75, 0.12, 0.05)
	cs.shape = box
	cs.position = Vector3(0.08, 0.0, 0.0) if is_blade else Vector3(0.12, 0.0, 0.0)
	body.add_child(cs)
	gun.get_parent().remove_child(gun)
	body.add_child(gun)
	gun.transform = Transform3D.IDENTITY
	# Into the level (the enemy's parent), so it outlives the enemy.
	var level: Node = owner_node.get_parent() if owner_node and owner_node.get_parent() else get_tree().root
	level.add_child(body)
	body.global_transform = xform
	body.linear_velocity = velocity
	var spin_max: float = cfg.pop_spin_rad if (popped and cfg) else 4.0
	body.angular_velocity = Vector3(randf_range(-spin_max, spin_max), randf_range(-spin_max * 0.5, spin_max * 0.5),
			randf_range(-spin_max, spin_max))
	body.configure(weapon_id, cfg, popped, false)
	gun = null
	return body


## Replaces the model in the weapon socket (e.g. MG42 Loader taking over the mounted MG42).
func swap_gun(scene: PackedScene) -> void:
	drawn.let_go()
	if gun and is_instance_valid(gun):
		gun.queue_free()
		gun = null
	if scene == null or _gun_socket == null:
		weapon_id = &""
		return
	weapon_id = SnatchableWeapon.id_from_scene_path(scene.resource_path)
	gun = scene.instantiate() as Node3D
	gun.transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)), Vector3.ZERO)
	_gun_socket.add_child(gun)
	GunFlatten.apply(gun)


# ------------------------------------------------------------------ build

func _setup_meshes() -> void:
	var whole: Garment = look.whole_body()
	material = ShaderMaterial.new()
	material.shader = SHADER_TRIPO if whole != null else SHADER
	material.render_priority = RENDER_PRIORITY
	_wound_flow.resize(MAX_WOUNDS)
	material.set_shader_parameter(&"wound_count", 0)
	material.set_shader_parameter(&"severed_mask", 0)
	material.set_shader_parameter(&"rim_color", config.rim_color)
	material.set_shader_parameter(&"rim_strength", config.rim_strength)
	material.set_shader_parameter(&"fill_light", config.fill_light)
	var empty_w: PackedVector4Array = PackedVector4Array()
	empty_w.resize(MAX_WOUNDS)
	material.set_shader_parameter(&"wounds", empty_w)
	if whole:
		# A Tripo man: his own maps; triad_tripo.gdshader skips legacy mask/skin/prints.
		var tex: Array = body_textures(whole.mesh)
		material.set_shader_parameter(&"base_tex", tex[0])
		material.set_shader_parameter(&"orm_tex", tex[1])
		material.set_shader_parameter(&"normal_tex", tex[2])
		look.apply_finish(material)
	else:
		_load_wardrobe()
		material.set_shader_parameter(&"base_tex", _legacy_tex(&"base"))
		material.set_shader_parameter(&"orm_tex", _legacy_tex(&"orm"))
		material.set_shader_parameter(&"normal_tex", _legacy_tex(&"normal"))
		material.set_shader_parameter(&"mask_tex", _legacy_tex(&"mask"))
		material.set_shader_parameter(&"skin_tex", _legacy_tex(&"skin"))
		material.set_shader_parameter(&"prints_tex", _legacy_tex(&"prints"))
		look.apply(material)
	for child: Node in skeleton.get_children():
		var mi: MeshInstance3D = child as MeshInstance3D
		if mi == null:
			continue
		mi.material_override = material
		_meshes[StringName(mi.name)] = mi
		mi.visible = mi.name == "triad" or (mi.name == "vest" and config.plate_carrier and not look.own_vest())
		if mi.name == "vest" and mi.visible:
			mi.mesh = prepared(&"vest", mi.mesh, 0, 0)
	_meshes[&"triad"].mesh = intact_mesh()


func _push_wounds() -> void:
	var w: PackedVector4Array = _wounds.duplicate()
	w.resize(MAX_WOUNDS)
	material.set_shader_parameter(&"wounds", w)
	material.set_shader_parameter(&"wound_flow", _wound_flow)
	material.set_shader_parameter(&"wound_count", _wounds.size())


func _setup_hitboxes() -> void:
	var attachments: Dictionary[StringName, BoneAttachment3D] = {}
	for zone: StringName in ZONES:
		var spec: Array = ZONES[zone]
		var bone: StringName = spec[0]
		var att: BoneAttachment3D = attachments.get(bone)
		if att == null:
			att = BoneAttachment3D.new()
			att.name = "Att_" + String(bone).replace(".", "_")
			att.bone_name = bone
			skeleton.add_child(att)
			attachments[bone] = att
			_attach[bone] = att
		var part: HitboxPart = HitboxPart.new()
		part.name = String(zone)
		part.target = owner_node
		part.collision_layer = Ballistics.LAYER_HITBOX
		part.collision_mask = 0
		part.set_meta(&"zone", zone)
		part.set_meta(&"surface", &"flesh")
		part.set_meta(&"bone", bone)
		part.add_to_group(&"gore_body")
		part.position = spec[3]
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: Shape3D = _zone_shapes.get(zone)
		if shape == null:
			var dims: Vector3 = spec[2]
			var kind: String = spec[1]
			match kind:
				"sphere":
					var sp: SphereShape3D = SphereShape3D.new()
					sp.radius = dims.x
					shape = sp
				"capsule":
					var c: CapsuleShape3D = CapsuleShape3D.new()
					c.radius = dims.x
					c.height = maxf(dims.y, dims.x * 2.0 + 0.01)
					shape = c
				_:
					var b: BoxShape3D = BoxShape3D.new()
					b.size = dims
					shape = b
			_zone_shapes[zone] = shape
		cs.shape = shape
		part.add_child(cs)
		att.add_child(part)
		hitboxes[zone] = part
		_own_shapes.append(part.get_rid())
	if config.plate_carrier:
		# Steel plates in the carrier, front and back (data/surfaces/armor_plate.tres).
		if _plate_shape == null:
			_plate_shape = BoxShape3D.new()
			_plate_shape.size = Vector3(0.26, 0.31, 0.008)
		var att_chest: BoneAttachment3D = attachments[&"chest"]
		for z: float in [0.158, -0.152]:
			var plate: StaticBody3D = StaticBody3D.new()
			plate.name = "Plate" + ("Front" if z > 0 else "Back")
			plate.collision_layer = Ballistics.LAYER_HITBOX
			plate.collision_mask = 0
			plate.set_meta(&"surface", &"armor_plate")
			plate.set_meta(&"dynamic_holes", true)
			plate.set_meta(&"armor", true)
			plate.set_script(preload("res://src/ai/armor_plate.gd"))
			plate.set(&"target", owner_node)
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = _plate_shape
			plate.add_child(cs)
			plate.position = Vector3(0, 0.03, z)
			att_chest.add_child(plate)
			add_plate(plate)


func _setup_gun() -> void:
	_gun_socket = BoneAttachment3D.new()
	_gun_socket.name = "GunSocket"
	_gun_socket.bone_name = &"weapon"
	skeleton.add_child(_gun_socket)
	_attach[&"weapon"] = _gun_socket
	var scene: PackedScene = config.gun_scene
	if config.melee and not config.melee_scenes.is_empty():
		scene = config.melee_scenes[randi() % config.melee_scenes.size()]
	if scene:
		weapon_id = SnatchableWeapon.id_from_scene_path(scene.resource_path)
		gun = scene.instantiate() as Node3D
		# Gun model: +X muzzle, +Y up, +Z its right. Weapon bone: +Y along the barrel, +Z up, +X right.
		gun.transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)), Vector3.ZERO)
		_gun_socket.add_child(gun)
		GunFlatten.apply(gun)


func _setup_animation() -> void:
	if _crossfade == null:
		_crossfade = Curve.new()
		_crossfade.add_point(Vector2.ZERO)
		_crossfade.add_point(Vector2.ONE)
	var ap: AnimationPlayer = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip: StringName in LOOPS:
		if ap.has_animation(clip):
			ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var is_boss: bool = config != null and config.boss != null
	var brute: bool = is_boss and config.boss.style == BossConfig.Style.BRAWLER
	var is_melee: bool = config != null and config.melee
	var is_jet: bool = config != null and config.jet != null and not is_boss and not is_melee
	_has_walk = not brute and not is_melee
	_has_reload = _has_walk and not (is_jet and config.jet.akimbo)
	_has_jet_oneshots = is_jet
	_has_melee_oneshots = is_melee
	_has_boss_oneshots = is_boss
	var stances: Array[StringName] = BOSS_TREE_STANCES if brute else (MELEE_TREE_STANCES if is_melee else GUN_STANCES)
	if is_jet:
		stances = stances.duplicate()
		stances.append_array(JET_STANCES)
	if is_boss and not brute:
		stances = stances.duplicate()
		stances.append(&"kneel_down")
	stance = &"brute_ready" if brute else (&"melee_ready" if is_melee else &"idle")
	var root: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	if _has_walk:
		var walk: AnimationNodeBlendSpace2D = AnimationNodeBlendSpace2D.new()
		walk.sync_mode = AnimationNodeBlendSpace2D.SYNC_MODE_CYCLIC_CONSTANT
		walk.cyclic_length = 1.0
		walk.add_blend_point(_anim(&"walk_f"), Vector2(0, 1), -1, &"walk_f")
		walk.add_blend_point(_anim(&"walk_b"), Vector2(0, -1), -1, &"walk_b")
		walk.add_blend_point(_anim(&"walk_l"), Vector2(1, 0), -1, &"walk_l")
		walk.add_blend_point(_anim(&"walk_r"), Vector2(-1, 0), -1, &"walk_r")
		root.add_node(&"walk", walk)
		root.add_node(&"walk_speed", AnimationNodeTimeScale.new())
		root.connect_node(&"walk_speed", 0, &"walk")
		root.add_node(&"guard", _stance_clip(ap, &"aim"))
		root.add_node(&"step", AnimationNodeBlend2.new())
		root.connect_node(&"step", 0, &"guard")
		root.connect_node(&"step", 1, &"walk_speed")
	var trans: AnimationNodeTransition = AnimationNodeTransition.new()
	trans.xfade_time = 0.3
	# Preserve the original run-to-chop blend. Its torso motion during
	# the opening frames determines which zone takes an interrupt shot.
	if not is_melee:
		trans.xfade_curve = _crossfade
	for s: StringName in stances:
		trans.add_input(String(s))
	root.add_node(&"stance", trans)
	for i: int in stances.size():
		var s: StringName = stances[i]
		if s == &"loco":
			root.connect_node(&"stance", i, &"step")
			continue
		var clip_node: StringName = StringName("clip_" + String(s))
		root.add_node(clip_node, _stance_clip(ap, s))
		var src: StringName = clip_node
		if s == &"run" or s == &"flee" or s == &"crawl" or s == &"melee_run" or s == &"brute_walk" or s == &"brute_run" \
				or s in TIMED_STANCES:
			var ts_name: StringName = &"crawl_speed" if s == &"crawl" else StringName(String(s) + "_speed")
			if s == &"flee":
				ts_name = &"run_speed_flee"
			root.add_node(ts_name, AnimationNodeTimeScale.new())
			root.connect_node(ts_name, 0, clip_node)
			src = ts_name
		root.connect_node(&"stance", i, src)
	var head: StringName = &"stance"
	# Only attach the role's own one-shots so standard gunmen don't evaluate
	# five idle melee/boss one-shot nodes on every skeleton update.
	if _has_melee_oneshots:
		head = _add_timed_oneshot(root, head, &"vault", 0.1, 0.18)
		head = _add_timed_oneshot(root, head, &"chop", 0.06, 0.18)
	if _has_boss_oneshots:
		head = _add_timed_oneshot(root, head, &"pound", 0.1, 0.18)
		head = _add_timed_oneshot(root, head, &"swing", 0.1, 0.18)
		head = _add_timed_oneshot(root, head, &"intro", 0.0, 0.3)
	elif _has_jet_oneshots:
		head = _add_timed_oneshot(root, head, &"jet_land", 0.04, 0.3)
	var react: AnimationNodeOneShot = AnimationNodeOneShot.new()
	react.fadein_time = 0.08
	react.fadeout_time = 0.25
	react.fadein_curve = _crossfade
	react.fadeout_curve = _crossfade
	root.add_node(&"react", react)
	root.add_node(&"clip_stumble", _anim(&"stumble"))
	root.connect_node(&"react", 0, head)
	root.connect_node(&"react", 1, &"clip_stumble")
	head = &"react"
	if _has_reload:
		var reload: AnimationNodeOneShot = AnimationNodeOneShot.new()
		reload.fadein_time = 0.15
		reload.fadeout_time = 0.2
		reload.fadein_curve = _crossfade
		reload.fadeout_curve = _crossfade
		reload.filter_enabled = true
		var sk_path: String = String(_model.get_path_to(skeleton))
		for b: StringName in UPPER_BONES:
			reload.set_filter_path(NodePath(sk_path + ":" + String(b)), true)
		root.add_node(&"reload", reload)
		# Match the gun's existing reload window, including long pump
		# and grenade launcher reloads. The AI still owns its timer.
		var clip := _anim(&"reload")
		clip.use_custom_timeline = true
		clip.timeline_length = maxf(0.5, config.reload_time)
		root.add_node(&"clip_reload", clip)
		root.connect_node(&"reload", 0, head)
		root.connect_node(&"reload", 1, &"clip_reload")
		head = &"reload"
	root.connect_node(&"output", 0, head)
	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	_tree.tree_root = root
	_model.add_child(_tree)
	_tree.root_node = NodePath("..")
	_tree.anim_player = _tree.get_path_to(ap)


func _add_timed_oneshot(root: AnimationNodeBlendTree, prev: StringName, one: StringName, fade_in: float, fade_out: float) -> StringName:
	var os: AnimationNodeOneShot = AnimationNodeOneShot.new()
	os.fadein_time = fade_in
	os.fadeout_time = fade_out
	if one != &"chop":
		os.fadein_curve = _crossfade
		os.fadeout_curve = _crossfade
	root.add_node(one, os)
	var clip_name: StringName = StringName("clip_" + String(one))
	var speed_name: StringName = StringName(String(one) + "_speed")
	root.add_node(clip_name, _anim(one))
	root.add_node(speed_name, AnimationNodeTimeScale.new())
	root.connect_node(speed_name, 0, clip_name)
	root.connect_node(one, 0, prev)
	root.connect_node(one, 1, speed_name)
	return one


func _stance_clip(ap: AnimationPlayer, clip: StringName) -> AnimationNodeAnimation:
	var a := _anim(clip)
	# Men arriving together breathe and scan independently. Derive the
	# phase from their appearance without advancing the encounter RNG.
	if clip in [&"idle", &"aim", &"cover", &"crouch_aim", &"brute_ready", &"jet_hover", &"jet_akimbo"]:
		var phase := float((look.finish_seed >> 8) & 255) / 256.0
		a.use_custom_timeline = true
		a.timeline_length = ap.get_animation(clip).length
		a.loop_mode = Animation.LOOP_LINEAR
		a.start_offset = phase * a.timeline_length
	return a


func _anim(clip: StringName) -> AnimationNodeAnimation:
	var a: AnimationNodeAnimation = AnimationNodeAnimation.new()
	a.animation = clip
	return a


func _ensure_ragdoll() -> void:
	if _sim != null:
		return
	_sim = PhysicalBoneSimulator3D.new()
	_sim.name = "Ragdoll"
	SmoothMotion.off(_sim)  # nothing in it is drawn
	# Finish the whole rig and its collision exceptions off-tree. Jolt
	# then sees each bone once, with the right mask on the first frame.
	for bone: StringName in RAGDOLL:
		var pb: PhysicalBone3D = ragdoll_bone(bone)
		_sim.add_child(pb)
		_bones[bone] = pb
	for pb: PhysicalBone3D in _bones.values():
		# Bodies hit each other and pile up; a man doesn't trip over himself.
		pb.collision_mask |= Ballistics.LAYER_RAGDOLL
		_sim.physical_bones_add_collision_exception(pb.get_rid())
	skeleton.add_child(_sim)
	for bone: StringName in HINGES:
		set_hinge(_bones[bone], _bones[HINGES[bone]], bone.begins_with("shin"))
	for seg: StringName in severed:
		var sp: Array = SEGMENTS[seg]
		for rb: StringName in sp[7]:
			if _bones.has(rb):
				_bones[rb].collision_layer = 0
				_bones[rb].collision_mask = 0
	_sim.active = false


## Knees and elbows, and the bone above each.
const HINGES: Dictionary[StringName, StringName] = {
	&"shin.L": &"thigh.L", &"shin.R": &"thigh.R", &"forearm.L": &"upper_arm.L", &"forearm.R": &"upper_arm.R",
}
## How far a knee and an elbow fold from straight, and how far past straight they give (degrees).
const FOLD: Vector3 = Vector3(142.0, 148.0, 3.0)


## Lets a knee or an elbow bend the way it does, and no further back than
## straight. A joint counts its angle from the pose the ragdoll was made in, and
## against the turn about its axis (until 2026-12-23 the limits had it the other
## way round: dead men's knees stayed locked, or bent forwards).
static func set_hinge(pb: PhysicalBone3D, above: PhysicalBone3D, knee: bool) -> void:
	var down: Vector3 = above.global_basis.y.normalized()
	var own: Basis = pb.global_basis.orthonormalized()
	var cross: Vector3 = down.cross(own.y)
	var bent: float = rad_to_deg(down.angle_to(own.y))
	# The axis it folds about, in the bone's own space: the knee's lies across
	# the shin; the elbow's is read off the bent arm.
	var axis: Vector3 = Vector3.LEFT
	if knee and cross.dot(own * axis) < 0.0:
		bent = -bent
	elif not knee:
		axis = own.inverse() * cross.normalized() if bent > 12.0 else Vector3.RIGHT
	# A new axis only counts for a joint made after it.
	pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
	pb.joint_rotation = Quaternion(Vector3.BACK, axis).get_euler()
	pb.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
	pb.set(&"joint_constraints/angular_limit_enabled", true)
	pb.set(&"joint_constraints/angular_limit_upper", FOLD.z + bent)
	pb.set(&"joint_constraints/angular_limit_lower", bent - (FOLD.x if knee else FOLD.y))


## One body of the ragdoll, with its joint. The operative falls on the same
## set (OperativeFall).
static func ragdoll_bone(bone: StringName) -> PhysicalBone3D:
	var spec: Array = RAGDOLL[bone]
	var radius: float = spec[0]
	var length: float = spec[1]
	var pb: PhysicalBone3D = PhysicalBone3D.new()
	pb.name = "PB_" + String(bone).replace(".", "_")
	pb.set(&"bone_name", String(bone))
	pb.mass = spec[5]
	pb.friction = 0.8
	pb.linear_damp = 0.1
	pb.angular_damp = BONE_DAMP
	pb.collision_layer = Ballistics.LAYER_RAGDOLL
	pb.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
	# Body at the bone's middle, same orientation as the bone (capsule along Y).
	pb.body_offset = Transform3D(Basis(), Vector3(0, length * 0.5, 0))
	pb.joint_offset = Transform3D(Basis(), Vector3(0, -length * 0.5, 0))
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = _ragdoll_shapes.get(bone)
	if cap == null:
		cap = CapsuleShape3D.new()
		cap.radius = radius
		cap.height = maxf(length, radius * 2.0 + 0.01)
		_ragdoll_shapes[bone] = cap
	cs.shape = cap
	pb.add_child(cs)
	var joint: String = spec[2]
	match joint:
		"cone":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.joint_rotation = Vector3(0, 0, PI * 0.5)  # twist axis (X) along the bone
			pb.set(&"joint_constraints/swing_span", spec[3])
			pb.set(&"joint_constraints/twist_span", spec[4])
		"hinge":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
			pb.joint_rotation = Vector3(0, PI * 0.5, 0)  # hinge axis (Z) across the bone
			pb.set(&"joint_constraints/angular_limit_enabled", true)
			pb.set(&"joint_constraints/angular_limit_upper", spec[3])
			pb.set(&"joint_constraints/angular_limit_lower", spec[4])
		_:
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
	return pb
