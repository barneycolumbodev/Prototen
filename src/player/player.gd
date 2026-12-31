class_name Player
extends CharacterBody3D
## First-person controller: controller look with shaped sticks and
## full-tilt acceleration; walk, sprint (L3), crouch (hold B), jump (A).
## Movement tech (M1b): B while sprinting slides (keeps momentum, A out of it
## hops); airborne against a wall at your side while pushing forward
## wall-runs (A jumps off); A at a ledge up to 2.2 m mantles onto it.
## Tuning lives in data/player/movement_default.tres.

@export var movement: MovementConfig = preload("res://data/player/movement_default.tres")
@export var dropkick_config: DropkickConfig = preload("res://data/player/dropkick_default.tres")
@export var clinch_config: ClinchConfig = preload("res://data/player/clinch_default.tres")
@export var execution_config: ExecutionConfig = preload("res://data/player/execution_default.tres")
@export var snatch_config: SnatchConfig = preload("res://data/player/snatch_default.tres")
@export var body_config: PlayerBodyConfig = preload("res://data/player/body_default.tres")
## Installed parts (docs/design.md §3). The loadout screen replaces this in M2.
@export var loadout: BodyLoadout = load("res://data/body/loadout_default.tres") as BodyLoadout
## The body as numbers: frame + parts (stats, mass, power, heat).
var body: BodyModel
## The visible suit. Bare controller tests omit the weapon rig and avatar.
var operative: OperativeBody
## Active parts on LB/RB/D-pad up.
var augments: Augments
## R3 strike.
var melee: PlayerMelee
## RB grab (docs/design.md §5.7c, docs/clinch-plan.md).
var clinch: PlayerClinch
## RB on a man who's given up (docs/design.md §5.10).
var execution: PlayerExecution
## RB midair weapon catch & chaining (docs/design.md §5.7d).
var snatch: PlayerSnatch
## True first-person melee weapon controller (Fire Axe & Chinese Cleaver, RT/LT).
var melee_weapon: PlayerMeleeWeapon
## First-person legs & boots for the midair dropkick (null in bare tests without a camera).
var dropkick_view: DropkickViewmodel
## Turned off while a benchmark or cutscene drives the camera.
@export var input_enabled: bool = true:
	set(enabled):
		if input_enabled and not enabled:
			_end_hunter()
		input_enabled = enabled
## The Hunter owns the view and input. The hidden node still follows it so
## callers with a cached Player (AI, audio) can track the right location.
var piloting: HunterKiller
var _link_origin: Vector3
var _link_layer: int
var _link_mask: int
var _link_mode: Node.ProcessMode
var _link_visible: bool
var _link_overlays: Array[CanvasLayer] = []
## The weapon wheel is open: the right stick picks a gun instead of looking.
var look_blocked: bool = false
## An active part has the right stick (the whip with LT held): the view holds still.
var look_frozen: bool = false
## Which running part has each hand (&"right", &"left"). The gun needs both
## hands, so it's put away while either is taken.
var hands: Dictionary[StringName, Node] = {}
## Running parts that take hits before the body does (the fan shield):
## func(hit: BallisticHit, amount: float) -> float, the damage left.
var hit_interceptors: Array[Callable] = []
## Melee blows go through these first: f(attacker: Node, amount: float,
## direction: Vector3) -> float (direction: the way the blow travels).
var melee_interceptors: Array[Callable] = []
## Speed multiplier from running parts (the shield slows you).
var aug_move_scale: float = 1.0
## Suit and hardware colours (the loadout screen's Colours page).
var colors: BodyColors
signal colors_changed
signal cloak_changed(material: Material)

signal landed(fall_speed: float)
signal dropkicked
signal damaged(amount: float, from_dir: Vector3)
## Health came back (heal()).
signal healed(amount: float)
signal died
signal respawned

var health: float = 200.0
## Temporary wave overshield (Survival Emergency Armor Plates, Plan 2026 W2.4).
var overshield: float = 0.0
## Set true during Survival between-wave intermission so partial heal & Med-Patch persist.
var regen_paused: bool = false
## The bare suit's damage per kJ (PlayerBodyConfig): melee damage is given for it.
const BASE_DAMAGE_PER_KJ: float = 7.0
var dead: bool = false
## Off in tests and benchmarks.
var invulnerable: bool = false
## 0..1, rises with near misses (HUD and camera react).
var suppression: float = 0.0
var spawn_point: Vector3 = Vector3.ZERO
var _since_hit: float = 99.0
var _dead_time: float = 0.0

## Set by the weapon each frame: aiming scales FOV, look speed and move speed.
var fov_scale: float = 1.0
var look_scale: float = 1.0
var move_scale: float = 1.0
## Degrees added to the field of view (time dilation widens it a touch).
var fov_add_deg: float = 0.0
## A shot's field-of-view punch (degrees; the arm cannon), and an extra zoom
## from an active part's own aiming (1 = none).
var fov_punch_deg: float = 0.0
## A gun's shot punch (WeaponData.shot_fov_punch_deg): eases back on its own.
var shot_fov_punch: float = 0.0
## Shake, blows, landings and recoil on the view, under one ceiling (docs/design.md §5.3b).
var view: ViewMotion = ViewMotion.new(preload("res://data/player/view_motion.tres"))
var fov_extra_scale: float = 1.0
## The Clinch's pull-in (degrees, negative zooms in); it eases back on its own.
var fov_clinch_deg: float = 0.0
## The upper body under the look (the Clinch's throw: the shoulders coiling
## and the lunge after him): head pitch, yaw and roll (radians) and a shift
## (m, local: right, up, back) on top of the aim. Aiming itself (yaw, pitch)
## doesn't move; whoever sets it sets it back to zero.
var body_motion_rot: Vector3 = Vector3.ZERO
var body_motion_pos: Vector3 = Vector3.ZERO
## Holding a man (the Clinch): sprint, crouch, jump and slide are the
## Clinch's while this is on, and `move_lock` holds the feet still.
var move_lock: bool = false
## An HK-50 Ravager has the operative by the throat (docs/design.md §8.8l): off
## the ground, `move_lock` on, but the gun and the RK-8 still work.
var seized_by: Node3D = null
## Extra slide-hit reach (m): the Clinch's slide-surf rides a man in front.
var slide_reach_bonus: float = 0.0
## Set by the weapon: carrying a heavy gun cuts sprint speed and jump height.
var sprint_scale: float = 1.0
var jump_scale: float = 1.0
## While true (aiming) a sprint can't start.
var sprint_blocked: bool = false
## While true (trigger held) full tilt doesn't start a sprint by itself.
var auto_sprint_blocked: bool = false
## Look speed in degrees per second: x = turning right, y = looking up.
var look_velocity: Vector2 = Vector2.ZERO
## Aim assist (set up by the level; null = off).
var aim_assist: AimAssist

const PITCH_LIMIT: float = deg_to_rad(88.0)

var yaw: float = 0.0
var pitch: float = 0.0

enum MoveState { NORMAL, SLIDE, WALLRUN, MANTLE, DROPKICK }
enum DropkickPhase { NONE, KICK, REBOUND, RECOVER }
var move_state: MoveState = MoveState.NORMAL
## +1 = the wall is on the right, -1 = left (while wall-running).
var wall_side: float = 0.0
var _wall_normal: Vector3 = Vector3.ZERO
var _last_wall_normal: Vector3 = Vector3.ZERO
var _wall_time: float = 0.0
var _wall_cd: float = 0.0
var _slide_cd: float = 0.0
var _mantle_from: Vector3
var _mantle_to: Vector3
var _mantle_t: float = 0.0
var _roll: float = 0.0
## Enemies already shoved during this slide (each only once).
var _slide_hit: Array[Node] = []

## Midair dropkick state (docs/design.md §5.7b).
var _dk_phase: DropkickPhase = DropkickPhase.NONE
var _dk_time: float = 0.0
var _dk_phase_time: float = 0.0
var _dk_dir: Vector3 = Vector3.FORWARD
var _dk_roll_sign: float = 1.0
var _dk_cd: float = 0.0
var _dk_used: bool = false
var _air_time: float = 0.0
var _dk_hit: Array[Node] = []
var _dk_tuck: float = 0.0
var _dk_dive: float = 0.0
var _dk_draw_started: bool = false
var _dk_slowmo_delay: float = -1.0
var _dk_eye_blend: float = 0.0
## Kickback belongs to the flight, so holstering or reloading cannot reset it.
var kickback_used: bool = false
var _move_stick: Vector2 = Vector2.ZERO
## A Clinch Launch or Kickback dive still has the dropkick in it.
var _dk_source: StringName = &"dropkick"
## The slow beat after the hit-stop: real seconds and world scale (the
## dropkick's own values, or the Clinch's).
var _dk_slowmo_time: float = 0.0
var _dk_slowmo_scale: float = 1.0
## The air stance's gravity (× movement gravity) and its apex hang: within
## `_dk_hang_speed` m/s of the top, × `_dk_hang_scale` more (the Launch's arc).
var _dk_air_gravity: float = 0.68
var _dk_hang_speed: float = 0.0
var _dk_hang_scale: float = 1.0

var _dash_vel: Vector3 = Vector3.ZERO
var _dash_left: float = 0.0
var _dash_on_hit: Callable = Callable()
var _dash_struck: Array[Node] = []

var _tilt_time: float = 0.0
var _return_stick: Vector2
var _return_left: float
var _return_time: float
var _sprinting: bool = false
var _crouching: bool = false
var _crouch_on: bool = false
var _crouch_blend: float = 0.0
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _capsule: CapsuleShape3D
var _capsule_height: float = -1.0
var _wall_ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, Ballistics.LAYER_WORLD)
var _last_yaw: float = 0.0
## Camera offset that eases out after stepping up or down a curb (m).
var _step_offset: float = 0.0
var _full_tilt_time: float = 0.0
var _last_pitch: float = 0.0
## Where the body was at the last two physics ticks: the camera is drawn
## between them (MovementConfig.camera_interpolation).
var _tick_prev: Vector3 = Vector3.ZERO
var _tick_now: Vector3 = Vector3.ZERO
## Camera offset this frame from interpolation (m, world; tests read it).
var camera_lag: Vector3 = Vector3.ZERO
## B pressed in the air: slide on touchdown if fast enough.
var _slide_buffer: float = 0.0
var _jump_held: bool = false
var _land_spring: Spring
var _move_fov: float = 0.0
var _strafe_roll: float = 0.0
## The stride's and the landing's turn of the head, and the gun's recoil (degrees, as `view`).
var _gait_deg: Vector3 = Vector3.ZERO
var _recoil_deg: Vector3 = Vector3.ZERO
## Wall-run entry: velocity swings onto the wall over a moment.
var _wall_entry_left: float = 0.0
var _wall_entry_speed: float = 0.0
var _mantle_exit_speed: float = 0.0
## Footfalls, the head riding the stride, weight shift (Gait, 2026-11-17).
var gait: Gait
## 0..1 how far the sights are up (set by the weapon): the stride shows less.
var view_steady: float = 0.0
## Footstep bank for what's underfoot (step_concrete, step_metal...).
var _floor_step: StringName = &"step_concrete"
var _floor_collider_id: int = 0

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _collision: CollisionShape3D = $CollisionShape3D


var _vector_dash: bool = false
var recharge_scale: float = 1.0


func _on_killed(victim: Node, info: DamageInfo) -> void:
	if dead or piloting or not body or body.stat(&"kill_heal") <= 0.0:
		return
	if not (victim is Enemy or victim is AttackDog or victim is HunterKiller) or (info and info.source and info.source != self):
		return
	var close: bool = info != null and info.type in [DamageInfo.Type.BLADE, DamageInfo.Type.BLUNT]
	if clinch and (clinch.victim == victim or clinch.dog == victim):
		close = true
	heal(body.stat(&"kill_heal") * (1.5 if close else 1.0))
	for part: ActivePart in augments.all_actives():
		part.advance_cooldown(1.0)


func _harvest_motion(distance: float, delta: float) -> void:
	recharge_scale = 1.0
	var rate: float = body.stat(&"kinetic_power")
	if dead or rate <= 0.0:
		return
	if distance > 8.0 * delta:
		recharge_scale = 1.35
	if is_sprinting() or is_sliding() or is_wallrunning() or is_dropkicking():
		body.power_j = minf(body.power_j + distance * rate, body.stat(&"power_capacity_j"))


