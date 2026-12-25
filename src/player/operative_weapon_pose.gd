class_name OperativeWeaponPose
extends RefCounted
## External view only. The gun glTF is +X muzzle, +Y up, +Z right. The
## operative faces +Z, his left is +X. All IK is in skeleton space.

const GUN_FRAME := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)


class Arm:
	var clavicle: int
	var upper: int
	var lower: int
	var hand: int
	var fingers: int
	var side: float
	var humerus: float
	var radius: float
	var relaxed: Array[Quaternion] = []

	func _init(sk: Skeleton3D, suffix: String, sign_x: float) -> void:
		side = sign_x
		clavicle = sk.find_bone("clavicle." + suffix)
		upper = sk.find_bone("upper_arm." + suffix)
		lower = sk.find_bone("forearm." + suffix)
		hand = sk.find_bone("hand." + suffix)
		fingers = sk.find_bone("fingers." + suffix)
		humerus = sk.get_bone_rest(lower).origin.length()
		radius = sk.get_bone_rest(hand).origin.length()
		for bone: int in [clavicle, upper, lower, hand, fingers]:
			relaxed.append(sk.get_bone_pose_rotation(bone))

	func relax(sk: Skeleton3D) -> void:
		sk.set_bone_pose_rotation(clavicle, relaxed[0])
		sk.set_bone_pose_rotation(upper, relaxed[1])
		sk.set_bone_pose_rotation(lower, relaxed[2])
		sk.set_bone_pose_rotation(hand, relaxed[3])
		sk.set_bone_pose_rotation(fingers, relaxed[4])

	func shoulder(sk: Skeleton3D, forward: float) -> Vector3:
		sk.set_bone_pose_rotation(clavicle, Quaternion(Vector3.UP, -side * forward) * relaxed[0])
		return sk.get_bone_global_pose(upper).origin

	## Slide the whole gun back into reach before solving either elbow.
	func correction(origin: Vector3, wrist: Vector3) -> Vector3:
		var offset := wrist - origin
		return offset.limit_length(humerus + radius - 0.014) - offset

	## Bone +Y runs down each limb, +Z faces the biceps. Build a common
	## hinge for both bones so roll can't accumulate across successive frames.
	func reach(sk: Skeleton3D, origin: Vector3, grip: Transform3D, down: Vector3) -> void:
		var offset := grip.origin - origin
		var axis := offset.normalized() if offset.length_squared() > 0.00001 else Vector3.BACK
		var d := clampf(offset.length(), absf(humerus - radius) + 0.001, humerus + radius - 0.001)
		var along := (humerus * humerus + d * d - radius * radius) / (2.0 * d)
		var pole := (down + Vector3.RIGHT * (side * 0.54)).slide(axis)
		# A melee swing can cross the usual elbow line.
		if pole.length_squared() < 0.00001:
			pole = (Vector3.RIGHT * side).slide(axis)
		pole = pole.normalized()
		var elbow := axis * along + pole * sqrt(maxf(0.0, humerus * humerus - along * along))
		var hinge := pole.cross(axis).normalized()
		var arm := elbow.normalized()
		var fore := (axis * d - elbow).normalized()
		var upper_basis := Basis(hinge, arm, hinge.cross(arm))
		# Split pronation between wrist and forearm, keeping the elbow plates outside.
		var wrist_axis := (-side * grip.basis.z).slide(fore)
		var twist := hinge.lerp(wrist_axis, 0.45).normalized()
		var lower_basis := Basis(twist, fore, twist.cross(fore))
		var parent := sk.get_bone_global_pose(clavicle).basis
		sk.set_bone_pose_rotation(upper, (parent.transposed() * upper_basis).get_rotation_quaternion())
		sk.set_bone_pose_rotation(lower, (upper_basis.transposed() * lower_basis).get_rotation_quaternion())
		sk.set_bone_pose_rotation(hand, (lower_basis.transposed() * grip.basis).get_rotation_quaternion())
		sk.set_bone_pose_rotation(fingers, Quaternion(Vector3.RIGHT, -1.39))


