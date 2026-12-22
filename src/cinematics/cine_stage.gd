class_name CineStage
extends Node3D
## One scripted scene (docs/design.md §5.9): an execution or the operative's
## death. Holds the clock, the actors, the camera and the moments things
## happen, and puts the game back when it's over.
##
## The stage has its own axes: the origin on the floor, +Z the way the one
## who strikes faces, +X to his left, metres. Times are game seconds, so
## hit-stop and slow motion hold everything together.

signal finished
## `length` is up on a stage that `holds` its last shot.
signal played_out

const FLOOR_MASK: int = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
## The canvas layer bit that still draws while a scene has the screen.
const CINEMA_LAYER: int = 1 << 19


class Beat:
	var t: float
	var run: Callable


class Span:
	var from: float
	var to: float
	var run: Callable


## A cut artery on anybody: a stream on each heartbeat, weaker as it goes.
class Wound:
	var who: Puppet
	var bone: StringName
	var offset: Vector3
	var dir: Vector3
	var strength: float
	var time: float
	var age: float = 0.0
	var owed: float = 0.0
	var count: int = 0


var player: Player
var xf: Transform3D
var yaw: float = 0.0
var t: float = 0.0
var length: float = 2.0
var running: bool = false
var done: bool = false
var cam: CineCamera
var actors: Array[Puppet] = []
## Ends with the camera back at the operative's eyes.
var return_to_eye: bool = true
## Stays on the last shot after `length`, until someone calls `end` (the
## operative's death waits there for the respawn).
var holds: bool = false
## The camera's keys are the last word: it doesn't turn or widen for the heads.
var tight: bool = false
var _beats: Array[Beat] = []
var _next: int = 0
var _spans: Array[Span] = []
var _wounds: Array[Wound] = []
var _heart: float = 0.0
var _slow_left: float = 0.0
var _slow_on: bool = false
var _floor_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _mask: int = 0
var _bars: Array[ColorRect] = []
var _props: Array[Node3D] = []
var _played_out: bool = false
var _covered: bool = true


## `at`: the origin. `forward`: +Z (flattened).
static func make(p: Player, at: Vector3, forward: Vector3) -> CineStage:
	var s: CineStage = CineStage.new()
	s.name = "Scene"
	s.player = p
	var f: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	s.yaw = atan2(f.x, f.z)
	s.xf = Transform3D(Basis(Vector3.UP, s.yaw), at)
	s.cam = CineCamera.new()
	return s


func _init() -> void:
	# After the operative's body has seen the camera change.
	process_priority = 60
	top_level = true
	_floor_ray.collision_mask = FLOOR_MASK


func _ready() -> void:
	add_child(cam)


func add_actor(p: Puppet) -> Puppet:
	actors.append(p)
	return p


# ------------------------------------------------------------------ writing a scene

func at(time: float, call: Callable) -> void:
	var b: Beat = Beat.new()
	b.t = time
	b.run = call
	var i: int = _beats.size()
	while i > 0 and _beats[i - 1].t > time:
		i -= 1
	_beats.insert(i, b)


## `call(k, delta)` every frame from `from` to `to`; k runs 0 to 1.
func during(from: float, to: float, call: Callable) -> void:
	var s: Span = Span.new()
	s.from = from
	s.to = to
	s.run = call
	_spans.append(s)


## Slow motion at `time`: the game at `speed` for `seconds` of real time.
func slow(time: float, speed: float, seconds: float) -> void:
	at(time, func() -> void:
		TimeControl.set_slowmo(speed)
		_slow_on = true
		_slow_left = seconds)


## A blow landing: the picture stops dead for `seconds` and shakes.
func punch(seconds: float, shake: float, rumble: Vector3 = Vector3(0.6, 0.9, 0.16)) -> void:
	TimeControl.hitstop(seconds, 0.03)
	cam.shake(shake)
	player._rumble_pad(rumble)


# ------------------------------------------------------------------ running

func begin() -> void:
	running = true
	_mask = get_viewport().canvas_cull_mask
	_build_bars()
	_hide_hud(true)
	_open_from_eye()
	if cam.keep.is_empty() and not tight:
		for a: Puppet in actors:
			cam.keep.append(a.ref(&"head", Vector3(0.0, 0.26, 0.0)))
	cam.pick_side(self)
	cam.make_current()
	_solve(0.0)
	_run_beats()
	cam.update(self, 0.0, 0.0, 0.0)


