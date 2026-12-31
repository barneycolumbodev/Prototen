class_name LastResort
extends Node
## Brings the HK-50 Ravager, and only when you're losing (docs/design.md §8.8l).
## It adds up what the fight is doing to you: how many are on you, how fast
## you're bleeding, what's left of you and of your magazine. Buried for long
## enough, and with the RK-8 ready to take it, the block's worst machine is let
## in out of your sight. One at a time, never next to another machine, and
## rarely: it's the way out, not another problem.

const TICK := 0.25
const CONFIG := "res://data/enemies/hk50_arrival.tres"

signal arrived(robot: Ravager)

var cfg: LastResortConfig
var spawner: RollingSpawner
## Sandbox: it was picked by hand, so it comes without the RK-8 too.
var asked_for := false
## How buried you are now, and for how long (0..1 of `hold_seconds`).
var pressure := 0.0
var buried := 0.0

var _tick := 0.0
var _clock := 0.0
var _rest := 0.0
var _hurt: Array[Vector2] = []
var _last_health := -1.0
var _last_wave := -99


func _init() -> void:
	cfg = load(CONFIG) as LastResortConfig


func begin() -> void:
	_clock = 0.0
	_rest = cfg.first_seconds
	_hurt.clear()
	_last_health = -1.0
	_last_wave = -99
	buried = 0.0
	pressure = 0.0


func _physics_process(delta: float) -> void:
	if not spawner.running or not is_instance_valid(spawner.player) or spawner.player.dead:
		buried = 0.0
		return
	_clock += delta
	_rest -= delta
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	_feel()
	if pressure >= cfg.enough:
		buried = minf(1.0, buried + TICK / cfg.hold_seconds)
	else:
		buried = maxf(0.0, buried - TICK * cfg.drain / cfg.hold_seconds)
	if buried >= 1.0 and may_come():
		_send()


## What this moment weighs.
func _feel() -> void:
	var you := spawner.player
	var most := you.max_health()
	if _last_health >= 0.0 and you.health < _last_health:
		_hurt.append(Vector2(_clock, _last_health - you.health))
	_last_health = you.health
	while not _hurt.is_empty() and _hurt[0].x < _clock - cfg.hurt_seconds:
		_hurt.pop_front()
	var lost := 0.0
	for h: Vector2 in _hurt:
		lost += h.y
	var men := 0
	var blades := 0
	for e: Enemy in spawner.enemies:
		if not is_instance_valid(e) or not e.alive or e.out_of_fight() or e.body.tumbling:
			continue
		var d := e.global_position.distance_to(you.global_position)
		men += int(d < cfg.near_m)
		blades += int(e.melee != null and d < cfg.blade_m)
	for dog: AttackDog in spawner.dogs:
		if is_instance_valid(dog) and dog.alive:
			var d := dog.global_position.distance_to(you.global_position)
			men += int(d < cfg.near_m)
			blades += int(d < cfg.blade_m)
	pressure = cfg.crowd_share * clampf(inverse_lerp(cfg.crowd.x, cfg.crowd.y, float(men)), 0.0, 1.0)
	pressure += cfg.blade_share * mini(blades, 3)
	pressure += cfg.hurt_share * clampf(lost / most / cfg.hurt_whole, 0.0, 1.0)
	pressure += cfg.low_health_share * clampf(1.0 - you.health / most / cfg.low_health, 0.0, 1.0)
	pressure += cfg.dry_share * (1.0 - _magazine(you))
	# With nobody near there's nothing to be got out of.
	if men == 0:
		pressure = 0.0


## Half what's in the gun, half what's left to put in it.
static func _magazine(you: Player) -> float:
	var gun := you.weapon()
	if gun == null or gun.slots.is_empty():
		return 1.0
	var now := gun.slots[gun.current].mechanism
	return 0.5 * float(now.loaded()) / maxf(1.0, float(now.capacity())) + 0.5 * minf(1.0, gun.total_ammo_fraction() * 3.0)


## The key it's meant for: carried, whole and charged.
static func key_ready(you: Player) -> bool:
	var key := you.augments.requisition()
	return key != null and not key.is_running() and key.can_start()


func may_come() -> bool:
	var you := spawner.player
	if _rest > 0.0 or you.piloting or you.move_lock or not you.input_enabled or spawner._hunter_alive():
		return false
	if get_tree().has_group(&"boss") or get_tree().has_group(&"boss_cinematic") or get_tree().has_group(&"hacked_hunters"):
		return false
	if not spawner._navigation_ready() or not (key_ready(you) or asked_for):
		return false
	var run := spawner as SurvivalDirector
	return run == null or (run.in_wave and run.wave >= cfg.first_wave and run.wave - _last_wave >= cfg.waves_apart)


func _send() -> void:
	var i := spawner.pick_spawn(true, true)
	if i < 0:
		return  # nowhere out of sight: again in a moment
	bring(spawner.spawn_points[i])


## Lets it in at `at`. The rest is its own idea.
func bring(at: Vector3) -> Ravager:
	buried = 0.0
	_rest = cfg.rest_seconds
	var run := spawner as SurvivalDirector
	if run:
		_last_wave = run.wave
	spawner._spawn_role(HunterKiller.RAVAGER_ROLE, at)
	var robot := spawner.hunter as Ravager
	robot.alone_left = cfg.alone_seconds
	RadioDirector.queue_line(&"ravager_in", RadioDirector.Priority.BOSS)
	Sfx.play_at(&"hk50_roar", at + Vector3.UP * 2.0, 6.0, 0.02)
	arrived.emit(robot)
	return robot