func _ready() -> void:
	add_to_group(&"player")
	EventBus.killed.connect(_on_killed)
	died.connect(_end_hunter)
	add_to_group(&"suppressible")
	set_meta(&"surface", &"flesh")
	set_meta(&"stops_rounds", true)
	# The default loadout is replaced by the one saved from the loadout screen;
	# either way the player edits a copy, never the resource on disk.
	if loadout.resource_path == LoadoutStore.DEFAULT_PATH:
		loadout = LoadoutStore.load_saved(loadout)
	else:
		loadout = loadout.copy()
	body = BodyModel.new(body_config, loadout)
	colors = LoadoutStore.load_colors()
	health = max_health()
	collision_layer = Ballistics.LAYER_PLAYER
	# Corpses and moving hitboxes don't block; living enemies do (their capsules).
	collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_ENEMY | Ballistics.LAYER_CLIP
	_capsule = (_collision.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	_collision.shape = _capsule
	yaw = rotation.y
	pitch = _head.rotation.x
	_camera.make_current()
	FirstPersonDepth.watch(_camera)
	augments = Augments.new()
	augments.name = "Augments"
	add_child(augments)
	melee = PlayerMelee.new()
	melee.name = "Melee"
	add_child(melee)
	clinch = PlayerClinch.new()
	clinch.name = "Clinch"
	clinch.cfg = clinch_config
	add_child(clinch)
	execution = PlayerExecution.new()
	execution.name = "Execution"
	execution.cfg = execution_config
	add_child(execution)
	snatch = PlayerSnatch.new()
	snatch.name = "Snatch"
	snatch.cfg = snatch_config
	add_child(snatch)
	melee_weapon = PlayerMeleeWeapon.new()
	melee_weapon.name = "MeleeWeapon"
	add_child(melee_weapon)
	_make_dropkick_view.call_deferred()
	# Snap down curbs and stairs instead of flying off them; constant speed on slopes.
	floor_snap_length = movement.step_height + 0.05
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(46.0)
	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()
	_repaint.call_deferred()
	_land_spring = Spring.new(movement.land_spring_hz, movement.land_spring_damping)
	gait = Gait.new(movement)
	_tick_prev = global_position
	_tick_now = global_position
	if weapon():
		operative = OperativeBody.new()
		operative.name = "Operative"
		add_child(operative)


func _make_dropkick_view() -> void:
	if dropkick_config and _camera:
		dropkick_view = DropkickViewmodel.make(self, dropkick_config)
		add_child(dropkick_view)


## New colours from the loadout screen: repaint the arms and part models.
func set_colors(c: BodyColors) -> void:
	colors = c
	_repaint()
	colors_changed.emit()


func _repaint() -> void:
	if is_inside_tree():
		get_tree().call_group(&"suit_painted", &"repaint", colors)


func is_sprinting() -> bool:
	return _sprinting


func is_crouching() -> bool:
	return _crouching


func is_sliding() -> bool:
	return move_state == MoveState.SLIDE


func is_wallrunning() -> bool:
	return move_state == MoveState.WALLRUN


func is_mantling() -> bool:
	return move_state == MoveState.MANTLE


func is_dropkicking() -> bool:
	return move_state == MoveState.DROPKICK


func dropkick_phase_now() -> DropkickPhase:
	return _dk_phase


## True only during the initial split-second leg launch snap before the gun can fire.
func dropkick_fire_blocked() -> bool:
	return move_state == MoveState.DROPKICK and _dk_phase == DropkickPhase.KICK and _dk_time < dropkick_config.fire_lock_time


## In the air stance (docs/design.md §5.7b, §5.7c): a dropkick, its rebound,
## or the Clinch's Launch, and the skid after it. One stance: the
## camera's cant, the canted gun and the tight airborne spread are the same.
func in_dive_stance() -> bool:
	return move_state == MoveState.DROPKICK


## What started the air stance (dropkick, launch or kickback).
func dive_source() -> StringName:
	return _dk_source


## Seconds (player time) of the air stance's flight after a rebound or the
## Clinch's Launch so far (0 on the ground and in the skid after it).
func dive_air_time() -> float:
	return _dk_phase_time if move_state == MoveState.DROPKICK and _dk_phase == DropkickPhase.REBOUND else 0.0


## 0..1 how far the gun is tucked down near the holster as the legs whip up.
func dive_gun_tuck() -> float:
	return _dk_tuck


## 0..1 how far the gun is in the canted Max Payne / John Woo dive-firing stance.
func dive_gun_amount() -> float:
	return _dk_dive


## +1 / -1 roll direction matching camera cant and gun inward cant.
func dive_roll_sign() -> float:
	return _dk_roll_sign


## Called by PlayerWeapon when the player shoots or aims during a dropkick:
## whips the gun immediately out of the holster-side tuck into dive fire.
func dropkick_notify_gun_action() -> void:
	if move_state == MoveState.DROPKICK and not _dk_draw_started and _dk_time >= dropkick_config.fire_lock_time:
		_trigger_dropkick_draw()


func camera() -> Camera3D:
	return _camera


func weapon() -> PlayerWeapon:
	return get_node_or_null(^"Weapon") as PlayerWeapon


## A scene has the body (docs/design.md §5.9): an execution or a death.
var scene: CineStage
var _scene_layer: int = 0


## Hands the body to `stage`. The gun stays in the hands for it to use.
func enter_scene(stage: CineStage) -> void:
	scene = stage
	if clinch:
		clinch.cancel()
	for part: ActivePart in augments.parts.values():
		if part.is_running():
			part.stop()
	_end_dropkick_immediate()
	move_state = MoveState.NORMAL
	_dash_left = 0.0
	_vector_dash = false
	_burn_left = 0.0
	stop_sprint()
	velocity = Vector3.ZERO
	look_velocity = Vector2.ZERO
	input_enabled = false
	_scene_layer = collision_layer
	collision_layer = 0
	TimeControl.set_window(1.0)


## Back in control where the scene left him.
func leave_scene() -> void:
	if scene == null:
		return
	scene = null
	collision_layer = _scene_layer
	velocity = Vector3.ZERO
	_fall_guard()
	reset_camera_smoothing()
	reset_physics_interpolation()
	if not dead:
		input_enabled = true


## Not inside anything: a scene can end a hand's breadth into a wall.
func _fall_guard() -> void:
	if not test_move(global_transform, Vector3.ZERO):
		return
	for k: int in 16:
		var out: Vector3 = Vector3(0.0, 0.05, 0.35 + 0.35 * (k / 8)).rotated(Vector3.UP, TAU * k / 8.0)
		if not test_move(Transform3D(global_basis, global_position + out), Vector3.ZERO):
			global_position += out
			return


## Keep the same body and inventory for the return. Disabling this branch
## suspends movement, gun, melee and the augment selector together. Individual
## parts use PAUSABLE, so interrupt them explicitly. Their clocks keep running
## and the key can still lose the link to EMP.
func enter_hunter(robot: HunterKiller) -> void:
	if dead or piloting or not is_instance_valid(robot):
		return
	piloting = robot
	_link_origin = global_position
	_link_layer = collision_layer
	_link_mask = collision_mask
	_link_mode = process_mode
	_link_visible = visible
	clinch.cancel()
	for part: ActivePart in augments.all_actives():
		if not part is RequisitionKey:
			part.interrupt()
	# CanvasLayers do not inherit Node3D visibility. Leave the loadout menu
	# available through View or Pause while the link is live.
	for layer: CanvasLayer in augments.find_children("*", "CanvasLayer", true, false):
		if layer.visible and layer != augments.status:
			_link_overlays.append(layer)
			layer.hide()
	weapon().suspend_for_hunter()
	melee.windup_left = -1.0
	melee_weapon.cancel_attack()
	_end_dropkick_immediate()
	move_state = MoveState.NORMAL
	_dash_left = 0.0
	_vector_dash = false
	_jump_buffer = 0.0
	_slide_buffer = 0.0
	stop_sprint()
	velocity = Vector3.ZERO
	look_velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED


func _end_hunter() -> void:
	if is_instance_valid(piloting):
		piloting.end_hack()


func leave_hunter() -> void:
	if not piloting:
		return
	piloting = null
	global_position = _return_position()
	velocity = Vector3.ZERO
	reset_camera_smoothing()
	reset_physics_interpolation()
	collision_layer = _link_layer
	collision_mask = _link_mask
	visible = _link_visible
	for layer: CanvasLayer in _link_overlays:
		if is_instance_valid(layer):
			layer.show()
	_link_overlays.clear()
	weapon().resume_from_hunter()
	augments.skip_use = Input.is_action_just_pressed(Augments.USE)
	process_mode = _link_mode


## Someone can step into the vacated spot. Try the exact position first,
## then a capsule-width step on clear ground on the same side of the wall.
func _return_position() -> Vector3:
	var space := get_world_3d().direct_space_state
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = _capsule
	fit.collision_mask = _link_mask
	var center := _link_origin + _collision.position + Vector3.UP * 0.012
	fit.transform = Transform3D(Basis.IDENTITY, center)
	if space.intersect_shape(fit, 1).is_empty():
		return _link_origin
	var ground := Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
	for i: int in 8:
		var offset := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * _capsule.radius * 2.5
		fit.transform = Transform3D(Basis.IDENTITY, center + offset)
		if not space.intersect_shape(fit, 1).is_empty():
			continue
		var path := PhysicsRayQueryParameters3D.create(center, center + offset, ground | Ballistics.LAYER_CLIP)
		if not space.intersect_ray(path).is_empty():
			continue
		var floor_ray := PhysicsRayQueryParameters3D.create(center + offset, _link_origin + offset + Vector3.DOWN * floor_snap_length, ground)
		if not space.intersect_ray(floor_ray).is_empty():
			return _link_origin + offset
	return _link_origin


## Enemy rounds land here (Ballistics hits the player's capsule).
func on_ballistic_hit(hit: BallisticHit) -> void:
	if dead or piloting or invulnerable or hit.shooter == self:
		return
	var amount: float = hit.energy_in * 0.001 * body.stat(&"damage_per_kj") * hit.damage_scale
	for f: Callable in hit_interceptors:
		amount = f.call(hit, amount)
	if amount > 0.0:
		take_damage(amount, -hit.direction)


## A blade or a blow from an enemy (the Hatchet Man's chop): `amount` is
## for the bare suit; armour scales it like a round (damage per kJ ÷ 7).
## `direction`: the way the blow travels. Shoves the operative along it.
## Returns the damage taken.
func on_melee_hit(attacker: Node, amount: float, direction: Vector3, push: float = 0.0) -> float:
	if dead or piloting or invulnerable:
		return 0.0
	var dmg: float = amount * body.stat(&"damage_per_kj") / BASE_DAMAGE_PER_KJ if body else amount
	for f: Callable in melee_interceptors:
		dmg = f.call(attacker, dmg, direction)
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
	if dmg > 0.0:
		velocity += flat * push
		take_damage(dmg, -direction)
	return dmg


## Health back (the HV-3's harvest, docs/design.md §3.4e), up to the max.
## Returns how much it actually restored.
func heal(amount: float) -> float:
	if dead or piloting or amount <= 0.0:
		return 0.0
	var before: float = health
	health = minf(health + amount, max_health())
	var got: float = health - before
	if got > 0.0:
		healed.emit(got)
	return got


var _burn_left: float = 0.0
var _burn_dps: float = 0.0
var _burn_tick: float = 0.0
var _burn_from: Vector3 = Vector3.FORWARD
var _burn_sfx_cd: float = 0.0


## Direct flame spray or fireball heat hitting the operative (Triad Flamer,
## docs/design.md §8.8c): scaled by armour like melee, blocked from the front
## by the BW-6 fan shield, and applies lingering afterburn.
func on_fire_hit(attacker: Node, amount: float, direction: Vector3, burn_time: float = 0.0, burn_dps: float = 0.0) -> float:
	if dead or piloting or invulnerable:
		return 0.0
	var scale: float = body.stat(&"damage_per_kj") / BASE_DAMAGE_PER_KJ if body else 1.0
	var dmg: float = amount * scale
	for f: Callable in melee_interceptors:
		dmg = f.call(attacker, dmg, direction)
	if dmg > 0.0:
		take_damage(dmg, -direction)
		if burn_time > 0.0 and burn_dps > 0.0:
			_burn_left = maxf(_burn_left, burn_time)
			_burn_dps = maxf(_burn_dps, burn_dps * scale)
			_burn_from = -direction
		if _burn_sfx_cd <= 0.0:
			_burn_sfx_cd = 0.35
			Sfx.play_ui(&"player_burn", -3.0, 0.08)
	return dmg


func is_burning() -> bool:
	return _burn_left > 0.0 and not dead


func burn_intensity() -> float:
	return clampf(_burn_left / 1.5, 0.0, 1.0) if not dead else 0.0


func set_overshield(amount: float) -> void:
	overshield = maxf(amount, 0.0)


func add_overshield(amount: float) -> void:
	overshield = maxf(overshield + amount, 0.0)


func take_damage(amount: float, from_dir: Vector3) -> void:
	if dead or piloting or invulnerable:
		return
	var remaining: float = amount
	if overshield > 0.0:
		var absorbed: float = minf(overshield, remaining)
		overshield -= absorbed
		remaining -= absorbed
	health -= remaining
	_since_hit = 0.0
	damaged.emit(amount, from_dir)
	EventBus.player_damaged.emit(amount, from_dir)
	if health <= 0.0:
		health = 0.0
		dead = true
		_burn_left = 0.0
		_dead_time = 0.0
		input_enabled = false
		_end_dropkick_immediate()
		if clinch:
			clinch.cancel()
		if snatch:
			snatch.discard_active(false, false)
		died.emit()
		EventBus.player_died.emit()


func suppress_point() -> Vector3:
	return _camera.global_position


## True if `side` (&"right" or &"left") isn't held by another part.
func hand_free(side: StringName, by: Node) -> bool:
	return not hands.has(side) or hands[side] == by or not is_instance_valid(hands[side])


## A part takes a hand; the gun goes down. False if another part has it.
func claim_hand(side: StringName, by: Node) -> bool:
	if not hand_free(side, by):
		return false
	hands[side] = by
	_update_hands()
	return true


func release_hand(side: StringName, by: Node) -> void:
	if hands.get(side) == by:
		hands.erase(side)
		_update_hands()


func _update_hands() -> void:
	var w: PlayerWeapon = weapon()
	if w == null:
		return
	# The Clinch takes the left hand by the collar: the gun stays in the right.
	var one_hand: bool = hands.size() == 1 and hands.has(&"left") and hands[&"left"] is PlayerClinch
	if hands.is_empty() or one_hand:
		w.unstow()
		return
	if snatch and melee_weapon and melee_weapon.is_active():
		snatch.discard_active(false, false)
	w.stow()
	# The HUD shows the rounds of the part in the right hand, if there is one.
	var owner_part: Node = hands.get(&"right", hands.values()[0])
	w.stowed_by = owner_part as ActivePart


## Thrown forward by a part (the ram thrusters): `velocity` for `seconds`,
## no steering, no gravity; `on_hit` is called for each living enemy struck.
func start_dash(dash_velocity: Vector3, seconds: float, on_hit: Callable = Callable()) -> void:
	_end_dropkick_immediate()
	_dash_vel = dash_velocity
	_vector_dash = false
	_dash_left = seconds
	_dash_on_hit = on_hit
	_dash_struck.clear()
	move_state = MoveState.NORMAL
	_crouching = false


## Only cancel the requesting part's burn. Another dash can replace it.
func cancel_dash(on_hit: Callable) -> void:
	if _dash_left > 0.0 and _dash_on_hit == on_hit:
		_dash_left = 0.0
		_dash_on_hit = Callable()
		velocity = Vector3.ZERO


func start_vector_dash(v: Vector3, seconds: float) -> void:
	start_dash(v, seconds)
	velocity = v
	_vector_dash = true
	_wall_cd = 0.0
	_last_wall_normal = Vector3.ZERO
	_dk_used = false
	_dk_cd = 0.0
	_coyote = movement.coyote_time
	_slide_cd = 0.0


func cancel_vector_dash() -> void:
	if _vector_dash:
		_dash_left = 0.0
		_vector_dash = false
		velocity.x = 0.0
		velocity.z = 0.0


func is_dashing() -> bool:
	return _dash_left > 0.0


## The Clinch, for the active parts (docs/design.md §5.7c): the way
## point-blank into the man held (zero: nobody), the man held on his feet, and
## the KR-5's rocket-spear multiplier.
func clinch_point_blank(eye: Vector3) -> Vector3:
	return clinch.point_blank_dir(eye) if clinch else Vector3.ZERO


func clinch_held() -> Enemy:
	return clinch.held_enemy() if clinch else null


func clinch_spear_scale() -> float:
	return clinch.spear_scale() if clinch else 1.0


## The thruster dash's velocity (m/s, world) while it lasts.
func dash_velocity() -> Vector3:
	return _dash_vel if _dash_left > 0.0 else Vector3.ZERO


## Rounds you fire don't hit the man you hold as a shield (the Clinch):
## the sidearm is over his shoulder, not in him.
func ballistic_exclude() -> Array[RID]:
	var held_man: Enemy = clinch.victim if clinch and clinch.is_holding() else null
	if held_man and is_instance_valid(held_man) and held_man.body:
		return held_man.body.ballistic_exclude()
	return []


var _last_whizz_ms: int = -1000


func on_near_miss(shooter: Node, _weapon: WeaponData, distance: float, point: Vector3) -> void:
	if shooter == self or dead or piloting:
		return
	suppression = minf(suppression + 0.25 * (1.0 - distance / Ballistics.NEAR_MISS_RADIUS), 1.0)
	var now: int = TimeControl.now_ms()
	if now - _last_whizz_ms >= 110:
		_last_whizz_ms = now
		Sfx.play_at(&"whizz", point, -2.0, 0.12)


func respawn() -> void:
	_end_hunter()
	_crouch_on = false
	dead = false
	_dash_left = 0.0
	_end_dropkick_immediate()
	if clinch:
		clinch.cancel()
	if snatch:
		snatch.discard_active(false, true)
	_burn_left = 0.0
	_burn_dps = 0.0
	_burn_tick = 0.0
	_burn_sfx_cd = 0.0
	_dk_cd = 0.0
	_dk_used = false
	kickback_used = false
	health = max_health()
	overshield = 0.0
	regen_paused = false
	input_enabled = true
	suppression = 0.0
	global_position = spawn_point
	velocity = Vector3.ZERO
	reset_camera_smoothing()
	respawned.emit()


func health_fraction() -> float:
	return health / max_health()


func max_health() -> float:
	return body.stat(&"max_health") if body else body_config.max_health


## L3 lowers a gun aimed on Toggle and runs, in one press (polish plan F4).
func sprint_from_aim() -> void:
	sprint_blocked = false
	_sprinting = true


func stop_sprint() -> void:
	_sprinting = false
	# Auto-sprint waits a moment after a shot before it kicks back in.
	_full_tilt_time = -0.25


## The weapon calls this each frame with its recoil spring (degrees: x = up,
## y = right, z = roll). Everything else that turns the view goes on top.
func set_camera_recoil(recoil: Spring, delta: float) -> void:
	view.step_kick(delta, recoil)
	_recoil_deg = recoil.value
	_turn_view()


## Shakes the view (a blast close by): `amount` 1 is a grenade at arm's
## length. Decays over about a second of real time.
func add_shake(amount: float) -> void:
	if not piloting:
		view.add_shake(amount)


## Kicks the view for anything but a shot (a stroke, a grab, a landing blow):
## peaks at `deg` and settles. A gun's own recoil is PlayerWeapon.cam_recoil.
func kick_view(deg: Vector3) -> void:
	view.kick.kick(deg)


## The look rate the hands trail behind, for a viewmodel's sway.
func look_sway() -> Vector2:
	return look_velocity * Settings.motion_scale()


## Turns head and camera off the aim by the recoil and everything in `view`.
func _turn_view() -> void:
	var motion: float = Settings.motion_scale()
	var shake: Vector3 = view.shake_offset() * motion
	var kick: Vector3 = view.kick.value * motion
	# A blow's kick and the body behind it are one move.
	var body_deg: Vector3 = body_motion_rot * Vector3(1.0, -1.0, 1.0) * (180.0 / PI) * motion
	var k: float = view.limit(_recoil_deg, [shake, kick + body_deg, _gait_deg])
	var d: Vector3 = _recoil_deg + (shake + kick) * k
	_camera.rotation = Vector3(deg_to_rad(d.x), -deg_to_rad(d.y), deg_to_rad(d.z))
	var body_rot: Vector3 = body_motion_rot * motion * k
	_head.rotation = Vector3(pitch + deg_to_rad(_gait_deg.x) * k + body_rot.x, body_rot.y,
			(_roll + _strafe_roll) * motion + deg_to_rad(_gait_deg.z) * k + body_rot.z)


## The camera jumps with the body (after a teleport: spawn, respawn).
func reset_camera_smoothing() -> void:
	_tick_prev = global_position
	_tick_now = global_position
	camera_lag = Vector3.ZERO


## Face back through the exchange on the arrival frame. Keep travel relative
## to the stick and do not feed a half-turn into gun sway or camera smoothing.
func exchange_position(at: Vector3, focus: Vector3) -> void:
	if is_wallrunning():
		_end_wallrun()
	_step_offset = 0.0
	_head.position -= global_basis.inverse() * camera_lag
	global_position = at
	reset_camera_smoothing()
	var aim := focus - _head.global_position
	var next_yaw := atan2(-aim.x, -aim.z)
	var turn := Basis(Vector3.UP, next_yaw - yaw)
	velocity = turn * velocity
	_dash_vel = turn * _dash_vel
	_dk_dir = turn * _dk_dir
	set_view(next_yaw, atan2(aim.y, Vector2(aim.x, aim.z).length()))
	_last_yaw = yaw
	_last_pitch = pitch
	look_velocity = Vector2.ZERO
	reset_physics_interpolation()


## Sets the view directly (radians). Used by the benchmark and spawn points.
func set_view(new_yaw: float, new_pitch: float) -> void:
	yaw = new_yaw
	pitch = clampf(new_pitch, -PITCH_LIMIT, PITCH_LIMIT)
	_apply_view()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or look_blocked:
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var whip: Whip = hands[&"right"] as Whip if hands.has(&"right") else null
		if whip and whip.wants_steer():
			whip.mouse_steer(motion.relative)
			return
		var k: float = deg_to_rad(Settings.look_config().mouse_deg_per_pixel) * look_scale
		set_view(yaw - motion.relative.x * k, pitch - motion.relative.y * k)
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click and click.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not CaptureDirector.is_capturing():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	# Looking is a reflex: real time, whatever the world's time scale.
	var look_dt: float = TimeControl.real_delta(delta)
	view.fade_shake(look_dt)
	# Read LT here before applying camera motion, even on the first frame.
	var whip: Whip = hands[&"right"] as Whip if hands.has(&"right") else null
	if whip:
		var frozen: bool = whip.wants_steer()
		if frozen:
			_tilt_time = 0.0
			_return_left = 0.0
		elif look_frozen:
			_return_stick = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.0)
			_return_time = whip.cfg.look_return_s
			_return_left = _return_time if _return_stick.length() > 0.5 else 0.0
		look_frozen = frozen
	if input_enabled and not look_blocked and not look_frozen:
		var look: LookConfig = Settings.look_config()
		var raw: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.0)
		_tilt_time = _tilt_time + look_dt if look.is_full_tilt(raw) else 0.0
		var rate: Vector2 = look.look_rate(raw, _tilt_time) * look_scale * Settings.look_sensitivity
		if _return_left > 0.0:
			if raw.length() < 0.2 or raw.normalized().dot(_return_stick.normalized()) < 0.85:
				_return_left = 0.0
			else:
				rate *= lerpf(1.0, 0.15, _return_left / _return_time)
				_return_left = maxf(0.0, _return_left - look_dt)
		if aim_assist:
			rate = aim_assist.apply(self, rate, look_dt)
		set_view(yaw - deg_to_rad(rate.x) * look_dt, pitch - deg_to_rad(rate.y) * look_dt)
	_update_dropkick_visuals(delta, look_dt)
	_update_gait(delta)
	_update_crouch_pose(delta)
	var real_dt: float = TimeControl.real_delta(delta)
	var h_speed: float = Vector2(velocity.x, velocity.z).length()
	var fov_target: float = 0.0
	if move_state == MoveState.DROPKICK and dropkick_config:
		if _dk_phase == DropkickPhase.KICK:
			fov_target = dropkick_config.dive_fov_deg
		elif _dk_phase == DropkickPhase.REBOUND:
			fov_target = dropkick_config.rebound_fov_deg
	elif move_state == MoveState.SLIDE:
		fov_target = movement.slide_fov_deg
	elif _sprinting or (not is_on_floor() and h_speed > movement.walk_speed):
		fov_target = movement.sprint_fov_deg * clampf((h_speed - movement.walk_speed) / maxf(movement.sprint_speed - movement.walk_speed, 0.1), 0.0, 1.0)
	_move_fov = lerpf(_move_fov, fov_target * fov_scale, 1.0 - exp(-movement.fov_smooth * real_dt))
	shot_fov_punch = move_toward(shot_fov_punch, 0.0, (shot_fov_punch * 14.0 + 2.0) * real_dt)
	fov_clinch_deg = move_toward(fov_clinch_deg, 0.0, (absf(fov_clinch_deg) * 9.0 + 1.0) * real_dt)
	# Aiming's zoom is gameplay. The rest is motion, and follows the Camera motion setting.
	var motion: float = Settings.motion_scale()
	var melee_fov: float = lerpf(1.0, melee_weapon.fov_scale(), motion) if melee_weapon else 1.0
	var pulse := fov_punch_deg + shot_fov_punch + fov_clinch_deg + (augments.switchback.feedback.fov if augments.switchback else 0.0)
	_camera.fov = Settings.vertical_fov * fov_scale * fov_extra_scale * melee_fov + (fov_add_deg + _move_fov + pulse) * motion
	if delta > 0.0:
		var measured: Vector2 = Vector2(-angle_difference(_last_yaw, yaw), angle_difference(_last_pitch, pitch)) / delta
		look_velocity = look_velocity.lerp(Vector2(rad_to_deg(measured.x), rad_to_deg(measured.y)), clampf(delta * 20.0, 0.0, 1.0))
	_last_yaw = yaw
	_last_pitch = pitch


