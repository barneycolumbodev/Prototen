extends GutTest
## Shell types in a tube gun (GunMechanism, the Mossberg 500): a swap tips every
## old shell out and loads the new ones one at a time, a trigger pull shoots
## what's in it, and no shell is made or lost.

const BUCK: int = 0
const SLUG: int = 1
const DB: int = 2

var data: WeaponData
var gun: GunMechanism
var events: Array[StringName] = []


func before_each() -> void:
	data = (load("res://data/weapons/mossberg500.tres") as WeaponData).duplicate() as WeaponData
	gun = GunMechanism.new(data)
	events.clear()
	_run(data.draw_time + 0.05)


func _step(pull: bool = false, reload: bool = false) -> void:
	events.append_array(gun.update(1.0 / 60.0, pull, pull, reload, false))


func _run(seconds: float) -> void:
	for i: int in ceili(seconds * 60.0):
		_step()


func _swap_to(load_index: int) -> void:
	gun.load_ammo = load_index
	gun.request_swap()
	_step()


func test_a_swap_tips_the_old_shells_out_and_loads_the_new() -> void:
	_swap_to(SLUG)
	_run(data.reload_open_time + 0.05)
	assert_has(events, GunMechanism.EV_TUBE_EMPTIED)
	assert_eq(gun.tipped_out, 7)
	assert_eq(gun.ejected_ammo, BUCK)
	assert_eq(gun.loaded(), 0)
	_run(data.round_load_time * 7.0 + data.reload_close_time + 0.1)
	assert_eq(gun.state, GunMechanism.State.READY)
	assert_eq(events.count(GunMechanism.EV_ROUND_IN), 7, "a shell at a time")
	assert_eq(gun.chamber_ammo, SLUG)
	assert_eq(gun.mag_ammo, SLUG)
	assert_false(gun.needs_swap())
	_step(true)
	assert_eq(gun.fired_ammo, SLUG)


func test_a_trigger_pull_shoots_what_is_in_it() -> void:
	_swap_to(SLUG)
	_step(true)
	_run(data.reload_close_time + 0.05)
	assert_has(events, GunMechanism.EV_FIRE, "before they're out: the old load")
	assert_eq(gun.fired_ammo, BUCK)
	assert_does_not_have(events, GunMechanism.EV_TUBE_EMPTIED)
	assert_eq(gun.loaded(), 6)
	events.clear()
	_run(data.fire_interval)
	_swap_to(DB)
	_run(data.reload_open_time + data.round_load_time * 2.0 + 0.05)
	_step(true)
	_run(data.reload_close_time + 0.05)
	assert_has(events, GunMechanism.EV_FIRE, "two in: it shuts and shoots one")
	assert_eq(gun.fired_ammo, DB)
	assert_eq(gun.loaded(), 1)


func test_changing_your_mind_halfway_starts_over_and_counts_every_shell() -> void:
	data.infinite_reserve = false
	gun.reserve = 20
	_swap_to(SLUG)
	_run(data.reload_open_time + data.round_load_time * 3.0 + 0.05)
	assert_eq(gun.loaded(), 3)
	_swap_to(DB)
	_run(data.round_load_time * 7.0 + data.reload_close_time + 0.2)
	assert_eq(gun.mag_ammo, DB)
	assert_eq(gun.chamber_ammo, DB)
	assert_eq(gun.loaded(), 7)
	assert_eq(gun.loaded() + gun.reserve, 27, "none made, none lost")
