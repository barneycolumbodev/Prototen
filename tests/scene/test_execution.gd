extends GutTest
## Executions (docs/design.md §5.10): a man who gives up can still be hit and
## kicked; RB beside him starts a scene that kills him and gives everything
## back; the way it goes follows what the operative has.

const GUNMAN: String = "res://data/enemies/gunman.tres"

## Where the ground for a place's own scene is put up, clear of the room.
const SET_AT: Vector3 = Vector3(0.0, 40.0, 80.0)

var room: TestRoom
var player: Player
## What ExecContext finds in place of a map's own (it looks up the tree).
var layout: Dictionary = {}
var _set: Node3D


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	await wait_physics_frames(10)
	room.shooting_range.clear_targets()
	player.global_position = Vector3(0.0, 0.0, 8.0)
	player.set_view(0.0, 0.0)
	player.reset_camera_smoothing()
	await wait_physics_frames(2)


func after_each() -> void:
	Input.action_release(&"clinch")
	if player and player.weapon():
		player.weapon().end_script_input()
	TimeControl.set_slowmo(1.0)
	TimeControl.set_window(1.0)
	Gore.clear()


func _broken(ahead: float, state: Enemy.State = Enemy.State.SURRENDER) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load(GUNMAN) as EnemyConfig
	e.passive = true
	room.add_child(e)
	e.global_position = player.global_position + Vector3(0.0, 0.0, -ahead)
	e.face(0.0)
	await wait_physics_frames(3)
	e._enter(state)
	await wait_physics_frames(3)
	return e


func _gun(file: String) -> void:
	player.melee_weapon.unequip()
	var w: PlayerWeapon = player.weapon()
	for i: int in w.slots.size():
		if w.slots[i].data.resource_path.get_file().get_basename() == file:
			w.select_now(i)
			return
	fail_test("no gun %s" % file)