func _physics_process(delta: float) -> void:
	# Time dilation: the player runs faster than the world (TimeControl).
	delta *= TimeControl.player_boost()
	if scene:
		_tick_prev = global_position
		_tick_now = global_position
		velocity = Vector3.ZERO
		return
	# Moved since the last tick by something other than a tick (a spawn,
	# a respawn, a test or a cutscene putting the body somewhere): the
	# camera goes straight there instead of gliding.
	_tick_prev = _tick_now if global_position.is_equal_approx(_tick_now) else global_position
	_physics_body(delta)
	if is_on_floor():
		kickback_used = false
	_tick_now = global_position
	_harvest_motion(_tick_prev.distance_to(_tick_now), delta)


func _physics_body(delta: float) -> void:
	_since_hit += delta
	suppression = maxf(0.0, suppression - delta * 0.5)
	if dead:
		_dead_time += delta
		velocity = Vector3(0, velocity.y - movement.gravity * delta, 0) if not is_on_floor() else Vector3.ZERO
		_slide_move()
		return
	body.tick(delta)
	_burn_sfx_cd = maxf(0.0, _burn_sfx_cd - delta)
	if _burn_left > 0.0:
		_burn_left = maxf(0.0, _burn_left - delta)
		_burn_tick += delta
		if _burn_tick >= 0.25:
			var step_t: float = _burn_tick
			_burn_tick = 0.0
			take_damage(_burn_dps * step_t, _burn_from)
			if dead:
				return
	var can_regen: bool = not regen_paused and not (body.frame.overheat_stops_regen and body.overheated()) and _burn_left <= 0.0
	if can_regen and _since_hit > body.stat(&"regen_delay") and health < max_health():
		health = minf(health + body.stat(&"regen_rate") * delta, max_health())
	if clinch and clinch.phase == PlayerClinch.Phase.STRUGGLE:
		velocity = Vector3.DOWN * movement.gravity * delta
		_slide_move()
		return
	var cfg: MovementConfig = movement
	var stick: Vector2 = Vector2.ZERO
	if input_enabled:
		var raw: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.0)
		stick = Stick.shape(raw, cfg.move_inner_deadzone, cfg.move_outer_deadzone, 1.0)
	var b_pressed: bool = input_enabled and Input.is_action_just_pressed(&"slide")
	var b_held: bool = input_enabled and Input.is_action_pressed(&"slide")
	var jump_pressed: bool = input_enabled and Input.is_action_just_pressed(&"jump")
	# Holding a man: A, B and the sprint are the Clinch's (the Launch, slide-surf).
	var holding: bool = clinch != null and clinch.blocks_moves()
	if holding:
		b_pressed = false
		b_held = false
		jump_pressed = false
		_sprinting = false
		_crouch_on = false
	if move_lock:
		stick = Vector2.ZERO
	_move_stick = stick
	_jump_buffer = cfg.jump_buffer if jump_pressed else (0.0 if holding else _jump_buffer - delta)
	_jump_held = input_enabled and Input.is_action_pressed(&"jump")
	_slide_buffer = cfg.slide_buffer if b_pressed and not is_on_floor() else _slide_buffer - delta
	_slide_cd -= delta
	_wall_cd -= delta
	_dk_cd = maxf(0.0, _dk_cd - delta)
	var wish: Vector3 = global_basis * Vector3(stick.x, 0.0, stick.y)
	wish.y = 0.0
	var forward_push: float = -stick.y

	if _dash_left > 0.0:
		if _vector_dash and ((b_pressed and is_on_floor()) or (jump_pressed and not is_on_floor() and dropkick_config != null)):
			_dash_left = 0.0
			_vector_dash = false
			if jump_pressed:
				_jump_buffer = 0.0
				_start_dropkick(Vector3(velocity.x, 0, velocity.z), wish, stick)
				return
		else:
			_dash(delta)
			return
	match move_state:
		MoveState.MANTLE:
			_mantle(delta)
			return
		MoveState.SLIDE:
			_slide(delta, wish, b_pressed, b_held, stick)
			return
		MoveState.WALLRUN:
			_wallrun(delta, forward_push)
			return
		MoveState.DROPKICK:
			_dropkick(delta, wish, b_held, jump_pressed, stick)
			return

	# Sprint: press L3 to start; ends when the stick stops pushing forward.
	# With Sprint on Hold (polish plan F4) it also ends when L3 comes up, and
	# comes back after a shot only while it's down.
	var hold_sprint: bool = Settings.sprint_mode == 1
	var sprint_held: bool = hold_sprint and input_enabled and Input.is_action_pressed(&"sprint")
	if hold_sprint and not sprint_held:
		_sprinting = false
	if input_enabled and Input.is_action_just_pressed(&"sprint") and not sprint_blocked:
		_sprinting = true
	if forward_push < cfg.auto_sprint_tilt or auto_sprint_blocked:
		_full_tilt_time = minf(_full_tilt_time, 0.0)
	else:
		_full_tilt_time += delta
	if (sprint_held if hold_sprint else cfg.auto_sprint) and _full_tilt_time >= cfg.auto_sprint_delay and not sprint_blocked and is_on_floor():
		_sprinting = true
	if not cfg.sprint_holds(stick) or holding:
		_sprinting = false
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	# Slide: B at speed on the ground (or B just before touching down).
	var slide_now: bool = b_pressed or (_slide_buffer > 0.0 and b_held)
	if slide_now and is_on_floor() and horizontal.length() >= cfg.slide_min_speed * 0.9 and _slide_cd <= 0.0:
		_slide_buffer = 0.0
		_crouch_on = false
		_start_slide(horizontal)
		return
	_crouching = b_held if Settings.crouch_mode == 0 else _toggled_crouch(b_pressed, jump_pressed)
	if _crouching or sprint_blocked:
		_sprinting = false
	var speed: float = cfg.walk_speed
	if _sprinting:
		speed = cfg.sprint_speed * sprint_scale
	elif _crouching:
		speed = cfg.crouch_speed
	speed *= move_scale * aug_move_scale * speed_factor()
	var agility: float = body.stat(&"agility")
	if is_on_floor():
		# Momentum above a full sprint carries; anything slower (aiming,
		# crouching, the shield) brakes normally.
		var carry: float = cfg.sprint_speed * sprint_scale * maxf(move_scale, 1.0) * aug_move_scale * speed_factor()
		horizontal = cfg.ground_step(horizontal, wish, speed, agility, delta, carry)
	else:
		horizontal = cfg.air_step(horizontal, wish, maxf(speed, cfg.walk_speed * move_scale * aug_move_scale * speed_factor()), agility, delta)

	_coyote = cfg.coyote_time if is_on_floor() else _coyote - delta
	_air_time = 0.0 if is_on_floor() else _air_time + delta
	if is_on_floor():
		_dk_used = false
	var vy: float = velocity.y
	if not is_on_floor():
		vy = maxf(vy - cfg.gravity * cfg.gravity_scale(vy, _jump_held) * delta, -cfg.max_fall_speed)
	# A at a ledge climbs it (from the ground or in the air).
	if _jump_buffer > 0.0 and forward_push > 0.2 and _try_mantle():
		_jump_buffer = 0.0
		return
	if _jump_buffer > 0.0 and _coyote > 0.0:
		vy = jump_velocity()
		_jump_buffer = 0.0
		_coyote = 0.0
		_on_jumped()
	elif jump_pressed and not is_on_floor() and _coyote <= 0.0 and dropkick_config != null \
			and not _dk_used and _dk_cd <= 0.0 and _air_time >= dropkick_config.min_air_time \
			and (vy >= -1.0 or not _near_floor(dropkick_config.land_grace_height)):
		_jump_buffer = 0.0
		_start_dropkick(horizontal, wish, stick)
		return
	velocity = Vector3(horizontal.x, vy, horizontal.z)
	var was_on_floor: bool = is_on_floor()
	_move_with_steps(delta, was_on_floor)
	if is_on_floor():
		_last_wall_normal = Vector3.ZERO
		_dk_used = false
		_update_floor_surface()
	if is_on_floor() and not was_on_floor and vy < -1.0:
		_on_landed(-vy)
	# Airborne next to a wall, pushing forward at speed: run along it.
	if not is_on_floor() and forward_push > 0.5 and _wall_cd <= 0.0 and horizontal.length() >= cfg.wallrun_min_speed and wallrun_time() > 0.05:
		_try_wallrun(horizontal)