## Body cloak also covers weapon models equipped after shroud activation.
var cloak: Material
var _sk: Skeleton3D
var _right: Arm
var _left: Arm
var _layer: int
var _gun: Node3D
var _source: Node3D
var _offhand: Node3D
var _blade: MeshInstance3D
var _parts: Dictionary[MeshInstance3D, MeshInstance3D] = {}
var _firing: Transform3D
var _support: Transform3D
var _length: float


func setup(appearance: BodyAppearance, external_layer: int) -> void:
	_sk = appearance.skeleton
	_layer = external_layer
	_right = Arm.new(_sk, "R", -1.0)
	_left = Arm.new(_sk, "L", 1.0)
	_gun = Node3D.new()
	_gun.name = "HeldWeapon"
	appearance.add_child(_gun)


## Release all shared resources when the external view ends so the
## viewmodel cache can still evict a gun after a few weapon switches.
func clear() -> void:
	if _parts.is_empty() and not _blade:
		return
	for part: Node in _gun.get_children():
		part.free()
	_parts.clear()
	_source = null
	_offhand = null
	_blade = null
	_right.relax(_sk)
	_left.relax(_sk)


## For a scene (docs/design.md §5.9): what he's holding, for the puppet to
## carry. Null with empty hands.
func hold(player: Player) -> Puppet.Held:
	var h: Puppet.Held = Puppet.Held.new()
	h.node = _gun
	var melee: PlayerMeleeWeapon = player.melee_weapon
	if melee and melee.is_active() and melee._rig:
		_take_blade(melee)
		var box: AABB = _blade.get_aabb()
		h.grip = _firing
		h.support = _grip(Vector3(0.0, box.position.y * 0.55 if box.position.y < -0.2 else 0.12, 0.0), 1.0, 0.0)
		h.muzzle = Vector3(box.end.x, lerpf(box.position.y, box.end.y, 0.86), 0.0)
		return h
	if not _take_gun(player):
		return null
	h.grip = _firing
	h.support = _support
	h.muzzle = player.weapon().data.muzzle_point
	return h


func update(player: Player, _delta: float) -> void:
	var aim := Basis(Vector3.RIGHT, -clampf(player.pitch, -1.02, 1.08)) * GUN_FRAME
	if player.melee_weapon and player.melee_weapon.is_active():
		_melee(player.melee_weapon, aim)
		return
	if not _take_gun(player):
		return
	sync()
	var weapon := player.weapon()
	var rig := weapon.rig()
	var paired: bool = _offhand != null
	_place_gun(player, weapon, rig, aim, paired)


## Copies the gun in his hands onto the body. False with none.
func _take_gun(player: Player) -> bool:
	var weapon := player.weapon()
	if not weapon or weapon.is_stowed_away() or weapon.is_melee_stowed() \
			or (weapon.slots.is_empty() and not weapon.is_snatched_active()):
		clear()
		return false
	var rig := weapon.rig()
	if not rig or not rig.is_loaded():
		clear()
		return false
	# ViewmodelRig tracks the active glTFs even with scoped or hidden arms.
	# During a rapid change its first child can still be a queued old gun.
	var source := rig._model_nodes[0] as Node3D
	var paired: bool = rig.offhand and rig.offhand.visible and rig.offhand.is_loaded()
	if source != _source or paired != (_offhand != null):
		clear()
		_source = source
		_length = 0.39
		_mount(source, _gun)
		if paired:
			_offhand = Node3D.new()
			_offhand.name = "Offhand"
			_gun.add_child(_offhand)
			_mount(rig.offhand._model_nodes[0] as Node3D, _offhand)
		_fit(source.scene_file_path.get_file().get_basename(), rig.config, weapon.data.sidearm)
	return true


