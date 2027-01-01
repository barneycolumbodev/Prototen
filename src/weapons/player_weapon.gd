class_name PlayerWeapon
extends Node
## The player's guns (docs/m1-gunplay-plan.md). Holds a small loadout (the
## suppressed pistol, the MG42, the Mossberg 500 pump gun, the RC-6 rail carbine, the M14/P, the MP5, the switched Glock 22, the M32A1,
## the Governor lever action, the SL-9 Slagger plasma pistol, the Steyr AUG, the SPAS-12 pump gun, the
## .44 Magnum revolver, MP40, bolter, SCAR-UH Fenrir, AMR-50 Kestrel and Type 1-1 flamethrower), one viewmodel
## rig per gun. Reads the
## controller, runs the active gun's GunMechanism, fires rounds through
## Ballistics from the eye (so the round goes exactly where the crosshair or
## sights point, plus the gun's spread), and drives every piece of feedback:
## camera recoil, viewmodel springs, flash, shells, tracers, sound and rumble.
##
## Controls (CLAUDE.md §9.4): RT fire, LT held = aim down sights, X reload.
## Y: a tap swaps back to the previous gun; holding it opens the weapon wheel
## (time slows; the right stick picks a category, the D-pad scrolls the guns
## in it, letting go draws the one shown; owner, 2026-11-20). Switching
## cancels a reload. `over_enemy` says whether the line of sight is on an
## enemy (reticles turn crimson, ReticleStyle). Firing during a sprint drops the
## sprint first. The active gun's "Carry" values slow the player down.
##
## D-pad Up toggles the Fenrir's underbarrel or picks the next load on
## guns with shell types (the Mossberg 500). A moment after the last press the
## gun swaps: a tube tips its shells out and takes the new ones, a magazine is
## changed and the old shell racked out (GunMechanism). Each shot fires
## the load in the chamber (`pellets` projectiles in a pattern). A load with
## `use_optic` mounts the optic: aiming goes through it, and near full aim the
## viewmodel hides behind the HUD's scope view (`scope_amount()`).
##
## Railguns (WeaponData.charge_time > 0): each shot gets the capacitor's
## charge as its power (speed, recoil); a rising whine plays while it
## recharges and a tone when it's full; overheating lifts the vent shroud and
## steams for `vent_time`; the glow strips follow charge and heat.
##
## Aim line (`aim_forward()`): rounds leave the eye along the centre of the
## view, or, for guns with `aim_follows_gun` > 0, turned by that fraction of
## the viewmodel's own turn (sway, recoil, poses), so they go where the gun
## points. A laser (`laser_range` > 0, the MP5) draws its beam and dot along
## that same line, so the dot is the centre of the shot cone. Guns with
## `sprint_fire` shoot on the run: the trigger doesn't end a sprint and the
## gun comes up out of the sprint pose while firing.
##
## Grenade launchers (WeaponData.grenade, the M32A1): each shot launches a
## 40 mm round from the muzzle (Grenades). At the hip it leaves toward what the
## view is on and drops on its way, and `impact_point` is where it would land
## (the HUD marks it). Aimed, the fire control lases the point under the sight
## (`fcs_*`): the round is sent on the arc that passes through it (just over
## it for a surface) and its fuze is set to burst `airburst_offset` past it.
## The cylinder (WeaponData.cylinder_chambers) turns a chamber per shot, swings
## out to reload a round at a time, and shows a case head in every loaded or
## spent chamber.
##
## The .44 Magnum (WeaponData.speedloader): the same cylinder, but a reload is
## a speedloader: swing out, muzzle up, the ejector throws all six cases, muzzle
## down, six rounds pushed in at once, the cylinder snapped shut. Every shot
## leaps the gun up out of the grip (`vm_flip_*`), shakes the view and punches
## the field of view, throws a cloud out of the muzzle and spits smoke from the
## cylinder gap, and the barrel keeps smoking after (BarrelSmoke).

signal fired
signal nanite_overdrive
signal ammo_changed(loaded: int, reserve: int)
signal weapon_changed(data: WeaponData)


## One gun in the loadout.
class Slot:
	extends RefCounted
	var data: WeaponData
	## Original .tres WeaponData resource (differs from `data` in Survival finite-ammo mode).
	var source_data: WeaponData
	var rig: ViewmodelRig
	var mechanism: GunMechanism
	var feed_progress: float = 0.0
	var motion: ViewmodelMotion
	var hip_xform: Transform3D
	var ads_xform: Transform3D
	var optic_xform: Transform3D
	## What one round of each load is fired with (AmmoData.apply_to), same order as data.ammo_types.
	var rounds: Array[WeaponData] = []
	## Revolver cylinder: what each chamber holds (CHAMBER_*), the one on the
	## bore, and how far it has turned (degrees; `cyl_target` is where it's going).
	var chambers: PackedInt32Array = PackedInt32Array()
	var bore: int = 0
	var cyl_angle: float = 0.0
	var cyl_target: float = 0.0
	## How far the crane is out on screen (0..1).
	var crane: float = 0.0
	## Plasma guns: the charge drawn at the emitter.
	var plasma_fx: PlasmaCharge
	## Rifle scopes: the stop the zoom ring is thrown to, and where it is on the way there.
	var scope_stop: int = 0
	var scope_lever: float = 0.0
	## The gun's other build (WeaponData.variant), put away. Only the one in the
	## loadout holds a reference, so the pair can be freed.
	var alt: Slot

	func _init(p_data: WeaponData, p_rig: ViewmodelRig, p_source: WeaponData = null) -> void:
		data = p_data
		source_data = p_source if p_source else p_data
		rig = p_rig
		mechanism = GunMechanism.new(data)
		motion = ViewmodelMotion.new(data)
		hip_xform = rig.config.weapon_transform()
		ads_xform = PlayerWeapon.ads_transform(data)
		optic_xform = PlayerWeapon.eye_transform(data.optic_eye_position, data.optic_look_target)
		build_rounds()
		chambers.resize(data.cylinder_chambers)
		chambers.fill(PlayerWeapon.CHAMBER_LIVE)

	func build_rounds() -> void:
		rounds.clear()
		for a: AmmoData in data.ammo_types:
			rounds.append(a.apply_to(data))
		if data.bow:
			for h: ArrowData in data.bow.heads:
				rounds.append(ArrowFlight.build_round(data, h))

	## Round data for load `index` (the gun's own data if it has no shell types).
	func round_for(index: int) -> WeaponData:
		return rounds[index] if index >= 0 and index < rounds.size() else data

	func ammo(index: int) -> AmmoData:
		return data.ammo_types[index] if index >= 0 and index < data.ammo_types.size() else null


## A cylinder chamber: empty, a live round, a spent case.
const CHAMBER_EMPTY: int = 0
const CHAMBER_LIVE: int = 1
const CHAMBER_SPENT: int = 2

## Guns in switch order, and the viewmodel rig of each (same order).
@export var loadout: Array[WeaponData] = [
	preload("res://data/weapons/pistol_57.tres"),
	preload("res://data/weapons/mg42.tres"),
	preload("res://data/weapons/mossberg500.tres"),
	preload("res://data/weapons/rail_carbine.tres"),
	preload("res://data/weapons/m14p.tres"),
	preload("res://data/weapons/mp5.tres"),
	preload("res://data/weapons/glock22.tres"),
	preload("res://data/weapons/m32.tres"),
	preload("res://data/weapons/governor.tres"),
	preload("res://data/weapons/slagger.tres"),
	preload("res://data/weapons/aug.tres"),
	preload("res://data/weapons/spas12.tres"),
	preload("res://data/weapons/magnum44.tres"),
	preload("res://data/weapons/mp40.tres"),
	preload("res://data/weapons/bolter.tres"),
	preload("res://data/weapons/fenrir.tres"),
	preload("res://data/weapons/kestrel.tres"),
	preload("res://data/weapons/flamethrower.tres"),
	preload("res://data/weapons/ironstave.tres"),
	preload("res://data/weapons/splinter.tres"),
]
@export var rig_paths: Array[NodePath] = [^"../Head/Camera3D/Viewmodel", ^"../Head/Camera3D/ViewmodelMG42",
		^"../Head/Camera3D/ViewmodelMossberg", ^"../Head/Camera3D/ViewmodelRail", ^"../Head/Camera3D/ViewmodelM14",
		^"../Head/Camera3D/ViewmodelMP5", ^"../Head/Camera3D/ViewmodelGlock", ^"../Head/Camera3D/ViewmodelM32",
		^"../Head/Camera3D/ViewmodelGovernor", ^"../Head/Camera3D/ViewmodelSlagger",
		^"../Head/Camera3D/ViewmodelAUG", ^"../Head/Camera3D/ViewmodelSPAS12", ^"../Head/Camera3D/ViewmodelMagnum",
		^"../Head/Camera3D/ViewmodelMP40", ^"../Head/Camera3D/ViewmodelBolter",
		^"../Head/Camera3D/ViewmodelFenrir", ^"../Head/Camera3D/ViewmodelKestrel",
		^"../Head/Camera3D/ViewmodelFlamethrower", ^"../Head/Camera3D/ViewmodelIronstave",
		^"../Head/Camera3D/ViewmodelSplinter"]
## The Fenrir's other build, the Hati (WeaponData.variant).
@export var variant_rig_path: NodePath = ^"../Head/Camera3D/ViewmodelHati"
@export var input_enabled: bool = true
@export var wheel_config: WeaponWheelConfig = preload("res://data/input/weapon_wheel.tres")

var slots: Array[Slot] = []
var current: int = 0
## Snatched single-magazine enemy firearm override (never added to `slots` / weapon wheel).
var _snatched: Slot = null
var _snatched_id: StringName = &""
var _snatched_rigs: Dictionary[StringName, ViewmodelRig] = {}
var _snatched_empty_t: float = -1.0
## True while a snatched first-person melee weapon (Fire Axe / Cleaver) is wielded.
var _melee_stowed: bool = false
## Active gun's data / mechanism / procedural motion.
var data: WeaponData:
	get:
		if _snatched != null:
			return _snatched.data
		return slots[current].data if not slots.is_empty() else loadout[0]
var mechanism: GunMechanism:
	get:
		return _snatched.mechanism if _snatched != null else slots[current].mechanism
var motion: ViewmodelMotion:
	get:
		return _snatched.motion if _snatched != null else slots[current].motion
## 0..1 aim-down-sights amount (linear in time; `ads_visual()` is eased).
var ads: float = 0.0
var aim_held: bool = false
var _aim_on: bool = false
var roll_call := RollCall.new()
var _sweep_turn: Quaternion = Quaternion.IDENTITY
var _sweep_start: Quaternion = Quaternion.IDENTITY
## Extra spread from rapid fire, degrees.
var bloom: float = 0.0
## Seconds of sustained fire (drives the hip walk of heavy guns).
var sustained: float = 0.0
## Current full-width spread cone in degrees (where the shot is centred).
var spread: float = 0.0
## Spread plus the pellet pattern: the cone the whole shot lands in (HUD reticle).
var reticle_spread: float = 0.0
## Camera recoil spring, degrees: x = pitch up, y = yaw right, z = roll.
var cam_recoil: Spring
## Gun being switched to (-1 = not switching) and holster time left.
var switching_to: int = -1
## Gun drawn before this one (a tap on Y goes back to it; -1 = none yet).
var previous: int = -1
## Weapon wheel: open, the category the stick points at
## (WeaponData.WheelCategory) and the gun (slot) shown in it.
var wheel_open: bool = false
var wheel_category: int = 0
var wheel_pick: int = 0
## The gun each category last showed (category -> slot), like GTA V's wheel.
var _category_pick: Dictionary[int, int] = {}
## The laser (guns with `laser_range` > 0): beam and dot on the aim line.
var laser: WeaponLaser
## Gun smoke (guns with `blast_smoke` / `barrel_smoke`): the shot's cloud and the smoking barrel.
var smoke: BarrelSmoke
## The trigger is held this physics tick (sprint fire keeps the gun up while it is).
var trigger_held: bool = false
var _wait_for_trigger_release := false
## The line of sight is on a live enemy; `enemy_amount` eases 0..1 for colour.
var over_enemy: bool = false
var enemy_amount: float = 0.0
## Metres along the sight line, reused by the scope without another cast.
var sight_range: float = -1.0
## Fire control (launchers, aimed): the rangefinder's point and range (-1:
## no return), whether it's on a body, inside the arming distance, and whether
## the solution is ready (aimed for `fcs_lock_time`).
var fcs_point: Vector3 = Vector3.INF
var fcs_range: float = -1.0
var fcs_on_body: bool = false
var fcs_too_close: bool = false
var fcs_locked: bool = false
## Launchers at the hip: where a round fired now would land (INF: nowhere
## near) and how far it would fly to get there.
var impact_point: Vector3 = Vector3.INF
var impact_path: float = 0.0
var _fcs_time: float = 0.0
var _impact_tick: int = 0

var _player: Player
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _sprint_out: float = 0.0
var _holster_left: float = 0.0
var _since_shot: float = 99.0
## The colour of a hull still in the gun (WeaponData.eject_at_rear), clear when there's none.
var _hull_waiting: Color = Color(0, 0, 0, 0)
var _shots: int = 0
var _tail_cooldown: float = 0.0
var _belt_shake: Spring
var _cover_closed_sound: bool = true
var _crane_closed_sound: bool = true
## Railgun charge whine (stopped when the next shot fires).
var _charge_voice: AudioStreamPlayer
var _glow_time: float = 0.0
## Scripted input for tests and the capture demo (overrides the controller).
var _script_pull: bool = false
## Scripted trigger held down until released (tests: charging a plasma gun).
var _script_hold: bool = false
var _script_aim: bool = false
var _script_reload: bool = false
var _script_switch: bool = false
var _script_ammo: int = 0
var _scripted: bool = false
## Scripted weapon-wheel input (tests): Y held, right stick.
var _script_wheel: bool = false
var _script_y: bool = false
var _script_stick: Vector2 = Vector2.ZERO
var _script_cycle: int = 0
## Plasma (WeaponData.plasma): seconds the trigger has been held charging,
## whether a charge is building, the charge the last shot left with, the
## overload lockout, and sound/rumble pacing.
var plasma_held: float = 0.0
var plasma_charging: bool = false
var plasma_shot_charge: float = 0.0
var _plasma_lock: float = 0.0
var _plasma_need_release: bool = false
var _plasma_voice: AudioStreamPlayer
var _plasma_full_sound: float = 0.0
var _plasma_rumble: float = 0.0
var _plasma_flash: float = 0.0
## Fuel (WeaponData.fuel): the igniter is shut (D-pad up), so RT pours unlit
## fuel and LT lights it. `FuelHose` has the levers, the nozzle flame and the roar.
var igniter_shut: bool = false
var _hose: FuelHose
## The bow (WeaponData.bow): the draw, the heads, the Call, the fold (docs/design.md §4.19).
var bow: BowControl
## Lever action (WeaponData.lever_action): wait before the stroke starts
## (-1 none), progress through it (0..1, -1 = lever home), whether the hammer
## is down (fired, not yet cocked), and the beats already played this stroke.
var _lever_wait: float = -1.0
var lever_t: float = -1.0
var hammer_down: bool = false
var _lever_beats: int = 0
## The pump's two sounds this stroke (they start ahead of the beats: data.pump_*_sound_t).
var _pump_back_heard: bool = false
var _pump_forward_heard: bool = false
## Pump action (WeaponData.pump_action) runs on the same stroke clock:
## `lever_t` is the progress through raise, rack and lower (-1 = ready).
var pump_t: float:
	get:
		return lever_t if data.pump_action else -1.0
## What RT does this tick while the Clinch holds a man (PlayerClinch.fire_mode):
## &"none", &"one_hand", &"gut" (a two-handed gun's round jammed through
## him) or &"stuff" (the M32's shell into his vest).
var hold_fire: StringName = &"none"
## Real time (ms) Y went down, -1 when it's up.
var _y_down_ms: int = -1
## Countdown from the last shell-type press to the swap (-1 = none pending).
var _select_left: float = -1.0
## D-pad up, for the gun's other build: real time (ms) it went down (-1 = up),
## and whether this press has had its swap.
var _up_down_ms: int = -1
var _up_spent: bool = false
var _script_up: bool = false
## Resident viewmodel rigs (most-recently-used at the back). Keeping only a few
## guns instantiated at once keeps weapon VRAM bounded on 4 GB phones.
const MAX_RESIDENT_RIGS: int = 3
var _loaded_rigs: Array[ViewmodelRig] = []
var _sight_ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, Ballistics.BULLET_MASK)
## The Clinch (docs/design.md §5.7c): the gun you had when it drew the sidearm
## (-1: none to go back to), how long you've been on your feet since, the
## last sidearm you used, and a faster draw for the Clinch's own swaps.
var _clinch_return: int = -1
var _return_wait: float = 0.0
var _last_sidearm: int = -1
var _draw_boost: float = 1.0
var _switch_boost: float = 1.0