## Crouch on Toggle (polish plan F4): B down and up again, a jump or a sprint stands him up.
func _toggled_crouch(b_pressed: bool, jump_pressed: bool) -> bool:
	if b_pressed:
		_crouch_on = not _crouch_on
	elif jump_pressed or (input_enabled and Input.is_action_just_pressed(&"sprint")):
		_crouch_on = false
	return _crouch_on


func _on_landed(fall_speed: float) -> void:
	landed.emit(fall_speed)
	_land_spring.kick(Vector3(0.0, -minf(fall_speed * movement.land_dip_per_mps, movement.land_dip_max), 0.0))
	_update_floor_surface()
	gait.land(fall_speed)
	if movement.footsteps:
		# Both feet: the step on that surface, and the body and suit taking the weight.
		var k: float = clampf(fall_speed / 8.0, 0.3, 1.6)
		Sfx.play_step(_step_bank(), movement.land_step_db + strength_db(k), 0.04)
		Sfx.play_step(&"step_land", movement.land_step_db + strength_db(k) * 1.5, 0.05)


## Volume change (dB) for a footfall of this strength (1 = a walking step).
static func strength_db(k: float) -> float:
	return 16.0 * log(clampf(k, 0.2, 2.0)) / log(10.0)


## Push off for a jump (from the ground, a slide or a wall).
func _on_jumped() -> void:
	_air_time = 0.0
	gait.takeoff()
	if movement.footsteps:
		Sfx.play_step(_step_bank(), movement.step_volume_db - 3.0, 0.08)


## Remembers what's underfoot (looked up only when the floor changes).
func _update_floor_surface() -> void:
	for i: int in get_slide_collision_count():
		var c: KinematicCollision3D = get_slide_collision(i)
		if c.get_normal().y < 0.6:
			continue
		var col: Object = c.get_collider()
		if col == null:
			return
		var id: int = col.get_instance_id()
		if id == _floor_collider_id:
			return
		_floor_collider_id = id
		_floor_step = footstep_bank(SurfaceLibrary.shared().for_collider(col))
		return


