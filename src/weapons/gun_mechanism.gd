class_name GunMechanism
extends RefCounted
## The gun as a machine: magazine, chamber, trigger, reload. No visuals or
## input, so it can be tested on its own. The weapon controller feeds it
## inputs each frame and reacts to the events it returns.
##
## Closed bolt: a round sits in the chamber separately from the magazine, so
## a tactical reload gives 20 + 1. When the last round fires the slide locks
## back and the next reload is the longer empty one (with a slide release).
## Ammo only changes when the new magazine seats, so a reload cancelled
## before that loses nothing.
##
## Open bolt (MG42, `closed_bolt = false`): the bolt waits back and strips the
## next round from the belt as it fires, so there is never a "+1" and every
## reload is the same length. With `recock_when_empty` (the MP40, which has no
## hold-open) a gun run dry has its bolt home on the empty chamber: the empty
## reload is the longer one and ends by cocking it (EV_SLIDE_RELEASE). Internally the round the bolt will strip next
## counts as `chambered`, so `loaded()` is simply the rounds left on the belt.
##
## Railguns (`WeaponData.charge_time > 0`): a capacitor bank recharges after
## every shot. `last_power` is the energy fraction the last shot got
## (`WeaponData.charge_power`). Every shot heats the rails in proportion to
## its energy; at full heat the gun vents for `vent_time` and can't fire
## (reloading still works). Heat bleeds off once the gun has rested.
## Shell types (guns with `WeaponData.ammo_types`): the
## chamber and the magazine each remember which load they hold. A reload
## seats a magazine of `load_ammo`. A swap (`request_swap()`, or reload while
## another load is selected) is a magazine change followed by racking the
## bolt, which throws the old chambered shell out (EV_EJECT_CHAMBERED) and
## chambers one of the new load: the empty-reload length.
##
## One round at a time (`WeaponData.round_load_time`, the M32's cylinder):
## the reload opens the gun (EV_MAG_OUT: the spent cases fall out), loads a
## round every `round_load_time` (EV_ROUND_IN, ammo committed each time) until
## it's full, then closes (EV_SLIDE_RELEASE). A trigger pull with a round in
## closes it early and the shot goes once it's shut; a cancel (sprint, switch)
## stops it with whatever went in. With shell types (the Mossberg 500), a swap
## opens the same way, tips every old round out (EV_TUBE_EMPTIED), then loads
## the new ones; a trigger pull before they're out drops the swap.
##
## Cyclic rate is exact: time left over after a cycle carries into the next
## shot, so 0.05 s (1,200 rpm) fires every third 60 Hz physics tick instead of
## drifting to every fourth.

enum State { DRAWING, READY, CYCLING, RELOADING }

const EV_FIRE: StringName = &"fire"
const EV_UNDER_FIRE: StringName = &"under_fire"
const EV_UNDER_READY: StringName = &"under_ready"
const EV_DRY_FIRE: StringName = &"dry_fire"
const EV_ACTIVE_RELOAD: StringName = &"active_reload"
const EV_RELOAD_START: StringName = &"reload_start"
const EV_MAG_OUT: StringName = &"mag_out"
const EV_TUBE_EMPTIED: StringName = &"tube_emptied"
const EV_MAG_IN: StringName = &"mag_in"
const EV_SLIDE_RELEASE: StringName = &"slide_release"
const EV_RELOAD_DONE: StringName = &"reload_done"
const EV_RELOAD_CANCEL: StringName = &"reload_cancel"
const EV_LAST_ROUND: StringName = &"last_round"
## Railguns: the capacitor is full again / the rails overheated / venting finished.
const EV_CHARGED: StringName = &"charged"
const EV_OVERHEAT: StringName = &"overheat"
const EV_VENT_DONE: StringName = &"vent_done"
## A swap racked a live shell out of the chamber (eject it, of `ejected_ammo`).
const EV_EJECT_CHAMBERED: StringName = &"eject_chambered"
## A single-round reload put one round in.
const EV_ROUND_IN: StringName = &"round_in"

## Single-round reload: opening the gun, loading rounds, closing it.
enum LoadPhase { OPENING, LOADING, CLOSING }

