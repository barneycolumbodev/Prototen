class_name CarrierHolster
extends Node3D
## GS-2 chest carrier. The reduced copies of the actual guns share one
## texture set and never keep a first-person rig resident. Each sits in
## the chest's rest space, in a shell fitted around its trigger and barrel.
## See raw_assets/characters/operative/carrier.py.

const MODEL_PATH: String = "res://assets/characters/operative/carrier.gltf"

var _model: Node3D
var _shell: MeshInstance3D
var _pistol: MeshInstance3D
var _source: WeaponData


## Attach once. BodyAppearance paints the harness through the same region
## map channels as the suit. The weapons retain their factory finishes.
func setup(appearance: BodyAppearance) -> void:
	name = "CarrierHolster"
	var rig: Skeleton3D = appearance.skeleton
	transform = rig.get_bone_global_rest(rig.find_bone(&"chest")).affine_inverse()
	appearance._socket(&"chest").add_child(self)
	_model = (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
	add_child(_model)
	for child: Node in _model.get_children():
		var mesh: MeshInstance3D = child as MeshInstance3D
		mesh.visible = mesh.name == &"harness" or mesh.name == &"shell_standard"
	_shell = _model.get_node(^"shell_standard") as MeshInstance3D
	refit(appearance.loadout)


## The extra plates lift the mounting face off the underlying weave.
func refit(loadout: BodyLoadout) -> void:
	var lift: float = 0.0
	if loadout:
		if loadout.has_part(&"rp2_ram_plating"):
			lift = 0.032
		elif loadout.has_part(&"ct7_trauma_plating") or loadout.has_part(&"ab1_ablative_shell"):
			lift = 0.021
		elif loadout.has_part(&"nw4_nanoweave"):
			lift = 0.014
	_model.position.z = lift


## Use the same owned sidearm that the Clinch will draw. A stolen weapon
## temporarily takes the hands, never this slot. Survival copies WeaponData
## for finite ammo, so identify the pistol by the slot's original resource.
func sync_weapon(weapon: PlayerWeapon) -> void:
	var slot: int = weapon.sidearm_slot() if weapon else -1
	var source: WeaponData = weapon.slots[slot].source_data if slot >= 0 else null
	if source != _source:
		_source = source
		if _pistol:
			_pistol.hide()
		var key: String = source.resource_path.get_file().get_basename() if source else ""
		_pistol = _model.get_node_or_null(NodePath("gun_" + key)) as MeshInstance3D
		_shell.hide()
		_shell = _model.get_node_or_null(NodePath("shell_" + key)) as MeshInstance3D
		if not _shell:
			_shell = _model.get_node(^"shell_standard") as MeshInstance3D
		_shell.show()
	if _pistol:
		var carried: bool = slot != weapon.current or weapon.is_stowed_away() \
				or weapon.is_snatched_active() or weapon.is_melee_stowed()
		if _pistol.visible != carried:
			_pistol.visible = carried