## The first move of the camera: out of the back of his head.
func _open_from_eye() -> void:
	if cam.shots.is_empty() or cam.shots[0].t <= 0.0:
		return
	var eye: Camera3D = player.camera()
	var back: Vector3 = eye.global_basis.z
	var inv: Transform3D = xf.affine_inverse()
	var s: CineCamera.Shot = CineCamera.Shot.new()
	s.t = 0.0
	s.from = CineRef.at(inv * (eye.global_position + back * 0.75 + Vector3.UP * 0.12))
	s.at = CineRef.at(inv * (eye.global_position - back * 1.6))
	s.fov = eye.fov
	s.ease = &"cut"
	cam.shots.push_front(s)


func _hide_hud(on: bool) -> void:
	get_viewport().canvas_cull_mask = CINEMA_LAYER if on else _mask


## Gives the screen back while the last shot runs on.
func uncover() -> void:
	_covered = false
	_hide_hud(false)
	for r: ColorRect in _bars:
		r.visible = false


func _notification(what: int) -> void:
	# The pause menu has to draw.
	if running and not done and _covered:
		if what == NOTIFICATION_PAUSED:
			_hide_hud(false)
		elif what == NOTIFICATION_UNPAUSED:
			_hide_hud(true)


func _process(delta: float) -> void:
	if not running or done:
		return
	var real: float = TimeControl.real_delta(delta)
	t += delta
	if _slow_on:
		_slow_left -= real
		if _slow_left <= 0.0:
			_slow_on = false
			TimeControl.set_slowmo(1.0)
	_solve(delta)
	_run_beats()
	for s: Span in _spans:
		if t >= s.from and t <= s.to + delta:
			s.run.call(clampf((t - s.from) / maxf(s.to - s.from, 0.001), 0.0, 1.0), delta)
	_bleed(delta)
	cam.update(self, t, delta, real)
	_update_bars()
	if t >= length:
		if not holds:
			end()
		elif not _played_out:
			_played_out = true
			played_out.emit()


## Twice: whoever holds on to the other sees where he is now.
func _solve(delta: float) -> void:
	for a: Puppet in actors:
		a.solve(self, t, delta)
	for a: Puppet in actors:
		a.solve(self, t, 0.0)
	for a: Puppet in actors:
		if a.limp and a.fall:
			a.fall.touch()


func _run_beats() -> void:
	while _next < _beats.size() and _beats[_next].t <= t and not done:
		_next += 1
		_beats[_next - 1].run.call()


func end() -> void:
	if done:
		return
	_put_back()
	finished.emit()
	queue_free()


func _put_back() -> void:
	done = true
	running = false
	if _slow_on:
		TimeControl.set_slowmo(1.0)
	if is_inside_tree():
		_hide_hud(false)
	for p: Node3D in _props:
		if is_instance_valid(p):
			p.queue_free()
	for a: Puppet in actors:
		a.release()
	if return_to_eye and is_instance_valid(player) and player.is_inside_tree():
		player.camera().make_current()


func _exit_tree() -> void:
	if running and not done:
		get_viewport().canvas_cull_mask = _mask
		_put_back()


# ------------------------------------------------------------------ the picture

func _build_bars() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	for k: int in 2:
		var r: ColorRect = ColorRect.new()
		r.color = Color.BLACK
		r.visibility_layer = CINEMA_LAYER
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(r)
		_bars.append(r)
	_update_bars()


func _update_bars() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var k: float = PoseTrack.curve(&"out", minf(t / 0.2, 1.0))
	if return_to_eye:
		k = minf(k, clampf((length - t) / 0.15, 0.0, 1.0))
	var h: float = vp.y * 0.085 * k
	_bars[0].size = Vector2(vp.x, h)
	_bars[1].position = Vector2(0.0, vp.y - h)
	_bars[1].size = Vector2(vp.x, h)


# ------------------------------------------------------------------ the place

## The floor under a world point, or INF when there's none within a step.
func floor_under(p: Vector3) -> float:
	_floor_ray.from = p + Vector3.UP * 0.9
	_floor_ray.to = p + Vector3.DOWN * 1.2
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(_floor_ray)
	if h.is_empty():
		return INF
	var hit_at: Vector3 = h[&"position"]
	return hit_at.y