func _ready() -> void:
	_rng.randomize()
	_player = get_parent() as Player
	bow = BowControl.new(self)
	_player.died.connect(_drop_bow)
	_player.respawned.connect(_reset_bow)
	tree_exiting.connect(bow.drop)
	_player.respawned.connect(_reset_akimbo)
	for i: int in loadout.size():
		var s: Slot = _new_slot(i, false)
		slots.append(s)
		s.rig.visible = i == current
	if not slots.is_empty():
		_touch_rig(slots[current].rig)
	cam_recoil = Spring.new(data.camera_spring_hz, data.camera_spring_damping)
	_belt_shake = Spring.new(14.0, 0.25)
	laser = WeaponLaser.new()
	laser.name = "Laser"
	add_child(laser)
	laser.set_data(data)
	smoke = BarrelSmoke.new()
	smoke.name = "BarrelSmoke"
	add_child(smoke)
	_player.landed.connect(func(speed: float) -> void: motion.landed(speed))
	EventBus.target_hit.connect(_on_target_hit)
	_emit_ammo.call_deferred()


## A slot for gun `at` of the loadout, its other build with it.
func _new_slot(at: int, finite: bool) -> Slot:
	var g: WeaponData = loadout[at]
	var s: Slot = Slot.new(_slot_data_for(g, finite), get_node(rig_paths[at]) as ViewmodelRig, g)
	var other: ViewmodelRig = get_node_or_null(variant_rig_path) as ViewmodelRig if g.variant else null
	if other:
		other.visible = false
		s.alt = Slot.new(_slot_data_for(g.variant, finite), other, g)
	return s


## Every slot and the builds put away under them.
func all_builds() -> Array[Slot]:
	var out: Array[Slot] = []
	for s: Slot in slots:
		out.append(s)
		if s.alt:
			out.append(s.alt)
	return out


func _drop_bow() -> void:
	bow.drop()
	var flight: ArrowFlight = ArrowFlight.current()
	if flight:
		flight.clear()


func _reset_bow() -> void:
	if data.bow:
		bow.drop()
		_wait_for_trigger_release = Input.is_action_pressed(&"fire")
		_sprint_out = 0.0


func _reset_akimbo() -> void:
	for s: Slot in slots:
		if s.data.akimbo:
			s.mechanism.holster()
			s.mechanism.clear_overdrive()
			s.rig.hide_offhand()


func _support_free() -> bool:
	return not stowed and not _melee_stowed and hold_fire == &"none" \
			and _player.hand_free(&"left", self) and _player.hand_free(&"right", self) \
			and (not _player.clinch or _player.clinch.hand_amount() <= 0.05)


func akimbo_active() -> bool:
	return data.akimbo and mechanism.can_pair() and _support_free() \
			and not is_reloading() and not is_switching()


func _emit_ammo() -> void:
	ammo_changed.emit(mechanism.loaded(), mechanism.reserve)


## Weapon placement (camera space) that puts the eye on the sight line.
static func ads_transform(d: WeaponData) -> Transform3D:
	return eye_transform(d.ads_eye_position, d.ads_look_target)


## Weapon placement (camera space) with the eye at `eye` looking at `look` (weapon space).
static func eye_transform(eye_pos: Vector3, look: Vector3) -> Transform3D:
	var dir: Vector3 = look - eye_pos
	if dir.length_squared() < 0.0001:
		dir = Vector3(1, 0, 0)
	var eye: Transform3D = Transform3D(Basis.looking_at(dir, Vector3.UP), eye_pos)
	return eye.affine_inverse()


func active_slot() -> Slot:
	return _snatched if _snatched != null else slots[current]


func is_snatched_active() -> bool:
	return _snatched != null


func snatched_id() -> StringName:
	return _snatched_id


func is_melee_stowed() -> bool:
	return _melee_stowed


func has_shell_types() -> bool:
	return not data.ammo_types.is_empty()


## The load in the chamber (fires next), in the magazine, and selected (null for guns without shell types).
func chamber_ammo() -> AmmoData:
	return active_slot().ammo(mechanism.chamber_ammo)


func magazine_ammo() -> AmmoData:
	return active_slot().ammo(mechanism.mag_ammo)


func selected_ammo() -> AmmoData:
	return active_slot().ammo(mechanism.load_ammo)


## What the next shot fires: the chambered load's round data.
func round_data() -> WeaponData:
	if mechanism.under_selected:
		return data.underbarrel
	if data.bow:
		return active_slot().rounds[bow.head]
	return active_slot().round_for(mechanism.chamber_ammo)


## A shell-type press is waiting out its delay, or the swap it asked for hasn't finished.
func swap_pending() -> bool:
	return has_shell_types() and (mechanism.needs_swap() or _select_left >= 0.0)


## Picks the next (+1) or previous (-1) load. The swap starts after `ammo_select_delay`.
func select_ammo(step: int) -> void:
	if step != 0 and data.underbarrel:
		if mechanism.toggle_underbarrel():
			_play(&"cant", -5.0)
		return
	if step != 0 and data.rifle_scope:
		throw_zoom()
		return
	if step != 0 and data.fuel:
		igniter_shut = not igniter_shut
		_play(&"igniter", -4.0)
		motion.jolt(Vector3(0, 0.001, 0), Vector3(0, 0, 0.8))
		Rumble.play(&"light_tap")
		return
	if step != 0 and data.bow:
		if not bow.drawing:
			bow.select(step)
		return
	if not has_shell_types() or step == 0:
		return
	mechanism.load_ammo = posmod(mechanism.load_ammo + step, data.ammo_types.size())
	_select_left = data.ammo_select_delay
	Sfx.play_ui(&"ammo_select", -6.0)


## Loads `index` straight away, chamber and magazine (tests, demos, spawn).
func select_ammo_now(index: int) -> void:
	if index < 0 or index >= data.ammo_types.size():
		return
	mechanism.load_ammo = index
	mechanism.mag_ammo = index
	mechanism.chamber_ammo = index
	_select_left = -1.0


## The load the magazine in view holds: the new one once the old magazine is out of sight.
func _shown_ammo() -> int:
	if data.loads_singly():
		return mechanism.mag_ammo
	if is_reloading() and mechanism.reload_progress() > (data.mag_out_point + data.mag_in_point) * 0.5:
		return mechanism.load_ammo
	return mechanism.mag_ammo


## The trigger is pulled far enough for automatic fire (progressive triggers).
func full_auto_pull() -> bool:
	return Input.get_action_raw_strength(&"fire") >= data.full_auto_pull


## Rounds in the magazine in view: the old one's count until it's out of
## sight, then the new one's (what the reload will leave in it).
func _rounds_in_view() -> int:
	if is_reloading() and mechanism.reload_progress() > (data.mag_out_point + data.mag_in_point) * 0.5:
		var room: int = data.magazine_size
		return room if data.infinite_reserve else mini(room, mechanism.magazine + mechanism.reserve)
	return mechanism.magazine


## The optic is mounted (the magazine in view holds a load that uses it).
func optic_on() -> bool:
	if data.integral_optic:
		return true
	var a: AmmoData = active_slot().ammo(_shown_ammo())
	return a != null and a.use_optic


## 0..1 how far the view has gone through the optic (HUD scope view, viewmodel hidden).
func scope_amount() -> float:
	if not optic_on():
		return 0.0
	if data.optic_magnification > 0.0:
		# The cup and the exit pupil each ease their own half of this
		# transition. Easing twice makes the glass snap open at 30 fps.
		return clampf(inverse_lerp(0.46, 0.97, ads), 0.0, 1.0)
	return smoothstep(0.72, 0.96, ads_visual())


## Rifle scopes: throws the zoom lever to the next stop (D-pad up).
func throw_zoom() -> void:
	var s: Slot = active_slot()
	s.scope_stop = (s.scope_stop + 1) % maxi(data.rifle_scope.powers.size(), 1)
	_play(&"zoom", -3.0)
	Rumble.play(&"light_tap")
	motion.jolt(Vector3(0.0, 0.0008, 0.0), Vector3(1.6 if s.scope_stop > 0 else -1.6, 0.0, 0.0))


## The power its lever is set to, and the true magnification right now (mid-throw too).
func scope_stop_power() -> float:
	return data.rifle_scope.power_at(active_slot().scope_stop) if data.rifle_scope else data.optic_magnification


func optic_power() -> float:
	return data.rifle_scope.power_at(active_slot().scope_lever) if data.rifle_scope else data.optic_magnification


func rig() -> ViewmodelRig:
	return active_slot().rig


## Eased ADS amount for visuals, FOV and sensitivity.
func ads_visual() -> float:
	return ads * ads * (3.0 - 2.0 * ads)


func is_reloading() -> bool:
	return mechanism.state == GunMechanism.State.RELOADING


func is_switching() -> bool:
	return switching_to >= 0


## The gun just let go of. It goes on falling out of view while the next one
## comes up, so no arm is gone between two frames. The gun in hand is `rig()`.
var _leaving: ViewmodelRig
var _leave_from: Transform3D = Transform3D.IDENTITY
var _leave_speed: float = 0.0
var _leave_t: float = 0.0


## `speed`: how fast it's going down already (m/s). `gun_gone`: it was tossed, only the hands drop.
func _let_go(r: ViewmodelRig, speed: float = 0.0, gun_gone: bool = false) -> void:
	if r == null or not is_instance_valid(r) or r == _leaving:
		return
	_end_leave(not _in_hand(_leaving))
	for s: Slot in slots:
		if s.rig == r and s.plasma_fx:
			s.plasma_fx.set_state(0.0, 0.0, 0.0)  # Nothing keeps up a charge out of the hands.
	if not r.visible or not r.is_loaded() or r.is_scoped():
		r.visible = false
		return
	_leaving = r
	_leave_from = r.transform
	_leave_speed = maxf(speed, 0.0)
	_leave_t = 0.0
	r.hide_offhand()
	r.show_gun(not gun_gone)


## Taken up again, maybe before it had fallen out of view.
func _in_hand(r: ViewmodelRig) -> bool:
	return r != null and not _melee_stowed and not slots.is_empty() and r == active_slot().rig


func _end_leave(hide_it: bool = true) -> void:
	if _leaving and is_instance_valid(_leaving):
		_leaving.show_gun(true)
		if hide_it:
			_leaving.visible = false
	_leaving = null


func _step_leave(delta: float) -> void:
	if _in_hand(_leaving):
		_end_leave(false)
		return
	_leave_t += delta
	var feel: ArmsFeel = ViewmodelMotion.FEEL
	var u: float = _leave_t / feel.leave_time
	if u >= 1.0:
		_end_leave()
		return
	# Falls from the speed it had, and is `leave_drop` down when it's done.
	var coast: float = minf(_leave_speed * feel.leave_time, feel.leave_drop)
	var turn: Basis = Basis.from_euler(feel.leave_turn_deg * (PI / 180.0) * u * u)
	_leaving.transform = Transform3D(turn * _leave_from.basis,
			_leave_from.origin + Vector3.DOWN * (coast * u + (feel.leave_drop - coast) * u * u))


## An active part has the hands (the GX-4 arm cannon): the gun goes down and
## stays down, no firing, reloading, switching or aiming until unstow().
var stowed: bool = false
## The part holding the hands while stowed (the HUD shows its rounds).
var stowed_by: ActivePart
var _stow_left: float = 0.0


## The laser and smoke have their own world-space roots outside the viewmodel.
## Cancel charge-on-release too, so dropping RT in the Hunter can't fire a cell.
func suspend_for_hunter() -> void:
	stow()
	_y_down_ms = -1
	trigger_held = false
	aim_held = false
	ads = 0.0
	plasma_charging = false
	plasma_held = 0.0
	_stop_plasma_voice()
	laser.hide_laser()
	smoke.hide()


func resume_from_hunter() -> void:
	_wait_for_trigger_release = Input.is_action_pressed(&"fire")
	smoke.show()
	unstow()


func stow() -> void:
	if stowed:
		return
	stowed = true
	if wheel_open:
		_close_wheel(false)
	for ev: StringName in mechanism.holster():
		_handle(ev)
	bow.drop()
	_stop_charge_whine()
	_finish_lever()
	_stow_left = data.holster_time / handling()
	Sfx.play_ui(&"holster", -4.0)


func unstow() -> void:
	if not stowed:
		return
	stowed = false
	stowed_by = null
	_stow_left = 0.0
	if _melee_stowed:
		return
	active_slot().rig.visible = true
	motion.start_draw()
	_bolt_home_if_dry()
	mechanism.draw()
	Sfx.play_ui(&"draw", -4.0)


## Equips a snatched single-magazine enemy firearm (never added to `slots` / Weapon Wheel).
func equip_snatched(id: StringName, p_data: WeaponData, model_paths: PackedStringArray, vm_cfg: ViewmodelConfig,
		boost: float = 2.6) -> void:
	if p_data == null or _player == null:
		return
	if wheel_open:
		_close_wheel(false)
	if not slots.is_empty():
		for ev: StringName in mechanism.holster():
			_handle(ev)
	bow.drop()
	_stop_charge_whine()
	_finish_lever()
	_clinch_return = -1
	switching_to = -1
	_select_left = -1.0
	if not slots.is_empty():
		_let_go(slots[current].rig)
	if _snatched != null and is_instance_valid(_snatched.rig):
		_let_go(_snatched.rig, 0.0, true)
	var rig_node: ViewmodelRig = _snatched_rigs.get(id)
	if rig_node == null or not is_instance_valid(rig_node):
		rig_node = ViewmodelRig.new()
		rig_node.name = "ViewmodelSnatched_" + String(id)
		rig_node.config = vm_cfg
		rig_node.model_paths = model_paths
		rig_node.visible = false
		if _player.camera():
			_player.camera().add_child(rig_node)
		else:
			add_child(rig_node)
		_snatched_rigs[id] = rig_node
	rig_node.visible = true
	if _player.colors:
		rig_node.repaint(_player.colors)
	var slot: Slot = Slot.new(p_data, rig_node)
	# A full load with the round ready to fire. Snatched guns use open-bolt
	# bookkeeping (closed_bolt = false), where the next round counts as
	# `chambered`; leaving it unchambered with no reserve made every pull a dry click.
	slot.mechanism.magazine = p_data.magazine_size - (0 if p_data.closed_bolt else 1)
	slot.mechanism.chambered = true
	slot.mechanism.reserve = 0
	_snatched = slot
	# Count a borrowed model against the same residency limit as owned guns.
	_touch_rig(rig_node)
	_snatched_id = id
	_snatched_empty_t = -1.0
	_melee_stowed = false
	ads = 0.0
	bloom = 0.0
	sustained = 0.0
	motion.start_draw()
	mechanism.draw()
	_draw_boost = maxf(boost, 1.0)
	apply_tuning()
	if laser:
		laser.set_data(data)
	weapon_changed.emit(data)
	ammo_changed.emit(mechanism.loaded(), mechanism.reserve)


## Clears snatched firearm without restoring the owned gun (used when switching straight to a melee weapon).
func clear_snatched_silent() -> void:
	if _snatched == null:
		return
	_stop_charge_whine()
	_finish_lever()
	if is_instance_valid(_snatched.rig):
		_let_go(_snatched.rig, 0.0, true)
	_snatched = null
	_snatched_id = &""
	_snatched_empty_t = -1.0


## Discards the snatched firearm and snaps rapidly back to the player's owned gun.
func discard_snatched(boost: float = 2.2) -> void:
	if _snatched == null:
		return
	clear_snatched_silent()
	if stowed or _melee_stowed or slots.is_empty():
		return
	ads = 0.0
	bloom = 0.0
	sustained = 0.0
	slots[current].rig.visible = true
	_touch_rig(slots[current].rig)
	motion.start_draw()
	_bolt_home_if_dry()
	mechanism.draw()
	_draw_boost = maxf(boost, 1.0)
	apply_tuning()
	if laser:
		laser.set_data(data)
	Sfx.play_ui(&"draw", -4.0)
	weapon_changed.emit(data)
	ammo_changed.emit(mechanism.loaded(), mechanism.reserve)


## Hides or restores the player's gun rig while a snatched first-person melee weapon is wielded.
func set_melee_stowed(on: bool, boost: float = 2.2, restore_draw: bool = true) -> void:
	if on == _melee_stowed:
		return
	_melee_stowed = on
	if on:
		if wheel_open:
			_close_wheel(false)
		if not slots.is_empty():
			for ev: StringName in mechanism.holster():
				_handle(ev)
		bow.drop()
		_stop_charge_whine()
		_finish_lever()
		switching_to = -1
		ads = 0.0
		if not slots.is_empty():
			_let_go(active_slot().rig)
	else:
		if restore_draw and not stowed and _snatched == null and not slots.is_empty():
			ads = 0.0
			bloom = 0.0
			sustained = 0.0
			slots[current].rig.visible = true
			_touch_rig(slots[current].rig)
			motion.start_draw()
			_bolt_home_if_dry()
			mechanism.draw()
			_draw_boost = maxf(boost, 1.0)
			apply_tuning()
			if laser:
				laser.set_data(data)
			Sfx.play_ui(&"draw", -4.0)
			weapon_changed.emit(data)
			ammo_changed.emit(mechanism.loaded(), mechanism.reserve)


