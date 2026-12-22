extends GutTest
## No gun, arm or active may be cut by a wall (docs/design.md §5.7e): each one
## is put in the player's hands and everything under the camera is checked.
## A new gun or active is covered by this test without being added to it.

var player: Player


func before_each() -> void:
	player = (load("res://src/player/player.tscn") as PackedScene).instantiate() as Player
	add_child_autofree(player)
	player.invulnerable = true
	await wait_physics_frames(3)


func _check(what: String) -> void:
	var left: PackedStringArray = FirstPersonDepth.uncovered(player.camera())
	assert_eq(left.size(), 0, "%s would be cut by a wall:\n%s" % [what, "\n".join(left)])


func test_every_gun_the_knife_and_the_kick() -> void:
	var w: PlayerWeapon = player.weapon()
	for i: int in w.slots.size():
		w.select_now(i)
		await wait_physics_frames(3)
		assert_gt(w.rig().find_children("*", "MeshInstance3D", true, false).size(), 0)
		_check(w.slots[i].data.display_name)
	# New suit colours swap the materials.
	var paint: BodyColors = BodyColors.new()
	paint.set_color(&"hands", Color.RED)
	player.set_colors(paint)
	await wait_physics_frames(2)
	_check("repainted")


func test_snatched_guns_and_melee_weapons() -> void:
	for id: StringName in PlayerSnatch.FIREARM_VM_PATHS:
		var models: PackedStringArray = [PlayerSnatch.FIREARM_GUN_PATHS[id], PlayerSnatch.FIREARM_ARMS_PATHS[id]]
		player.weapon().equip_snatched(id, load(PlayerSnatch.FIREARM_DATA_PATHS[id]) as WeaponData, models,
				load(PlayerSnatch.FIREARM_VM_PATHS[id]) as ViewmodelConfig)
		await wait_physics_frames(3)
		_check(String(id))
	for id: StringName in PlayerSnatch.MELEE_DATA_PATHS:
		player.melee_weapon.equip(load(PlayerSnatch.MELEE_DATA_PATHS[id]) as MeleeWeaponData)
		await wait_physics_frames(3)
		_check(String(id))


func test_every_active() -> void:
	for file: String in ResourceLoader.list_directory("res://data/body/parts"):
		var data: ActivePartData = load("res://data/body/parts/" + file) as ActivePartData
		if data == null:
			continue
		var lo: BodyLoadout = player.loadout.copy()
		lo.install(data)
		player.apply_loadout(lo)
		await wait_physics_frames(3)
		assert_not_null(player.augments.find(data.id), String(data.id))
		_check(String(data.id))