## The slide, the lever, the magazine: the copy moves as the gun does.
func sync() -> void:
	for mesh: MeshInstance3D in _parts:
		if not is_instance_valid(mesh):
			continue
		var part := _parts[mesh]
		part.visible = mesh.visible or mesh.name == &"stock"
		if part.transform != mesh.transform:
			part.transform = mesh.transform
		if part.mesh != mesh.mesh:
			part.mesh = mesh.mesh  # another head on the string
		var material := cloak if cloak else mesh.material_override
		if part.material_override != material:
			part.material_override = material


func _place_gun(player: Player, weapon: PlayerWeapon, rig: ViewmodelRig, aim: Basis, paired: bool) -> void:
	var ads := weapon.ads_visual()
	var pistol := weapon.data.sidearm
	var right := _right.shoulder(_sk, (0.32 if pistol else 0.12) + 0.12 * ads)
	var left := _left.shoulder(_sk, 0.33 + 0.13 * ads)
	var pose := _placement(weapon, aim, ads, pistol)
	pose.origin += (right + left) * 0.5
	var front := rig.reload_motion.hand * _support.translated(rig.pump_position())
	var collar: bool = player.clinch and player.clinch.hand_out()
	if paired or collar:
		pose.origin += aim.z * 0.12
	pose.origin += _right.correction(right, pose * _firing.origin)
	if not paired and not collar:
		pose.origin += _left.correction(left, pose * front.origin)
	_gun.transform = pose
	_right.reach(_sk, right, pose * _firing, -aim.y)
	var support := pose * front
	if paired:
		var other := pose.translated(-aim.z * 0.33)
		other.origin += _left.correction(left, other * front.origin)
		_offhand.transform = pose.inverse() * other
		support = other * front
	elif collar:
		var target := _sk.to_local(player.camera().to_global(player.clinch._hand_now))
		support.origin = target - support.basis.y * 0.07
	_left.reach(_sk, left, support, -aim.y)


## Stolen blades have a single low-detail world mesh. The animated first
## person rig merges the blade with its hand, so use only its wrist motion.
func _melee(melee: PlayerMeleeWeapon, aim: Basis) -> void:
	var rig := melee._rig
	if not rig or not rig.visible:
		clear()
		return
	_take_blade(melee)
	# The FP blade's cutting edge is +X and its handle points along -Z.
	var view := Basis(aim.z, aim.y, -aim.x)
	var axes := view * rig.basis
	var shoulder := _right.shoulder(_sk, 0.22)
	var wrist := shoulder + view * (rig.position + Vector3(-0.18, 0.14, 0.0))
	wrist += _right.correction(shoulder, wrist)
	var basis := Basis(axes.x, -axes.z, axes.y)
	_gun.transform = Transform3D(basis, wrist - basis * _firing.origin)
	_right.reach(_sk, shoulder, _gun.transform * _firing, -aim.y)


func _take_blade(melee: PlayerMeleeWeapon) -> void:
	if _source != melee._rig:
		clear()
		_source = melee._rig
		var model := (load(melee.data.world_scene_path) as PackedScene).instantiate()
		_blade = model.get_child(0) as MeshInstance3D
		_blade.layers = _layer
		_gun.add_child(model)
		_firing = _grip(Vector3.ZERO, -1.0, 0.0)
	if _blade.material_override != cloak:
		_blade.material_override = cloak