## Fraction of an empty reload where the slide closes.
const SLIDE_RELEASE_POINT: float = 0.86
## A reload press while the gun is busy (cycling, mid-burst) still counts this long.
const RELOAD_BUFFER: float = 0.3

enum Timing { WAITING, FAST, PERFECT, MISSED }
const ACTIVE: ActiveReloadConfig = preload("res://data/input/active_reload.tres")

var timing: Timing = Timing.WAITING
var stall_left: float = 0.0
## A powered feed can top up this slot, but can't extend its original bonus.
var overdrive_rounds: int = 0
var support_free: bool = true
var last_shot_rounds: int = 1
## A special bow head spends several shafts on one projectile.
var arrow_cost: int = 1
var last_shot_overdrive: bool = false
var followup_shot_id: int = -1
var followup_ready: bool = false

var data: WeaponData
var state: State = State.DRAWING
var magazine: int = 0
var chambered: bool = false
var reserve: int = 0
## True while the current reload started from an empty gun (or is a swap).
var empty_reload: bool = false
## Railguns: rail heat 0..1, forced vent in progress, energy fraction of the last shot.
var heat: float = 0.0
var venting: bool = false
var last_power: float = 1.0
## True while the current reload is a swap to another load.
var swapping: bool = false
## Load (index into WeaponData.ammo_types) in the chamber, in the magazine,
## and the one the next magazine will hold.
var chamber_ammo: int = 0
var mag_ammo: int = 0
var load_ammo: int = 0
## Load of the round the last EV_FIRE fired, and of the shell the last swap racked out.
var fired_ammo: int = 0
var ejected_ammo: int = 0
## Rounds the last EV_TUBE_EMPTIED tipped out.
var tipped_out: int = 0
## Set by the weapon from the body (docs/design.md §3.6): reloads and draws
## run this many times faster (reload speed × proficiency, handling).
var reload_rate: float = 1.0
var draw_rate: float = 1.0
## Single-round reload: where it is, and rounds put in so far this reload.
var load_phase: LoadPhase = LoadPhase.OPENING
var rounds_loaded: int = 0

## Both clocks belong to this slot, including while it is off screen.
var under_selected: bool = false
var under_reload: float = 0.0
var under_cant: float = 0.0
var recovery_left: float = 0.0
var recovery_duration: float = 0.0
var recovery_kick: float = 1.0
var under_control: float = 1.0
var _state_time: float = 0.0
var _buffered: float = -1.0
## Overshoot from the last completed cycle (only used by a shot on the same tick).
var _carry: float = 0.0
var _reload_buffered: float = -1.0
var _swap_wanted: bool = false
var _mag_out_done: bool = false
var _mag_in_done: bool = false
var _slide_done: bool = false
var _since_shot: float = 999.0
var _vent_left: float = 0.0
var _charged_sent: bool = true
var _phase_time: float = 0.0
var _single_need: int = 0
var _fire_after_close: bool = false


func _init(p_data: WeaponData) -> void:
	data = p_data
	magazine = data.magazine_size if data.closed_bolt else data.magazine_size - 1
	chambered = true
	reserve = data.reserve_ammo
	_enter(State.DRAWING)


## Starts the draw (weapon switched to). A reload in progress is abandoned.
func draw() -> void:
	_buffered = -1.0
	_enter(State.DRAWING)


## The gun is being put away: drop any buffered trigger pull and reload.
func holster() -> Array[StringName]:
	under_selected = false
	under_cant = 0.0
	var events: Array[StringName] = []
	_buffered = -1.0
	if state == State.RELOADING:
		_cancel_reload(events)
	return events


## The last powered round gets its entire lever stroke, even on an empty tube.
func cycle_rate() -> float:
	return data.overdrive_cycle_rate if last_shot_overdrive else 1.0


func has_charged_cell() -> bool:
	return data.overdrive_plasma_shots > 0 and overdrive_rounds > 0


## Most rounds the gun holds: the magazine (or tube, or cylinder), plus one
## in the chamber for a closed bolt.
func capacity() -> int:
	if has_charged_cell():
		return data.overdrive_plasma_shots
	return data.magazine_size + (1 if data.closed_bolt else 0)


