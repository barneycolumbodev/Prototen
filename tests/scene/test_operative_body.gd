extends GutTest
## Gameplay uses the same avatar, skin and sockets across both camera paths.

var player: Player
var avatar: OperativeBody


func before_each() -> void:
	player = (load("res://src/player/player.tscn") as PackedScene).instantiate() as Player
	add_child_autofree(player)
	player.input_enabled = false
	player.camera().make_current()
	avatar = player.operative
	await wait_process_frames(2)


func test_look_down_camera_swap_and_return_keep_the_painted_suit() -> void:
	assert_false(avatar.visible, "no pose or rendering cost looking level")
	player.set_view(0.0, deg_to_rad(-85.0))
	await wait_process_frames(2)
	assert_true(avatar.visible)
	var suit: MeshInstance3D = avatar.appearance.part_mesh("operative")
	var helm: MeshInstance3D = avatar.appearance.part_mesh("operative_helmet")
	var eye_mesh: ArrayMesh = suit.mesh as ArrayMesh
	var imported: Mesh = suit.get_meta(&"first_person_mesh")
	assert_eq(eye_mesh, imported)
	assert_eq(player.camera().cull_mask & helm.layers, 0)
	var paint: BodyColors = BodyColors.new()
	paint.set_color(&"torso", Color.FIREBRICK)
	player.set_colors(paint)
	var finish: Material = suit.get_surface_override_material(0)
	assert_not_null(finish)
	var observer: Camera3D = Camera3D.new()
	add_child_autofree(observer)
	observer.make_current()
	await wait_process_frames(2)
	assert_true(avatar.external)
	assert_false(player.camera().visible, "one pair of arms")
	assert_ne(observer.cull_mask & helm.layers, 0)
	assert_gt((suit.mesh as ArrayMesh).surface_get_array_index_len(0), eye_mesh.surface_get_array_index_len(0))
	assert_eq(suit.get_surface_override_material(0), finish)
	assert_gt(avatar.appearance.get_node(^"HeldWeapon").get_child_count(), 0)
	player.camera().make_current()
	await wait_process_frames(2)
	assert_false(avatar.external)
	assert_true(player.camera().visible)
	assert_eq(suit.mesh, eye_mesh)
	assert_eq(suit.get_surface_override_material(0), finish)
	assert_eq(avatar.appearance.get_node(^"HeldWeapon").get_child_count(), 0)


func test_new_loadout_refits_the_live_body_while_culled() -> void:
	var lo: BodyLoadout = BodyLoadout.new()
	lo.install(LoadoutStore.LIBRARY.find(&"cs1_carapace"))
	lo.install(LoadoutStore.LIBRARY.find(&"hs5_heat_sinks"))
	player.apply_loadout(lo)
	await wait_process_frames(2)
	assert_has(avatar.appearance.mounted_ids, &"hs5_heat_sinks")
	assert_does_not_have(avatar.appearance.mounted_ids, &"gx4_gauss_arm")
	assert_eq(avatar.appearance.loadout, player.loadout)


func test_holster_remembers_the_last_pistol_when_survival_slots_shift() -> void:
	player.set_view(0.0, deg_to_rad(-85.0))
	var w: PlayerWeapon = player.weapon()
	w.set_guns([preload("res://data/weapons/mp5.tres"), preload("res://data/weapons/glock22.tres"),
			preload("res://data/weapons/magnum44.tres"), preload("res://data/weapons/slagger.tres"),
			preload("res://data/weapons/mg42.tres")], true)
	w.select_now(2)
	w.select_now(4)
	w.drop_gun(0)
	await wait_process_frames(2)
	var carrier: CarrierHolster = avatar.appearance.carrier
	var magnum: Node3D = carrier.find_child("gun_magnum44", true, false) as Node3D
	var shell: Node3D = carrier.find_child("shell_magnum44", true, false) as Node3D
	assert_true(magnum.is_visible_in_tree())
	assert_true(shell.is_visible_in_tree())
	w.select_now(1)
	await wait_process_frames(2)
	assert_false(magnum.visible, "no second copy of a drawn sidearm")
	assert_true(shell.visible)
