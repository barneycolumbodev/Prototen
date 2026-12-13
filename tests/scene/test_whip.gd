extends GutTest
## Exercise exactly the same solver and hit dispatch at each render cadence.
## A non-destructive hitbox lets us reuse the same room for all 54 sweeps.

var room: TestRoom
var player: Player
var whip: Whip
var _hits: int


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	var lo: BodyLoadout = player.loadout.copy()
	lo.install(LoadoutStore.LIBRARY.find(&"mw7_monofilament_whip"))
	player.apply_loadout(lo)
	whip = player.augments.find(&"mw7_monofilament_whip") as Whip
	whip.set_process(false)
	await wait_physics_frames(4)
	player.set_view(0.0, 0.0)


func after_each() -> void:
	for action: StringName in [&"aim", &"fire", &"look_right"]:
		Input.action_release(action)
	TimeControl.reset()


func on_part_hit(_part: HitboxPart, _hit: BallisticHit) -> void:
	_hits += 1


func _box(body: StaticBody3D, pos: Vector3, dims: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = dims
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	room.add_child(body)
	body.global_position = pos


func _tick(frames: int, fps: int = 60) -> void:
	for i: int in frames:
		whip._process(1.0 / fps)
		TimeControl.reset()


func test_ordinary_and_close_contact_from_both_sides_at_every_mark() -> void:
	var run: SurvivalConfig = load("res://data/run/survival.tres") as SurvivalConfig
	var item: RunItem = run.item_by_id(&"mw7_monofilament_whip")
	var target := HitboxPart.new()
	target.target = self
	target.collision_layer = Ballistics.LAYER_HITBOX
	var eye: Vector3 = player.camera().global_position
	_box(target, eye, Vector3(0.38, 0.5, 0.24))
	for mark: int in [1, 2, 3]:
		whip.cfg = item.active_at(mark) as WhipData
		for distance: float in [1.25, 3.0, whip.cfg.length * 0.85]:
			target.global_position = eye + Vector3.FORWARD * distance
			await wait_physics_frames(2)
			for fps: int in [30, 40, 60]:
				whip.toggle()
				_tick(fps, fps)
				assert_eq(whip.cuts, 0)
				for side: int in 2:
					_hits = 0
					whip.script_lash()
					_tick(ceili(fps * 0.5), fps)
					assert_eq(_hits, 1, "Mk %d, %.2f m, %d fps, side %d" % [mark, distance, fps, side])
					assert_lte(whip.tension(), 1.001)
				whip.interrupt()
				_tick(fps / 3, fps)


func test_cover_and_distance_block_contact_even_during_takeover() -> void:
	var target := HitboxPart.new()
	target.target = self
	target.collision_layer = Ballistics.LAYER_HITBOX
	var eye: Vector3 = player.camera().global_position
	_box(target, eye + Vector3.FORWARD * 8, Vector3(0.5, 0.7, 0.24))
	await wait_physics_frames(2)
	whip.toggle()
	_tick(75)
	_hits = 0
	whip.script_lash()
	_tick(32)
	assert_eq(_hits, 0)
	target.global_position = eye + Vector3.FORWARD * 3
	_box(StaticBody3D.new(), eye + Vector3.FORWARD * 2, Vector3(5, 3, 0.08))
	await wait_physics_frames(2)
	whip.script_directional_lash(Vector2.UP)
	_tick(6)
	whip.set_script_steering(Vector2.RIGHT)
	_tick(5)
	assert_true(whip.controller.manual)
	_tick(25)
	assert_eq(_hits, 0, "solid cover")
	whip.interrupt()
	assert_false(player.look_frozen)
	assert_true(player.hand_free(&"right", self))
