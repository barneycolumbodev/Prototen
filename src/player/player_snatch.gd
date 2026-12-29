class_name PlayerSnatch
extends Node
## The Snatch mechanic (RB on airborne / pinned enemy weapons; docs/design.md §5.7d).
##
## When an enemy is hit the right way (Collar Check / failed clinch, arm/hand
## shot, heavy flinch/stagger, interrupted Hatchet Man chop, R3 strike, dropkick
## / slide launch, or close-range kill), their weapon pops spinning into the air.
## Pressing RB near a spinning weapon prioritizes Snatch over Clinch: the GS-2's
## prosthetic hand whips it out of midair into immediate use.
## - Firearms (Type 56, Saiga-12K, Uzi, .44 Magnum, M32A1): always start with a
##   single full magazine (0 reserve, no reload), never added to the weapon wheel,
##   and auto-discarded when dry or manually tossed on Y / weapon-wheel / chain-snatch.
## - Melee weapons (Fire Axe, Chinese Cleaver): full first-person RT weapons with
##   light combos, Elder Scrolls hold-release power attacks, embed + LT wrench/rip
##   finishers, and LT+RT throwing.

signal snatched(weapon_id: StringName, display_name: String)
signal discarded(weapon_id: StringName)

const WORLD_SCENES: Dictionary[StringName, String] = {
	&"type56": "res://assets/weapons/enemy/type56.gltf",
	&"saiga12k": "res://assets/weapons/enemy/saiga12k.gltf",
	&"smg": "res://assets/weapons/enemy/smg.gltf",
	&"magnum44": "res://assets/weapons/enemy/magnum44.gltf",
	&"m32": "res://assets/weapons/enemy/m32.gltf",
	&"hatchet": "res://assets/weapons/enemy/hatchet.gltf",
	&"cleaver": "res://assets/weapons/enemy/cleaver.gltf",
}

const MELEE_DATA_PATHS: Dictionary[StringName, String] = {
	&"hatchet": "res://data/weapons/snatched/fire_axe.tres",
	&"cleaver": "res://data/weapons/snatched/cleaver.tres",
}

const FIREARM_DATA_PATHS: Dictionary[StringName, String] = {
	&"type56": "res://data/weapons/snatched/type56.tres",
	&"saiga12k": "res://data/weapons/saiga12k.tres",
	&"smg": "res://data/weapons/snatched/uzi.tres",
	&"magnum44": "res://data/weapons/magnum44.tres",
	&"m32": "res://data/weapons/m32.tres",
}

const FIREARM_GUN_PATHS: Dictionary[StringName, String] = {
	&"type56": "res://assets/weapons/snatched/type56_fp.gltf",
	&"saiga12k": "res://assets/weapons/saiga12k/saiga12k.gltf",
	&"smg": "res://assets/weapons/snatched/uzi_fp.gltf",
	&"magnum44": "res://assets/weapons/magnum44/magnum44.gltf",
	&"m32": "res://assets/weapons/m32/m32.gltf",
}

const FIREARM_ARMS_PATHS: Dictionary[StringName, String] = {
	&"type56": "res://assets/characters/fp_arms_saiga/fp_arms_saiga.gltf",
	&"saiga12k": "res://assets/characters/fp_arms_saiga/fp_arms_saiga.gltf",
	&"smg": "res://assets/characters/fp_arms_mp5/fp_arms_mp5.gltf",
	&"magnum44": "res://assets/characters/fp_arms/fp_arms.gltf",
	&"m32": "res://assets/characters/fp_arms_mg42/fp_arms_mg42.gltf",
}

const FIREARM_VM_PATHS: Dictionary[StringName, String] = {
	&"type56": "res://data/player/viewmodel_type56.tres",
	&"saiga12k": "res://data/player/viewmodel_saiga.tres",
	&"smg": "res://data/player/viewmodel_uzi.tres",
	&"magnum44": "res://data/player/viewmodel_magnum44.tres",
	&"m32": "res://data/player/viewmodel_m32.tres",
}