func _box(size: Vector3, at: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.collision_layer = Ballistics.LAYER_WORLD
	body.position = at
	_set.add_child(body)


## A floor to stand on, and past the man (1.4 m ahead) what the move is about.
func _build_set(kind: String) -> void:
	_set = Node3D.new()
	room.add_child(_set)
	_set.position = SET_AT
	var end: float = -2.4
	var past: float = 0.0 if kind == "ledge" else 4.0
	_box(Vector3(8.0, 0.4, 6.0 + past), Vector3(0.0, -0.2, end + (6.0 + past) * 0.5 - past))
	match kind:
		"ledge":
			layout = {"markers": [], "water_z": SET_AT.y - 2.1}
		"wall":
			_box(Vector3(6.0, 3.0, 0.4), Vector3(0.0, 1.5, end - 0.2))
		"edge":
			_box(Vector3(1.2, 0.9, 0.8), Vector3(0.0, 0.45, end - 0.4))
		"fire":
			layout = {"markers": [{"kind": "smoke", "p": [SET_AT.x, -(SET_AT.z + end - 0.2), SET_AT.y + 0.6]}]}
	player.global_position = SET_AT


## Puts the active a move is about in the operative.
func _install(prefix: String) -> void:
	for p: PartData in LoadoutStore.LIBRARY.parts:
		if p.is_active() and String(p.id).begins_with(prefix):
			var lo: BodyLoadout = player.loadout.copy()
			for need: String in ActivesDemo.NEEDS.get(String(p.id), []):
				lo.install(LoadoutStore.LIBRARY.find(StringName(need)))
			lo.install(p)
			player.apply_loadout(lo)
			return
	fail_test("no active %s" % prefix)


func test_rb_beside_a_man_who_gave_up_executes_him_and_hands_everything_back() -> void:
	var e: Enemy = await _broken(1.6)
	assert_false(e.is_in_group(&"enemies"), "he's no threat")
	assert_true(e in Enemy.in_reach(get_tree()), "and still there to be hit")
	assert_eq(player._dropkick_target(Vector3.FORWARD), e, "a dropkick finds him")
	assert_eq(player.clinch.prompt, &"execute")
	var mask: int = get_viewport().canvas_cull_mask
	Input.action_press(&"clinch")
	await wait_physics_frames(2)
	Input.action_release(&"clinch")
	var ex: PlayerExecution = player.execution
	assert_true(ex.is_running())
	assert_true(ex.stage.cam.current, "seen from outside")
	assert_false(player.input_enabled)
	await wait_for_signal(ex.finished, 6.0)
	await wait_physics_frames(2)
	assert_false(e.alive)
	assert_true(player.input_enabled)
	assert_true(player.camera().current, "back in his eyes")
	assert_eq(get_viewport().canvas_cull_mask, mask, "the HUD is back")
	assert_almost_eq(Engine.time_scale, 1.0, 0.01)
	assert_null(player.operative.puppet)


func test_with_the_sights_up_rb_takes_him_as_a_shield() -> void:
	var e: Enemy = await _broken(1.2)
	player.weapon().aim_held = true
	player.clinch._press()
	assert_true(e.clinched)
	assert_false(player.execution.is_running())
	player.clinch.cancel()


func test_the_move_follows_what_he_has() -> void:
	var e: Enemy = await _broken(1.5)
	var ex: PlayerExecution = player.execution
	_gun("spas12")
	var c: ExecContext = ExecContext.read(player, e)
	for m: ExecMove in PlayerExecution.moves():
		if m.pillar == ExecMove.Pillar.GUN and m.fits.call(c):
			assert_string_starts_with(m.id, "shotgun")
	player.melee_weapon.equip(load("res://data/weapons/snatched/fire_axe.tres") as MeleeWeaponData)
	c = ExecContext.read(player, e)
	assert_eq(c.blade, &"hatchet")
	var with_axe: int = 0
	for i: int in 20:
		with_axe += int(ex.choose(c).pillar == ExecMove.Pillar.BLADE)
	assert_gt(with_axe, 9, "with an axe in his hand he uses it")
	assert_false(c.parts.has(&"rx9_reflex_overclock"), "slow motion is no way to kill a man")


## Every move, with what it needs, played through frame by frame.
func test_every_move_plays_to_the_end_and_kills() -> void:
	const GUNS: Dictionary[String, String] = {"shotgun": "spas12", "rifle": "aug", "long": "aug", "heavy": "mg42", "mg": "mg42",
		"smg": "mp5", "magnum": "magnum44", "slagger": "slagger", "bolter": "bolter", "amr": "kestrel", "m32": "m32"}
	for m: ExecMove in PlayerExecution.moves():
		var kind: String = String(m.id).get_slice("_", 0)
		player.global_position = Vector3(0.0, 0.0, 8.0)
		player.set_view(0.0, 0.0)
		if kind == "axe" or kind == "cleaver":
			player.melee_weapon.equip(load("res://data/weapons/snatched/%s.tres" % ("fire_axe" if kind == "axe" else "cleaver")) as MeleeWeaponData)
		else:
			_gun(GUNS[kind] if GUNS.has(kind) else "pistol_57")
		var own: bool = m.pillar == ExecMove.Pillar.PLACE or m.pillar == ExecMove.Pillar.PART
		if m.pillar == ExecMove.Pillar.PART:
			_install(kind)
		elif m.pillar == ExecMove.Pillar.PLACE:
			_build_set(kind)
			await wait_physics_frames(2)
		var e: Enemy = await _broken(1.4, Enemy.State.CRAWL if kind == "prone" else Enemy.State.SURRENDER)
		if own:
			var offered: bool = m.fits.call(ExecContext.read(player, e))
			assert_true(offered, "%s is offered there" % m.id)
		if kind == "ledge":
			assert_true(ExecContext.read(player, e).ledge_water, "and the water's seen")
		assert_true(player.execution.begin(e, m.id), m.id)
		var s: CineStage = player.execution.stage
		for i: int in 200:
			if s.done:
				break
			s._process(0.03)
		assert_true(s.done, "%s ends" % m.id)
		assert_false(e.alive, "%s kills" % m.id)
		await wait_physics_frames(2)
		e.queue_free()
		if _set:
			_set.queue_free()
			_set = null
		layout = {}
		Gore.clear()