## An open bolt without a hold-open (the MP40) run dry stays home on the empty
## chamber until the reload cocks it, also when the gun is drawn again.
func _bolt_home_if_dry() -> void:
	if (data.recock_when_empty or data.slide_slam) and mechanism.loaded() == 0:
		motion.lock_slide()


## The gun is all the way down (hidden) while stowed.
func is_stowed_away() -> bool:
	return stowed and _stow_left <= 0.0


func index_of(display_name: String) -> int:
	for i: int in slots.size():
		if slots[i].data.display_name == display_name or (slots[i].alt and slots[i].alt.data.display_name == display_name):
			return i
	return -1


## Puts the gun's other build in its slot: the same magazine, the same reserve.
func _change_build(i: int) -> void:
	var was: Slot = slots[i]
	var now: Slot = was.alt
	was.alt = null
	now.alt = was
	now.mechanism.take_over(was.mechanism)
	now.feed_progress = was.feed_progress
	if now.motion.slide_locked() and now.mechanism.loaded() > 0:
		now.motion.release_slide()  # put away dry, loaded while it was the other build
	was.rig.visible = false
	slots[i] = now


## Swaps the gun in hand for its other build, put away and drawn like any gun.
func swap_build() -> void:
	if slots.is_empty() or slots[current].alt == null or _snatched != null or _melee_stowed \
			or is_switching() or stowed or wheel_open or hold_fire != &"none":
		return
	_put_away(current, slots[current].alt.rig, 1.0)


## Has `display_name` in the hand at once, whichever build it is (tests, demos).
func select_named(display_name: String) -> void:
	var i: int = index_of(display_name)
	if i < 0:
		return
	if slots[i].data.display_name != display_name:
		_change_build(i)
	select_now(i)


## Holding D-pad up. Real time, like the wheel: slow motion doesn't stretch it.
func _update_build_hold(held: bool) -> void:
	if not held:
		_up_down_ms = -1
		_up_spent = false
		return
	var other: Slot = slots[current].alt if not slots.is_empty() and _snatched == null else null
	if _up_down_ms < 0:
		_up_down_ms = TimeControl.now_ms()
		_up_spent = other == null or wheel_open or is_switching()
		if not _up_spent:
			other.rig.preload_async()
	elif not _up_spent and TimeControl.now_ms() - _up_down_ms >= int(slots[current].source_data.variant_hold * 1000.0):
		_up_spent = true
		swap_build()


## Holds D-pad up without a controller (tests, demos).
func script_up(on: bool) -> void:
	_script_up = on


## Drives the gun without a controller (tests, capture demos).
## `ammo_step`: a D-pad shell-type press (+1 next, -1 previous).
func script_input(pull: bool, aim: bool, reload: bool = false, switch: bool = false, ammo_step: int = 0) -> void:
	_scripted = true
	_script_pull = pull
	_script_aim = aim
	_script_reload = reload
	_script_switch = switch
	_script_ammo = ammo_step


## Holds the trigger down (scripted) until called with false.
func script_hold(on: bool) -> void:
	_scripted = true
	_script_hold = on


func end_script_input() -> void:
	_scripted = false
	_script_hold = false
	_script_wheel = false
	_script_up = false


## Drives Y and the right stick for the weapon wheel without a controller (tests).
func script_wheel(y_held: bool, stick: Vector2 = Vector2.ZERO) -> void:
	_script_wheel = true
	_script_y = y_held
	_script_stick = stick


## A D-pad press while the wheel is open (tests): +1 right (next gun in the
## category), -1 left.
func script_wheel_cycle(step: int) -> void:
	_script_wheel = true
	_script_cycle = step


## Number of wheel categories (wedges).
static func wheel_categories() -> int:
	return WeaponData.WHEEL_NAMES.size()


## Slots of the carried guns in `category`, in loadout order.
func wheel_guns(category: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in slots.size():
		if slots[i].data.wheel_category == category:
			out.append(i)
	return out


## The gun a category shows on the wheel: the one picked there last, else its first (-1 = empty).
func wheel_shown(category: int) -> int:
	var guns: Array[int] = wheel_guns(category)
	if guns.is_empty():
		return -1
	var last: int = _category_pick.get(category, -1)
	return last if guns.has(last) else guns[0]


## Next (+1) or previous (-1) gun in the highlighted category, wrapping.
func wheel_cycle(step: int) -> void:
	var guns: Array[int] = wheel_guns(wheel_category)
	if guns.size() < 2 or step == 0:
		return
	var at: int = maxi(guns.find(wheel_pick), 0)
	wheel_pick = guns[posmod(at + step, guns.size())]
	_category_pick[wheel_category] = wheel_pick
	slots[wheel_pick].rig.preload_async()
	Sfx.play_ui(&"wheel_tick", -10.0, 0.02)


## Wheel slot the stick points at: slot 0 at the top, then clockwise.
## `stick` uses Input.get_vector axes (x right, y down).
static func wheel_slot(stick: Vector2, count: int) -> int:
	if count <= 0:
		return 0
	var angle: float = atan2(stick.x, -stick.y)
	return posmod(roundi(angle / (TAU / count)), count)


## A tap on Y: discard a snatched weapon/blade and snap back to your gun, else swap to previous gun.
func quick_switch() -> void:
	if _snatched != null or _melee_stowed:
		if _player and _player.snatch:
			_player.snatch.discard_active(true, true)
		else:
			discard_snatched()
			set_melee_stowed(false)
		return
	_clinch_return = -1
	var target: int = previous if previous >= 0 and previous != current else (current + 1) % slots.size()
	request_switch(target)


func _open_wheel() -> void:
	wheel_open = true
	wheel_pick = current
	wheel_category = slots[current].data.wheel_category
	_category_pick[wheel_category] = current
	_player.look_blocked = true
	TimeControl.set_slowmo(wheel_config.time_scale)
	Sfx.play_ui(&"wheel_open", -6.0)


## Closes the wheel; `apply` draws the highlighted gun.
func _close_wheel(apply: bool) -> void:
	wheel_open = false
	_player.look_blocked = false
	TimeControl.set_slowmo(1.0)
	if apply:
		_category_pick[wheel_category] = wheel_pick
	if apply and (_snatched != null or _melee_stowed):
		if _player and _player.snatch:
			_player.snatch.discard_active(true, wheel_pick == current)
		else:
			clear_snatched_silent()
			set_melee_stowed(false, 2.2, wheel_pick == current)
		if wheel_pick != current:
			_clinch_return = -1
			_activate(wheel_pick)
			motion.start_draw()
			_bolt_home_if_dry()
			mechanism.draw()
			_draw_boost = 2.0
			Sfx.play_ui(&"draw", -4.0)
		return
	if apply and wheel_pick != current and wheel_pick != switching_to:
		_clinch_return = -1
		request_switch(wheel_pick)


## Y and the wheel, in real time (the wheel slows the game down).
func _update_wheel() -> void:
	var melee_locked: bool = _player.melee_weapon != null and (_player.melee_weapon.is_embedded() or _player.melee_weapon.is_wrenching())
	var active: bool = input_enabled and _player.input_enabled and not stowed and not melee_locked
	var held: bool = _script_y if _script_wheel else (active and not _scripted and Input.is_action_pressed(&"switch_weapon"))
	var now: int = TimeControl.now_ms()
	if held and _y_down_ms < 0:
		_y_down_ms = now
	if held and not wheel_open and slots.size() > 2 and now - _y_down_ms >= int(wheel_config.hold_time * 1000.0):
		_open_wheel()
	if wheel_open:
		var stick: Vector2 = _script_stick if _script_wheel else Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.0)
		if stick.length() >= wheel_config.stick_deadzone:
			# The stick picks a category; an empty one (a gun you don't carry) is skipped.
			var cat: int = wheel_slot(stick, wheel_categories())
			var shown: int = wheel_shown(cat)
			if cat != wheel_category and shown >= 0:
				wheel_category = cat
				wheel_pick = shown
				slots[wheel_pick].rig.preload_async()
				Sfx.play_ui(&"wheel_tick", -12.0, 0.02)
		# D-pad left / right scrolls the guns in the category (the actives ignore it while the wheel is up).
		var step: int = _script_cycle
		_script_cycle = 0
		if Input.is_action_just_pressed(&"active_select_3"):
			step += 1
		if Input.is_action_just_pressed(&"active_select_1"):
			step -= 1
		wheel_cycle(step)
	if not held and _y_down_ms >= 0:
		_y_down_ms = -1
		if wheel_open:
			_close_wheel(true)
		else:
			quick_switch()


## Is the first thing along the line of sight a live enemy?
func _check_enemy() -> void:
	sight_range = -1.0
	var cam: Camera3D = _player.camera()
	if cam == null or not cam.is_inside_tree():
		over_enemy = false
		return
	var from: Vector3 = cam.global_position
	_sight_ray.from = from
	_sight_ray.to = from + aim_forward() * minf(round_data().max_range, 400.0)
	var res: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(_sight_ray)
	over_enemy = false
	if res.is_empty():
		return
	if data.scope_reticle == &"mil" or data.bow:
		var point: Vector3 = res["position"]
		sight_range = from.distance_to(point)
	var hit_obj: Object = res["collider"]
	var n: Node = hit_obj as Node
	for i: int in 9:
		if n == null:
			return
		if n.is_in_group(&"enemies") or n.is_in_group(Enemy.BROKEN):
			over_enemy = true
			return
		n = n.get_parent()


## When true (Survival 2.0), equipped weapons use duplicated WeaponData with finite reserves.
var survival_finite_ammo: bool = false


## Balanced starting reserve ammo for Survival 2.0 (Plan 2026 W2.3):
## ~4-5 mags for pistols/SMGs/rifles, 28-32 shells for shotguns, 18 grenades for M32, 300 for MG42.
static func survival_reserve_for(g: WeaponData) -> int:
	if g == null:
		return 60
	if g.grenade != null:
		return 18
	if g.magazine_size >= 100:
		return 300
	if g.weapon_class == WeaponData.WeaponClass.SHOTGUN:
		return clampi(g.magazine_size * 4, 24, 32)
	if g.weapon_class == WeaponData.WeaponClass.HEAVY:
		return g.magazine_size * 4
	if g.magazine_size <= 32:
		return g.magazine_size * 5
	return g.magazine_size * 4


func _slot_data_for(g: WeaponData, finite: bool) -> WeaponData:
	if not finite or g == null:
		return g
	var copy: WeaponData = g.duplicate() as WeaponData
	copy.infinite_reserve = false
	copy.reserve_ammo = survival_reserve_for(g)
	return copy


## Carries only these guns (Survival, docs/design.md §8.2: you start with
## one and pick up more). Each keeps its viewmodel rig; the first is drawn.
## Guns that aren't in `loadout` are skipped.
func set_guns(guns: Array[WeaponData], finite_ammo: bool = false) -> void:
	survival_finite_ammo = finite_ammo
	_last_sidearm = -1
	if wheel_open:
		_close_wheel(false)
	clear_snatched_silent()
	_melee_stowed = false
	_stop_charge_whine()
	slots.clear()
	for path: NodePath in rig_paths + ([variant_rig_path] as Array[NodePath]):
		var shown: ViewmodelRig = get_node_or_null(path) as ViewmodelRig
		if shown:
			shown.visible = false
	for g: WeaponData in guns:
		var i: int = loadout.find(g)
		if i >= 0:
			slots.append(_new_slot(i, finite_ammo))
	if slots.is_empty():
		return
	current = 0
	switching_to = -1
	_activate(0)
	previous = -1
	select_now(0)
	_emit_ammo()


## Adds a gun (a supply drop) and draws it. Returns its slot, or -1.
func give_gun(g: WeaponData, finite_ammo: bool = false) -> int:
	for i: int in slots.size():
		if slots[i].source_data == g or slots[i].data == g:
			return i
	var at: int = loadout.find(g)
	if at < 0:
		return -1
	var use_finite: bool = finite_ammo or survival_finite_ammo
	slots.append(_new_slot(at, use_finite))
	slots.back().rig.visible = false
	var idx: int = slots.size() - 1
	if not stowed:
		request_switch(idx)
	return idx


## Drops an owned gun by slot index (Survival Field Terminal). Requires at least 2 guns.
func drop_gun(slot_index: int) -> WeaponData:
	if slots.size() <= 1 or slot_index < 0 or slot_index >= slots.size():
		return null
	if wheel_open:
		_close_wheel(false)
	var removed: Slot = slots[slot_index]
	if is_instance_valid(removed.rig):
		removed.rig.visible = false
	slots.remove_at(slot_index)
	# The chest holster and Clinch share the last owned sidearm.
	if _last_sidearm == slot_index:
		_last_sidearm = -1
	elif _last_sidearm > slot_index:
		_last_sidearm -= 1
	_category_pick.clear()
	previous = -1
	switching_to = -1
	if current == slot_index:
		current = mini(slot_index, slots.size() - 1)
		select_now(current)
	elif current > slot_index:
		current -= 1
	_emit_ammo()
	return removed.source_data


## Drops an owned gun matching `g` (source or active WeaponData).
func drop_gun_by_data(g: WeaponData) -> bool:
	for i: int in slots.size():
		if slots[i].source_data == g or slots[i].data == g:
			return drop_gun(i) != null
	return false


## Total remaining ammo fraction across finite owned slots (1.0 in infinite-ammo Sandbox).
func total_ammo_fraction() -> float:
	var have: int = 0
	var max_total: int = 0
	for s: Slot in slots:
		if s.data.infinite_reserve:
			continue
		have += s.mechanism.loaded() + s.mechanism.reserve
		max_total += s.mechanism.capacity() + s.data.reserve_ammo
	if max_total <= 0:
		return 1.0
	return clampf(float(have) / float(max_total), 0.0, 1.0)


## Restores `mags` magazines of reserve ammo to the active finite gun (or most-depleted owned gun).
## Returns the actual number of rounds added.
func add_ammo_mags(mags: float = 1.5) -> int:
	if slots.is_empty():
		return 0
	var target: Slot = null
	var cur: Slot = slots[current]
	if not cur.data.infinite_reserve and cur.mechanism.reserve < cur.data.reserve_ammo:
		target = cur
	else:
		var lowest_frac: float = 2.0
		for s: Slot in slots:
			if s.data.infinite_reserve or s.mechanism.reserve >= s.data.reserve_ammo:
				continue
			var frac: float = float(s.mechanism.reserve) / float(maxi(s.data.reserve_ammo, 1))
			if frac < lowest_frac:
				lowest_frac = frac
				target = s
	if target == null:
		return 0
	var before: int = target.mechanism.reserve
	var add: int = maxi(1, roundi(float(target.data.magazine_size) * mags))
	target.mechanism.reserve = mini(target.data.reserve_ammo, before + add)
	var gained: int = target.mechanism.reserve - before
	if gained > 0 and target == active_slot():
		_emit_ammo()
	return gained


## Refills magazine and reserve of every owned gun (Survival Terminal Full Ammo Resupply).
func refill_all_ammo() -> void:
	for s: Slot in slots:
		s.mechanism.clear_overdrive()
		s.mechanism.magazine = s.data.magazine_size if s.data.closed_bolt else s.data.magazine_size - 1
		s.mechanism.chambered = true
		s.mechanism.reserve = s.data.reserve_ammo
		if s.data.cylinder_chambers > 0:
			s.chambers.fill(CHAMBER_LIVE)
	if not slots.is_empty():
		_emit_ammo()


## Switches to gun `index` immediately, already drawn (tests, demos, spawn).
func select_now(index: int) -> void:
	if index < 0 or index >= slots.size():
		return
	clear_snatched_silent()
	_melee_stowed = false
	_activate(index)
	motion.pose_pos.reset()
	motion.pose_rot.reset()
	mechanism.state = GunMechanism.State.READY


## Starts putting the current gun away; the next one is drawn after.
func request_switch(index: int = -1, boost: float = 1.0) -> void:
	if slots.size() < 2 or is_switching():
		return
	var target: int = (current + 1) % slots.size() if index < 0 else index
	if target == current:
		return
	_put_away(target, slots[target].rig, boost)


## The gun in hand goes down; slot `target` comes up after it. The slot already
## in hand means its other build (swap_build).
func _put_away(target: int, incoming: ViewmodelRig, boost: float) -> void:
	for ev: StringName in mechanism.holster():
		_handle(ev)
	bow.drop()
	_stop_charge_whine()
	_finish_lever()
	switching_to = target
	incoming.preload_async()
	_switch_boost = maxf(boost, 0.1)
	_holster_left = data.holster_time / handling() / _switch_boost
	Sfx.play_ui(&"holster", -4.0)


## The Clinch's sidearm (docs/design.md §5.7c): the gun in your hand if it's a
## sidearm, else the last one you used, else the first you carry (-1: none).
func sidearm_slot() -> int:
	if not slots.is_empty() and slots[current].data.sidearm:
		return current
	if _last_sidearm >= 0 and _last_sidearm < slots.size() and slots[_last_sidearm].data.sidearm:
		return _last_sidearm
	for i: int in slots.size():
		if slots[i].data.sidearm:
			return i
	return -1