const FIREARM_SHORT_DRAW: Dictionary[StringName, bool] = {
	&"saiga12k": true,
	&"magnum44": true,
	&"m32": true,
}

var player: Player
var cfg: SnatchConfig = preload("res://data/player/snatch_default.tres")
## Best airborne / pinned weapon in snatch reach right now (read by CombatHud).
var prompt_weapon: SnatchableWeapon
## Counters for tests, demos, and weapon-chaining telemetry.
var snatches: int = 0
var chains: int = 0
var last_snatched_id: StringName = &""

var _active_id: StringName = &""
var _firearm_cache: Dictionary[StringName, WeaponData] = {}
var _melee_cache: Dictionary[StringName, MeleeWeaponData] = {}
var _vm_cache: Dictionary[StringName, ViewmodelConfig] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	player = get_parent() as Player
	if player and player.snatch_config:
		cfg = player.snatch_config


func _physics_process(_delta: float) -> void:
	if player == null or player.dead or not player.input_enabled:
		prompt_weapon = null
		return
	if player.clinch and (player.clinch.is_holding() or player.clinch.phase == PlayerClinch.Phase.STRUGGLE):
		prompt_weapon = null
		return
	if player.melee_weapon and (player.melee_weapon.is_embedded() or player.melee_weapon.is_wrenching()):
		prompt_weapon = null
		return
	prompt_weapon = target()


func has_target() -> bool:
	return prompt_weapon != null and is_instance_valid(prompt_weapon) and prompt_weapon.snatchable


func active_id() -> StringName:
	return _active_id


func has_snatched_weapon() -> bool:
	var w: PlayerWeapon = player.weapon() if player else null
	var m: PlayerMeleeWeapon = player.melee_weapon if player else null
	return (w != null and w.is_snatched_active()) or (m != null and m.is_active())


## Finds the best snatchable airborne or wall-pinned weapon in reach and view cone.
func target() -> SnatchableWeapon:
	if player == null or not get_tree().has_group(&"snatchable_weapons") or player.camera() == null:
		return null
	var cam: Camera3D = player.camera()
	var eye: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_basis.z
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var best: SnatchableWeapon = null
	var best_score: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"snatchable_weapons"):
		var sw: SnatchableWeapon = n as SnatchableWeapon
		if sw == null or not is_instance_valid(sw) or not sw.snatchable:
			continue
		if not is_supported(sw.weapon_id):
			continue
		var to: Vector3 = sw.global_position - eye
		var dist: float = to.length()
		var max_r: float = cfg.snatch_aim_reach if not sw.pinned else minf(cfg.snatch_reach, 3.2)
		if dist > max_r:
			continue
		var ang: float = rad_to_deg(fwd.angle_to(to / maxf(dist, 0.01)))
		if dist > cfg.snatch_reach and ang > 18.0:
			continue
		if ang > cfg.snatch_cone_deg and not (dist <= cfg.snatch_close_range and ang < 82.0):
			continue
		# Prefer airborne weapons slightly over wall-pinned ones and closer/centred weapons first.
		var score: float = ang + dist * 11.0 + (14.0 if sw.pinned else 0.0)
		if score < best_score:
			var q := PhysicsRayQueryParameters3D.create(eye, sw.global_position, Ballistics.LAYER_WORLD)
			if not space.intersect_ray(q).is_empty():
				continue
			best_score = score
			best = sw
	return best


static func is_supported(id: StringName) -> bool:
	return MELEE_DATA_PATHS.has(id) or FIREARM_DATA_PATHS.has(id)