func ray(from: Vector3, to: Vector3, mask: int = FLOOR_MASK) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


func world(p: Vector3) -> Vector3:
	return xf * p


## A direction, always one metre long: for an offset use `xf.basis * v`.
func dir(d: Vector3) -> Vector3:
	return (xf.basis * d).normalized()


# ------------------------------------------------------------------ blood and noise

func sound(bank: StringName, where: Vector3, db: float = 0.0, pitch: float = 0.05) -> void:
	Sfx.play_at(bank, where, db, pitch)


## Opens an artery on `who`: it pumps along `d` (rest-pose axes of `bone`).
func open_wound(who: Puppet, bone: StringName, offset: Vector3, d: Vector3, strength: float = 1.0, seconds: float = 3.0) -> void:
	var w: Wound = Wound.new()
	w.who = who
	w.bone = bone
	w.offset = offset
	w.dir = d
	w.strength = strength
	w.time = seconds
	_wounds.append(w)


func close_wounds(who: Puppet) -> void:
	for i: int in range(_wounds.size() - 1, -1, -1):
		if _wounds[i].who == who:
			_wounds.remove_at(i)


func _bleed(delta: float) -> void:
	if _wounds.is_empty():
		return
	var before: float = _heart
	_heart = fposmod(_heart + delta * 2.4, 1.0)
	var push: float = sin(_heart / 0.4 * PI) if _heart < 0.4 else 0.0
	var beat: bool = before < 0.2 and _heart >= 0.2
	for i: int in range(_wounds.size() - 1, -1, -1):
		var w: Wound = _wounds[i]
		w.age += delta
		if w.age > w.time:
			_wounds.remove_at(i)
			continue
		var flow: float = w.strength * (1.0 - 0.6 * w.age / w.time) * push
		var from: Vector3 = w.who.point(w.bone, w.offset)
		var d: Vector3 = w.who.axis(w.bone, w.dir)
		var ground: float = xf.origin.y
		if flow > 0.05:
			w.owed += delta * (24.0 + 150.0 * flow) * Gore.config.blood_amount
			var n: int = floori(w.owed)
			if n > 0:
				w.owed -= float(n)
				w.count += n
				Gore.spurt(from, d, 1.0 + 3.6 * flow, n, 1 if w.count % 6 < n else 0, Vector3.ZERO, ground)
			if beat:
				Gore.pulse(from, d, 1.0 + 3.6 * flow, lerpf(0.13, 0.42, minf(flow, 1.0)), Vector3.ZERO, ground)
		else:
			w.owed += delta * 3.0
			if w.owed >= 1.0:
				w.owed -= 1.0
				Gore.drip(from, 0.012)


# ------------------------------------------------------------------ doing

## A shot from the gun in `who`'s hand, for show: sound, flash, case, recoil.
func fire(who: Puppet, kick: float = 1.0) -> void:
	if who.held == null:
		return
	var gun: Transform3D = who.held_transform()
	var m: Transform3D = Transform3D(gun.basis, who.muzzle())
	who.recoil(kick)
	if who.player:
		var d: WeaponData = player.weapon().data
		if d.plasma:
			Sfx.play_weapon(d, &"shot_charged")
			Fx.gauss_beam(m.origin, m.origin + m.basis.x * 1.2, d.flash_color)
		else:
			Sfx.play_shot(d)
		if d.is_rail():
			Fx.gauss_beam(m.origin, m.origin + m.basis.x * 14.0, d.flash_color)
		Fx.muzzle_flash(m, d)
		if not d.is_rail() and not d.plasma and not d.lever_action and not d.pump_action and not d.speedloader:
			Fx.eject_shell(gun * d.ejection_point, gun.basis * d.ejection_velocity, gun.basis,
					d.hull_color if d.shotshell else Color(0.0, 0.0, 0.0, 0.0))
		EventBus.shot_fired.emit(player, m.origin, m.basis.x)
	else:
		var e: Enemy = who.enemy
		Sfx.play_at(e._shot_bank(), m.origin, e.config.weapon.shot_volume_db + 2.0, 0.05)
		e._show_flash(m)
		EventBus.shot_fired.emit(e, m.origin, m.basis.x)