## Rounds the player can fire before reloading.
func loaded() -> int:
	return magazine + (1 if chambered else 0)


## A partial powered feed keeps the current ammo type and never cancels
## a cycle, swaps the selected shell or competes with a manual reload.
func feed_from_reserve(rounds: int) -> int:
	# Precharged cells cannot mix with ordinary rounds from passive feeds.
	if state == State.RELOADING or rounds <= 0 or has_charged_cell():
		return 0
	var count: int = feed(rounds if data.infinite_reserve else mini(rounds, reserve))
	if not data.infinite_reserve:
		reserve -= count
	return count


## A powered feed or a returning arrow. The next round counts toward capacity.
func feed(rounds: int) -> int:
	var count: int = mini(rounds, capacity() - loaded())
	if count <= 0:
		return 0
	magazine += count
	if not chambered:
		chambered = true
		chamber_ammo = mag_ammo
		magazine -= 1
	return count


func reload_duration() -> float:
	if data.loads_singly():
		var rounds: int = maxi(_single_need, 1)
		return (data.reload_open_time + data.round_load_time * rounds + data.reload_close_time) / maxf(reload_rate, 0.05)
	var t: float = data.reload_empty_time if empty_reload else data.reload_tactical_time
	return t / maxf(reload_rate, 0.05)


## Half widths in normalized progress, centred on the halfway mark.
func perfect_window() -> float:
	return _half_window(ACTIVE.perfect_max_fraction, ACTIVE.perfect_seconds)


func fast_window() -> float:
	return _half_window(ACTIVE.fast_max_fraction, ACTIVE.fast_seconds)


func _half_window(max_fraction: float, seconds: float) -> float:
	return 0.5 * data.active_window_scale * minf(max_fraction, seconds / maxf(reload_duration(), 0.01))


func _attempt_reload(events: Array[StringName]) -> void:
	var distance: float = absf(reload_progress() - 0.5)
	if distance <= perfect_window():
		timing = Timing.PERFECT
	elif distance <= fast_window():
		timing = Timing.FAST
	else:
		timing = Timing.MISSED
		stall_left = clampf(reload_duration() * ACTIVE.stall_fraction, ACTIVE.stall_limits.x, ACTIVE.stall_limits.y)
	events.append(EV_ACTIVE_RELOAD)


## The magazine, the round in the chamber and the reserve go over to another
## build of the same gun (WeaponData.variant).
func take_over(from: GunMechanism) -> void:
	magazine = mini(from.magazine, data.magazine_size)
	chambered = from.chambered
	reserve = from.reserve
	overdrive_rounds = mini(from.overdrive_rounds, loaded())
	from.clear_overdrive()


func clear_overdrive() -> void:
	overdrive_rounds = 0
	followup_ready = false
	followup_shot_id = -1


## 0..1 progress through the current reload (0 when not reloading).
func reload_progress() -> float:
	if state != State.RELOADING:
		return 0.0
	if data.loads_singly():
		var open_t: float = data.reload_open_time
		var load_t: float = data.round_load_time
		var close_t: float = data.reload_close_time
		var total: float = open_t + load_t * maxi(_single_need, 1) + close_t
		var done: float = _phase_time
		match load_phase:
			LoadPhase.LOADING:
				done = open_t + load_t * rounds_loaded + _phase_time
			LoadPhase.CLOSING:
				total = open_t + load_t * rounds_loaded + close_t
				done = total - close_t + _phase_time
		return clampf(done / maxf(total, 0.01), 0.0, 1.0)
	return clampf(_state_time / reload_duration(), 0.0, 1.0)


## Single-round reload: 0..1 through putting the current round in (-1 when
## not loading one).
func round_progress() -> float:
	if state != State.RELOADING or not data.loads_singly() or load_phase != LoadPhase.LOADING:
		return -1.0
	return clampf(_phase_time / maxf(data.round_load_time, 0.01), 0.0, 1.0)


