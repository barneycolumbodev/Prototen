class_name BowControl
extends RefCounted
## The operative's half of the Ironstave (docs/design.md §4.19): drawing,
## holding and loosing it, letting it down, folding it away, choosing a head
## and the Call. PlayerWeapon owns one and asks it what the trigger does; the
## mechanism still counts arrows and paces the next one onto the string.
## BowView shows it, ArrowFlight has whatever has left it.

signal called(answered: int)
signal caught(arrow: ArrowFlight.Arrow)

## How far shut it is when the limbs lock out, and when the string is tight.
const LIMBS_LOCK: float = 0.52
const STRING_LOCK: float = 0.12

var w: PlayerWeapon
var view: BowView = BowView.new()

## Head picked with D-pad up (index into BowData.heads).
var head: int = 0
## Seconds the string has been coming back, at the arms' own rate, and how far it is (0..1).
var drawn_t: float = 0.0
var drawing: bool = false
var amount: float = 0.0
## Seconds held at full draw; the drum has clunked.
var held_full: float = 0.0
var is_set: bool = false
## What the last arrow left with (0..1 of the draw).
var shot_amount: float = 0.0
var since_loose: float = 9.0
## 1 = a staff, 0 = a bow.
var fold: float = 1.0
## The hand is up, calling.
var call_left: float = 0.0
## Arrows caught just now (the HUD counts them), and how long ago.
var catch_flash: float = 0.0

var needs_reload: bool = false
var _tap: float = 0.0
var _need_release: bool = false
var _voice: AudioStreamPlayer
var _buzz: float = 0.0
var _fold_to: float = 1.0
var _to_nock: bool = false
var _staff_left: float = 0.0
var _flight: ArrowFlight


func _init(weapon: PlayerWeapon) -> void:
	w = weapon


func bow() -> BowData:
	return w.data.bow


func arrow() -> ArrowData:
	var heads: Array[ArrowData] = bow().heads
	return heads[clampi(head, 0, heads.size() - 1)]


func strength() -> float:
	return clampf(bow().power(amount), 0.0, 1.0)


func overwound() -> bool:
	return w.mechanism.overdrive_rounds > 0


func flight() -> ArrowFlight:
	var f: ArrowFlight = ArrowFlight.get_for(w)
	if f != _flight:
		_flight = f
		f.came_home.connect(_on_home)
	return f


## Arrows the Call would bring back, and charges it would set off.
func waiting() -> int:
	var f: ArrowFlight = ArrowFlight.current()
	if f == null:
		return 0
	return f.out_count(w._player.global_position, bow().call_range) + f.charges()


func select(step: int) -> void:
	var b: BowData = bow()
	head = posmod(head + step, b.heads.size())
	w._play(&"select", -4.0)
	Rumble.play(&"light_tap")
	view.head_swapped()


# ------------------------------------------------------------------ the trigger

