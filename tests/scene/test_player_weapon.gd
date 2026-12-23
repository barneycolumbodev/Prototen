extends GutTest
## The gun in the real test room, driven through the same input actions as
## the controller (LT = aim, RT = fire, X = reload, L3 = sprint).

var room: TestRoom
var player: Player
var weapon: PlayerWeapon


func before_each() -> void:
	Fx.enabled = false
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	weapon = player.weapon()
	await wait_physics_frames(int(weapon.data.draw_time * 60.0) + 10)


func after_each() -> void:
	for action: StringName in [&"aim", &"fire", &"reload", &"sprint", &"move_forward"]:
		Input.action_release(action)
	Fx.enabled = true
	Engine.time_scale = 1.0


func _pull() -> void:
	Input.action_press(&"fire")
	await wait_physics_frames(2)
	Input.action_release(&"fire")
	await wait_physics_frames(1)


func test_holding_lt_aims_down_sights_and_releasing_returns() -> void:
	var fov: float = player.camera().fov
	Input.action_press(&"aim")
	await wait_seconds(weapon.data.ads_time + 0.15)
	assert_eq(weapon.ads, 1.0, "fully aimed while held")
	assert_almost_eq(player.camera().fov, fov * weapon.data.ads_fov_scale, 0.1)
	assert_lt(weapon.spread, 0.05, "aimed spread is the gun's precision")
	assert_lt(player.look_scale, 1.0, "aimed look is slower")
	Input.action_release(&"aim")
	await wait_seconds(weapon.data.ads_time + 0.15)
	assert_eq(weapon.ads, 0.0, "hold, not toggle")