## A man taken in the Clinch: the sidearm comes up fast (`boost` × the usual
## switch), and the gun you had comes back once you're on your feet after it.
## With no sidearm the gun goes away (only a sidearm fires over his shoulder).
func clinch_begin(boost: float) -> void:
	if slots.is_empty() or stowed:
		return
	if _snatched != null and _snatched.data.sidearm:
		return
	if wheel_open:
		_close_wheel(false)
	_return_wait = 0.0
	var aim_at: int = switching_to if is_switching() else current
	if slots[aim_at].data.sidearm:
		return
	var i: int = sidearm_slot()
	if i < 0:
		stow()
		return
	if _clinch_return < 0:
		_clinch_return = aim_at
	if is_switching():
		switching_to = i
		_switch_boost = maxf(boost, 0.1)
		_holster_left = minf(_holster_left, data.holster_time / handling() / _switch_boost)
		slots[i].rig.preload_async()
	else:
		request_switch(i, boost)


## Puts gun `index` in the hand at once and draws it at `boost` × the usual
## speed (the Clinch's grenade: the M32 up into his back, and the sidearm back
## after). `previous` (the Y tap) is left as it was.
func flash_to(index: int, boost: float) -> void:
	if index < 0 or index >= slots.size():
		return
	var keep_prev: int = previous
	if stowed:
		stowed = false
		stowed_by = null
		_stow_left = 0.0
	if index != current or is_switching():
		for ev: StringName in mechanism.holster():
			_handle(ev)
		_stop_charge_whine()
		_finish_lever()
		_activate(index)
	previous = keep_prev
	slots[current].rig.visible = true
	motion.start_draw()
	_bolt_home_if_dry()
	mechanism.draw()
	_draw_boost = maxf(boost, 0.1)
	Sfx.play_ui(&"draw", -4.0)


## Slot of a gun that fires grenades with a round in it or in reserve, or -1.
func grenade_slot() -> int:
	for i: int in slots.size():
		var m: GunMechanism = slots[i].mechanism
		if slots[i].data.grenade and (m.loaded() > 0 or m.reserve > 0):
			return i
	return -1


## Takes one round out of gun `index` by hand (the Clinch's grenade). False if it had none.
func take_round(index: int) -> bool:
	if index < 0 or index >= slots.size():
		return false
	var m: GunMechanism = slots[index].mechanism
	if m.magazine > 0:
		m.magazine -= 1
	elif m.chambered:
		m.chambered = false
	elif m.reserve > 0:
		m.reserve -= 1
	else:
		return false
	m.overdrive_rounds = mini(m.overdrive_rounds, m.loaded())
	if index == current:
		if data.cylinder_chambers > 0:
			_cylinder_fired()
		ammo_changed.emit(mechanism.loaded(), mechanism.reserve)
	return true


# ------------------------------------------------------------------ body stats (docs/design.md §3.6)

func _stat(s: StringName) -> float:
	return _player.body.stat(s) if _player and _player.body else 1.0


## Proficiency with the current gun's class (handgun, shotgun, rifle, heavy).
func proficiency() -> float:
	return _player.body.proficiency(data.weapon_class) if _player and _player.body else 1.0


## Recoil multiplier: recoil stat ÷ proficiency (heavy: also strength, structure),
## × how hard the gun fights a body too weak for it (`strain`).
func recoil_scale() -> float:
	var r: float = _player.body.recoil_scale(data.weapon_class) if _player and _player.body else 1.0
	return r * strained(data.strain_recoil)


func aim_rate() -> float:
	return maxf(_stat(&"aim_speed") * proficiency(), 0.1) / strained(data.strain_aim)


func reload_rate() -> float:
	return maxf(_stat(&"reload_speed") * proficiency(), 0.1)


func handling() -> float:
	return maxf(_stat(&"handling"), 0.1) / strained(data.strain_aim)


## Usable strength (the skeleton's cap applied; 1 with no body).
func usable_strength() -> float:
	return _player.body.usable_strength() if _player and _player.body else 1.0


## How hard the current gun fights the body (docs/design.md §4.15): its
## `wield_strength` ÷ usable strength. 1 = as tuned; above 1 the body is too
## weak for it (straining); below 1 it's mastered, down to `strain_floor`.
## Guns with no requirement: always 1.
func strain() -> float:
	if data == null or data.wield_strength <= 0.0:
		return 1.0
	return clampf(data.wield_strength / maxf(usable_strength(), 0.1), data.strain_floor, 3.0)


## `strain()` raised to `power` (each handling value has its own exponent).
func strained(power: float) -> float:
	var k: float = strain()
	return 1.0 if is_equal_approx(k, 1.0) else pow(k, power)


## A heavy gun's handling penalty (1 - scale) shrinks with the body's carry
## stat: base carry ÷ carry, so TL-3 (+25 kg) takes off ~40 % and the DL-1
## frame (+55 kg) ~60 %.
func carry_scale(scale: float) -> float:
	if _player == null or _player.body == null or scale >= 1.0:
		return scale
	return _loaded_scale(scale, _carry_ratio(), strained(data.strain_carry))


func _carry_ratio() -> float:
	return clampf(_player.body.frame.carry_kg / maxf(_player.body.stat(&"carry_kg"), 1.0), 0.0, 2.0)


static func _loaded_scale(scale: float, ratio: float, effort: float) -> float:
	if scale >= 1.0 or is_equal_approx(scale, 1.0):
		return scale  # a light gun's gift, not a load the body can shrink
	return clampf(1.0 - (1.0 - scale) * ratio * effort, 0.1, 1.0)


## Aim on Toggle (polish plan F4): LT up, LT down again. A sprint, another
## gun, the wheel or an active in the hands lowers it too.
func _toggled_aim(switching: bool) -> bool:
	if Input.is_action_just_pressed(&"aim"):
		_aim_on = not _aim_on
	if _aim_on and Input.is_action_just_pressed(&"sprint"):
		_aim_on = false
		_player.sprint_from_aim()
	if switching or wheel_open or stowed or is_switching():
		_aim_on = false
	return _aim_on


## Re-reads tuning that springs cache (call after editing `data` live).
func apply_tuning() -> void:
	for s: Slot in all_builds():
		s.motion.apply_tuning()
		s.ads_xform = ads_transform(s.data)
		s.optic_xform = eye_transform(s.data.optic_eye_position, s.data.optic_look_target)
		s.build_rounds()
	if _snatched != null:
		_snatched.motion.apply_tuning()
		_snatched.ads_xform = ads_transform(_snatched.data)
		_snatched.optic_xform = eye_transform(_snatched.data.optic_eye_position, _snatched.data.optic_look_target)
		_snatched.build_rounds()
	cam_recoil.frequency = data.camera_spring_hz
	cam_recoil.damping = data.camera_spring_damping


## Keeps at most MAX_RESIDENT_RIGS weapons instantiated at once, unloading the
## least-recently-used hidden rig (never the current, previous or incoming gun).
func _touch_rig(r: ViewmodelRig) -> void:
	if r == null:
		return
	var idx: int = _loaded_rigs.find(r)
	if idx >= 0:
		_loaded_rigs.remove_at(idx)
	_loaded_rigs.append(r)
	var prev_rig: ViewmodelRig = slots[previous].rig if previous >= 0 and previous < slots.size() else null
	var next_rig: ViewmodelRig = slots[switching_to].rig if switching_to >= 0 and switching_to < slots.size() else null
	var cur_rig: ViewmodelRig = slots[current].rig if current >= 0 and current < slots.size() else null
	var sn_rig: ViewmodelRig = _snatched.rig if _snatched != null else null
	while _loaded_rigs.size() > MAX_RESIDENT_RIGS:
		var evict: int = -1
		for i: int in _loaded_rigs.size():
			var cand: ViewmodelRig = _loaded_rigs[i]
			if cand != cur_rig and cand != prev_rig and cand != next_rig and cand != sn_rig and not cand.visible:
				evict = i
				break
		if evict < 0:
			break
		var old: ViewmodelRig = _loaded_rigs[evict]
		_loaded_rigs.remove_at(evict)
		old.unload_models()


func _activate(index: int) -> void:
	roll_call.clear()
	_sweep_turn = Quaternion.IDENTITY
	var old: Slot = slots[current] if index != current and current < slots.size() else null
	if index != current:
		previous = current
	current = index
	if slots[index].data.sidearm:
		_last_sidearm = index
	for i: int in slots.size():
		if slots[i] != old:
			slots[i].rig.visible = i == current
	if old:
		_let_go(old.rig, -old.motion.pose_pos.velocity.y)
	switching_to = -1
	_select_left = -1.0
	_touch_rig(slots[current].rig)
	bloom = 0.0
	sustained = 0.0
	apply_tuning()
	bow.drop()
	if data.bow:
		bow.wake()
	if laser:
		laser.set_data(data)
	weapon_changed.emit(data)
	ammo_changed.emit(mechanism.loaded(), mechanism.reserve)


func motion_reload() -> void:
	if not _player or not _player.body or _snatched or _melee_stowed:
		return
	var rounds: int = roundi(data.magazine_size * _player.body.stat(&"slide_reload"))
	_powered_feed(active_slot(), rounds)


func _powered_feed(s: Slot, rounds: int) -> void:
	if s.mechanism.feed_from_reserve(rounds) == 0:
		return
	if s.motion.slide_locked():
		s.motion.release_slide()
	for i: int in s.chambers.size():
		s.chambers[(s.bore + i) % s.chambers.size()] = CHAMBER_LIVE if i < s.mechanism.loaded() else CHAMBER_EMPTY
	if s == active_slot():
		_emit_ammo()


func _feed_stowed(delta: float) -> void:
	if not _player or not _player.body or _player.dead:
		return
	var rate: float = _player.body.stat(&"holster_reload")
	if rate <= 0.0:
		return
	for s: Slot in slots:
		var m: GunMechanism = s.mechanism
		if (s == active_slot() and not _melee_stowed and not is_stowed_away()) or m.loaded() >= m.capacity():
			s.feed_progress = 0.0
			continue
		s.feed_progress += delta * rate * m.capacity() / 3.5
		var rounds: int = floori(s.feed_progress + 0.00001)
		if rounds > 0:
			s.feed_progress -= rounds
			_powered_feed(s, rounds)


## Walk the slots directly. Changing builds swaps the slot and its alt,
## so this also covers the put-away build without rebuilding all_builds().
func _idle_holstered(delta: float, drawn: Slot) -> void:
	for s: Slot in slots:
		if s != drawn:
			s.mechanism.idle(delta)
		if s.alt:
			s.alt.mechanism.idle(delta)


func _physics_process(delta: float) -> void:
	# The gun runs in the player's time (faster than the world while dilated).
	delta *= TimeControl.player_boost()
	_feed_stowed(delta)
	if _melee_stowed:
		# A snatched melee weapon owns RT & LT; holstered firearms keep idling cleanly.
		_idle_holstered(delta, null)
		trigger_held = false
		aim_held = false
		ads = 0.0
		over_enemy = false
		return
	var active: bool = input_enabled and _player.input_enabled
	var pull: bool = false
	var held: bool = false
	var reload: bool = false
	var switch: bool = false
	var ammo_step: int = 0
	if _scripted:
		pull = _script_pull
		held = _script_pull or _script_hold
		reload = _script_reload
		switch = _script_switch
		aim_held = _script_aim
		ammo_step = _script_ammo
		_script_pull = false
		_script_reload = false
		_script_switch = false
		_script_ammo = 0
	elif active:
		pull = Input.is_action_just_pressed(&"fire")
		held = Input.is_action_pressed(&"fire")
		if _wait_for_trigger_release:
			_wait_for_trigger_release = held
			pull = false
			held = false
		if held and data.progressive_trigger and not full_auto_pull():
			held = false  # a light pull on the AUG's trigger: one round per pull
		reload = Input.is_action_just_pressed(&"reload")
		aim_held = Input.is_action_pressed(&"aim") if Settings.aim_mode == 0 else _toggled_aim(switch)
		if Input.is_action_just_pressed(&"item_next"):
			ammo_step += 1
		if Input.is_action_just_pressed(&"item_prev"):
			ammo_step -= 1
	else:
		aim_held = false
		_aim_on = false
	if not _scripted and Input.is_action_just_pressed(&"item_next"):
		_up_down_ms = -1  # let go and pressed again inside one tick: a new press
	_update_build_hold(_script_up if _scripted else active and Input.is_action_pressed(&"item_next"))

	# Snatched firearms have a single magazine (0 reserve, no reload); toss away when dry!
	if _snatched != null:
		if reload:
			reload = false
			if mechanism.loaded() == 0:
				if _player and _player.snatch:
					_player.snatch.discard_active(true, true)
				else:
					discard_snatched()
				return

	# Shell type: pick now, swap once the presses stop.
	if ammo_step != 0 and not is_switching() and not stowed and not wheel_open:
		select_ammo(ammo_step)
	if _select_left >= 0.0:
		_select_left -= delta
		if _select_left < 0.0 and mechanism.needs_swap():
			mechanism.request_swap()

	# Holding a man in the Clinch (docs/design.md §5.7c, owner 2026-11-29): only
	# a sidearm fires, over his shoulder (LT is the sight picture there); it
	# reloads itself when it runs dry, X is the grenade, Y waits. Anything else
	# in the hand (the sidearm still coming up, the Clinch's own moves) holds fire.
	hold_fire = _player.clinch.fire_mode(data) if _player.clinch else &"none"
	if hold_fire != &"none":
		reload = false
		switch = false
		if hold_fire == &"sidearm":
			if mechanism.loaded() == 0 and mechanism.can_reload() and not is_switching():
				reload = true
		else:
			pull = false
			held = false
			aim_held = false
	elif _clinch_return >= 0:
		# Back to the gun you had, once you're on your feet and not shooting.
		var steady: bool = not _player.in_dive_stance() and _player.is_on_floor() and not is_switching() \
				and not is_reloading() and not held and not pull and not aim_held and not stowed
		_return_wait = _return_wait + delta if steady else 0.0
		var cc: ClinchConfig = _player.clinch.cfg if _player.clinch else null
		if cc == null or not cc.return_to_previous:
			_clinch_return = -1
		elif _return_wait >= cc.return_delay:
			var back: int = _clinch_return
			_clinch_return = -1
			if back >= 0 and back < slots.size() and back != current:
				request_switch(back)
	if wheel_open:
		# Picking a gun: no shooting, aiming or shell swaps until the wheel closes.
		reload = false
		pull = false
		held = false
		aim_held = false
	if stowed:
		pull = false
		held = false
		reload = false
		switch = false
		aim_held = false
		if _stow_left > 0.0:
			_stow_left -= delta
			if _stow_left <= 0.0:
				active_slot().rig.visible = false
	if switch:
		quick_switch()
	if is_switching():
		_holster_left -= delta
		pull = false
		held = false
		reload = false
		if _holster_left <= 0.0:
			var next: int = switching_to
			if next == current:
				_change_build(next)
			_activate(next)
			motion.start_draw()
			_bolt_home_if_dry()
			mechanism.draw()
			_draw_boost = _switch_boost
			_switch_boost = 1.0
			Sfx.play_ui(&"draw", -4.0)

	# Aiming or shooting beats sprinting (a run-and-gun gun only gives way to aiming).
	var run_gun: bool = data.sprint_fire
	trigger_held = held or pull
	_player.sprint_blocked = aim_held
	# Holding the trigger keeps auto-sprint from starting again mid-burst.
	_player.auto_sprint_blocked = (held or pull) and not run_gun
	if ((pull and not run_gun) or aim_held) and _player.is_sprinting():
		_player.stop_sprint()
	if _player.is_dropkicking():
		_sprint_out = 0.0
		if pull or held or aim_held:
			_player.dropkick_notify_gun_action()
	elif run_gun:
		_sprint_out = 0.0
	elif _player.is_sprinting():
		_sprint_out = data.sprint_to_fire / handling()
	else:
		_sprint_out = maxf(0.0, _sprint_out - delta)
	var sprint_block: bool = _player.is_sprinting() and not run_gun
	var blocked: bool = sprint_block or _sprint_out > 0.0 or is_switching() or _player.is_mantling() or _player.dropkick_fire_blocked() or stowed
	if data.plasma:
		# Normal cells fire on release. Solar Flare fires on a fresh press.
		pull = _plasma_trigger(delta, held, pull, blocked or wheel_open)
		held = false
		_player.sprint_blocked = aim_held or plasma_charging
	if data.bow:
		# Held: the string comes back. Let go: it leaves.
		mechanism.arrow_cost = bow.arrow().cost
		var unavailable: bool = blocked or wheel_open or _player.dead or hold_fire == &"busy"
		if reload and not is_reloading() and not _player.dead and bow.on_x():
			reload = false
		pull = bow.trigger(delta, held, pull, unavailable)
		reload = reload or bow.needs_reload
		held = false
		_player.sprint_blocked = aim_held or bow.drawing

	if data.overdrive_marks > 0:
		if mechanism.overdrive_rounds > 0 and aim_held and ads >= 0.5 and not blocked \
				and not reload and not is_reloading() and hold_fire == &"none":
			pull = roll_call.trigger(_player, mechanism, pull)
		else:
			roll_call.clear()

	# Holstered guns keep recharging and cooling.
	var out: Slot = active_slot()
	_idle_holstered(delta, out)
	var before: int = mechanism.loaded()
	if data.underbarrel:
		mechanism.under_control = recoil_scale() / sqrt(maxf(usable_strength(), 0.1))
		blocked = blocked or wheel_open or hold_fire == &"busy"
	if data.akimbo:
		mechanism.support_free = _support_free()
	mechanism.reload_rate = reload_rate()
	if mechanism.state != GunMechanism.State.DRAWING:
		_draw_boost = 1.0
	mechanism.draw_rate = handling() * _draw_boost
	var events: Array[StringName] = mechanism.update(delta, pull, held, reload, blocked)
	for ev: StringName in events:
		_handle(ev)
	if mechanism.loaded() != before or events.has(GunMechanism.EV_MAG_IN):
		ammo_changed.emit(mechanism.loaded(), mechanism.reserve)

	# Single-mag snatched firearm ran dry: brief beat after the last shot (waiting out pump stroke), then toss aside!
	if _snatched != null and mechanism.loaded() == 0:
		var busy_cycle: bool = (data.pump_action or data.lever_action) and (lever_t >= 0.0 or _lever_wait >= 0.0)
		if events.has(GunMechanism.EV_DRY_FIRE):
			if _player and _player.snatch:
				_player.snatch.discard_active(true, true)
			else:
				discard_snatched()
			return
		if not busy_cycle:
			if _snatched_empty_t < 0.0:
				var delay: float = _player.snatch_config.empty_discard_delay if _player and _player.snatch_config else 0.24
				_snatched_empty_t = delay
			else:
				_snatched_empty_t -= delta
				if _snatched_empty_t <= 0.0:
					if _player and _player.snatch:
						_player.snatch.discard_active(true, true)
					else:
						discard_snatched()
					return

	# ADS: hold LT. Reloading and switching drop the sights.
	var can_aim: bool = aim_held and not is_reloading() and not _player.is_sprinting() and not is_switching()
	var aim_time: float = (data.optic_ads_time if optic_on() else data.ads_time) / aim_rate()
	if mechanism.under_selected:
		aim_time = data.underbarrel.ads_time / aim_rate()
	ads = move_toward(ads, 1.0 if can_aim else 0.0, delta / maxf(aim_time, 0.01))
	bloom = maxf(0.0, bloom - data.bloom_recovery_deg_s * delta)
	_since_shot += delta
	_tail_cooldown -= delta
	if _since_shot < data.fire_interval * 2.5 + 0.03:
		sustained += delta
	else:
		sustained = maxf(0.0, sustained - delta * 3.0)
	var r: WeaponData = round_data()
	var powered: bool = mechanism.overdrive_rounds > 0 and not mechanism.under_selected
	_update_spread(r, powered)
	_check_enemy()
	if data.grenade:
		_update_fire_control(delta)