## What the boot comes down on now: water over it, or marble in a lobby.
func _step_bank() -> StringName:
	if Sfx.map:
		if Sfx.map.wet_at(global_position):
			return &"step_water"
		if _floor_step == &"step_concrete" and Sfx.map.space_at(global_position).concrete == &"tile":
			return &"step_tile"
	return _floor_step


## Footstep bank for a surface (by its impact sound): metal, wood, dirt, or concrete.
static func footstep_bank(surface: SurfaceMaterial) -> StringName:
	if surface == null:
		return &"step_concrete"
	match surface.impact_sound:
		&"metal", &"steel", &"can":
			return &"step_metal"
		&"wood":
			return &"step_wood"
		&"dirt":
			return &"step_dirt"
	return &"step_concrete"


## Steps the stride (in _process, so it's smooth at any frame rate; the
## player's own time) and plays its footfalls.
func _update_gait(delta: float) -> void:
	var dt: float = delta * TimeControl.player_boost()
	var local_vel: Vector3 = global_basis.inverse() * velocity
	# Feet on the ground: walking, or running along a wall. Not sliding or climbing.
	var footed: bool = not dead and _dash_left <= 0.0 and (move_state == MoveState.WALLRUN or (is_on_floor() and move_state == MoveState.NORMAL))
	if move_state == MoveState.WALLRUN:
		local_vel.y = 0.0
	gait.update(dt, local_vel, footed, _crouching)
	if not movement.footsteps:
		return
	for f: Vector2 in gait.footfalls:
		var db: float = movement.step_volume_db + strength_db(f.y)
		if _crouching:
			db += movement.crouch_step_db
		elif _sprinting:
			db += movement.sprint_step_db
		Sfx.play_step(&"step_metal" if move_state == MoveState.WALLRUN else _step_bank(), db)
		if _sprinting or move_state == MoveState.WALLRUN:
			# The suit's plates and the kit on it, every stride at a run.
			Sfx.play_step(&"step_gear", db - 5.0, 0.1)


## A thruster dash: straight along _dash_vel; living enemies in the way are
## reported to the part that started it. Ends early against a wall.
func _dash(delta: float) -> void:
	# Fractional last step keeps short burns consistent across tick rates and RX-9.
	var step: float = minf(delta, _dash_left) if _vector_dash else delta
	velocity = _dash_vel * (step / delta) if delta > 0.0 else _dash_vel
	_dash_left -= delta
	_sprinting = false
	var before: Vector3 = global_position
	_slide_move()
	var moved: float = (global_position - before).length()
	var dir: Vector3 = _dash_vel.normalized()
	if _dash_on_hit.is_valid():
		for n: Node in Enemy.in_reach(get_tree()):
			if n in _dash_struck or not FieldImpact.center(n).is_finite():
				continue
			var to: Vector3 = (n as Node3D).global_position - global_position
			if to.length() < 1.5 and (to.length() < 0.6 or to.normalized().dot(dir) > 0.1):
				_dash_struck.append(n)
				_dash_on_hit.call(n)
	# Delta already includes the time dilation multiplier.
	if moved < _dash_vel.length() * step * 0.25:
		_dash_left = 0.0
	if _dash_left <= 0.0:
		if _vector_dash:
			# Drop the impulse. Input takes over on the very next movement tick.
			cancel_vector_dash()
			_coyote = movement.coyote_time
			_slide_cd = 0.0
			return
		# Come out of it running, not flying.
		var h: Vector3 = Vector3(_dash_vel.x, 0.0, _dash_vel.z)
		velocity = h.normalized() * minf(h.length(), movement.sprint_speed * 1.2) + Vector3.UP * minf(velocity.y, 2.0)


## move_and_slide, plus walking up steps up to step_height (curbs, sills,
## stair treads) and easing the camera over steps up and down.
func _move_with_steps(delta: float, was_on_floor: bool) -> void:
	var before: Transform3D = global_transform
	var keep: Vector3 = velocity
	var want: Vector3 = Vector3(velocity.x, 0.0, velocity.z) * delta
	_slide_move()
	var after: Vector3 = global_position
	var moved: Vector3 = Vector3(after.x - before.origin.x, 0.0, after.z - before.origin.z)
	# On the ground, or coming down onto a lip (landing on a curb shouldn't snag).
	if (was_on_floor or keep.y <= 0.0) and velocity.y <= 0.5 and want.length() > 0.001 and is_on_wall() and moved.length() < want.length() * 0.7:
		var stepped: Vector3 = _step_up(before, want)
		if stepped != Vector3.INF:
			_step_offset -= stepped.y - before.origin.y
			global_position = stepped
			# The curb didn't stop you: keep the speed you had.
			velocity = Vector3(keep.x, 0.0, keep.z)
			apply_floor_snap()
			return
	# Stepping down a curb on foot: ease the camera down too.
	if was_on_floor and is_on_floor():
		var drop: float = before.origin.y - global_position.y
		if drop > 0.04 and drop <= movement.step_height + 0.06:
			_step_offset += drop


## Where the body ends up if it lifts by step_height, moves `want`, and drops
## back onto walkable ground; Vector3.INF if it can't (wall too tall, ceiling,
## no floor there).
func _step_up(from: Transform3D, want: Vector3) -> Vector3:
	var up: Vector3 = Vector3.UP * movement.step_height
	if test_move(from, up):
		return Vector3.INF
	var fwd: Vector3 = want
	if fwd.length() < 0.06:
		fwd = fwd.normalized() * 0.06  # enough to get the capsule over a sill
	var raised: Transform3D = from.translated(up)
	if test_move(raised, fwd):
		return Vector3.INF
	var over: Transform3D = raised.translated(fwd)
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(over, -up - Vector3.UP * 0.05, hit):
		return Vector3.INF
	if hit.get_normal().angle_to(Vector3.UP) > floor_max_angle:
		return Vector3.INF
	var land: Vector3 = over.origin + hit.get_travel()
	if land.y - from.origin.y < 0.02:
		return Vector3.INF
	return land


## move_and_slide in the player's own time: while the world is dilated the
## player covers player_boost() times more ground per world second.
func _slide_move() -> void:
	var boost: float = TimeControl.player_boost()
	if is_equal_approx(boost, 1.0):
		move_and_slide()
		return
	velocity *= boost
	move_and_slide()
	velocity /= boost


func _start_slide(horizontal: Vector3) -> void:
	if weapon():
		weapon().motion_reload()
	var cfg: MovementConfig = movement
	move_state = MoveState.SLIDE
	_sprinting = false
	_crouching = true
	var slide: float = body.stat(&"slide")
	var speed: float = minf(horizontal.length() + cfg.slide_boost * slide, cfg.slide_max_speed * sqrt(slide))
	var h: Vector3 = horizontal.normalized() * speed
	velocity = Vector3(h.x, velocity.y, h.z)
	_slide_hit.clear()
	Sfx.play_ui(&"slide", -6.0, 0.05)


## Drops into a slide from wherever the operative is (the Clinch's
## slide-surf): along the view at `min_speed` or faster.
func start_clinch_slide(min_speed: float) -> void:
	var fwd: Vector3 = -global_basis.z
	fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
	var h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if h.dot(fwd) < min_speed:
		h = fwd * min_speed
	_slide_cd = 0.0
	_start_slide(h)


func _slide(delta: float, wish: Vector3, b_pressed: bool, b_held: bool, stick: Vector2) -> void:
	var cfg: MovementConfig = movement
	_crouching = true
	var h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var speed: float = maxf(0.0, h.length() - cfg.slide_friction / maxf(body.stat(&"slide"), 0.1) * delta)
	if is_on_floor() and h.length() > 0.1:
		# Downhill pulls the slide along; uphill slows it.
		var n: Vector3 = get_floor_normal()
		var downhill: Vector3 = Vector3(n.x, 0.0, n.z)
		speed = maxf(0.0, speed + downhill.dot(h.normalized()) * cfg.gravity * cfg.slide_slope_accel * delta)
	var dir: Vector3 = h.normalized() if h.length() > 0.01 else -global_basis.z
	# A little steering with the stick.
	if wish.length() > 0.2:
		var ang: float = dir.signed_angle_to(wish.normalized(), Vector3.UP)
		var steer: float = cfg.slide_steer * body.stat(&"agility")
		dir = dir.rotated(Vector3.UP, clampf(ang, -steer * delta, steer * delta))
	h = dir * speed
	var vy: float = velocity.y - cfg.gravity * delta if not is_on_floor() else -1.0
	if _jump_buffer > 0.0:
		# Slide-hop: keep the speed, jump out of it.
		_jump_buffer = 0.0
		move_state = MoveState.NORMAL
		_crouching = false
		_slide_cd = cfg.slide_cooldown
		velocity = Vector3(h.x, jump_velocity(), h.z)
		_on_jumped()
		_slide_move()
		return
	velocity = Vector3(h.x, vy, h.z)
	_move_with_steps(delta, is_on_floor())
	_slide_knock(dir, speed)
	var released: bool = not b_held if cfg.slide_hold else b_pressed
	var braked: bool = stick.y > cfg.slide_brake_stick
	if speed <= cfg.slide_end_speed or released or braked or not is_on_floor():
		move_state = MoveState.NORMAL
		_slide_cd = cfg.slide_cooldown
		_crouching = b_held and is_on_floor() and not b_pressed


## Sliding into a living enemy knocks him into the air (owner, 2026-11-14,
## after Dishonored: "I don't need it to do damage, I just need it to knock
## them in the air"): no damage, he tumbles up in front of you, can't shoot
## until he's back on his feet, and a short slow beat sells the hit and
## gives you the shot. How high and far scales with the body's momentum ×
## strength × impact (docs/design.md §3.6). The slide loses most of its speed.
func _slide_knock(dir: Vector3, speed: float) -> void:
	var cfg: MovementConfig = movement
	if speed < cfg.slide_knock_min_speed:
		return
	var me: Vector3 = global_position
	for n: Node in Enemy.in_reach(get_tree()):
		var e: Enemy = n as Enemy
		if e == null or not e.alive or e.launched or n in _slide_hit:
			continue
		var to: Vector3 = e.global_position - me
		if absf(to.y) > 1.2:
			continue
		to.y = 0.0
		if to.length() > cfg.slide_knock_reach + slide_reach_bonus or (to.length() > 0.2 and to.normalized().dot(dir) < 0.15):
			continue
		_slide_hit.append(n)
		var push: float = slide_knock_strength(cfg, body.mass_kg, body.usable_strength() * body.stat(&"impact"), speed)
		# Mostly along the slide, partly away from the line of contact.
		var away: Vector3 = (dir * 0.75 + to.normalized() * 0.25).normalized() if to.length() > 0.05 else dir
		e.launch(slide_launch_velocity(cfg, push, away), self, cfg.slide_knock_morale,
				cfg.slide_launch_gravity, cfg.slide_launch_tumble_deg, cfg.slide_launch_stun)
		var keep: float = 1.0 - cfg.slide_knock_speed_loss
		velocity.x *= keep
		velocity.z *= keep
		EventBus.slide_impact.emit(e, push)
		# Feel it: a hard thump in the pads, then a slow beat to line up the shot.
		TimeControl.hitstop(cfg.slide_launch_slowmo_time, cfg.slide_launch_slowmo_scale)
		Rumble.pulse(Vector3(0.6, 0.9, 0.16), Rumble.Rank.HIT)
		kick_view(Vector3(-1.2, 0.0, 2.0 * signf(to.x if absf(to.x) > 0.01 else 1.0)))


## Launch velocity (m/s, world) for a slide hit of strength `push` along
## the horizontal `dir`: the base operative (push = slide_knock_speed) sends
## a man slide_launch_up up and slide_launch_forward along (he arcs up in
## front of you, not over your head); a stronger, heavier body more, by the
## square root of the hit within slide_launch_scale_min..max.
static func slide_launch_velocity(cfg: MovementConfig, push: float, dir: Vector3) -> Vector3:
	var k: float = clampf(push / maxf(cfg.slide_knock_speed, 0.1), cfg.slide_launch_scale_min, cfg.slide_launch_scale_max)
	var r: float = sqrt(k)
	return (dir * cfg.slide_launch_forward + Vector3.UP * cfg.slide_launch_up) * r