func test_rt_fires_one_round_and_recoil_recovers() -> void:
	var pitch0: float = player.pitch
	# The peak is read off the spring's own trajectory right after the kick, in
	# 1 ms steps. Sampling it once per rendered frame missed the peak whenever
	# the CI runner dropped a slow frame (CI run 42893461601: 0.71 for 0.94).
	var peak: Array[float] = [0.0]
	var on_shot: Callable = func(_shooter: Node, _origin: Vector3, _dir: Vector3) -> void:
		var probe := Spring.new(weapon.cam_recoil.frequency, weapon.cam_recoil.damping)
		probe.value = weapon.cam_recoil.value
		probe.velocity = weapon.cam_recoil.velocity
		probe.target = weapon.cam_recoil.target
		for i: int in 500:
			peak[0] = maxf(peak[0], probe.step(0.001).x)
	EventBus.shot_fired.connect(on_shot, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	Input.action_press(&"fire")
	for i: int in 20:
		await wait_frames(1)
	Input.action_release(&"fire")
	if EventBus.shot_fired.is_connected(on_shot):
		EventBus.shot_fired.disconnect(on_shot)
	assert_eq(weapon.mechanism.loaded(), 20)
	var expected: float = weapon.data.kick_pitch_deg * (1.0 - weapon.data.kick_permanent)
	assert_between(peak[0], expected * 0.8, expected * 1.2, "camera kicked up by the tuned amount")
	await wait_seconds(1.0)
	assert_lt(absf(weapon.cam_recoil.value.x), 0.05, "spring recovered")
	var kept: float = rad_to_deg(player.pitch - pitch0)
	assert_between(kept, 0.0, weapon.data.kick_pitch_deg * 0.4, "only a little climb stays (moderate recoil)")


func test_rounds_land_where_the_sights_point() -> void:
	var dummy: Enemy = room.shooting_range.targets[0]
	var head: Vector3 = dummy.parts[&"head"].global_position
	var kinds: Array[StringName] = []
	EventBus.target_hit.connect(func(kind: StringName, _h: BallisticHit) -> void: kinds.append(kind))
	Input.action_press(&"aim")
	await wait_seconds(weapon.data.ads_time + 0.1)
	GunplayDemo.aim_at(player, head)
	weapon.cam_recoil.reset()
	await _pull()
	await wait_physics_frames(4)
	assert_true(kinds.has(&"kill") or kinds.has(&"headshot"), "aimed shot at the head is a headshot: %s" % [kinds])
	assert_true(dummy.zone_hits.has(&"head"))


func test_x_reloads_and_the_magazine_refills() -> void:
	for i: int in 3:
		await _pull()
		await wait_seconds(weapon.data.fire_interval)
	assert_eq(weapon.mechanism.loaded(), 18)
	Input.action_press(&"reload")
	await wait_physics_frames(2)
	Input.action_release(&"reload")
	assert_true(weapon.is_reloading())
	await wait_seconds(weapon.data.reload_tactical_time + 0.1)
	assert_eq(weapon.mechanism.loaded(), 21, "tactical: 20 + 1")


func test_firing_out_of_a_sprint_drops_the_sprint_then_shoots() -> void:
	Input.action_press(&"move_forward", 1.0)
	Input.action_press(&"sprint")
	await wait_physics_frames(20)
	assert_true(player.is_sprinting())
	await _pull()
	assert_false(player.is_sprinting(), "trigger ends the sprint")
	await wait_seconds(weapon.data.sprint_to_fire + 0.05)
	assert_eq(weapon.mechanism.loaded(), 20, "the buffered shot fired after the sprint-out delay")


func test_aiming_blocks_sprint() -> void:
	Input.action_press(&"aim")
	Input.action_press(&"move_forward", 1.0)
	Input.action_press(&"sprint")
	await wait_physics_frames(10)
	assert_false(player.is_sprinting())


func test_perfect_reload_flashes_then_double_punch_buffs_only_the_followup() -> void:
	var meter := get_tree().get_first_node_in_group(&"reload_meter") as ActiveReloadView
	var m: GunMechanism = weapon.mechanism
	assert_false(meter.visible)
	m.magazine -= 2
	weapon.script_input(false, false, true)
	await wait_physics_frames(3)
	assert_true(meter.visible)
	m.update(m.reload_duration() * (0.50 - m.reload_progress()), false, false, false, false)
	weapon.script_input(false, false, true)
	await wait_physics_frames(2)
	assert_eq(m.timing, GunMechanism.Timing.PERFECT)
	assert_false(weapon.rig()._rim_meshes.is_empty())
	weapon.script_input(false, true)
	await wait_seconds(0.85)
	assert_false(meter.visible)
	assert_true(weapon.rig()._rim_meshes.is_empty())
	assert_eq(m.overdrive_rounds, m.loaded())
	# A real marker primes the next shot. Fire it into a wall so it can't re-prime.
	var dummy: Enemy = room.shooting_range.targets[0]
	GunplayDemo.aim_at(player, dummy.parts[&"chest"].global_position)
	weapon.cam_recoil.reset()
	weapon.script_input(true, true)
	await wait_physics_frames(10)
	assert_true(m.followup_ready)
	var hits: Array[BallisticHit] = []
	var record: Callable = func(h: BallisticHit) -> void:
		if h.shooter == player and h.weapon == weapon.data:
			hits.append(h)
	EventBus.ballistic_hit.connect(record)
	for scale: float in [1.35, 1.0]:
		hits.clear()
		player.set_view(PI, 0.0)
		weapon.cam_recoil.reset()
		weapon.script_input(true, true)
		await wait_physics_frames(10)
		assert_false(m.followup_ready)
		assert_false(hits.is_empty())
		if not hits.is_empty():
			var hit: BallisticHit = hits[0]
			assert_almost_eq(hit.damage.amount, weapon.data.damage_for(hit.deposited()) * scale, 0.01)
	EventBus.ballistic_hit.disconnect(record)


func test_paired_shots_keep_both_flashes_then_clear() -> void:
	Fx.enabled = true
	Fx.clear()
	var origins: Array[Vector3] = [Vector3(-0.15, 1.5, 0.0), Vector3(0.15, 1.5, 0.0)]
	for p: Vector3 in origins:
		Fx.muzzle_flash(Transform3D(Basis.IDENTITY, p), weapon.data)
	var lit: Array[Vector3] = []
	for flash: MeshInstance3D in Fx._flashes:
		if flash.visible:
			lit.append(flash.global_position)
	assert_eq(lit.size(), 2)
	for p: Vector3 in origins:
		assert_true(lit.has(p), "each barrel has its own flash")
	await wait_seconds(0.15)
	for flash: MeshInstance3D in Fx._flashes:
		assert_false(flash.visible)
		assert_false(flash.is_processing())


func test_camera_motion_off_keeps_recoil_and_never_touches_the_aim() -> void:
	var aim := Vector2(player.yaw, player.pitch)
	var cam: Camera3D = player.camera()
	player.add_shake(1.0)
	player.kick_view(Vector3(-2.0, 3.0, 4.0))
	await wait_frames(3)
	assert_gt(cam.rotation.length(), deg_to_rad(1.0), "the view shakes")
	assert_eq(Vector2(player.yaw, player.pitch), aim, "the aim doesn't")
	Settings.camera_motion = 0
	await wait_frames(1)
	assert_almost_eq(cam.rotation, Vector3.ZERO, Vector3.ONE * 0.0001, "no shake, no kick")
	weapon.cam_recoil.kick(Vector3(5.0, 0.0, 0.0))
	await wait_frames(2)
	assert_almost_eq(rad_to_deg(cam.rotation.x), weapon.cam_recoil.value.x, 0.01, "recoil is gameplay: it stays")
	assert_gt(weapon.cam_recoil.value.x, 0.2)
	Settings.camera_motion = 2


## E5: nothing in the hands is gone, or back, from one frame to the next.
func test_what_leaves_the_hands_drops_out_of_view() -> void:
	var old: ViewmodelRig = weapon.rig()
	var at: float = old.position.y
	weapon.flash_to(1, 1.0)
	assert_true(old.visible, "the gun let go of is still seen")
	await wait_physics_frames(4)
	assert_lt(old.position.y, at, "it falls")
	assert_true(weapon.rig().visible, "the next one is up already")
	await wait_seconds(ViewmodelMotion.FEEL.leave_time + 0.1)
	assert_false(old.visible, "and is gone once it's out of view")
	weapon.select_now(0)
	weapon.select_now(1)
	await wait_physics_frames(3)
	assert_true(weapon.rig().visible, "changed back at once, the gun is in the hand")
	var hand: Node3D = weapon.rig().find_child("support_arm", true, false) as Node3D
	weapon.rig().set_support_hidden(true)
	assert_true(hand.visible, "the free hand comes off the gun")