## Single-round reload: 0..1 how far the gun is open (the cylinder swung out).
func open_amount() -> float:
	if state != State.RELOADING or not data.loads_singly():
		return 0.0
	match load_phase:
		LoadPhase.OPENING:
			var k: float = clampf(_phase_time / maxf(data.reload_open_time, 0.01), 0.0, 1.0)
			return k * k * (3.0 - 2.0 * k)
		LoadPhase.CLOSING:
			var k: float = clampf(_phase_time / maxf(data.reload_close_time * 0.6, 0.01), 0.0, 1.0)
			return 1.0 - k * k * (3.0 - 2.0 * k)
	return 1.0


func state_time() -> float:
	return _state_time


## Railguns: 0..1 how full the capacitor is (1 for other guns).
func charge() -> float:
	return data.charge_fraction(_since_shot)


## Seconds since the last shot.
func since_shot() -> float:
	return _since_shot


## 0..1 through the forced vent (0 when not venting).
func vent_progress() -> float:
	if not venting:
		return 0.0
	return clampf(1.0 - _vent_left / maxf(data.vent_time, 0.01), 0.0, 1.0)


func toggle_underbarrel() -> bool:
	if not data.underbarrel or under_reload > 0.0 or state == State.RELOADING:
		return false
	under_selected = not under_selected
	_buffered = -1.0
	return true


func _advance_underbarrel(delta: float, events: Array[StringName]) -> void:
	if not data.underbarrel:
		return
	if under_reload > 0.0:
		under_reload = maxf(under_reload - delta, 0.0)
		if under_reload == 0.0:
			events.append(EV_UNDER_READY)
	recovery_left = maxf(recovery_left - delta, 0.0)
	# Hold the cant through the initial kick, roll back while coming down.
	if recovery_left > 0.0:
		under_cant = smoothstep(0.12, 0.78, recovery_left / recovery_duration)
	else:
		under_cant = move_toward(under_cant, 1.0 if under_selected else 0.0, delta / data.cant_time)


func _fire_underbarrel(events: Array[StringName]) -> void:
	under_selected = false
	recovery_kick = clampf(under_control, 0.50, 1.35)
	recovery_duration = data.underbarrel.fire_interval * sqrt(recovery_kick)
	recovery_left = recovery_duration
	under_reload = maxf(data.underbarrel.reload_empty_time, recovery_duration)
	_buffered = -1.0
	_carry = 0.0
	events.append(EV_UNDER_FIRE)


## The animation and fire gate use the same clock, even during hit-stop.
func under_lift() -> float:
	if recovery_left <= 0.0:
		return 0.0
	var t: float = 1.0 - recovery_left / recovery_duration
	return recovery_kick * sin(minf(t / 0.18, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.24, 1.0, t))


## Holstered guns finish their background cycles silently.
func idle(delta: float) -> void:
	if stall_left > 0.0:
		stall_left = maxf(stall_left - delta, 0.0)
	# Ordinary holstered guns only need their clock. Keep ticking the
	# capacitor and the launcher on the builds that actually have them.
	if data.is_rail():
		_update_rail(delta, [])
	else:
		_since_shot += delta
	if data.underbarrel:
		_advance_underbarrel(delta, [])


## The gun holds something other than the selected load.
func needs_swap() -> bool:
	return mag_ammo != load_ammo or (chambered and chamber_ammo != load_ammo)


## Swap to `load_ammo` as soon as the gun is free (cycling, drawing). Dropped
## by a reload, or if the selection goes back to what's loaded.
func request_swap() -> void:
	_swap_wanted = true


func can_swap() -> bool:
	if state == State.RELOADING or state == State.DRAWING:
		return false
	return needs_swap() and (data.infinite_reserve or reserve > 0)


func can_reload() -> bool:
	if state == State.RELOADING or state == State.DRAWING:
		return false
	return loaded() < capacity() and (data.infinite_reserve or reserve > 0)