## Speed (m/s) a slide gives the enemy it hits: momentum of the operative
## (mass × slide speed) × strength × impact (docs/design.md §3.6).
static func slide_knock_strength(cfg: MovementConfig, mass_kg: float, strength: float, speed: float) -> float:
	return cfg.slide_knock_speed * (mass_kg / 100.0) * strength * clampf(speed / cfg.slide_knock_ref_speed, 0.5, 1.4)


## Damage of a body hit of strength `push` (the RAM thrusters' charge; the
## slide itself does none since 2026-11-14): grows with the square of the
## shove (energy). At slide_knock_lethal_speed and above it breaks the body.
static func slide_knock_damage(cfg: MovementConfig, push: float) -> float:
	if push >= cfg.slide_knock_lethal_speed:
		return 9999.0
	var k: float = push / maxf(cfg.slide_knock_speed, 0.1)
	return cfg.slide_knock_damage * k * k


## What the body does to ground speed: the move_speed stat × the load.
func speed_factor() -> float:
	return body.stat(&"move_speed") * body.load_scale()


## Jump take-off speed: jump height scales with the jump stat and the load.
func jump_velocity() -> float:
	return movement.jump_velocity * jump_scale * sqrt(body.stat(&"jump") * body.load_scale())


## How long a wall-run lasts (0: the body can't wall-run, e.g. the DL-1 frame).
func wallrun_time() -> float:
	return movement.wallrun_time * body.stat(&"wallrun") * body.load_scale()


## 0..1+ how much noise the operative makes moving (enemies hear it):
## speed relative to a sprint × the noise stat; crouching is quieter.
func noise_level() -> float:
	if dead:
		return 0.0
	var h: float = Vector3(velocity.x, 0.0, velocity.z).length()
	var n: float = clampf(h / movement.sprint_speed, 0.0, 1.5)
	if _crouching and move_state != MoveState.SLIDE:
		n *= 0.4
	if not is_on_floor() and move_state != MoveState.WALLRUN:
		n *= 0.3
	return n * body.stat(&"noise")


## Rebuilds everything that depends on the body after the loadout changed
## (the loadout screen): stats, actives, health kept in proportion.
func apply_loadout(lo: BodyLoadout) -> void:
	_end_hunter()
	var frac: float = health_fraction()
	loadout = lo
	body.loadout = lo
	body.rebuild()
	health = max_health() * frac
	if augments:
		augments.rebuild()
	if operative:
		operative.rebuild()


func _side_wall() -> Dictionary:
	var cfg: MovementConfig = movement
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from: Vector3 = global_position + Vector3.UP * 1.0
	var right: Vector3 = global_basis.x
	_wall_ray.from = from
	for side: float in [1.0, -1.0]:
		_wall_ray.to = from + right * side * (_capsule.radius + cfg.wallrun_detect)
		var res: Dictionary = space.intersect_ray(_wall_ray)
		if not res.is_empty():
			var n: Vector3 = res["normal"]
			if absf(n.y) < 0.3:
				res["side"] = side
				return res
	return {}


func _try_wallrun(horizontal: Vector3) -> void:
	var res: Dictionary = _side_wall()
	if res.is_empty():
		return
	var n: Vector3 = res["normal"]
	if _last_wall_normal != Vector3.ZERO and n.dot(_last_wall_normal) > 0.9:
		return  # same wall again: touch the floor or another wall first
	move_state = MoveState.WALLRUN
	_dk_used = false
	_wall_normal = Vector3(n.x, 0.0, n.z).normalized()
	wall_side = res["side"]
	_wall_time = 0.0
	_sprinting = false
	var t: Vector3 = _wall_normal.cross(Vector3.UP)
	if t.dot(horizontal) < 0.0:
		t = -t
	_wall_entry_speed = maxf(horizontal.length(), movement.wallrun_speed)
	_wall_entry_left = movement.wallrun_entry_time
	# Swing onto the wall over a moment (see _wallrun) instead of snapping.
	velocity = velocity.lerp(t * _wall_entry_speed, 0.35)
	velocity.y = maxf(velocity.y, 1.5)


func _wallrun(delta: float, forward_push: float) -> void:
	var cfg: MovementConfig = movement
	_wall_time += delta
	var res: Dictionary = _side_wall()
	var run_time: float = wallrun_time()
	var off: bool = res.is_empty() or forward_push < 0.3 or _wall_time > run_time or is_on_floor()
	if _jump_buffer > 0.0:
		# Jump off the wall: away from it, up, and on along it.
		_jump_buffer = 0.0
		var h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
		velocity = h * 0.9 + _wall_normal * cfg.wallrun_jump_out + Vector3.UP * cfg.wallrun_jump_up * jump_scale * sqrt(body.stat(&"jump") * body.load_scale())
		_on_jumped()
		_end_wallrun()
		_slide_move()
		return
	if off:
		_end_wallrun()
		_slide_move()
		return
	var wn: Vector3 = res["normal"]
	_wall_normal = Vector3(wn.x, 0.0, wn.z).normalized()
	var t: Vector3 = _wall_normal.cross(Vector3.UP)
	var h2: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if t.dot(h2) < 0.0:
		t = -t
	var k: float = clampf(_wall_time / maxf(run_time, 0.05), 0.0, 1.0)
	var g: float = cfg.gravity * lerpf(cfg.wallrun_gravity_scale, 1.0, k * k)
	var vy: float = velocity.y - g * delta
	var speed: float = maxf(h2.length(), cfg.wallrun_speed * move_scale)
	var along: Vector3 = t * speed
	if _wall_entry_left > 0.0:
		_wall_entry_left -= delta
		var k2: float = clampf(delta / maxf(_wall_entry_left + delta, 0.001), 0.0, 1.0)
		along = h2.lerp(t * maxf(_wall_entry_speed, speed), k2)
	# Hug the wall a little so small gaps don't drop you.
	velocity = along - _wall_normal * 0.8 + Vector3.UP * vy
	_slide_move()


func _end_wallrun() -> void:
	move_state = MoveState.NORMAL
	_last_wall_normal = _wall_normal
	_wall_cd = movement.wallrun_cooldown
	wall_side = 0.0


# ------------------------------------------------------------------ dropkick (docs/design.md §5.7b)

## Speed (m/s) a dropkick gives the enemy it hits: scales with mass, usable
## strength, impact stat and impact speed.
static func dropkick_strength(cfg: DropkickConfig, mass_kg: float, strength: float, speed: float) -> float:
	return cfg.knock_speed * (mass_kg / 100.0) * strength * clampf(speed / maxf(cfg.knock_ref_speed, 0.1), 0.7, 1.35)


## Launch velocity (m/s, world) given to a dropkicked enemy along horizontal `dir`.
static func dropkick_launch_velocity(cfg: DropkickConfig, push: float, dir: Vector3) -> Vector3:
	var k: float = clampf(push / maxf(cfg.knock_speed, 0.1), cfg.launch_scale_min, cfg.launch_scale_max)
	var r: float = sqrt(k)
	return (dir * cfg.launch_forward_speed + Vector3.UP * cfg.launch_up_speed) * r


## Blunt chest-kick damage of a dropkick of strength `push`; past lethal_push
## breaks the body, unless `dilated` (RX-9 slow-mo: he always flies, design §5.7b).
static func dropkick_damage(cfg: DropkickConfig, push: float, dilated: bool = false) -> float:
	if push >= cfg.lethal_push and (cfg.lethal_when_dilated or not dilated):
		return 9999.0
	var k: float = push / maxf(cfg.knock_speed, 0.1)
	return cfg.damage * clampf(k, 0.65, 2.2)


func _start_dropkick(horizontal: Vector3, wish: Vector3, stick: Vector2) -> void:
	if weapon():
		weapon().motion_reload()
	var cfg: DropkickConfig = dropkick_config
	var cam_fwd: Vector3 = -global_basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var assist: Node3D = _dropkick_target(cam_fwd)
	var forward_push: float = -stick.y
	# Deliberate hard sideways/backward stick with no target ahead -> Max Payne lateral/back dive.
	var is_lateral: bool = assist == null and stick.length() > 0.7 and forward_push < 0.1 and wish.length_squared() > 0.01
	var dir: Vector3 = wish.normalized() if is_lateral else cam_fwd
	if assist != null and not is_lateral:
		var to_t: Vector3 = assist.global_position - global_position
		to_t.y = 0.0
		if to_t.length_squared() > 0.04:
			dir = cam_fwd.lerp(to_t.normalized(), cfg.assist_strength).normalized()
	_dk_dir = dir
	if is_lateral and absf(stick.x) > 0.35:
		_dk_roll_sign = -signf(stick.x)
	else:
		_dk_roll_sign = 1.0
	var sf: float = speed_factor()
	var base_spd: float = maxf(horizontal.length() + cfg.speed_boost, cfg.launch_speed) * sf
	var spd: float = minf(base_spd, cfg.max_speed * maxf(sf, 1.0))
	if is_lateral:
		spd *= 0.85
	var up_scale: float = jump_scale * sqrt(body.stat(&"jump") * body.load_scale())
	var up_pop: float = cfg.launch_up * up_scale
	var vy: float = minf(maxf(velocity.y, 0.0) * cfg.keep_up_fraction + up_pop, up_pop * 1.25)
	velocity = _dk_dir * spd + Vector3.UP * vy
	move_state = MoveState.DROPKICK
	_dk_source = &"dropkick"
	_dk_phase = DropkickPhase.KICK
	_dk_time = 0.0
	_dk_phase_time = 0.0
	_dk_used = true
	_sprinting = false
	_crouching = true
	_dk_hit.clear()
	_dk_draw_started = false
	_dk_slowmo_delay = -1.0
	if dropkick_view:
		dropkick_view.start(yaw, pitch, _dk_roll_sign, is_lateral)
	Sfx.play_ui(&"dropkick_launch", -1.5, 0.06)
	_rumble_pad(cfg.rumble_launch)
	kick_view(cfg.launch_kick_deg * Vector3(1.0, 1.0, _dk_roll_sign))
	dropkicked.emit()


## Closest living enemy or dog inside the subtle dropkick lunge-assist cone.
func _dropkick_target(cam_fwd: Vector3) -> Node3D:
	var cfg: DropkickConfig = dropkick_config
	if cfg.assist_range <= 0.0 or cfg.assist_strength <= 0.0:
		return null
	var me: Vector3 = global_position
	var best: Node3D = null
	var best_score: float = INF
	for n: Node in Enemy.in_reach(get_tree()):
		var n3: Node3D = n as Node3D
		if n3 == null:
			continue
		var e: Enemy = n as Enemy
		var d: AttackDog = n as AttackDog
		# A man tossed up by your own Alley-oop is fair game in the air (§5.7c).
		var oop: bool = e != null and e.alley_by == self and e.in_air()
		if e != null and (not e.alive or (e.launched and not oop)):
			continue
		if d != null and not d.alive:
			continue
		if e == null and d == null and not n is HunterKiller:
			continue
		var to: Vector3 = n3.global_position - me
		if absf(to.y) > (3.4 if oop else 2.2):
			continue
		to.y = 0.0
		var dist: float = to.length()
		if dist < 0.4 or dist > cfg.assist_range:
			continue
		var ang: float = rad_to_deg(cam_fwd.angle_to(to / dist))
		if ang > cfg.assist_cone_deg:
			continue
		var score: float = ang * 0.45 + dist * 4.0
		if score < best_score:
			best_score = score
			best = n3
	return best