func _update_spread(r: WeaponData, powered: bool) -> void:
	var walk: float = minf(sustained * data.hip_walk_deg_s, data.hip_walk_max_deg)
	# Stability divides the movement and air penalties; proficiency tightens the whole cone (÷ √).
	# Diving in a dropkick locks the wrists for crisp Max Payne / John Woo aerial gunplay.
	var move_f: float = _move_fraction()
	var air_k: float = 1.0
	if _player.in_dive_stance() and _player.dropkick_config:
		move_f *= _player.dropkick_config.dive_move_spread_scale
		air_k = _player.dropkick_config.dive_air_spread_scale
	if powered:
		move_f *= data.overdrive_move_spread
		walk *= data.overdrive_hip_walk
	spread = r.spread_deg(ads, move_f, not _player.is_on_floor(), bloom, walk, _stat(&"stability"), air_k) / sqrt(proficiency())
	if data.wield_strength > 0.0:
		# Too heavy for the arms: the cone opens (the hip more than the shoulder).
		spread *= lerpf(strained(data.strain_spread), strained(data.strain_spread * 0.5), ads)
	if data.bow:
		spread *= bow.spread_scale(ads)
	if hold_fire == &"sidearm" and _player.clinch:
		# The wrist braced on his shoulder.
		spread *= lerpf(_player.clinch.cfg.shield_hip_spread, 1.0, ads)
	reticle_spread = spread + (_pattern(r, powered) if r.pellets > 1 else 0.0)


func _process(delta: float) -> void:
	var boost := TimeControl.player_boost()
	delta *= boost
	_update_wheel()
	if _leaving:
		_step_leave(delta)
	# Camera recoil always steps so melee strikes & snatch catches kick the view smoothly.
	cam_recoil.step(delta)
	_player.set_camera_recoil(cam_recoil, delta)
	if _melee_stowed:
		enemy_amount = 0.0
		_player.fov_scale = 1.0
		_player.look_scale = 1.0
		_player.move_scale = 1.0
		_player.sprint_scale = 1.0
		_player.jump_scale = 1.0
		_player.view_steady = 0.0
		if _player.aim_assist:
			_player.aim_assist.ads = 0.0
			_player.aim_assist.angular_scale = 1.0
		if laser:
			laser.hide_laser()
		if smoke:
			smoke.follow(Vector3.INF, delta)
		return
	enemy_amount = move_toward(enemy_amount, 1.0 if over_enemy else 0.0, TimeControl.real_delta(delta / boost) / 0.06)
	# The wheel has settled this frame's active build, including any
	# snatched gun. Resolve its getters once for all the pose updates.
	var s := active_slot()
	var d := s.data
	var gun := s.mechanism
	var a: float = ads_visual()
	var optic: bool = optic_on()
	var fov: float = d.optic_fov_scale if optic else d.ads_fov_scale
	# Let the last pair recoil together until the next round is ready.
	var finishing_pair: bool = gun.state == GunMechanism.State.CYCLING \
			and gun.last_shot_rounds == 2 and s.rig.offhand and s.rig.offhand.visible \
			and _support_free() and not is_switching()
	var paired: bool = akimbo_active() or finishing_pair
	if paired:
		fov = d.akimbo_fov_scale
	var sens: float = d.optic_sensitivity if optic else d.ads_sensitivity
	var shoulder: float = a
	var zoom: float = 1.0
	var look: float = lerpf(1.0, sens * fov, a)
	_player.fov_scale = lerpf(1.0, fov, a)
	if optic and d.optic_magnification > 0.0:
		# Shoulder the gun first. Interpolate in log magnification so apparent
		# image speed eases in and out, even if LT reverses partway through.
		shoulder = smoothstep(0.0, 0.75, ads)
		if d.rifle_scope:
			s.scope_lever = move_toward(s.scope_lever, s.scope_stop, delta / d.rifle_scope.throw_time)
		zoom = pow(optic_power(), 0.12 * a + 0.88 * smoothstep(0.43, 1.0, ads))
		var half: float = deg_to_rad(Settings.vertical_fov) * 0.5
		_player.fov_scale = atan(tan(half) / zoom) / half
		look = lerpf(1.0, sens, a) / zoom
	# Carry and strain are the same for all four handling penalties.
	var turn := d.carry_turn_scale
	var speed := d.carry_speed_scale
	var sprint := d.carry_sprint_scale
	var jump := d.carry_jump_scale
	if _player.body and minf(minf(turn, speed), minf(sprint, jump)) < 1.0:
		var load_ratio := _carry_ratio()
		var effort := strained(d.strain_carry)
		turn = _loaded_scale(turn, load_ratio, effort)
		speed = _loaded_scale(speed, load_ratio, effort)
		sprint = _loaded_scale(sprint, load_ratio, effort)
		jump = _loaded_scale(jump, load_ratio, effort)
	_player.look_scale = look * turn
	_player.move_scale = lerpf(1.0, d.ads_move_speed, a) * speed
	if d.bow:
		_player.move_scale *= lerpf(1.0, d.bow.draw_move_scale, bow.amount)
	_player.sprint_scale = sprint
	_player.jump_scale = jump
	if _player.aim_assist:
		_player.aim_assist.ads = a
		_player.aim_assist.angular_scale = 1.0 / zoom

	var pose: int = 0
	if is_switching() or _player.is_mantling() or stowed:
		pose = 3
	elif is_reloading():
		pose = 2
	elif _player.is_sprinting() and not firing_on_the_run():
		pose = 1
	_player.view_steady = a
	# A gun too heavy for the arms swings wider and shakes when held up (docs/design.md §4.15).
	s.motion.weight = strained(d.strain_sway)
	s.motion.motion_scale = Settings.motion_scale()
	s.motion.tremor_deg = d.strain_tremor_deg * clampf(strain() - 0.85, 0.0, 2.0) * lerpf(0.55, 1.0, a)
	s.motion.update(delta, a, _player.look_velocity, _move_fraction(), _player.is_on_floor(), pose, _player.gait)
	# The Clinch's over-the-shoulder stance (docs/design.md §5.7c): from the hip
	# the sidearm is pushed out over his right shoulder, part of the way to the
	# sights and canted in; LT brings the sights up there.
	var hand_k: float = _player.clinch.hand_amount() if _player.clinch else 0.0
	var h_e: float = hand_k * hand_k * (3.0 - 2.0 * hand_k)
	var hip_x: Transform3D = s.hip_xform
	# Ease the hip-fired gun clear of the carrier on a steep look down.
	# The sight transform and aim ray are unchanged.
	if not paired and _player.pitch < -1.0:
		hip_x.origin.x += _player.body_config.look_down_outset * smoothstep(1.0, 1.5, -_player.pitch)
	if h_e > 0.001 and d.sidearm:
		var cc: ClinchConfig = _player.clinch.cfg
		hip_x = s.hip_xform.interpolate_with(s.ads_xform, cc.shield_ads_share * h_e)
		hip_x.origin += cc.shield_gun_offset * h_e
		var g_piv: Vector3 = d.grip_pivot
		hip_x = hip_x * Transform3D(Basis(), g_piv) * Transform3D(Basis.from_euler(cc.shield_gun_rot_deg * (PI / 180.0) * h_e), Vector3.ZERO) * Transform3D(Basis(), -g_piv)
	var aim_x: Transform3D = s.optic_xform if optic else s.ads_xform
	if paired:
		hip_x.origin += d.akimbo_hip_offset
		aim_x.origin += d.akimbo_aim_offset
	if d.underbarrel and gun.under_cant > 0.0:
		# Roll around the view axis for ADS, around the grip at the hip.
		var k: float = smoothstep(0.0, 1.0, gun.under_cant)
		var offset: Vector3 = d.underbarrel.ads_eye_position
		var angle: float = atan2(-offset.z, offset.y)
		var bead: Transform3D = Transform3D(Basis(Vector3.BACK, -angle), Vector3.ZERO) * ads_transform(d.underbarrel)
		aim_x = aim_x.interpolate_with(bead, k)
		var roll: Basis = Basis(Vector3.RIGHT, angle * k)
		hip_x *= Transform3D(roll, d.grip_pivot - roll * d.grip_pivot)
	if d.bow:
		# Leaned over at the hip, all but upright at the eye, turning about the arrow or the sight line.
		hip_x.origin += d.bow.draw_shift * bow.amount
		hip_x *= Transform3D(Basis(Vector3.RIGHT, deg_to_rad(d.bow.hip_cant_deg)), Vector3.ZERO)
		var lean: Basis = Basis(Vector3.RIGHT, deg_to_rad(d.bow.aim_cant_deg))
		var line: Vector3 = d.ads_look_target
		aim_x *= Transform3D(lean, line - lean * line)
	s.rig.transform = s.motion.compose(hip_x, aim_x, shoulder)
	if gun.recovery_left > 0.0:
		# Pitch in camera space so the canted gun kicks up and unwinds together.
		var lift: float = gun.under_lift()
		var sub: WeaponData = d.underbarrel
		var pivot: Vector3 = s.rig.transform * d.grip_pivot
		var flip: Basis = Basis.from_euler(Vector3(sub.vm_flip_deg, 0.0, sub.vm_flip_roll_deg) * deg_to_rad(lift))
		s.rig.transform = Transform3D(flip, pivot - flip * pivot + sub.vm_flip_offset * lift) * s.rig.transform
	var away: float = _player.melee.gun_away() if _player.melee else 0.0
	if away > 0.0:
		# Dropped out of the knife's way (PlayerMelee / KnifeViewmodel).
		var mc: MeleeConfig = _player.melee.cfg
		s.rig.transform.basis = Basis.from_euler(mc.gun_away_rot_deg * (PI / 180.0) * away) * s.rig.transform.basis
		s.rig.transform.origin += mc.gun_away_offset * away + Vector3.DOWN * mc.gun_away_drop * away * away * away
	if h_e > 0.001 and _player.clinch:
		var cc2: ClinchConfig = _player.clinch.cfg
		if is_reloading() and d.sidearm:
			# One hand on his neck: the sidearm dips under his shoulder to reload.
			var rp: float = gun.reload_progress()
			var dip: float = clampf(minf(rp / 0.15, (1.0 - rp) / 0.2), 0.0, 1.0) * h_e
			dip = dip * dip * (3.0 - 2.0 * dip)
			s.rig.transform.basis = Basis.from_euler(cc2.reload_dip_rot_deg * (PI / 180.0) * dip) * s.rig.transform.basis
			s.rig.transform.origin += cc2.reload_dip_offset * dip
		var jam: float = _player.clinch.jam_amount()
		if jam > 0.001 and d.grenade:
			# The M32's muzzle jammed into his back.
			var j_e: float = jam * jam * (3.0 - 2.0 * jam)
			s.rig.transform.basis = Basis.from_euler(cc2.grenade_jam_rot_deg * (PI / 180.0) * j_e) * s.rig.transform.basis
			s.rig.transform.origin += cc2.grenade_jam_offset * j_e
	if _player.clinch and _player.clinch.heave_amount() > 0.001:
		# The Clinch's throw: the right hand swings the gun out of the heave's way.
		var swung: Array[Vector3] = _player.clinch.gun_swing()
		s.rig.transform.basis = Basis.from_euler(swung[1]) * s.rig.transform.basis
		s.rig.transform.origin += swung[0]
	var dk_cfg: DropkickConfig = _player.dropkick_config
	if dk_cfg:
		var tuck: float = _player.dive_gun_tuck()
		var dive: float = _player.dive_gun_amount() * (1.0 - a)
		if tuck > 0.001:
			var t_e: float = tuck * tuck * (3.0 - 2.0 * tuck)
			s.rig.transform.basis = Basis.from_euler(dk_cfg.tuck_rot_deg * (PI / 180.0) * t_e) * s.rig.transform.basis
			s.rig.transform.origin += dk_cfg.tuck_offset * t_e
		if dive > 0.001:
			var d_e: float = dive * dive * (3.0 - 2.0 * dive)
			var cant_k: float = 1.0
			if d.weapon_class == WeaponData.WeaponClass.HEAVY:
				cant_k = 0.6
			elif d.weapon_class == WeaponData.WeaponClass.RIFLE or d.weapon_class == WeaponData.WeaponClass.SHOTGUN:
				cant_k = 0.78
			var cant_rad: float = -deg_to_rad(dk_cfg.dive_cant_deg * cant_k) * _player.dive_roll_sign() * d_e
			var piv: Vector3 = d.grip_pivot
			var cant_x: Transform3D = Transform3D(Basis(), piv) * Transform3D(Basis(Vector3.RIGHT, cant_rad), Vector3.ZERO) * Transform3D(Basis(), -piv)
			s.rig.transform = s.rig.transform * cant_x
			s.rig.transform.origin += dk_cfg.dive_offset * d_e
	if paired:
		s.rig.show_offhand(delta, d)
	else:
		s.rig.hide_offhand()
		var wrist := _player.augments and _player.augments.switchback and _player.augments.switchback.feedback.show_arm()
		s.rig.set_support_hidden(wrist or hand_k > 0.05 or (d.akimbo and not _player.hand_free(&"left", self)))
	s.rig.set_slide(s.motion.slide * d.slide_travel)
	if d.barrel_travel > 0.0:
		s.rig.set_bolt(s.motion.barrel_back())
	if d.charging_handle_travel > 0.0:
		# Follow the bolt into lock-back and home again. On an ordinary
		# shot this non-reciprocating handle stays in its forward notch.
		var back := d.charging_handle_travel * s.motion.slide
		s.rig.set_charging_handle(back if s.motion.slide_locked() else minf(back, s.rig.charging_handle_back()))
	s.rig.set_aimed(a)
	var kick: float = clampf(1.0 - _since_shot / 0.14, 0.0, 1.0)
	if d.underbarrel:
		s.rig.set_reticle_visible(gun.under_cant < 0.15 and a > 0.62)
		s.rig.set_reticle_color(Color(1.0, 0.055, 0.025))
		var lamp: Color = d.glow_hot_color if gun.under_selected else d.glow_color
		s.rig.set_glow(lamp, d.glow_energy.x if gun.under_reload > 0.0 else d.glow_energy.y)
	else:
		s.rig.set_reticle_target(enemy_amount, kick)
	if s.rig.has_part(&"holo"):
		var full: float = float(gun.magazine) / float(maxi(d.magazine_size, 1))
		s.rig.set_holo(gun.magazine, d.magazine_size, gun.chambered, a, enemy_amount, kick)
		s.rig.set_pips(ceili(full * 4.0), d.glow_hot_color if full <= 0.25 else d.glow_color)
	if d.slide_slam:
		if s.motion.slide_hit_rear:
			_play(&"back", -3.0)
			s.motion.jolt(Vector3(0, 0.001, d.slam_rear.x), Vector3(-d.slam_rear.z, 0, d.slam_rear.y))
			_player.add_shake(d.slam_shake)
			if d.eject_at_rear:
				_eject_waiting()
		if s.motion.slide_hit_front:
			_play(&"slam", -2.0)
			s.motion.jolt(Vector3(0, -0.001, -d.slam_home.x), Vector3(d.slam_home.z, 0, -d.slam_home.y))
			_player.add_shake(d.slam_shake)
			_rumble(d.rumble_slam)
	if d.is_rail():
		_update_rail_visuals(delta, s)
	if has_shell_types():
		var shown: AmmoData = s.ammo(_shown_ammo())
		s.rig.set_optic(shown.use_optic)
		s.rig.set_shell_color(shown.hull())
		s.rig.set_scoped(scope_amount() > 0.5)
	elif d.integral_optic:
		s.rig.set_scoped(scope_amount() > 0.5)
	elif d.shotshell:  # one load and no slugs (a stolen Saiga-12K): no scope on it
		s.rig.set_optic(false)
		s.rig.set_shell_color(d.hull_color)
	if s.rig.has_part(&"mag_rounds"):
		s.rig.set_mag_rounds(_rounds_in_view(), d.magazine_size, d.mag_arc_center, d.mag_follower_step_deg, d.mag_follower_step)
	if not is_zero_approx(d.cover_open_deg):
		var cover: float = s.rig.reload_motion.cover_open(gun)
		s.rig.set_cover_open(cover * d.cover_open_deg, d.cover_hinge)
		if cover > 0.5:
			_cover_closed_sound = false
		elif not _cover_closed_sound and is_reloading():
			_cover_closed_sound = true
			_play(&"slide_release")
			s.motion.jolt(Vector3(0, -0.006, 0.004), Vector3(-2, 0, -3))
			_rumble(Vector3(0.3, 0.35, 0.08))
	if d.belt_jiggle > 0.0:
		_belt_shake.step(delta)
		s.rig.set_belt_offset(_belt_shake.value)
	if d.cylinder_chambers > 0:
		_update_cylinder(delta, s)
	if d.lever_action:
		_update_lever(delta, s)
	elif d.pump_action:
		_update_pump(delta, s)
	if d.plasma:
		_update_plasma(delta, s)
	if d.bow:
		# A change of carry pose leaves both limbs locked open.
		bow.frame(delta, s, is_switching() or stowed)
	if d.fuel:
		_update_hose(delta, s)
	elif _hose:
		_hose.shut()
	s.rig.update_reload(gun, delta, h_e)
	_update_laser(s)
	_update_smoke(delta, s)