## The blow that does it, for the ones who count (the HUD, the score, his squad).
func blow(who: Enemy, zone: StringName, push: Vector3, type: DamageInfo.Type) -> BallisticHit:
	var h: BallisticHit = BallisticHit.new()
	h.shooter = player
	h.collider = who
	h.weapon = player.weapon().data if type == DamageInfo.Type.BALLISTIC else null
	h.direction = push.normalized() if push.length_squared() > 0.0001 else xf.basis.z
	h.normal = -h.direction
	h.point = who.body.head_position() if zone == &"head" else who.body.chest_position()
	h.damage = DamageInfo.new()
	h.damage.amount = 400.0
	h.damage.type = type
	h.damage.zone = zone
	h.damage.point = h.point
	h.damage.impulse = push.length()
	h.damage.source = player
	h.damage.flags = DamageInfo.Flags.HEADSHOT if zone == &"head" else DamageInfo.Flags.NONE
	return h


## Dead from here on. He keeps his place in the scene until `drop`.
func kill(v: Puppet, zone: StringName = &"head", push: Vector3 = Vector3.ZERO,
		type: DamageInfo.Type = DamageInfo.Type.BALLISTIC, cry: StringName = &"") -> void:
	var e: Enemy = v.enemy
	if e == null or not e.alive:
		return
	var h: BallisticHit = blow(e, zone, push, type)
	e.last_hit = h
	e.health = 0.0
	e.die(h, zone, &"execution", player)
	EventBus.target_hit.emit(&"kill", h)
	if cry != &"":
		e.vocal(cry, 0.0, 0.08)
	elif e.mouth:
		e.mouth.stop()


## His head comes off whole (`burst` false) or apart.
func behead(v: Puppet, velocity: Vector3, burst: bool, type: DamageInfo.Type = DamageInfo.Type.BALLISTIC) -> void:
	kill(v, &"head", velocity, type)
	v.enemy.sever(&"head", velocity, burst, null, &"head")
	forget_head(v)
	if not Gore.is_maximum():
		Gore.spray(v.point(&"head", Vector3(0.0, 0.1, 0.0)), velocity.normalized(), 1.2, 24)


## From here the camera keeps his chest in the picture, not his head (it's
## gone, or on the floor).
func forget_head(v: Puppet) -> void:
	for r: CineRef in cam.keep:
		if r.who == v and r.bone == &"head":
			r.bone = &"chest"
			r.offset = Vector3.ZERO


func cut_off(v: Puppet, segment: StringName, velocity: Vector3, destroy: bool = false) -> void:
	v.enemy.sever(segment, velocity, destroy, null, &"chest")


## A body blown apart.
func burst(v: Puppet, push: Vector3, type: DamageInfo.Type = DamageInfo.Type.BALLISTIC) -> void:
	kill(v, &"chest", push, type)
	v.enemy.burst(push, null, &"chest")
	v.limp = true


## The strings are cut: he falls from where he is, at `velocity`, turning
## over at `spin` (rad/s, world).
func drop(v: Puppet, velocity: Vector3 = Vector3.ZERO, spin: Vector3 = Vector3.ZERO) -> void:
	if v.limp:
		return
	forget_head(v)
	if v.enemy:
		kill(v, &"chest", velocity, DamageInfo.Type.BLUNT)
		v.limp = true
		v.enemy.body.drop_puppet()
		v.enemy.body.fling_spin(velocity, spin)
	else:
		if v.fall == null:
			v.fall = OperativeFall.new(v.skeleton)
		v.fall.start(velocity, spin)
		v.limp = true


## A hole in him at `where` (world), with the spray out of the back.
func wound(v: Puppet, zone: StringName, where: Vector3, along: Vector3, radius: float = 0.04, spray: float = 1.0) -> void:
	if v.enemy:
		v.enemy.body.add_wound(zone, where, radius, true)
	Gore.spray(where, along, spray, roundi(18.0 * spray))
	Gore.mist(where, along, spray)


## A thing that belongs to the scene and goes with it.
func prop(n: Node3D, parent: Node = null) -> Node3D:
	if parent == null:
		parent = self
	parent.add_child(n)
	_props.append(n)
	return n