## Runs the draw. True on the tick the string goes (the mechanism fires on it).
func trigger(delta: float, held: bool, pull: bool, blocked: bool) -> bool:
	var b: BowData = bow()
	since_loose += delta
	call_left = maxf(0.0, call_left - delta)
	catch_flash = maxf(0.0, catch_flash - delta)
	_tap = maxf(0.0, _tap - delta)
	needs_reload = false
	if not held:
		_need_release = false
	if blocked:
		# A tap that stopped a sprint should still draw once the arms settle.
		if pull and w._sprint_out > 0.0:
			_tap = w._sprint_out + 0.1
		if drawing:
			let_down(true)
		return false
	if pull:
		_tap = 0.3
	var m: GunMechanism = w.mechanism
	var ready: bool = m.state == GunMechanism.State.READY and call_left <= 0.0 and fold < 0.35
	if not drawing and ready and not _need_release:
		var wants_draw: bool = held or _tap > 0.0
		if m.loaded() < arrow().cost:
			# Keep the Call on RT. Don't start a quiver swap under an incoming
			# shaft, or detonate a Breaker just because we ran dry.
			if flight().homing_count() > 0:
				return false
			_tap = 0.0
			if wants_draw:
				if call_home():
					return false
			elif waiting() > 0:
				return false
			needs_reload = m.can_reload()
			if not needs_reload and pull:
				w._play(&"dry_fire")
			return false
		if wants_draw:
			_begin()
	if not drawing:
		return false
	drawn_t += delta * b.draw_rate(w.usable_strength()) * (b.overwound_draw if overwound() else 1.0)
	amount = b.draw_at(drawn_t)
	if amount >= 0.999:
		if not is_set:
			is_set = true
			_stop(_voice)
			w._play(&"set", -1.0)
			w._rumble(b.rumble_set, Rumble.Rank.GUN)
			w.motion.jolt(Vector3(0.0, 0.0, 0.004), Vector3(0.0, 0.0, -0.7))
			_voice = Sfx.play_ui(Sfx.weapon_bank(w.data, &"hold"), -12.0, 0.0)
			if _voice:
				FuelHose.looped(_voice.stream)
		held_full += delta
	if held or drawn_t < b.tap_time:
		return false
	# Let go.
	_tap = 0.0
	shot_amount = amount
	_end_draw()
	since_loose = 0.0
	return true


func _begin() -> void:
	drawing = true
	is_set = false
	drawn_t = 0.0
	amount = 0.0
	held_full = 0.0
	_buzz = 0.0
	_stop(_voice)
	_voice = Sfx.play_ui(Sfx.weapon_bank(w.data, &"draw"), -3.0, 0.02)
	if _voice:
		# The creak lasts as long as this pair of arms takes.
		var rate: float = bow().draw_rate(w.usable_strength()) * (bow().overwound_draw if overwound() else 1.0)
		_voice.pitch_scale *= clampf(rate, 0.85, 1.35)


## Eased back down without shooting (X, a sprint, a knife).
func let_down(quiet: bool = false) -> void:
	if not drawing:
		return
	_end_draw()
	_need_release = true
	_tap = 0.0
	if not quiet or amount > 0.4:
		w._play(&"letdown", -5.0)


func _end_draw() -> void:
	drawing = false
	is_set = false
	drawn_t = 0.0
	held_full = 0.0
	_stop(_voice)
	_voice = null


## Holstered, seized or dead: nothing plays, nothing's drawn.
func drop() -> void:
	_end_draw()
	amount = 0.0
	call_left = 0.0
	_to_nock = false
	_tap = 0.0
	_need_release = false
	needs_reload = false
	catch_flash = 0.0
	since_loose = 9.0
	view.reset()


func _stop(v: AudioStreamPlayer) -> void:
	if is_instance_valid(v) and v.playing and v.stream:
		var n: String = v.stream.resource_path
		if n.contains("ironstave_draw") or n.contains("ironstave_hold"):
			v.stop()


# ------------------------------------------------------------------ loosing

## The arrow leaves: from the string toward what the sights are on, lifted so
## it comes down on it (out to BowData.zero_range; past that you hold over).
func loose(r: WeaponData, eye: Vector3, forward: Vector3, tip: Vector3, spread_deg: float, rng: RandomNumberGenerator) -> void:
	var a: ArrowData = r.arrow
	var speed: float = launch_speed(a, shot_amount, w.mechanism.last_shot_overdrive)
	var from: Vector3 = w._launch_origin(eye, tip)
	var aim: Vector3 = w._view_point(eye, forward, 400.0)
	# Someone inside the arrow's own length: it starts at the eye.
	var start: Vector3 = Vector3.INF
	var near: Dictionary = ArrowFlight._ray(w._player.get_world_3d().direct_space_state, eye, from + forward * 0.1,
			Ballistics.LAYER_HITBOX, w._player.ballistic_exclude() if w._player.has_method(&"ballistic_exclude") else [])
	if not near.is_empty():
		start = eye
	var leaves: Vector3 = from if start == Vector3.INF else start
	var dir: Vector3 = Ballistics.random_in_cone(launch_direction(a, speed, aim - leaves), spread_deg, rng)
	flight().loose(r, a, from, dir, speed, w._player, lerpf(1.0, 0.35, shot_amount), start)
	view.loosed(shot_amount)
	_to_nock = true