## How far the view is kicked off the aim now (degrees): recoil and blows.
func view_kick() -> Vector3:
	return cam_recoil.value + _player.view.kick.value * Settings.motion_scale()


## Rounds leave along this line (world space, unit). The centre of the view,
## turned by `aim_follows_gun` of the gun's own turn away from its rest
## placement (sway and poses; not the viewmodel's recoil flip, bob or landing).
## The camera kick (real recoil) turns the view itself, so it's in here too.
func aim_forward() -> Vector3:
	var cam: Camera3D = _player.camera() if _player else null
	if cam == null:
		return Vector3.FORWARD
	var forward: Vector3 = -cam.global_basis.z
	var k: float = data.aim_follows_gun
	if k <= 0.0 or (slots.is_empty() and _snatched == null):
		return forward
	var s: Slot = active_slot()
	var rest: Transform3D = s.hip_xform.interpolate_with(s.optic_xform if optic_on() else s.ads_xform, ads_visual())
	var turn_w: Basis = Basis.from_euler(s.motion.aim_rotation_deg() * (PI / 180.0))
	var d0: Vector3 = (rest.basis * Vector3.RIGHT).normalized()
	var d1: Vector3 = (rest.basis * (turn_w * Vector3.RIGHT)).normalized()
	if d0.dot(d1) > 0.999999:
		return forward
	var turn: Quaternion = Quaternion.IDENTITY.slerp(Quaternion(d0, d1), k)
	return (cam.global_basis * (turn * Vector3.FORWARD)).normalized()


## Sprinting with the trigger down (or just after a shot) on a run-and-gun gun.
func firing_on_the_run() -> bool:
	return data.sprint_fire and _player.is_sprinting() and (trigger_held or _since_shot < 0.35)


## The laser follows the aim line; it's off while the gun is away.
func _update_laser(s: Slot) -> void:
	if laser == null:
		return
	var cam: Camera3D = _player.camera()
	var knife: float = _player.melee.gun_away() if _player.melee else 0.0
	var away: bool = stowed or is_switching() or not s.rig.visible or knife > 0.5 or _player.dive_gun_tuck() > 0.5
	if data.laser_range <= 0.0 or cam == null or not cam.is_inside_tree() or away:
		laser.hide_laser()
		return
	var emitter: Vector3 = s.rig.model_transform() * data.laser_point
	laser.update_laser(emitter, cam.global_position, aim_forward(), cam.get_world_3d().direct_space_state,
			[_player.get_rid()])


## The barrel keeps smoking at the muzzle while the gun is out; the puffs
## already in the air carry on whatever the gun does.
func _update_smoke(delta: float, s: Slot) -> void:
	if smoke == null:
		return
	var knife: float = _player.melee.gun_away() if _player.melee else 0.0
	var away: bool = stowed or is_switching() or not s.rig.visible or knife > 0.5 or data.barrel_smoke <= 0.0
	smoke.follow(Vector3.INF if away else s.rig.model_transform() * data.muzzle_point, delta)


## The laser dot is on a surface (the HUD hides the hip reticle for it).
func laser_on() -> bool:
	return laser != null and laser.on_surface


## The six pairs of telltales follow the capacitor (dim after a shot, bright when full) and
## heat (toward orange, pulsing while venting); the vent shroud lifts and
## steams while the rails vent.
func _update_rail_visuals(delta: float, s: Slot) -> void:
	_glow_time += delta
	var m: GunMechanism = s.mechanism
	var charge: float = m.charge()
	var energy: float = lerpf(data.glow_energy.x, data.glow_energy.y, charge * charge)
	energy *= 1.0 + 0.8 * m.heat
	# Discharge flash on the shot itself.
	var discharge := exp(-m.since_shot() * 22.0)
	energy += data.glow_energy.y * 2.5 * discharge
	var lamps := maxf(charge, minf(1.0, 4.0 * discharge))
	if m.venting:
		lamps = 1.0
		energy *= 0.75 + 0.25 * sin(_glow_time * 14.0)
	s.rig.set_glow(data.glow_color.lerp(data.glow_hot_color, pow(m.heat, 0.8)), energy, lamps)
	var p: float = m.vent_progress()
	var open: float = smoothstep(0.0, 0.1, p) * (1.0 - smoothstep(0.85, 1.0, p)) if m.venting else 0.0
	s.rig.set_vent(open * data.vent_lift)
	if open > 0.3:
		var at: Vector3 = s.rig.global_transform * Vector3(0.2, 0.06, 0.0)
		Fx.vent_steam(at, s.rig.global_basis.y, 1.0 - p * 0.6)


## The charge whine plays on a shared voice; only stop it if it's still ours.
func _stop_charge_whine() -> void:
	if _charge_voice and _charge_voice.playing and _charge_voice.stream in Sfx.bank(Sfx.weapon_bank(data, &"charge")):
		_charge_voice.stop()
	_charge_voice = null


func _move_fraction() -> float:
	var v: Vector3 = _player.velocity
	return Vector2(v.x, v.z).length() / maxf(_player.movement.walk_speed, 0.1)


func _play(event_name: StringName, volume_db: float = 0.0) -> void:
	Sfx.play_weapon(data, event_name, volume_db)


func _handle(ev: StringName) -> void:
	match ev:
		GunMechanism.EV_FIRE:
			_fire()
		GunMechanism.EV_UNDER_FIRE:
			_fire(true)
		GunMechanism.EV_UNDER_READY:
			if not stowed and not is_switching():
				_play(&"ready", -5.0)
		GunMechanism.EV_LAST_ROUND:
			motion.lock_slide()
		GunMechanism.EV_DRY_FIRE:
			_play(&"dry_fire")
			hammer_down = true
			motion.jolt(Vector3(0, 0, 0.003), Vector3(0, 0, 0.6))
		GunMechanism.EV_RELOAD_START:
			_play(&"reload_start", -6.0)
		GunMechanism.EV_ACTIVE_RELOAD:
			match mechanism.timing:
				GunMechanism.Timing.PERFECT:
					rig().flash_overdrive(GunMechanism.ACTIVE.rim_seconds)
					nanite_overdrive.emit()
					Sfx.play_ui(&"rail_ready", -7.0)
					_rumble(Vector3(0.22, 0.12, 0.06))
				GunMechanism.Timing.FAST:
					Sfx.play_ui(&"ammo_select", -5.0)
				GunMechanism.Timing.MISSED:
					Sfx.play_ui(&"td_denied", -6.0)
					motion.jolt(Vector3(0, -0.014, 0.01), Vector3(-5, 0, 6))
					_rumble(Vector3(0.1, 0.42, 0.14))
		GunMechanism.EV_MAG_OUT:
			_play(&"mag_out")
			motion.jolt(Vector3(0, -0.004, 0), Vector3(-3, 0, 2))
			if data.cylinder_chambers > 0:
				_cylinder_cases_out()
			if data.speedloader:
				motion.jolt(Vector3(0, 0.006, 0.004), Vector3(0, 0, 6))  # the ejector rod slapped
				_rumble(Vector3(0.1, 0.3, 0.05))
		GunMechanism.EV_TUBE_EMPTIED:
			_tip_shells_out()
		GunMechanism.EV_ROUND_IN:
			_play(&"round_in")
			motion.jolt(Vector3(0, 0.003, 0.002), Vector3(1.5, 0, 1.2))
			Rumble.play(&"light_tap")
			if data.cylinder_chambers > 0:
				_cylinder_round_in()
		GunMechanism.EV_MAG_IN:
			_play(&"mag_in")
			motion.jolt(Vector3(0, 0.01, 0), Vector3(4, 0, 5))
			_rumble(Vector3(0.0, 0.2, 0.04))
			if data.speedloader:
				_cylinder_speedloaded()
			if mechanism.swapping:
				motion.lock_slide()  # hand pulls the charging handle back to rack the old shell out
		GunMechanism.EV_EJECT_CHAMBERED:
			var gun: Transform3D = rig().model_transform()
			var spent: AmmoData = active_slot().ammo(mechanism.ejected_ammo)
			var vel: Vector3 = gun.basis * (data.ejection_velocity * 0.6) + _player.velocity
			Fx.eject_shell(gun * data.ejection_point, vel, gun.basis, spent.hull() if spent and data.shotshell else Color(0, 0, 0, 0))
		GunMechanism.EV_SLIDE_RELEASE when data.speedloader:
			pass  # the cylinder's snap shut plays when it closes (_update_cylinder)
		GunMechanism.EV_SLIDE_RELEASE when data.lever_action or data.pump_action:
			# Gate loaded: if it went in empty, the lever (or the pump) chambers a round.
			if mechanism.empty_reload or hammer_down:
				_start_lever(0.05)
			else:
				_play(&"slide_release", -6.0)
		GunMechanism.EV_SLIDE_RELEASE:
			if data.cylinder_chambers > 0:
				_cylinder_closed()
			_play(&"slide_release")
			motion.release_slide()
			motion.jolt(Vector3(0, 0, 0.008), Vector3(-2, 0, 3))
			_rumble(Vector3(0.15, 0.1, 0.04))
		GunMechanism.EV_RELOAD_DONE when mechanism.has_charged_cell():
			_plasma_lock = 0.0
			_plasma_need_release = false
		GunMechanism.EV_RELOAD_CANCEL:
			_play(&"reload_cancel", -8.0)
			if data.cylinder_chambers > 0:
				_cylinder_closed()
		GunMechanism.EV_CHARGED:
			_play(&"ready", -6.0)
		GunMechanism.EV_OVERHEAT:
			_stop_charge_whine()
			_play(&"overheat", -4.0)
			_play(&"vent", -2.0)
			motion.jolt(Vector3(0, -0.004, 0.006), Vector3(-1.5, 0, -2.5))
			_rumble(Vector3(0.2, 0.15, 0.25))
		GunMechanism.EV_VENT_DONE:
			_play(&"ready", -4.0)
			motion.jolt(Vector3(0, 0.003, 0), Vector3(0, 0, 1.5))


## The old load comes back out of the gun before the new one goes in.
func _tip_shells_out() -> void:
	_play(&"pump_back", -4.0)
	motion.jolt(Vector3(0, 0.004, -0.004), Vector3(2.0, 0, 4.0))
	_rumble(Vector3(0.1, 0.3, 0.06))
	var gun: Transform3D = rig().global_transform
	var old: AmmoData = active_slot().ammo(mechanism.ejected_ammo)
	var port := Vector3(data.ejection_point.x, -0.05, 0.0)  # where they went in, under the receiver
	for i: int in mini(mechanism.tipped_out, 4):
		var spill := Vector3(randf_range(-0.5, 0.3), randf_range(-1.3, -0.6), randf_range(-0.2, 0.6))
		Fx.eject_shell(gun * port, gun.basis * spill + _player.velocity, gun.basis, old.hull())


func _pattern(r: WeaponData, powered: bool) -> float:
	return r.pattern_deg * (data.overdrive_pattern if powered else 1.0)