## Attempts to snatch the current target weapon out of midair. Returns true if caught.
func try_snatch(forced: SnatchableWeapon = null) -> bool:
	if player == null or player.dead:
		return false
	if player.melee_weapon and (player.melee_weapon.is_embedded() or player.melee_weapon.is_wrenching()):
		return false
	var sw: SnatchableWeapon = forced if forced != null else target()
	if sw == null or not is_instance_valid(sw) or not sw.snatchable:
		return false
	var id: StringName = sw.weapon_id
	if not is_supported(id):
		return false

	# Catching a popped weapon commits both hands to the new weapon.
	# Release the guard before drawing so the gun doesn't stay stowed.
	var left: Node = player.hands.get(&"left")
	if left is ActivePart and (left as ActivePart).data.id == &"bw6_fan_shield":
		for arm: Node in player.hands.values():
			if arm is ActivePart:
				(arm as ActivePart).interrupt()

	var chaining: bool = has_snatched_weapon()
	if chaining:
		# Rapid badass chain: toss the previous snatched weapon aside as we grab the new one!
		_spawn_discard_debris(_active_id)
		if player.melee_weapon and player.melee_weapon.is_active():
			player.melee_weapon.unequip()
		chains += 1

	if sw.popped and not sw.pinned:
		for node: Node in get_tree().get_nodes_in_group(&"squads"):
			var squad: Squad = node as Squad
			if squad:
				squad.witness_callout(&"snatch_disarm", sw.global_position, null, 1)
	sw.capture_to_hand(player.camera(), cfg.catch_fly_time)
	prompt_weapon = null
	snatches += 1
	last_snatched_id = id
	_active_id = id

	# Equip either as a true FP melee weapon or a single-magazine snatched firearm.
	var w: PlayerWeapon = player.weapon()
	var label: String = SnatchableWeapon.label_for(id)
	if MELEE_DATA_PATHS.has(id):
		var md: MeleeWeaponData = _get_melee_data(id)
		if w:
			if w.is_snatched_active():
				w.clear_snatched_silent()
			w.set_melee_stowed(true)
		if player.melee_weapon:
			player.melee_weapon.equip(md)
		label = md.display_name
	else:
		if player.melee_weapon and player.melee_weapon.is_active():
			player.melee_weapon.unequip()
		if w:
			w.set_melee_stowed(false, cfg.catch_draw_boost, false)
			var wd: WeaponData = _get_firearm_data(id)
			var models: PackedStringArray = PackedStringArray([FIREARM_GUN_PATHS[id], FIREARM_ARMS_PATHS[id]])
			var vm: ViewmodelConfig = _get_vm_config(id)
			w.equip_snatched(id, wd, models, vm, cfg.catch_draw_boost)
			label = wd.display_name

	# Tactile badass catch feedback: metallic latch, hitstop, camera snap, rumble!
	Sfx.play_ui(&"snatch_catch", 1.5, 0.08)
	if chaining:
		Sfx.play_ui(&"snatch_toss", -4.0, 0.1)
	player.kick_view(cfg.catch_kick_deg * (1.25 if chaining else 1.0))
	TimeControl.hitstop(cfg.catch_hitstop.x, cfg.catch_hitstop.y)
	_rumble(cfg.catch_rumble)
	snatched.emit(id, label)
	EventBus.weapon_snatched.emit(id, label)
	return true


## Scripted test / demo helper to snatch a specific weapon (or best airborne target).
func script_snatch(forced: SnatchableWeapon = null) -> bool:
	return try_snatch(forced)


## Called by PlayerMeleeWeapon right after a melee weapon is hurled away (LT + RT).
func on_melee_thrown() -> void:
	var old_id: StringName = _active_id
	_active_id = &""
	var w: PlayerWeapon = player.weapon() if player else null
	if w:
		w.set_melee_stowed(false, cfg.return_draw_boost, true)
	if old_id != &"":
		discarded.emit(old_id)


## Discards whatever snatched firearm or melee weapon is currently held, tossing
## a physical prop aside and snapping rapidly back to the player's owned gun.
func discard_active(fling_prop: bool = true, restore_gun: bool = true) -> void:
	if not has_snatched_weapon():
		return
	var old_id: StringName = _active_id
	_active_id = &""
	if fling_prop and old_id != &"":
		_spawn_discard_debris(old_id)
		Sfx.play_ui(&"snatch_toss", -2.0, 0.1)
	if player.melee_weapon and player.melee_weapon.is_active():
		player.melee_weapon.unequip()
	var w: PlayerWeapon = player.weapon() if player else null
	if w:
		if w.is_snatched_active():
			if restore_gun:
				w.discard_snatched(cfg.return_draw_boost)
			else:
				w.clear_snatched_silent()
		else:
			w.set_melee_stowed(false, cfg.return_draw_boost, restore_gun)
	if old_id != &"":
		discarded.emit(old_id)