## Advances the mechanism.
## `pull`: the trigger was pressed this frame. `held`: it is down.
## `reload`: reload pressed. `blocked`: can't shoot right now (sprinting).
## `cancel`: interrupt a reload (sprint, switch, or a trigger pull with a round ready).
func update(delta: float, pull: bool, held: bool, reload: bool, blocked: bool, cancel: bool = false) -> Array[StringName]:
	var events: Array[StringName] = []
	_update_rail(delta, events)
	_advance_underbarrel(delta, events)
	var action_delta: float = delta
	# Judge the displayed position, before this tick moves it. Only a fresh
	# press can try, and subsequent taps must never queue another reload.
	if state == State.RELOADING:
		if reload and timing == Timing.WAITING and not cancel and not _fire_after_close:
			_attempt_reload(events)
		reload = false
		if timing == Timing.PERFECT:
			action_delta *= ACTIVE.perfect_rate
		elif timing == Timing.FAST:
			action_delta *= ACTIVE.fast_rate
	if stall_left > 0.0:
		# Freeze the actual action, even on late misses after the mag seats.
		# Holstering still works and runs down the penalty on this slot.
		stall_left = maxf(stall_left - delta, 0.0)
		_buffered = -1.0
		if cancel and state == State.RELOADING:
			_cancel_reload(events)
		return events
	_state_time += action_delta
	if pull:
		_buffered = data.fire_buffer
	elif _buffered >= 0.0:
		_buffered -= delta
	var wants_shot: bool = _buffered >= 0.0 or (data.automatic and held)
	if reload:
		_reload_buffered = RELOAD_BUFFER
	elif _reload_buffered >= 0.0:
		_reload_buffered -= delta
	reload = _reload_buffered >= 0.0

	match state:
		State.DRAWING:
			if _state_time >= data.draw_time / maxf(draw_rate, 0.05):
				_enter(State.READY)
		State.CYCLING:
			var interval: float = data.fire_interval / cycle_rate()
			if _state_time + 0.00001 >= interval:
				var over: float = _state_time - interval
				_enter(State.READY)
				_carry = clampf(over, 0.0, interval)
		State.RELOADING when data.loads_singly():
			_advance_single(action_delta, pull, cancel, events)
		State.RELOADING:
			var interrupt: bool = cancel or (pull and (chambered or _mag_in_done))
			if interrupt and not _mag_in_done:
				_cancel_reload(events)
			else:
				_advance_reload(events)
				if interrupt and state == State.RELOADING:
					# Past the point of no return: finish instantly (augmented hands).
					_finish_reload(events)
			# An interrupt can fire a precharged bolt, but a regular cell
			# must charge again instead of recycling the previous shot.
			if interrupt and data.plasma and not has_charged_cell():
				_buffered = -1.0
				wants_shot = false

	if recovery_left > 0.0:
		return events
	if under_selected and state == State.READY and wants_shot and not blocked:
		# A quick tap during the roll waits for the bead to settle.
		if under_cant >= 1.0:
			_fire_underbarrel(events)
		return events
	if _swap_wanted and not needs_swap():
		_swap_wanted = false
	if state == State.READY and not blocked:
		if (reload or _swap_wanted) and can_swap():
			_start_reload(events, true)
		elif reload and can_reload():
			_start_reload(events)
		elif wants_shot and venting:
			# Rails too hot: the trigger only clicks (once per pull, buffered pulls included).
			if _buffered >= 0.0:
				events.append(EV_DRY_FIRE)
			_buffered = -1.0
		elif wants_shot:
			_buffered = -1.0
			if chambered and loaded() >= arrow_cost:
				_fire(events)
			else:
				events.append(EV_DRY_FIRE)
				if can_reload():
					_start_reload(events)
	elif state == State.READY and (reload or _swap_wanted) and can_swap():
		_start_reload(events, true)
	elif state == State.READY and reload and can_reload():
		_start_reload(events)
	# The press was only held for a busy gun; a ready gun that didn't reload (full) drops it.
	if state == State.READY and not blocked:
		_reload_buffered = -1.0
	return events


func _update_rail(delta: float, events: Array[StringName]) -> void:
	_since_shot += delta
	if not data.is_rail():
		return
	if not _charged_sent and charge() >= 1.0:
		_charged_sent = true
		events.append(EV_CHARGED)
	if venting:
		_vent_left -= delta
		heat = clampf(_vent_left / maxf(data.vent_time, 0.01), 0.0, 1.0)
		if _vent_left <= 0.0:
			venting = false
			heat = 0.0
			events.append(EV_VENT_DONE)
	elif _since_shot > data.heat_cool_delay:
		heat = maxf(0.0, heat - data.heat_cool_per_s * delta)