func _dropkick(delta: float, wish: Vector3, b_held: bool, jump_pressed: bool, stick: Vector2 = Vector2.ZERO) -> void:
	var cfg: DropkickConfig = dropkick_config
	_dk_time += delta
	_dk_phase_time += delta
	_crouching = true
	match _dk_phase:
		DropkickPhase.KICK:
			var h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
			var spd: float = h.length()
			if spd > 0.2 and wish.length() > 0.2:
				var dir: Vector3 = h / spd
				var ang: float = dir.signed_angle_to(wish.normalized(), Vector3.UP)
				var turn: float = clampf(ang, -cfg.air_steer * delta, cfg.air_steer * delta)
				dir = dir.rotated(Vector3.UP, turn)
				_dk_dir = dir
				h = dir * spd
			var vy: float = maxf(velocity.y - movement.gravity * cfg.gravity_scale * delta, -movement.max_fall_speed)
			velocity = Vector3(h.x, vy, h.z)
			var pre_speed: float = maxf(spd, cfg.launch_speed * 0.8)
			_slide_move()
			if _dropkick_check_hits(pre_speed):
				return
			if is_on_floor() and _dk_phase_time > 0.06:
				_dropkick_enter_recover(absf(vy))
		DropkickPhase.REBOUND:
			var h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
			# Launch and Kickback leave A available for one dropkick.
			if _dk_source != &"dropkick" and jump_pressed and not _dk_used and _dk_cd <= 0.0 \
					and _dk_phase_time >= cfg.min_air_time and not _near_floor(cfg.land_grace_height):
				_jump_buffer = 0.0
				_start_dropkick(h, wish, stick)
				return
			if wish.length() > 0.15:
				h = movement.air_step(h, wish, movement.walk_speed * speed_factor(), body.stat(&"agility") * 0.6, delta)
			var own_arc: bool = _dk_source != &"dropkick"
			var g: float = movement.gravity * (_dk_air_gravity if own_arc else cfg.rebound_gravity_scale)
			if own_arc and absf(velocity.y) < _dk_hang_speed:
				g *= _dk_hang_scale
			var vy: float = maxf(velocity.y - g * delta, -movement.max_fall_speed)
			velocity = Vector3(h.x, vy, h.z)
			_slide_move()
			if is_on_floor() and _dk_phase_time > 0.05:
				_dropkick_enter_recover(absf(vy))
		DropkickPhase.RECOVER:
			var h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
			var spd: float = maxf(0.0, h.length() - cfg.recover_friction * delta)
			h = h.normalized() * spd if spd > 0.01 else Vector3.ZERO
			var vy: float = -1.0 if is_on_floor() else maxf(velocity.y - movement.gravity * delta, -movement.max_fall_speed)
			velocity = Vector3(h.x, vy, h.z)
			_move_with_steps(delta, is_on_floor())
			if jump_pressed and is_on_floor() and _dk_phase_time >= cfg.recover_time * cfg.recover_jump_cancel_at and _can_stand():
				_finish_dropkick(false)
				velocity.y = jump_velocity()
				_on_jumped()
				_slide_move()
				return
			if _dk_phase_time >= cfg.recover_time:
				_finish_dropkick(b_held or not _can_stand())


## Checks boot contact against living enemies (and dogs) during KICK.
## Blasts struck enemies far into the air and triggers the fall-back rebound.
func _dropkick_check_hits(impact_speed: float) -> bool:
	var cfg: DropkickConfig = dropkick_config
	var me: Vector3 = global_position
	var travel_dir: Vector3 = _dk_dir if _dk_dir.length_squared() > 0.01 else -global_basis.z
	travel_dir.y = 0.0
	travel_dir = travel_dir.normalized()
	# RX-9's extra push sends him further, it doesn't hurt him more: damage and
	# the lethal check use the kick without it, and slowed time never kills outright.
	var dilation_bonus: float = 1.0 + 0.15 * TimeControl.dilation_amount()
	var base_push: float = dropkick_strength(cfg, body.mass_kg, body.usable_strength() * body.stat(&"impact"), impact_speed)
	var push: float = base_push * dilation_bonus
	var dmg: float = dropkick_damage(cfg, base_push, TimeControl.dilation_amount() >= 0.2)
	var lethal: bool = dmg >= 9999.0
	var hit_any: bool = false
	var hit_point: Vector3 = me + travel_dir * 0.9 + Vector3.UP * 1.1
	var primary_away: Vector3 = travel_dir

	for n: Node in Enemy.in_reach(get_tree()):
		if n in _dk_hit:
			continue
		var e: Enemy = n as Enemy
		var d: AttackDog = n as AttackDog
		if n is HunterKiller:
			var robot := n as HunterKiller
			var gap := robot.global_position - me
			if not robot.alive or absf(gap.y) > cfg.hit_vertical_reach:
				continue
			gap.y = 0.0
			if gap.length() > cfg.hit_reach + 0.15 or gap.normalized().dot(travel_dir) < -0.1:
				continue
			if not robot.clear_path(me + Vector3.UP, robot.chest_position()):
				continue
			_dk_hit.append(robot)
			var away := (travel_dir * 0.78 + gap.normalized() * 0.22).normalized()
			var staggered := robot.dropkick(away, body.mass_kg, body.usable_strength(), base_push)
			_dropkick_rebound(robot.chest_position(), away, &"impact_metal")
			if not staggered:
				velocity = -away * robot.config.bounce_back + Vector3.UP * robot.config.bounce_up
			EventBus.dropkick_impact.emit(robot, base_push)
			return true
		if e != null:
			var oop: bool = e.alley_by == self and e.in_air()
			if not e.alive or (e.launched and not oop):
				continue
			if e.boss and (e.boss.is_down() or e.boss.phase == BossBrain.Phase.INTRO):
				continue
			var to: Vector3 = e.global_position - me
			if to.y > cfg.hit_vertical_reach + (1.4 if oop else 0.0) or to.y < -cfg.hit_vertical_reach:
				continue
			to.y = 0.0
			var dist: float = to.length()
			var reach: float = cfg.hit_reach + (0.55 if hit_any else 0.0)
			if dist > reach or (dist > 0.25 and to.normalized().dot(travel_dir) < -0.1):
				continue
			_dk_hit.append(n)
			var away: Vector3 = (travel_dir * 0.78 + to.normalized() * 0.22).normalized() if dist > 0.05 else travel_dir
			var chest: Vector3 = e.body.chest_position()
			if not hit_any:
				hit_point = chest
				primary_away = away
			hit_any = true
			if e.boss:
				e.knock_back(away * push + Vector3.UP * 3.0, self, dmg, cfg.morale_loss)
			else:
				var lv: Vector3 = dropkick_launch_velocity(cfg, push, away)
				if oop:
					# The alley-oop finish: a body you threw yourself goes × alley_scale into the pack.
					lv *= e.alley_scale
					e.alley_by = null
					EventBus.clinch_move.emit(e, &"alley_dropkick")
				e.launch(lv, self, cfg.morale_loss, cfg.launch_gravity, cfg.launch_tumble_deg,
						cfg.launch_stun, dmg, cfg.launch_max_speed, cfg.wall_slam_damage, cfg)
			Gore.spray(chest, away + Vector3.UP * 0.25, clampf(push / 7.5, 0.7, 2.0), 8 if lethal else 5)
			Gore.mist(chest, away, 0.9 if lethal else 0.55)
			EventBus.dropkick_impact.emit(e, push)
		elif d != null:
			if not d.alive:
				continue
			var to_d: Vector3 = d.global_position - me
			if absf(to_d.y) > cfg.hit_vertical_reach:
				continue
			to_d.y = 0.0
			var dist_d: float = to_d.length()
			if dist_d > cfg.hit_reach + 0.25 or (dist_d > 0.25 and to_d.normalized().dot(travel_dir) < -0.1):
				continue
			_dk_hit.append(n)
			var away_d: Vector3 = (travel_dir * 0.78 + to_d.normalized() * 0.22).normalized() if dist_d > 0.05 else travel_dir
			var chest_d: Vector3 = d.chest_position()
			if not hit_any:
				hit_point = chest_d
				primary_away = away_d
			hit_any = true
			d.strike(dmg, away_d * push + Vector3.UP * 4.2, self)
			Gore.spray(chest_d, away_d + Vector3.UP * 0.2, 1.0, 5)
			EventBus.dropkick_impact.emit(d, push)

	if hit_any:
		_dropkick_rebound(hit_point, primary_away)
	return hit_any


## Newton's third law: kicking off an enemy pops you up and back so they arc
## across your crosshair while your gun whips up for Max Payne follow-up shots.
func _dropkick_rebound(hit_point: Vector3, away: Vector3, sound: StringName = &"impact_flesh") -> void:
	var cfg: DropkickConfig = dropkick_config
	_dk_phase = DropkickPhase.REBOUND
	_dk_phase_time = 0.0
	var up_scale: float = jump_scale * sqrt(body.stat(&"jump") * body.load_scale())
	velocity = -away * cfg.rebound_back + Vector3.UP * cfg.rebound_up * up_scale
	if dropkick_view:
		dropkick_view.on_impact()
	_trigger_dropkick_draw()
	Sfx.play_ui(&"dropkick_hit", 0.5, 0.05)
	Sfx.play_at(sound, hit_point, 2.5, 0.08)
	_rumble_pad(cfg.rumble_impact)
	kick_view(cfg.impact_kick_deg * Vector3(1.0, 1.0, _dk_roll_sign))
	# Crisp impact crunch hitstop; if RX-9 time dilation isn't already slowing the
	# world, follow with a short slow-mo rebound beat to line up the midair shot.
	_dive_beat(cfg.hitstop_time, cfg.hitstop_scale, cfg.slowmo_time, cfg.slowmo_scale)


## The air stance's beat: a crisp hit-stop, then (unless RX-9 is already
## slowing the world: then it carries it, no double stall) a short slow beat.
func _dive_beat(hitstop_time: float, hitstop_scale: float, slowmo_time: float, slowmo_scale: float) -> void:
	_dk_slowmo_time = slowmo_time
	_dk_slowmo_scale = slowmo_scale
	if TimeControl.dilation_amount() >= 0.2:
		TimeControl.hitstop(hitstop_time * 0.85, maxf(hitstop_scale, 0.28))
		_dk_slowmo_delay = -1.0
	else:
		TimeControl.hitstop(hitstop_time, hitstop_scale)
		_dk_slowmo_delay = hitstop_time + 0.01


## The 629's powered hip shot triggers the suit's lateral or backward dive.
## A rebound can change course, but keeps its original dropkick and gravity rules.
func try_kickback(gun: WeaponData) -> bool:
	if kickback_used or is_on_floor() or is_dashing() or dead or move_lock or not input_enabled:
		return false
	if not dropkick_config or (clinch and clinch.blocks_moves()):
		return false
	var rebound: bool = in_dive_stance() and _dk_phase == DropkickPhase.REBOUND
	if move_state != MoveState.NORMAL and not rebound:
		return false
	var tilt: float = gun.overdrive_kickback_tilt
	var side: float = _move_stick.x
	var back: float = _move_stick.y
	if gun.overdrive_kickback_speed <= 0.0 or maxf(absf(side), back) < tilt:
		return false
	var dir: Vector3 = global_basis * Vector3(side, 0.0, maxf(back, 0.0)).normalized()
	var launch: Vector3 = dir * gun.overdrive_kickback_speed * speed_factor()
	launch.y = dropkick_config.rebound_up
	var roll: float = -signf(side) if absf(side) >= tilt else 1.0
	kickback_used = true
	if rebound:
		velocity = launch
		_dk_roll_sign = roll
	else:
		enter_dive_stance(&"kickback", roll, launch)
	Sfx.play_ui(&"dropkick_launch", -5.0, 0.06)
	return true


## Into the air stance from outside a dropkick (docs/design.md §5.7c: the
## Clinch's Launch): flying on `launch` (m/s, world) with the gun
## going straight into the canted pose (it's already in the right hand: no
## holster tuck), the camera canted by `roll_sign`, the tight airborne spread,
## and the dropkick still to come on A (one per airtime). Lands in the
## dropkick's braking skid. `beat`: hit-stop time and scale, slow-motion time
## and scale (zero time: none). `air`: gravity (× movement gravity; zero: the
## dropkick's rebound_gravity_scale), apex hang speed (m/s) and scale.
func enter_dive_stance(source: StringName, roll_sign: float, launch: Vector3, beat: Vector4 = Vector4.ZERO, air: Vector3 = Vector3.ZERO) -> void:
	if dropkick_config == null:
		velocity = launch
		return
	_dash_left = 0.0
	move_state = MoveState.DROPKICK
	_dk_source = source
	_dk_phase = DropkickPhase.REBOUND
	_dk_time = dropkick_config.fire_lock_time
	_dk_phase_time = 0.0
	_dk_roll_sign = roll_sign if absf(roll_sign) > 0.01 else 1.0
	_dk_used = false
	_dk_hit.clear()
	_dk_tuck = 0.0
	_dk_air_gravity = air.x if air.x > 0.0 else dropkick_config.rebound_gravity_scale
	_dk_hang_speed = air.y
	_dk_hang_scale = air.z if air.z > 0.0 else 1.0
	_dk_draw_started = true
	_sprinting = false
	_crouching = true
	velocity = launch
	# The Clinch's own leg beat (the boot on his back) plays out; a dropkick's stops.
	if dropkick_view and not dropkick_view.in_beat():
		dropkick_view.stop()
	if beat.x > 0.0 or beat.z > 0.0:
		_dive_beat(beat.x, beat.y, beat.z, beat.w)