func _spawn_discard_debris(id: StringName) -> void:
	if player == null or player.camera() == null:
		return
	var path: String = WORLD_SCENES.get(id, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		return
	var cam: Camera3D = player.camera()
	var sw: SnatchableWeapon = SnatchableWeapon.new()
	sw.collision_layer = Ballistics.LAYER_DEBRIS
	sw.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_DEBRIS
	sw.mass = 1.4 if SnatchableWeapon.is_melee_id(id) else 3.4
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.38, 0.12, 0.04) if SnatchableWeapon.is_melee_id(id) else Vector3(0.72, 0.12, 0.05)
	cs.shape = box
	sw.add_child(cs)
	var mesh_root: Node3D = ps.instantiate() as Node3D
	sw.add_child(mesh_root)
	var level: Node = player.get_parent() if player.get_parent() else get_tree().root
	level.add_child(sw)
	var fwd: Vector3 = -cam.global_basis.z
	var side: Vector3 = -cam.global_basis.x
	sw.global_transform = _held_transform(mesh_root, cam)
	sw.linear_velocity = (fwd * 0.55 + side * 0.65 + Vector3.UP * 0.35).normalized() * cfg.discard_throw_speed + player.velocity * 0.5
	sw.angular_velocity = Vector3(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-8.0, 8.0), _rng.randf_range(-9.0, 9.0))
	# Empty / tossed weapons are NOT snatchable again.
	sw.configure(&"", cfg, false, false)


## The tossed prop starts where the hand had it, so it's one weapon to the eye.
func _held_transform(mesh_root: Node3D, cam: Camera3D) -> Transform3D:
	var w: PlayerWeapon = player.weapon()
	if w and w.is_snatched_active():
		return w.rig().global_transform.orthonormalized()
	if player.melee_weapon and player.melee_weapon.is_active():
		var meshes: Array[Node] = mesh_root.find_children("*", "MeshInstance3D", true, false)
		if mesh_root is MeshInstance3D:
			meshes.push_front(mesh_root)
		if not meshes.is_empty():
			var box: AABB = (meshes[0] as MeshInstance3D).get_aabb()
			return player.melee_weapon.held_model_transform(Vector3(box.end.x, box.end.y, 0.0))
	var b: Basis = cam.global_basis
	return Transform3D(b * Basis(Vector3.UP, PI * 0.5), cam.global_position - b.z * 0.42 - b.x * 0.12 - b.y * 0.18)


func _get_firearm_data(id: StringName) -> WeaponData:
	if _firearm_cache.has(id):
		return _firearm_cache[id]
	var src: WeaponData = load(FIREARM_DATA_PATHS[id]) as WeaponData
	var copy: WeaponData = src.duplicate() as WeaponData
	copy.infinite_reserve = false
	copy.reserve_ammo = 0
	copy.closed_bolt = false
	if FIREARM_SHORT_DRAW.get(id, false):
		copy.draw_time = minf(copy.draw_time, 0.25)
	_firearm_cache[id] = copy
	return copy


func _get_vm_config(id: StringName) -> ViewmodelConfig:
	if _vm_cache.has(id):
		return _vm_cache[id]
	var vm: ViewmodelConfig = load(FIREARM_VM_PATHS[id]) as ViewmodelConfig
	_vm_cache[id] = vm
	return vm


func _get_melee_data(id: StringName) -> MeleeWeaponData:
	if _melee_cache.has(id):
		return _melee_cache[id]
	var md: MeleeWeaponData = load(MELEE_DATA_PATHS[id]) as MeleeWeaponData
	_melee_cache[id] = md
	return md


func _rumble(r: Vector3) -> void:
	Rumble.pulse(r, Rumble.Rank.HIT)