## Shoulder the stock, extend a sidearm. The same springs that animate the
## gun at the eye give it stride, sprint carry, recoil and a reload cant.
func _placement(weapon: PlayerWeapon, aim: Basis, ads: float, pistol: bool) -> Transform3D:
	var motion := weapon.motion
	var ready := maxf(ads, 1.0 - smoothstep(0.2, 0.5, weapon.mechanism.since_shot()))
	var distance := lerpf(0.58, 0.696, ready) if pistol else _length
	var up := lerpf(-0.035, 0.15, ready) if pistol else lerpf(0.015, 0.10, ready)
	var across := lerpf(0.055, 0.035, ready) if pistol else lerpf(0.135, 0.104, ready)
	var rot := motion.aim_rotation_deg() * 0.65 + motion.gait_rot + motion.recoil_rot.value * 0.65
	rot.z += motion.flip_amount() * weapon.data.vm_flip_deg * 0.58 - 9.0 * (1.0 - ready)
	var offset := motion.recoil_pos.value + motion.bob + motion.gait_pos + motion.land.value + motion.pose_pos.value * 0.7
	var grip := Vector3(distance, up, across) + _firing.origin + Vector3(-offset.z, offset.y, offset.x)
	var basis := aim * Basis.from_euler(rot * (PI / 180.0))
	return Transform3D(basis, aim * grip - basis * _firing.origin)


## Gun glTFs consist of rigid pieces in weapon space. Share their mesh
## buffers and materials, including the live glow and magazine shaders.
func _mount(source: Node3D, root: Node3D) -> void:
	for node: Node in source.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not mesh or not mesh.mesh or mesh.name in [&"reticle", &"holo"]:
			continue
		var part := MeshInstance3D.new()
		part.name = mesh.name
		part.mesh = mesh.mesh
		part.layers = _layer
		# The AUG's magazine contains its rounds and the Saiga's its shell tapes.
		var parent := mesh.get_parent() as MeshInstance3D
		if parent and _parts.has(parent):
			_parts[parent].add_child(part)
		else:
			root.add_child(part)
		_parts[mesh] = part
		if mesh.name == &"body" or mesh.name == &"stock":
			_length = maxf(_length, -mesh.get_aabb().position.x + 0.032)


## Grip centres measured on the arm builders in raw_assets/characters/fp_arms*.
## A sidearm is cupped in both hands. The support palm rolls up under a
## handguard or stays upright around a foregrip.
func _fit(model: String, config: ViewmodelConfig, pistol: bool) -> void:
	var back := Vector3(-0.067, -0.085, 0.0)
	var front := config.support_grip
	var cradle := false
	match model:
		"mp40":
			back.y -= 0.012
		"m14p":
			back.y -= 0.022
		"governor":
			back = Vector3(-0.055, -0.043, 0.0)
			cradle = true
		"bolter":
			back = Vector3(-0.075, -0.15, 0.0)
			cradle = true
		"spas12", "remington870_fp":
			back = Vector3(-0.05, -0.107, 0.0)
			cradle = true
		"uzi_fp":
			cradle = true
		"ironstave":
			# The drawing hand on the string, the bow out in the other.
			_firing = _grip(Vector3(-0.175, 0.0, 0.0), -1.0, 0.0)
			_support = _grip(Vector3(-0.022, -0.08, 0.0), 1.0, 0.1)
			return
		"hati":
			back.x = -0.056  # its support hand has a grip of its own
		"saiga12k", "fenrir", "kestrel", "type56_fp":
			back.x = -0.056
			cradle = true
	if pistol and _offhand:
		front = back
	_firing = _grip(back + config.firing_hand_offset, -1.0, 0.17 if pistol else 0.50)
	_support = _grip(front + config.support_hand_offset, 1.0, 0.19, cradle)


## Hand +Y points from wrist to knuckles, +Z out through the back plate.
static func _grip(center: Vector3, side: float, tilt: float, cradle: bool = false) -> Transform3D:
	var basis := Basis(Vector3.UP * side, Vector3.RIGHT, Vector3.FORWARD * side)
	basis = Basis.from_euler(Vector3(0.0, -side * 0.33, tilt)) * basis
	if cradle:
		var knuckles := Vector3(0.59, 0.15, 0.79).normalized()
		var thumb := knuckles.cross(Vector3.DOWN).normalized()
		basis = Basis(thumb, knuckles, thumb.cross(knuckles))
	return Transform3D(basis, center - basis.y * 0.064 + basis.z * 0.033)