func _dropkick_enter_recover(fall_speed: float) -> void:
	var cfg: DropkickConfig = dropkick_config
	_dk_phase = DropkickPhase.RECOVER
	_dk_phase_time = 0.0
	_dk_used = false
	if dropkick_view:
		dropkick_view.begin_retract()
	_trigger_dropkick_draw()
	_update_floor_surface()
	_land_spring.kick(Vector3(0.0, -minf(maxf(fall_speed, 5.0) * movement.land_dip_per_mps * 1.15, movement.land_dip_max), 0.0))
	Sfx.play_ui(&"dropkick_land", -2.5, 0.06)
	if movement.footsteps:
		Sfx.play_step(_step_bank(), movement.land_step_db - 2.0, 0.05)
	_rumble_pad(cfg.rumble_land)
	landed.emit(fall_speed)


func _finish_dropkick(stay_crouched: bool) -> void:
	move_state = MoveState.NORMAL
	_dk_phase = DropkickPhase.NONE
	_dk_cd = dropkick_config.cooldown
	_crouching = stay_crouched
	if dropkick_view:
		dropkick_view.begin_retract()


func _end_dropkick_immediate() -> void:
	if move_state == MoveState.DROPKICK:
		move_state = MoveState.NORMAL
	_dk_phase = DropkickPhase.NONE
	_dk_tuck = 0.0
	_dk_dive = 0.0
	_dk_eye_blend = 0.0
	_dk_draw_started = false
	_dk_slowmo_delay = -1.0
	if dropkick_view:
		dropkick_view.stop()


func _trigger_dropkick_draw() -> void:
	if _dk_draw_started:
		return
	_dk_draw_started = true
	var w: PlayerWeapon = weapon()
	if w != null and not w.stowed and _dk_tuck > 0.15:
		Sfx.play_ui(&"dropkick_draw", -4.5, 0.05)


func _update_dropkick_visuals(delta: float, real_dt: float) -> void:
	var cfg: DropkickConfig = dropkick_config
	if cfg == null:
		return
	if _dk_slowmo_delay >= 0.0:
		_dk_slowmo_delay -= real_dt
		if _dk_slowmo_delay < 0.0 and TimeControl.dilation_amount() < 0.2 and _dk_slowmo_time > 0.0:
			TimeControl.hitstop(_dk_slowmo_time, _dk_slowmo_scale)
	var pdt: float = delta * TimeControl.player_boost()
	if dropkick_view:
		dropkick_view.tick(pdt, view_steady)
	if move_state == MoveState.DROPKICK:
		if not _dk_draw_started and (_dk_phase != DropkickPhase.KICK or _dk_time >= cfg.tuck_in_time + cfg.tuck_hold_time):
			_trigger_dropkick_draw()
		if not _dk_draw_started:
			_dk_tuck = move_toward(_dk_tuck, 1.0, pdt / maxf(cfg.tuck_in_time, 0.01))
			_dk_dive = move_toward(_dk_dive, 0.0, pdt * 10.0)
		else:
			_dk_tuck = move_toward(_dk_tuck, 0.0, pdt / maxf(cfg.draw_up_time * 0.65, 0.01))
			var dive_target: float = 0.0 if _dk_phase == DropkickPhase.RECOVER else 1.0
			var dive_rate: float = 1.0 / maxf(cfg.recover_time * 0.7, 0.05) if _dk_phase == DropkickPhase.RECOVER else 1.0 / maxf(cfg.draw_up_time, 0.01)
			_dk_dive = move_toward(_dk_dive, dive_target, pdt * dive_rate)
	else:
		_dk_tuck = move_toward(_dk_tuck, 0.0, pdt * 10.0)
		_dk_dive = move_toward(_dk_dive, 0.0, pdt * 8.0)


func _near_floor(dist: float) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * 0.15, global_position - Vector3.UP * dist,
			Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
	return not space.intersect_ray(q).is_empty()


func _can_stand() -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var shape: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = _capsule.radius * 0.88
	cap.height = movement.stand_height * 0.94
	shape.shape = cap
	shape.transform = Transform3D(Basis(), global_position + Vector3.UP * (movement.stand_height * 0.5 + 0.02))
	shape.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
	return space.intersect_shape(shape, 1).is_empty()


func _rumble_pad(r: Vector3) -> void:
	Rumble.pulse(r, Rumble.Rank.HIT)


func _try_mantle() -> bool:
	var cfg: MovementConfig = movement
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var fwd: Vector3 = -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var feet: Vector3 = global_position
	var wall: Dictionary = {}
	for h: float in [0.5, 1.1, 1.7]:
		_wall_ray.from = feet + Vector3.UP * h
		_wall_ray.to = _wall_ray.from + fwd * (_capsule.radius + cfg.mantle_reach)
		wall = space.intersect_ray(_wall_ray)
		if not wall.is_empty():
			break
	if wall.is_empty():
		return false
	var wall_at: Vector3 = wall["position"]
	var max_h: float = cfg.mantle_max_height * body.stat(&"climb")
	var probe: Vector3 = Vector3(wall_at.x, feet.y + max_h + 0.3, wall_at.z) + fwd * 0.4
	_wall_ray.from = probe
	_wall_ray.to = Vector3(probe.x, feet.y + cfg.mantle_min_height - 0.05, probe.z)
	var top: Dictionary = space.intersect_ray(_wall_ray)
	if top.is_empty():
		return false
	var top_at: Vector3 = top["position"]
	var top_n: Vector3 = top["normal"]
	var height: float = top_at.y - feet.y
	if top_n.y < 0.7 or height < cfg.mantle_min_height or height > max_h:
		return false
	# Room to stand up there?
	var shape: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = _capsule.radius * 0.9
	cap.height = cfg.stand_height * 0.95
	shape.shape = cap
	shape.transform = Transform3D(Basis(), top_at + Vector3.UP * (cfg.stand_height * 0.5 + 0.06))
	shape.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
	if not space.intersect_shape(shape, 1).is_empty():
		return false
	move_state = MoveState.MANTLE
	_dk_used = false
	_mantle_from = global_position
	_mantle_to = top_at + Vector3.UP * 0.02
	_mantle_t = 0.0
	_mantle_exit_speed = maxf(Vector2(velocity.x, velocity.z).length() * cfg.mantle_keep_speed, 3.0)
	_sprinting = false
	velocity = Vector3.ZERO
	Sfx.play_ui(&"mantle", -6.0, 0.05)
	return true


func _mantle(delta: float) -> void:
	var cfg: MovementConfig = movement
	var height: float = maxf(_mantle_to.y - _mantle_from.y, 0.1)
	var vault: float = clampf(_mantle_exit_speed / maxf(cfg.sprint_speed, 0.1), 0.6, 1.25)
	_mantle_t = minf(_mantle_t + delta * body.stat(&"agility") * vault / (cfg.mantle_time * (0.7 + 0.3 * height / cfg.mantle_max_height)), 1.0)
	# Up first, then over the edge.
	var up: float = clampf(_mantle_t / 0.65, 0.0, 1.0)
	var over: float = clampf((_mantle_t - 0.45) / 0.55, 0.0, 1.0)
	up = 1.0 - (1.0 - up) * (1.0 - up)
	over = over * over * (3.0 - 2.0 * over)
	var p: Vector3 = _mantle_from.lerp(Vector3(_mantle_to.x, _mantle_from.y, _mantle_to.z), over)
	p.y = lerpf(_mantle_from.y, _mantle_to.y, up)
	global_position = p
	if _mantle_t >= 1.0:
		move_state = MoveState.NORMAL
		var fwd: Vector3 = -global_basis.z
		fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
		# Come over the top still moving: a vault at a run, a climb from a stand.
		velocity = fwd * _mantle_exit_speed
		_sprinting = _mantle_exit_speed > cfg.walk_speed


func _apply_view() -> void:
	rotation.y = yaw
	_head.rotation.x = pitch


func _update_crouch_pose(delta: float) -> void:
	var cfg: MovementConfig = movement
	var target: float = 1.0 if _crouching else 0.0
	# Camera roll: into the slide a little, away from the wall on a wall-run,
	# cinematic John Woo / Max Payne cant during an airborne dropkick.
	var roll: float = 0.0
	if move_state == MoveState.DROPKICK and dropkick_config:
		if _dk_phase == DropkickPhase.KICK or _dk_phase == DropkickPhase.REBOUND:
			roll = -deg_to_rad(dropkick_config.dive_roll_deg) * _dk_roll_sign
	elif move_state == MoveState.SLIDE:
		roll = deg_to_rad(cfg.slide_tilt_deg)
	elif move_state == MoveState.WALLRUN:
		roll = deg_to_rad(cfg.wallrun_tilt_deg) * wall_side
	# A slight lean into a strafe.
	var side: float = velocity.dot(global_basis.x) / maxf(cfg.sprint_speed, 0.1)
	var strafe: float = -deg_to_rad(cfg.strafe_roll_deg) * clampf(side, -1.0, 1.0) if move_state == MoveState.NORMAL and is_on_floor() else 0.0
	_strafe_roll = lerpf(_strafe_roll, strafe, 1.0 - exp(-6.0 * delta))
	_roll = lerpf(_roll, roll, 1.0 - exp(-10.0 * delta))
	# The stride, the heel strikes and the weight shift (Gait); less with the sights up.
	var motion: float = Settings.motion_scale()
	gait.motion = motion
	var g_k: float = (lerpf(1.0, cfg.ads_bob_scale, view_steady) if not dead else 0.0) * motion
	_gait_deg = gait.head_rotation_deg() * Vector3(-g_k, g_k, g_k)
	_turn_view()
	_crouch_blend = move_toward(_crouch_blend, target, cfg.crouch_transition_speed * delta)
	# Eased in and out (smoothstep), so the camera doesn't drop at a constant rate.
	var ease_c: float = _crouch_blend * _crouch_blend * (3.0 - 2.0 * _crouch_blend)
	var height: float = lerpf(cfg.stand_height, cfg.crouch_height, _crouch_blend)
	# Writing the shape invalidates Jolt's collider, even while standing
	# still. Compare the requested height before the engine rounds it.
	if height != _capsule_height:
		_capsule_height = height
		_capsule.height = height
		_collision.position.y = height * 0.5
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-cfg.step_smooth * delta))
	_land_spring.step(delta)
	# Airborne dropkick sits slightly above crouch height, then drops to crouch on touchdown.
	var dk_air: float = 1.0 if move_state == MoveState.DROPKICK and _dk_phase != DropkickPhase.RECOVER else 0.0
	_dk_eye_blend = lerpf(_dk_eye_blend, dk_air, 1.0 - exp(-12.0 * delta))
	var base_eye: float = lerpf(cfg.stand_eye_height, cfg.crouch_eye_height, ease_c)
	if dropkick_config and _dk_eye_blend > 0.001:
		base_eye = lerpf(base_eye, dropkick_config.dive_eye_height, _dk_eye_blend)
	# Draw the camera between the last two physics ticks.
	camera_lag = Vector3.ZERO
	if cfg.camera_interpolation and not dead:
		var f: float = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
		camera_lag = _tick_prev.lerp(_tick_now, f) - global_position
		if camera_lag.length() > 1.0 or not global_position.is_equal_approx(_tick_now):
			camera_lag = Vector3.ZERO  # teleported this frame
	var local_lag: Vector3 = global_basis.inverse() * camera_lag
	var g_pos: Vector3 = gait.head_offset() * g_k
	var moved: Vector3 = g_pos + (Vector3(0.0, _land_spring.value.y, 0.0) + body_motion_pos) * motion
	moved.y = maxf(moved.y, -view.cfg.dip_max)
	_head.position = local_lag + moved + Vector3(0.0, base_eye + _step_offset, 0.0)


func _on_settings_changed() -> void:
	_camera.fov = Settings.vertical_fov * fov_scale