func _fire(secondary: bool = false) -> void:
	var powered: bool = not secondary and mechanism.last_shot_overdrive
	var paired: bool = not secondary and mechanism.last_shot_rounds == 2
	# The round that just left: the load that was in the chamber.
	var r: WeaponData = data.underbarrel if secondary else active_slot().round_for(mechanism.fired_ammo)
	if data.bow:
		r = active_slot().rounds[bow.head]
	var shell: AmmoData = active_slot().ammo(mechanism.fired_ammo)
	var cam: Camera3D = _player.camera()
	var eye: Transform3D = cam.global_transform
	var forward: Vector3 = aim_forward()
	# Commit on EV_FIRE so a dry or blocked trigger never moves the player.
	# The shot that starts the dive gets its steadier aim, including the last chamber.
	if powered and data.overdrive_kickback_speed > 0.0 and not aim_held and _player.try_kickback(data):
		_update_spread(r, powered)
	var marked: bool = powered and roll_call.firing
	if marked:
		forward = eye.origin.direction_to(roll_call.take_point())
		# The augmented arms snap onto the mark, leaving the camera under stick control.
		var turn := Quaternion(Vector3.FORWARD, eye.basis.inverse() * forward)
		_turn_rifle(rig(), turn * _sweep_turn.inverse())
		_sweep_turn = turn
		_sweep_start = turn
	var dir: Vector3 = Ballistics.random_in_cone(forward, spread, _rng)
	var gun: Transform3D = rig().global_transform
	var muzzle: Transform3D = gun * Transform3D(Basis(), r.muzzle_point)
	var left_muzzle: Transform3D
	if paired:
		# A held trigger can fire on the reload completion tick, before rendering.
		if not rig().offhand or not rig().offhand.visible:
			rig().show_offhand(0.0, data)
		left_muzzle = rig().offhand.global_transform.translated_local(r.muzzle_point)
		left_muzzle.basis.z *= -1.0
	_shots += 1
	var tracer: bool = marked or (r.tracer_every > 0 and _shots % r.tracer_every == 0) or r.beam_trail_time > 0.0
	var trail_from: Vector3 = muzzle.origin if tracer or r.embers else Vector3.INF
	# Railguns: the capacitor's charge sets this shot's energy (1 for other guns).
	var power: float = mechanism.last_power
	# A close kill can start hit-stop inside Ballistics.fire. Sample the
	# player's speed at discharge so the crack and relays keep time with the
	# capacitor instead of playing the entire cycle at quarter speed.
	if r.is_rail():
		_play_report(r, power, secondary, paired)
		_stop_charge_whine()
		if not mechanism.venting:
			_charge_voice = Sfx.play_ui(Sfx.weapon_bank(r, &"charge"), -10.0, 0.0)
	if r.plasma:
		# Use the shot snapshot so the last bolt still gets full power.
		if powered and data.overdrive_plasma_shots > 0:
			plasma_shot_charge = 1.0
		# From the emitter toward what the sights are on (plus the spread).
		var to_aim: Vector3 = (_view_point(eye.origin, forward, 400.0) - muzzle.origin).normalized()
		PlasmaBolts.get_for(self).launch(r, _launch_origin(eye.origin, muzzle.origin),
				Ballistics.random_in_cone(to_aim, spread, _rng), plasma_shot_charge, _player)
	elif r.fuel:
		# Poured, not shot: it leaves with your own way on it.
		var from_f: Vector3 = _launch_origin(eye.origin, muzzle.origin)
		var to_f: Vector3 = Ballistics.random_in_cone((_view_point(eye.origin, forward, 60.0) - from_f).normalized(), spread, _rng)
		var fast: float = r.fuel.speed * lerpf(1.0, r.fuel.braced_speed, ads_visual()) * (r.fuel.overpressure_speed if powered else 1.0)
		FuelFire.get_for(self).spray(r, from_f, muzzle.origin, to_f * fast + _player.velocity * 0.6, fuel_lit(), _player)
	elif r.bow:
		bow.loose(r, eye.origin, forward, muzzle.origin, spread, _rng)
	elif r.grenade:
		_launch(r, muzzle.origin, forward)
	elif r.bolt:
		# From the muzzle toward what the sights are on: a rocket, it converges on the aim point.
		var from_b: Vector3 = _launch_origin(eye.origin, muzzle.origin)
		var to_b: Vector3 = (_view_point(eye.origin, forward, 600.0) - from_b).normalized()
		BoltRounds.get_for(self).launch(r, from_b, Ballistics.random_in_cone(to_b, spread, _rng), _player, _player.velocity)
		Sfx.play_at(&"bolter_ignite", muzzle.origin + muzzle.basis.x.normalized() * 1.2, -2.0, 0.08)
	else:
		# Pellets: a pattern around the aim point, all one volley (one shot in the stats).
		var volley: int = 0
		var phase: float = _rng.randf() * TAU
		var pattern: float = _pattern(r, powered)
		var damage_scale: float = 1.0
		if powered and data.overdrive_followup_damage > 1.0:
			# Consume even on a miss. A close hit can prime the next shot inside fire().
			if mechanism.followup_ready:
				damage_scale = data.overdrive_followup_damage
			mechanism.followup_ready = false
			mechanism.followup_shot_id = Ballistics.next_shot_id() if mechanism.overdrive_rounds > 0 else -1
		for i: int in r.pellets:
			var pellet_dir: Vector3 = Ballistics.pattern_dir(dir, pattern, i, r.pellets, phase, _rng)
			var id: int = Ballistics.fire(r, eye.origin, pellet_dir, _player, trail_from, volley, power,
					Color.TRANSPARENT, 1.0, damage_scale)
			if volley == 0:
				volley = id
		if paired:
			var left_dir: Vector3 = Ballistics.random_in_cone(forward, spread, _rng)
			Ballistics.fire(r, eye.origin, left_dir, _player, left_muzzle.origin if tracer else Vector3.INF, volley, power)
	if data.cylinder_chambers > 0:
		_cylinder_fired()
	EventBus.shot_fired.emit(_player, eye.origin, dir)

	var a: float = ads_visual()
	# Recoil is the round's momentum: for a railgun it goes with speed, √power;
	# for plasma, with the charge that left.
	var strength: float = sqrt(power) if r.plasma == null else r.plasma.recoil(plasma_shot_charge)
	if r.bow:
		strength = bow.recoil()
	var control: float = mechanism.recovery_kick if secondary else recoil_scale()
	var s: float = lerpf(1.0, r.ads_recoil_scale, a) * strength * control
	if powered:
		s *= lerpf(1.0, data.overdrive_ads_recoil, a)
	var pitch_kick: float = r.kick_pitch_deg * _rng.randf_range(0.9, 1.1) * s
	var yaw_kick: float = (_rng.randf_range(-1.0, 1.0) * r.kick_yaw_deg + r.kick_yaw_bias_deg) * s
	if powered:
		yaw_kick *= data.overdrive_yaw
	cam_recoil.kick(Vector3(pitch_kick, yaw_kick, _rng.randf_range(-0.4, 0.4) * s) * (1.0 - r.kick_permanent))
	# The part that stays: muzzle climb the player pulls down.
	_player.set_view(_player.yaw - deg_to_rad(yaw_kick * r.kick_permanent),
			_player.pitch + deg_to_rad(pitch_kick * r.kick_permanent))
	bloom = minf(bloom + data.bloom_per_shot_deg * (data.overdrive_bloom if powered else 1.0), data.bloom_max_deg)
	_since_shot = 0.0
	if secondary:
		# Independent shot, even with the main slide locked back.
		motion.jolt(Vector3(0, 0, r.vm_kick_back) * control, Vector3(0, 0, r.vm_kick_rise_deg) * control)
	else:
		var scale: float = (shell.recoil_scale if shell else 1.0) * strength
		if data.slide_slam:
			scale *= control
		motion.fire(a, _rng, scale)
	if data.belt_jiggle > 0.0:
		_belt_shake.kick(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.2, 1.0), _rng.randf_range(-1.0, 1.0)) * data.belt_jiggle)

	if r.fuel == null and r.bow == null:
		Fx.muzzle_flash(muzzle, r, true)
	if paired:
		Fx.muzzle_flash(left_muzzle, r, true)
	if r.blast_smoke > 0.0 or r.barrel_smoke > 0.0:
		var gap: Vector3 = gun * data.cylinder_gap_point if data.cylinder_gap_point != Vector3.ZERO else Vector3.INF
		smoke.shot(muzzle, gap, gun.basis.z.normalized(), r, _player.velocity)
	if r.shot_shake > 0.0:
		_player.add_shake(r.shot_shake * lerpf(1.0, 0.7, a) * strength)
	if r.shot_fov_punch_deg > 0.0:
		_player.shot_fov_punch = maxf(_player.shot_fov_punch, r.shot_fov_punch_deg * lerpf(1.0, 0.5, a))
	if data.lever_action:
		hammer_down = true
		_start_lever(data.lever_delay / mechanism.cycle_rate())
	elif data.pump_action:
		hammer_down = true
		_start_lever(data.pump_delay)
	if r.ejects_shells:
		var hull: Color = shell.hull() if shell and data.shotshell else Color(0, 0, 0, 0)
		if (secondary or data.bolt or shell == null) and r.shotshell:
			hull = r.hull_color
		if data.eject_at_rear and data.slide_slam and not secondary:
			_hull_waiting = hull  # out when the bolt has run back (_eject_waiting)
		else:
			Fx.eject_shell(gun * r.ejection_point, gun.basis * r.ejection_velocity + _player.velocity, gun.basis, hull)
	if not r.is_rail() and r.fuel == null:
		_play_report(r, power, secondary, paired)
	if r.plasma:
		_plasma_flash = 1.0
	var pulse: Vector3 = r.akimbo_rumble if paired else r.rumble_fire
	_rumble(pulse * Vector3(strength, strength, 1.0), Rumble.Rank.GUN)
	fired.emit()


## WeaponData.eject_at_rear: the bolt is all the way back, the port is open and
## the case goes out through it, trailing smoke.
func _eject_waiting() -> void:
	if _hull_waiting.a <= 0.0:
		return
	var gun: Transform3D = rig().model_transform()
	var out: Vector3 = gun.basis * data.ejection_velocity
	Fx.eject_shell(gun * data.ejection_point, out + _player.velocity, gun.basis, _hull_waiting)
	smoke.vent(gun * data.ejection_point, out * 0.35, _player.velocity)
	_hull_waiting = Color(0, 0, 0, 0)


func _play_report(r: WeaponData, power: float, secondary: bool, paired: bool) -> void:
	if r.bow:
		# A tap is a slap of the string; a full draw is the whole frame letting go.
		if bow.shot_amount < 0.45:
			_play(&"snap", lerpf(-5.0, 0.0, bow.shot_amount / 0.45))
		else:
			_play(&"shot", lerpf(-3.0, 1.5, bow.shot_amount))
		return
	var loud: float = lerpf(0.35, 1.0, plasma_shot_charge) if r.plasma else lerpf(0.55, 1.0, power)
	Sfx.play_shot(r, secondary or _tail_cooldown <= 0.0, linear_to_db(loud) + (r.akimbo_report_db if paired else 0.0))
	if _tail_cooldown <= 0.0:
		_tail_cooldown = data.tail_interval


func _on_target_hit(kind: StringName, hit: BallisticHit) -> void:
	if hit.shooter != _player or _player.piloting:
		return
	if hit.shot_id == mechanism.followup_shot_id and hit.weapon == data:
		# Targets also include steel plates and props. Only enemies prime Double Punch.
		var target: Node = hit.collider as Node
		while target:
			if target is Enemy or target is AttackDog or target is HunterKiller:
				mechanism.followup_ready = true
				break
			target = target.get_parent()
	match kind:
		&"headshot":
			TimeControl.hitstop(data.hitstop_headshot, data.hitstop_time_scale)
			_rumble(data.rumble_kill, Rumble.Rank.HIT)
		&"kill":
			var head: bool = hit.damage != null and hit.damage.has_flag(DamageInfo.Flags.HEADSHOT)
			TimeControl.hitstop(data.hitstop_headshot if head else data.hitstop_kill, data.hitstop_time_scale)
			_rumble(data.rumble_kill, Rumble.Rank.HIT)
		_:
			_rumble(data.rumble_hit, Rumble.Rank.HIT)


## `r`: weak motor, strong motor, seconds.
func _rumble(r: Vector3, rank: Rumble.Rank = Rumble.Rank.GEAR) -> void:
	Rumble.pulse(r, rank)


# ------------------------------------------------------------------ fuel (docs/design.md §4.18)

## Fuel leaving now is lit: the igniter is open, or held in with LT.
func fuel_lit() -> bool:
	return not igniter_shut or aim_held


func _update_hose(delta: float, s: Slot) -> void:
	if _hose == null:
		_hose = FuelHose.new()
		_hose.name = "FuelHose"
		add_child(_hose)
		FuelFire.get_for(self).fx.warm()
	var knife: float = _player.melee.gun_away() if _player.melee else 0.0
	var ready_now: bool = not stowed and not is_switching() and not is_reloading() and s.rig.visible and knife < 0.5
	_hose.update(delta, s.rig, data, ready_now and trigger_held and _since_shot < data.fire_interval * 2.5,
			fuel_lit() and ready_now, ready_now and mechanism.loaded() > 0, mechanism.overdrive_rounds > 0)


# ------------------------------------------------------------------ plasma (docs/design.md §4.9)

## 0..1 how far past full toward an overload.
func plasma_strain() -> float:
	if not plasma_charging or data.plasma == null:
		return 0.0
	return clampf((plasma_held - data.plasma.full_charge_time) / maxf(data.plasma.overload_time, 0.1), 0.0, 1.0)


## Recovering from an overload (can't charge).
func plasma_locked() -> bool:
	return _plasma_lock > 0.0


## 0..1 charge built at the emitter right now.
func plasma_charge() -> float:
	if mechanism.has_charged_cell():
		return 1.0
	return data.plasma.charge_fraction(plasma_held) if data.plasma and plasma_charging else 0.0


## The trigger for a plasma gun: holding it charges; letting go returns a
## pull for the mechanism if the charge is enough (else it fizzles). Held
## past full for `overload_time`, the field fails.
func _plasma_trigger(delta: float, held_now: bool, pull_now: bool, blocked: bool) -> bool:
	if mechanism.has_charged_cell():
		# The field is stable even at rest. No hold timer, overload or repeat fire.
		return pull_now and not blocked
	var pd: PlasmaData = data.plasma
	if _plasma_lock > 0.0:
		_plasma_lock -= delta
		held_now = false
	if not held_now:
		_plasma_need_release = false
	var can: bool = mechanism.state == GunMechanism.State.READY and mechanism.loaded() > 0 and not blocked
	if plasma_charging:
		if not can:
			_plasma_fizzle()
			return false
		if held_now:
			plasma_held += delta
			if plasma_held >= pd.full_charge_time + pd.overload_time:
				_plasma_overload()
			return false
		plasma_charging = false
		var c: float = pd.charge_fraction(plasma_held)
		plasma_held = 0.0
		_stop_plasma_voice()
		if c < pd.min_charge:
			_plasma_fizzle()
			return false
		plasma_shot_charge = c
		return true
	if mechanism.loaded() == 0 or mechanism.state == GunMechanism.State.RELOADING:
		return pull_now  # empty: the click, the auto-reload; reloading: a pull still interrupts
	if held_now and can and not _plasma_need_release:
		plasma_charging = true
		plasma_held = 0.0
		_plasma_full_sound = 0.0
		_stop_plasma_voice()
		_plasma_voice = Sfx.play_ui(Sfx.weapon_bank(data, &"charge"), -3.0, 0.0)
	return false


func _stop_plasma_voice() -> void:
	if _plasma_voice and _plasma_voice.playing and _plasma_voice.stream in Sfx.bank(Sfx.weapon_bank(data, &"charge")):
		_plasma_voice.stop()
	_plasma_voice = null


## Let go too early, or interrupted: the field collapses with a pop.
func _plasma_fizzle() -> void:
	plasma_charging = false
	plasma_held = 0.0
	_stop_plasma_voice()
	_play(&"fizzle", -4.0)
	var s: Slot = slots[current]
	Fx._emit(&"sparks", s.rig.global_transform * data.muzzle_point, s.rig.global_basis.x, Color(1.0, 0.5, 0.15, 1.0), 8, 0.6)


## Held too long at full: the field fails in your hands.
func _plasma_overload() -> void:
	var pd: PlasmaData = data.plasma
	plasma_charging = false
	plasma_held = 0.0
	_plasma_lock = pd.overload_lockout
	_plasma_need_release = true
	_stop_plasma_voice()
	_play(&"overload", 0.0)
	var s: Slot = slots[current]
	var at: Vector3 = s.rig.global_transform * data.muzzle_point
	Fx._emit(&"sparks", at, s.rig.global_basis.x, Color(1.0, 0.55, 0.2, 1.0), 30, 2.0)
	Fx.vent_steam(at, s.rig.global_basis.y, 1.0)
	motion.jolt(Vector3(0.0, 0.01, 0.02), Vector3(-6.0, 3.0, 10.0))
	_rumble(Vector3(0.8, 1.0, 0.3), Rumble.Rank.HURT)


func _update_plasma(delta: float, s: Slot) -> void:
	var pd: PlasmaData = data.plasma
	if s.plasma_fx == null:
		s.plasma_fx = PlasmaCharge.new()
		s.plasma_fx.name = "PlasmaCharge"
		s.plasma_fx.data = pd
		s.rig.add_child(s.plasma_fx)
		s.plasma_fx.position = data.muzzle_point
	var c: float = plasma_charge()
	var strain: float = plasma_strain()
	s.plasma_fx.set_state(c, strain, delta)
	_plasma_flash = maxf(0.0, _plasma_flash - delta * 4.0)
	# The coils and vents glow with the charge, white-hot near full, and flare on the shot.
	var col: Color = pd.hot_color.lerp(pd.core_color, clampf(c * 1.2, 0.0, 1.0)).lerp(Color(1, 1, 1), strain * 0.5)
	var energy: float = 0.3 + 7.0 * c * (0.9 + 0.2 * randf()) + 9.0 * _plasma_flash + 4.0 * strain
	if _plasma_lock > 0.0:
		energy = 0.6 + 0.6 * sin(_plasma_lock * 40.0)
	s.rig.set_glow(col, energy)
	s.rig.set_meter(c, delta)
	if not plasma_charging:
		return
	# The gun trembles in the hands as the field strains to hold it: a fresh
	# small offset every frame (bounded; it never builds up), about the grip.
	var k: float = c * c + strain
	var e: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * deg_to_rad(pd.tremble_rot) * k
	var piv: Vector3 = data.grip_pivot
	s.rig.transform = s.rig.transform * Transform3D(Basis(), piv) * Transform3D(Basis.from_euler(e), Vector3.ZERO) \
			* Transform3D(Basis(), -piv)
	s.rig.transform.origin += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * pd.tremble_pos * k
	_plasma_rumble -= delta
	if _plasma_rumble <= 0.0:
		_plasma_rumble = 0.1
		_rumble(Vector3(pd.rumble_charge.x * c, pd.rumble_charge.y * c * c + 0.35 * strain, 0.13))
	if c >= 1.0:
		_plasma_full_sound -= delta
		if _plasma_full_sound <= 0.0:
			_plasma_full_sound = 0.85
			_play(&"full", -4.0 + 4.0 * strain)


# ------------------------------------------------------------------ lever action

## The lever will be thrown `wait` seconds from now.
func _start_lever(wait: float) -> void:
	_lever_wait = wait
	lever_t = -1.0
	_lever_beats = 0
	_pump_back_heard = false
	_pump_forward_heard = false


## Put away mid-stroke: the hands finish it (no sounds, no case).
func _finish_lever() -> void:
	roll_call.clear()
	_sweep_turn = Quaternion.IDENTITY
	if lever_t >= 0.0 or _lever_wait >= 0.0:
		hammer_down = false
	_lever_wait = -1.0
	lever_t = -1.0


## 0..1 how far the lever is down at stroke progress `t` (0..1): thrown fast,
## a short dwell at the bottom, back up harder and home with a snap.
static func lever_open(t: float) -> float:
	if t < 0.0 or t >= 1.0:
		return 0.0
	if t < 0.38:
		var k: float = t / 0.38
		return 1.0 - (1.0 - k) * (1.0 - k)
	if t < 0.5:
		return 1.0
	var c: float = (t - 0.5) / 0.5
	return 1.0 - c * c