func can_pair() -> bool:
	return data.akimbo and support_free and overdrive_rounds >= 2 and loaded() >= 2


func _fire(events: Array[StringName]) -> void:
	last_shot_overdrive = overdrive_rounds > 0
	last_shot_rounds = 2 if can_pair() else 1
	var cost: int = arrow_cost if data.bow else last_shot_rounds
	if last_shot_overdrive:
		overdrive_rounds = maxi(0, overdrive_rounds - cost)
	last_power = data.charge_power(_since_shot)
	_since_shot = 0.0
	_charged_sent = not data.is_rail()
	events.append(EV_FIRE)
	if data.heat_per_shot > 0.0 and not venting:
		heat += data.heat_per_shot * last_power * (data.overdrive_heat if last_shot_overdrive else 1.0)
		if heat >= 1.0:
			heat = 1.0
			venting = true
			_vent_left = data.vent_time
			events.append(EV_OVERHEAT)
	fired_ammo = chamber_ammo
	# Spend the extra round of a pair or a special head before cycling.
	magazine -= cost - 1
	if magazine > 0:
		magazine -= 1
		chambered = true
		chamber_ammo = mag_ammo
	else:
		chambered = false
		events.append(EV_LAST_ROUND)
	# Fired on the tick the last cycle finished: keep that cycle's overshoot.
	var carry: float = _carry if _state_time <= 0.0 else 0.0
	_enter(State.CYCLING)
	_state_time = carry


func _start_reload(events: Array[StringName], swap: bool = false) -> void:
	under_selected = false
	_reload_buffered = -1.0
	_swap_wanted = false
	swapping = swap and data.closed_bolt
	empty_reload = (swapping and data.closed_bolt) or (not chambered and (data.closed_bolt or data.recock_when_empty))
	_mag_out_done = false
	_mag_in_done = false
	_slide_done = false
	load_phase = LoadPhase.OPENING
	_phase_time = 0.0
	rounds_loaded = 0
	timing = Timing.WAITING
	_single_need = capacity() - loaded()
	if not data.infinite_reserve:
		_single_need = mini(_single_need, reserve)
	if swapping:
		_single_need = capacity() if data.infinite_reserve else mini(capacity(), reserve + loaded())
	_fire_after_close = false
	_enter(State.RELOADING)
	events.append(EV_RELOAD_START)


## One step of a single-round reload.
func _advance_single(delta: float, pull: bool, cancel: bool, events: Array[StringName]) -> void:
	if cancel:
		_cancel_reload(events)
		return
	if pull and loaded() > 0 and load_phase != LoadPhase.CLOSING:
		# Enough: shut it and shoot.
		_fire_after_close = true
		if load_phase == LoadPhase.OPENING:
			if swapping:
				# The old rounds are still in it: shoot those.
				swapping = false
				empty_reload = false
			# Not open yet: close from as far as it got.
			_phase_time = data.reload_close_time * (1.0 - clampf(_phase_time / maxf(data.reload_open_time, 0.01), 0.0, 1.0))
		else:
			_phase_time = 0.0
		load_phase = LoadPhase.CLOSING
		return
	_phase_time += delta * maxf(reload_rate, 0.05)
	match load_phase:
		LoadPhase.OPENING:
			if _phase_time >= data.reload_open_time:
				_phase_time -= data.reload_open_time
				load_phase = LoadPhase.LOADING
				events.append(EV_MAG_OUT)
				if swapping:
					_tip_out(events)
		LoadPhase.LOADING when _swap_wanted and needs_swap():
			# Another load picked halfway through: start over with that one.
			_swap_wanted = false
			empty_reload = true
			_tip_out(events)
		LoadPhase.LOADING:
			if _phase_time >= data.round_load_time:
				_phase_time -= data.round_load_time
				_insert_round(events)
				if loaded() >= capacity() or (not data.infinite_reserve and reserve <= 0):
					load_phase = LoadPhase.CLOSING
					_phase_time = 0.0
		LoadPhase.CLOSING:
			if _phase_time >= data.reload_close_time:
				events.append(EV_SLIDE_RELEASE)
				_complete_reload(events)
				if _fire_after_close:
					_buffered = data.fire_buffer
				_fire_after_close = false