func launch_speed(a: ArrowData, draw: float, powered: bool) -> float:
	var b: BowData = bow()
	return b.full_speed * a.speed_scale * b.power(draw) * (b.overwound_speed if powered else 1.0)


## Lift the shot through the zero. Include the first gravity step, since
## ArrowFlight updates velocity before it moves the tip.
func launch_direction(a: ArrowData, speed: float, target: Vector3) -> Vector3:
	var far: float = minf(target.length(), bow().zero_range)
	if far <= 0.0:
		return target.normalized()
	var t: float = far / maxf(speed * (1.0 - a.drag_per_m * far * 0.5), 1.0)
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	var lift: float = 0.5 * g * a.gravity_scale * t * (t + Engine.time_scale / Engine.physics_ticks_per_second)
	return (target.normalized() * far + Vector3.UP * lift).normalized()


## View-space offset from the top pin at a given range, before random spread.
## Advance the same velocity as a real shot to a plane normal to the aim line.
## No collision queries. Limit work during hit-stop and omit unreachable pins.
func pin_offset(far: float) -> Vector2:
	if far <= bow().zero_range:
		return Vector2.ZERO
	var cam: Camera3D = w._player.camera()
	var forward: Vector3 = w.aim_forward()
	var a: ArrowData = arrow()
	var draw: float = maxf(amount, bow().draw_at(bow().tap_time)) if drawing else 1.0
	var speed: float = launch_speed(a, draw, overwound())
	var p: Vector3 = w.rig().global_transform * w.data.muzzle_point - cam.global_position
	var v: Vector3 = launch_direction(a, speed, forward * far - p) * speed
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	var dt: float = maxf(Engine.time_scale / Engine.physics_ticks_per_second, a.max_flight_time / 240.0)
	for i: int in floori(a.max_flight_time / dt):
		v = a.step_velocity(v, dt, g)
		var step: Vector3 = v * dt
		var left: float = far - forward.dot(p)
		if forward.dot(step) >= left:
			p += step * (left / forward.dot(step))
			var local: Vector3 = cam.global_basis.inverse() * p
			var aim: Vector3 = cam.global_basis.inverse() * forward
			return Vector2(local.x, local.y) / -local.z - Vector2(aim.x, aim.y) / -aim.z
		p += step
	return Vector2.INF


func recoil() -> float:
	return lerpf(bow().snap_recoil, 1.0, shot_amount)


# ------------------------------------------------------------------ the Call (X)

## X: let the string down, else call the arrows home. False: nothing to do
## here (the quiver is changed as usual).
func on_x() -> bool:
	if drawing:
		let_down()
		return true
	return call_home()


func call_home() -> bool:
	if waiting() == 0 or call_left > 0.0:
		return false
	var n: int = flight().call_home(w._player, _hand_point)
	if n == 0:
		return false
	call_left = bow().call_hand_time
	w._play(&"recall", 0.0)
	w._rumble(Vector3(0.35, 0.5, 0.16), Rumble.Rank.GUN)
	view.calling()
	called.emit(n)
	return true


## Where they come back to: over the right shoulder.
func _hand_point() -> Vector3:
	var cam: Camera3D = w._player.camera()
	return cam.global_transform * Vector3(0.24, -0.16, -0.2)