func _turn_rifle(model: ViewmodelRig, turn: Quaternion) -> void:
	var pivot: Vector3 = model.transform * data.grip_pivot
	var basis := Basis(turn)
	model.transform = Transform3D(basis, pivot - basis * pivot) * model.transform


func _update_lever(delta: float, s: Slot) -> void:
	if roll_call.firing or not _sweep_turn.is_equal_approx(Quaternion.IDENTITY):
		# Swing to the next mark on the return stroke, or settle back on the sights.
		var goal := Quaternion.IDENTITY
		if roll_call.firing:
			var local: Vector3 = _player.camera().to_local(roll_call.marks[0].point)
			goal = Quaternion(Vector3.FORWARD, local.normalized())
		_sweep_turn = _sweep_start.slerp(goal, smoothstep(0.0, 1.0, lever_t))
		if lever_t < 0.0 and _lever_wait < 0.0:
			_sweep_turn = goal
			_sweep_start = goal
		_turn_rifle(s.rig, _sweep_turn)
	if _lever_wait >= 0.0:
		_lever_wait -= delta
		if _lever_wait < 0.0:
			lever_t = 0.0
	if lever_t >= 0.0:
		lever_t += delta * mechanism.cycle_rate() / maxf(data.lever_time / handling(), 0.05)
		# Bottom of the stroke: the case flies, the hammer is cocked, clunk.
		if _lever_beats == 0 and lever_t >= 0.36:
			_lever_beats = 1
			hammer_down = false
			_play(&"lever_open")
			_rumble(data.rumble_lever_open)
			motion.jolt(Vector3(0.0, -0.012, 0.01), Vector3(-2.0, 0.0, -4.0))
			var gun: Transform3D = s.rig.global_transform
			var vel: Vector3 = gun.basis * data.ejection_velocity + _player.velocity
			Fx.eject_shell(gun * data.ejection_point, vel, gun.basis)
		# Home: the bolt locks up, the heavy clunk.
		if _lever_beats == 1 and lever_t >= 0.97:
			_lever_beats = 2
			_play(&"lever_close")
			_rumble(data.rumble_lever_close)
			motion.jolt(Vector3(0.0, 0.01, -0.006), Vector3(3.0, 0.0, 5.0))
		if lever_t >= 1.0:
			lever_t = -1.0
	var open: float = lever_open(lever_t)
	s.rig.set_lever(open * data.lever_open_deg, data.lever_hinge)
	# The firing hand rides the lever (most of its swing; the wrist bends).
	s.rig.set_hand_bend(deg_to_rad(open * data.lever_open_deg * data.lever_hand_follow), data.lever_hinge)
	s.rig.set_bolt(open * data.bolt_travel)
	var cock: float = 0.0 if not hammer_down else 1.0
	if lever_t >= 0.0 and _lever_beats == 0:
		cock = 1.0 - clampf(open * 1.6, 0.0, 1.0)
	s.rig.set_hammer(cock * data.hammer_fall_deg, data.hammer_hinge)
	# The gun cants as the lever is thrown (about the grip).
	if open > 0.0:
		var e: Vector3 = data.lever_cant_deg * (PI / 180.0) * open
		var piv: Vector3 = data.grip_pivot
		var tilt: Transform3D = Transform3D(Basis(), piv) * Transform3D(Basis.from_euler(e), Vector3.ZERO) * Transform3D(Basis(), -piv)
		s.rig.transform = s.rig.transform * tilt
		s.rig.transform.origin += data.lever_cant_offset * open
	# Loading through the gate: the round slides in.
	s.rig.set_load_round(mechanism.round_progress() * 1.25, data.load_round_from)


# ------------------------------------------------------------------ pump action

## 0..1 how far the gun is raised at stroke progress `t` (0..1): it comes up
## fast after the shot, stays up while the pump is worked, and settles back.
static func pump_raise(t: float) -> float:
	if t < 0.0 or t >= 1.0:
		return 0.0
	if t < 0.24:
		var k: float = t / 0.24
		return 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k)
	if t < 0.68:
		return 1.0
	return 1.0 - smoothstep(0.68, 1.0, t)


## 0..1 how far the fore-end is racked back at stroke progress `t`: yanked
## back hard, a beat at the rear, slammed home (WeaponData.pump_beats).
static func pump_back(t: float, beats: Vector4) -> float:
	if t < beats.x or t >= beats.w:
		return 0.0
	if t < beats.y:
		var k: float = (t - beats.x) / (beats.y - beats.x)
		return 1.0 - (1.0 - k) * (1.0 - k)
	if t < beats.z:
		return 1.0
	var c: float = (t - beats.z) / (beats.w - beats.z)
	return 1.0 - c * c


func _update_pump(delta: float, s: Slot) -> void:
	if _lever_wait >= 0.0:
		_lever_wait -= delta
		if _lever_wait < 0.0:
			lever_t = 0.0
	if lever_t >= 0.0:
		lever_t += delta / maxf(data.pump_time / handling(), 0.05)
		if not _pump_back_heard and lever_t >= data.pump_back_sound_t:
			_pump_back_heard = true
			_play(&"pump_back")
		if not _pump_forward_heard and lever_t >= data.pump_forward_sound_t:
			_pump_forward_heard = true
			_play(&"pump_forward")
		# Rear of the stroke: the hull flies out, the action unlocks with a rasp.
		if _lever_beats == 0 and lever_t >= data.pump_beats.y - 0.01:
			_lever_beats = 1
			hammer_down = false
			_rumble(data.rumble_pump_back)
			motion.jolt(Vector3(0.0, -0.006, 0.012) * data.pump_jolt, Vector3(-1.5, 0.0, -3.0) * data.pump_jolt)
			var gun: Transform3D = s.rig.global_transform
			var vel: Vector3 = gun.basis * data.ejection_velocity + _player.velocity
			var spent: AmmoData = active_slot().ammo(mechanism.fired_ammo)
			Fx.eject_shell(gun * data.ejection_point, vel, gun.basis, spent.hull() if spent else data.hull_color)
		# Home: the fore-end slams forward and locks, the big chunk-chunk.
		if _lever_beats == 1 and lever_t >= data.pump_beats.w - 0.02:
			_lever_beats = 2
			_rumble(data.rumble_pump_forward)
			motion.jolt(Vector3(0.0, 0.012, -0.01) * data.pump_jolt, Vector3(4.0, 0.0, 6.0) * data.pump_jolt)
		if lever_t >= 1.0:
			lever_t = -1.0
	var back: float = pump_back(lever_t, data.pump_beats)
	s.rig.set_pump(back * data.pump_travel)
	s.rig.set_bolt(back * data.bolt_travel)
	var up: float = pump_raise(lever_t)
	if up > 0.0:
		var e: Vector3 = data.pump_raise_deg * (PI / 180.0) * up
		var piv: Vector3 = data.grip_pivot
		var tilt: Transform3D = Transform3D(Basis(), piv) * Transform3D(Basis.from_euler(e), Vector3.ZERO) * Transform3D(Basis(), -piv)
		s.rig.transform = s.rig.transform * tilt
		s.rig.transform.origin += data.pump_raise_offset * up
	s.rig.set_load_round(mechanism.round_progress() * 1.25, data.load_round_from)


# ------------------------------------------------------------------ grenade launchers

## Launches a grenade from the muzzle (Grenades). Aimed with a fire-control
## solution: on the arc through the lased point, fuzed to burst past it.
## Otherwise toward what the view is on, and gravity takes it from there.
func _launch(r: WeaponData, muzzle: Vector3, forward: Vector3) -> void:
	var g: GrenadeData = r.grenade
	var cam: Camera3D = _player.camera()
	var eye: Vector3 = cam.global_position
	var from: Vector3 = _launch_origin(eye, muzzle)
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	var dir: Vector3
	var fuze_at: float = -1.0
	if fcs_locked and fcs_point.is_finite() and not fcs_too_close:
		var target: Vector3 = fcs_point
		if not fcs_on_body:
			target += Vector3.UP * g.airburst_clearance
		dir = g.solve_launch(from, target, gravity)
		fuze_at = from.distance_to(target) + g.airburst_offset
	else:
		dir = (_view_point(eye, forward, 400.0) - from).normalized()
	dir = Ballistics.random_in_cone(dir, spread, _rng)
	Grenades.launch(g, r, from, dir * g.muzzle_velocity, _player, fuze_at)


## Where a round leaves: the muzzle, or short of it if the muzzle is through a wall.
func _launch_origin(eye: Vector3, muzzle: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, muzzle, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
	var res: Dictionary = space.intersect_ray(q)
	if res.is_empty():
		return muzzle
	var hit: Vector3 = res["position"]
	return hit - (muzzle - eye).normalized() * 0.08


## The first thing along the view (or `reach` metres out).
func _view_point(eye: Vector3, forward: Vector3, reach: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye + forward * reach, Ballistics.BULLET_MASK)
	var res: Dictionary = space.intersect_ray(q)
	return eye + forward * reach if res.is_empty() else res["position"]


## Aimed: lase the point under the sight. At the hip: where a round would land.
func _update_fire_control(delta: float) -> void:
	var g: GrenadeData = data.grenade
	var cam: Camera3D = _player.camera()
	if cam == null or not cam.is_inside_tree():
		return
	var eye: Vector3 = cam.global_position
	var aimed: bool = ads_visual() > 0.85 and not stowed and not is_switching() and not is_reloading()
	if aimed:
		_fcs_time += delta
		var space: PhysicsDirectSpaceState3D = cam.get_world_3d().direct_space_state
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye + aim_forward() * g.fcs_max_range,
				Ballistics.BULLET_MASK)
		var res: Dictionary = space.intersect_ray(q)
		if res.is_empty():
			fcs_point = Vector3.INF
			fcs_range = -1.0
			fcs_locked = false
		else:
			fcs_point = res["position"]
			fcs_range = eye.distance_to(fcs_point)
			fcs_on_body = res["collider"] is HitboxPart
			fcs_too_close = fcs_range < g.arming_distance
			fcs_locked = _fcs_time >= g.fcs_lock_time
		impact_point = Vector3.INF
		return
	_fcs_time = 0.0
	fcs_locked = false
	fcs_range = -1.0
	fcs_point = Vector3.INF
	# The hip marker: every other tick is plenty.
	_impact_tick += 1
	if _impact_tick % 2 == 0:
		_predict_impact(g, eye)


## Steps a round fired now (no spread) until it hits something, ~2 s at most.
func _predict_impact(g: GrenadeData, eye: Vector3) -> void:
	impact_point = Vector3.INF
	if stowed or is_switching() or not active_slot().rig.visible:
		return
	var muzzle: Vector3 = rig().global_transform * data.muzzle_point
	var p: Vector3 = _launch_origin(eye, muzzle)
	var v: Vector3 = (_view_point(eye, aim_forward(), 400.0) - p).normalized() * g.muzzle_velocity
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var dt: float = 1.0 / 15.0
	var path: float = 0.0
	for i: int in 30:
		v = g.step_velocity(v, dt, gravity)
		var np: Vector3 = p + v * dt
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p, np, Ballistics.BULLET_MASK)
		var res: Dictionary = space.intersect_ray(q)
		if not res.is_empty():
			var hit: Vector3 = res["position"]
			impact_point = hit
			impact_path = path + p.distance_to(hit)
			return
		path += p.distance_to(np)
		p = np


## The cylinder turns toward its next chamber, swings out while reloading,
## and shows a case head in every chamber that holds one.
func _update_cylinder(delta: float, s: Slot) -> void:
	var step: float = 360.0 / float(data.cylinder_chambers)
	s.cyl_angle = move_toward(s.cyl_angle, s.cyl_target, step / maxf(data.cylinder_index_time, 0.01) * delta)
	var open: float = crane_open() if data.speedloader else mechanism.open_amount()
	# Cut short, the crane falls shut instead of being shut.
	s.crane = open if is_reloading() else maxf(open, s.crane - delta / ViewmodelMotion.FEEL.shut_time)
	var swing: float = s.crane * data.crane_swing_deg
	s.rig.set_cylinder(-s.cyl_angle, swing, data.cylinder_axis, data.crane_hinge)
	for k: int in data.cylinder_chambers:
		s.rig.set_round_visible(k, s.chambers[k] != CHAMBER_EMPTY)
	if not data.speedloader:
		return
	s.motion.reload_turn = reload_turn()
	var t: float = mechanism.reload_progress()
	var come: float = data.reload_load_turn.y - 0.06
	var shown: bool = is_reloading() and t >= come and t < data.mag_in_point
	var k_in: float = smoothstep(come, data.mag_in_point, t)
	s.rig.set_speedloader(shown, data.speedloader_from * (1.0 - k_in * k_in * (3.0 - 2.0 * k_in)))
	if open > 0.5:
		_crane_closed_sound = false
	elif not _crane_closed_sound and is_reloading():
		_crane_closed_sound = true
		_play(&"slide_release")
		s.motion.jolt(Vector3(0, -0.004, 0.006), Vector3(-6, 0, -4))
		_rumble(Vector3(0.35, 0.45, 0.08))


func _cylinder_fired() -> void:
	var s: Slot = active_slot()
	s.chambers[s.bore] = CHAMBER_SPENT
	s.bore = (s.bore + 1) % data.cylinder_chambers
	s.cyl_target += 360.0 / float(data.cylinder_chambers)


## Speedloader reloads: 0..1 how far the cylinder is swung out. Out by 80 %
## of the way to the ejector stroke, snapped shut just after the rounds go in.
func crane_open() -> float:
	if not is_reloading():
		return 0.0
	var t: float = mechanism.reload_progress()
	var open_end: float = data.mag_out_point * 0.8
	var close_start: float = data.mag_in_point + 0.06
	if t < open_end:
		return smoothstep(0.0, open_end, t)
	if t < close_start:
		return 1.0
	return 1.0 - smoothstep(close_start, close_start + 0.05, t)


## Speedloader reloads: 0 = the eject pose (muzzle up), 1 = the load pose (muzzle down).
func reload_turn() -> float:
	if not is_reloading():
		return 0.0
	return smoothstep(data.reload_load_turn.x, data.reload_load_turn.y, mechanism.reload_progress())


## The speedloader is in: a live round in as many chambers as the gun holds
## now, from the one on the bore.
func _cylinder_speedloaded() -> void:
	var s: Slot = active_slot()
	var n: int = data.cylinder_chambers
	var live: int = mini(mechanism.loaded(), n)
	for i: int in n:
		s.chambers[(s.bore + i) % n] = CHAMBER_LIVE if i < live else CHAMBER_EMPTY


## The cylinder is out: the spent cases fall from it (a speedloader reload
## throws every case, live ones too: they go back in the pouch, the mechanism
## counts them back into the reserve).
func _cylinder_cases_out() -> void:
	var s: Slot = active_slot()
	var gun: Transform3D = rig().model_transform()
	var swing: Basis = Basis(Vector3.RIGHT, deg_to_rad(data.crane_swing_deg))
	var rear: Vector3 = data.crane_hinge + swing * (data.cylinder_axis + Vector3(0.06, 0.0, 0.0) - data.crane_hinge)
	for k: int in data.cylinder_chambers:
		if s.chambers[k] != CHAMBER_SPENT and not (data.speedloader and s.chambers[k] == CHAMBER_LIVE):
			continue
		var was_live: bool = s.chambers[k] == CHAMBER_LIVE
		s.chambers[k] = CHAMBER_EMPTY
		if was_live:
			continue
		var at: Vector3 = gun * (rear + Vector3(0.0, _rng.randf_range(-0.03, 0.03), _rng.randf_range(-0.03, 0.03)))
		var vel: Vector3 = gun.basis * Vector3(_rng.randf_range(-1.6, -0.8), _rng.randf_range(-1.2, -0.4), _rng.randf_range(0.2, 0.9))
		Fx.eject_shell(at, vel + _player.velocity, gun.basis, Color(0.6, 0.6, 0.58))


## A round goes into the first empty chamber after the bore (firing order).
func _cylinder_round_in() -> void:
	var s: Slot = active_slot()
	var n: int = data.cylinder_chambers
	for i: int in n:
		var k: int = (s.bore + i) % n
		if s.chambers[k] == CHAMBER_EMPTY:
			s.chambers[k] = CHAMBER_LIVE
			return


## Closed: the spring turns the next live chamber onto the bore.
func _cylinder_closed() -> void:
	var s: Slot = active_slot()
	var n: int = data.cylinder_chambers
	if s.chambers[s.bore] == CHAMBER_LIVE:
		return
	for i: int in range(1, n):
		var k: int = (s.bore + i) % n
		if s.chambers[k] == CHAMBER_LIVE:
			s.bore = k
			s.cyl_target += 360.0 / float(n) * float(i)
			return


## Chambers holding a live round (tests).
func live_chambers() -> int:
	var n: int = 0
	for c: int in active_slot().chambers:
		if c == CHAMBER_LIVE:
			n += 1
	return n