## Every round in a tube comes out again before another load goes in.
func _tip_out(events: Array[StringName]) -> void:
	swapping = false
	tipped_out = loaded()
	ejected_ammo = mag_ammo
	if not data.infinite_reserve:
		reserve += tipped_out
	clear_overdrive()
	magazine = 0
	chambered = false
	chamber_ammo = load_ammo
	mag_ammo = load_ammo
	rounds_loaded = 0
	_single_need = capacity() if data.infinite_reserve else mini(capacity(), reserve)
	_phase_time = 0.0
	if tipped_out > 0:
		events.append(EV_TUBE_EMPTIED)


func _insert_round(events: Array[StringName]) -> void:
	if rounds_loaded == 0:
		clear_overdrive()
	if not data.infinite_reserve:
		if reserve <= 0:
			return
		reserve -= 1
	if loaded() == 0:
		mag_ammo = load_ammo
	if not chambered:
		chambered = true
		chamber_ammo = mag_ammo
	else:
		magazine += 1
	rounds_loaded += 1
	events.append(EV_ROUND_IN)


func _advance_reload(events: Array[StringName]) -> void:
	var t: float = reload_progress()
	if not _mag_out_done and t >= data.mag_out_point:
		_mag_out_done = true
		events.append(EV_MAG_OUT)
	if not _mag_in_done and t >= data.mag_in_point:
		_mag_in_done = true
		_seat_magazine()
		events.append(EV_MAG_IN)
	if empty_reload and _mag_in_done and not _slide_done and t >= SLIDE_RELEASE_POINT:
		_release_slide(events)
	if t >= 1.0:
		_finish_reload(events)


func _finish_reload(events: Array[StringName]) -> void:
	if not _mag_in_done:
		_mag_in_done = true
		_seat_magazine()
		events.append(EV_MAG_IN)
	if empty_reload and not _slide_done:
		_release_slide(events)
	_complete_reload(events)


func _complete_reload(events: Array[StringName]) -> void:
	# Closing a single-loader before inserting anything isn't a new magazine.
	if timing == Timing.PERFECT and (_mag_in_done or rounds_loaded > 0):
		overdrive_rounds = loaded()
	events.append(EV_RELOAD_DONE)
	_enter(State.READY)


func _cancel_reload(events: Array[StringName]) -> void:
	events.append(EV_RELOAD_CANCEL)
	swapping = false
	_enter(State.READY)


func _seat_magazine() -> void:
	clear_overdrive()
	# The old magazine's rounds go back into reserve; a fresh one comes out.
	if not data.closed_bolt:
		# Open bolt: the old belt (including the round the bolt would strip) comes out with the box.
		if not data.infinite_reserve:
			reserve += loaded()
		chambered = false
		magazine = 0
	elif not data.infinite_reserve:
		reserve += magazine
	var take: int = data.magazine_size
	if timing == Timing.PERFECT and data.overdrive_plasma_shots > 0:
		take = data.overdrive_plasma_shots
	if not data.infinite_reserve:
		take = mini(take, reserve)
		reserve -= take
	magazine = take
	mag_ammo = load_ammo
	if not data.closed_bolt and magazine > 0:
		magazine -= 1
		chambered = true
		chamber_ammo = mag_ammo


func _release_slide(events: Array[StringName]) -> void:
	_slide_done = true
	if swapping and chambered and magazine > 0:
		# Racked: the live shell flies out and one of the new load goes in.
		ejected_ammo = chamber_ammo
		events.append(EV_EJECT_CHAMBERED)
		magazine -= 1
		chamber_ammo = mag_ammo
	elif magazine > 0 and not chambered:
		magazine -= 1
		chambered = true
		chamber_ammo = mag_ammo
	swapping = false
	events.append(EV_SLIDE_RELEASE)


func _enter(s: State) -> void:
	state = s
	_state_time = 0.0
	_carry = 0.0