func _on_home(a: ArrowFlight.Arrow) -> void:
	if a.bow != bow() and not w.slots.any(func(s: PlayerWeapon.Slot) -> bool: return s.data.bow == a.bow):
		return
	for s: PlayerWeapon.Slot in w.slots:
		if s.data.bow != a.bow:
			continue
		var loaded: int = s.mechanism.feed(a.head.cost)
		if not s.data.infinite_reserve:
			s.mechanism.reserve += a.head.cost - loaded
		w._emit_ammo()
		break
	catch_flash = 0.35
	Sfx.play_ui(&"ironstave_catch", -3.0, 0.06)
	Rumble.pulse(Vector3(0.18, 0.32, 0.05), Rumble.Rank.GUN)
	w.cam_recoil.kick(Vector3(-0.25, randf_range(-0.12, 0.12), 0.3))
	w.motion.jolt(Vector3(-0.004, 0.003, 0.006), Vector3(0.5, -0.6, 0.8))
	caught.emit(a)


# ------------------------------------------------------------------ every frame

## Out of the holster: it hisses and folds out.
func wake() -> void:
	fold = 1.0
	_fold_to = 1.0
	_staff_left = bow().staff_time
	view.reset()


func frame(delta: float, s: PlayerWeapon.Slot, away: bool) -> void:
	var b: BowData = bow()
	_staff_left = maxf(0.0, _staff_left - delta)
	var to: float = 1.0 if away or _staff_left > 0.0 else 0.0
	if to != _fold_to:
		if to < _fold_to:
			w._play(&"unfold", 0.0 if since_loose > 2.0 and fold > 0.95 else -7.0)
			w._rumble(Vector3(0.12, 0.25, 0.08))
		else:
			w._play(&"fold", -4.0)
		_fold_to = to
	var time: float = b.fold_time if to > fold else b.unfold_time
	var was: float = fold
	fold = move_toward(fold, to, delta / maxf(time, 0.01))
	if was > LIMBS_LOCK and fold <= LIMBS_LOCK:
		# The limbs hit their stops: the frame jumps in the hand.
		w.motion.jolt(Vector3(0.012, 0.004, -0.006), Vector3(3.2, -1.4, 4.0))
		w._rumble(Vector3(0.45, 0.75, 0.06), Rumble.Rank.GUN)
	elif was > STRING_LOCK and fold <= STRING_LOCK:
		w.motion.jolt(Vector3(-0.004, 0.0, 0.004), Vector3(-1.2, 0.8, -1.6))
		w._rumble(Vector3(0.2, 0.4, 0.04), Rumble.Rank.GUN)
	if _to_nock and s.mechanism.state == GunMechanism.State.READY and since_loose > 0.1:
		# The next one clicks onto the string.
		_to_nock = false
		if s.mechanism.loaded() >= arrow().cost and not away:
			w._play(&"nock", -5.0)
			Rumble.play(&"light_tap")
	if drawing:
		_tremble(delta, s)
	else:
		amount = move_toward(amount, 0.0, delta * (30.0 if since_loose < 0.3 else 5.0))
	view.update(delta, self, s)


## The weight of it: the whole frame leans into the draw, and shakes when the
## arms have held it too long.
func _tremble(delta: float, s: PlayerWeapon.Slot) -> void:
	var b: BowData = bow()
	var tired: float = clampf((held_full - b.steady_time * sqrt(maxf(w.usable_strength(), 0.2))) / 1.5, 0.0, 1.0)
	var k: float = 0.12 * amount * (0.0 if is_set else 1.0) + 0.06 * amount + tired
	var e: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * deg_to_rad(b.shake_deg) * k
	s.rig.transform = s.rig.transform * Transform3D(Basis.from_euler(e), Vector3.ZERO)
	_buzz -= delta
	if _buzz <= 0.0:
		_buzz = 0.08
		var weight: float = amount * (0.35 if is_set else 1.0) + tired
		w._rumble(Vector3(b.rumble_draw.x * weight, b.rumble_draw.y * weight, 0.1))


## Extra hip cone while the string is slack.
func spread_scale(ads: float) -> float:
	var k: float = lerpf(bow().slack_spread, 1.0, amount)
	return lerpf(k, 1.0, ads * 0.7)
