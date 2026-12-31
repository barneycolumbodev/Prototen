class_name RavagerKills
extends RefCounted
## Seven ways it finishes a man (docs/design.md §8.8l), seen from outside. Each
## uses the rig's clip clock for both performances, the camera and the blows.
## A kill and a release are separate events. Only Maximum takes pieces off.

const CLIPS: Dictionary[StringName, StringName] = {&"wishbone": &"Wishbone", &"skullcap": &"Skullcap", &"ragdoll": &"Ragdoll", &"drum": &"Drum",
	&"ornament": &"Ornament", &"headhunter": &"Headhunter", &"hanging": &"Hanging"}
const NAMES: Dictionary[StringName, String] = {&"wishbone": "WISHBONE", &"skullcap": "SKULLCAP", &"ragdoll": "RAG DOLL", &"drum": "DRUM SOLO",
	&"ornament": "HOOD ORNAMENT", &"headhunter": "HEADHUNTER", &"hanging": "THE HANGING"}
const ANYWHERE: Array[StringName] = [&"wishbone", &"skullcap", &"ragdoll", &"drum", &"headhunter"]
## Fist after fist on the floor.
const BEATS: Array[String] = ["hit", "hit2", "hit3", "hit4", "hit5", "hit6", "hit7", "hit8"]

var r: Ravager
var rig: HK50
var kind := &""
var man: Enemy
var _wanted: Enemy
## The last one, for the sight's report.
var last := &""

var _recent: Array[StringName] = []
var _stage: CineStage
var _cam: CineCamera
var _victim: RavagerVictim
var _focus := CineRef.at(Vector3.ZERO)
var _wall := {}
var _piece: Gore.Gib
var _serial: int
var _held_piece: Transform3D
var _loose := false


func _init(robot: Ravager) -> void:
	r = robot
	rig = robot.body


func busy() -> bool:
	return kind != &""


# ------------------------------------------------------------------ in and out

## From the end of this step: whoever asks is in the middle of its own.
func ask(who: Enemy) -> void:
	_wanted = who


func answer() -> void:
	var who := _wanted
	_wanted = null
	if is_instance_valid(who):
		start(who)


func start(who: Enemy) -> void:
	if busy() or not is_instance_valid(who) or who.in_scene or who.body.gibbed:
		return
	if not r.grip.has(who) and not r.grip.take(who):
		return
	_wall = _wall_ahead()
	kind = _pick(who == r.grip.tail and r.grip.hand != who)
	last = kind
	man = who
	_recent.append(kind)
	if _recent.size() > 4:
		_recent.pop_front()
	_loose = false
	r.moves.still()
	rig.act(CLIPS[kind], 0.12)
	_stage = CineStage.make(r.player, r.global_position, r.global_basis.z)
	r.add_child(_stage)
	_victim = RavagerVictim.new(rig, man, _stage)
	r.grip.lend(who)
	rig.laden = r.grip.hand != null
	_victim.step(0.0)
	Sfx.play_at(&"hk50_huff", r.head_position(), 2.0)
	if r.piloted:
		_film()


func _pick(in_tail: bool) -> StringName:
	if in_tail:
		return &"hanging"
	if not _wall.is_empty() and &"ornament" not in _recent.slice(-2):
		return &"ornament"
	var fresh := ANYWHERE.filter(func(k: StringName) -> bool: return k not in _recent)
	return fresh[r._rng.randi() % fresh.size()]


## Cut short: whatever's left of him falls.
func cut() -> void:
	if not busy():
		return
	if not _loose and is_instance_valid(man) and man.is_inside_tree():
		_drop(Vector3.ZERO)
	_end()
	if rig.clip == CLIPS[last]:
		rig.rest()


func _end() -> void:
	kind = &""
	man = null
	_victim = null
	_release_piece(Vector3.ZERO)
	if is_instance_valid(_cam) and _cam.current and is_instance_valid(r.player) and r.player.is_inside_tree():
		r.player.camera().make_current()
	_cam = null
	if is_instance_valid(_stage):
		_stage.queue_free()
	_stage = null


func _finish() -> void:
	if not _loose:
		_drop(Vector3.ZERO)
	_end()
	# Fed: the nanites get the metal back out of what's left of him.
	r._set_health(r.health + r.ravager.feeds_hull * r.config.health)
	r.link_left = minf(r.link_duration, r.link_left + r.ravager.feeds_link) if r.hacked else r.link_left
	if r.pilot is RavagerPilot:
		(r.pilot as RavagerPilot).face(r.rotation.y + PI)
		r.pilot.frame(0.0)
	r.moves._free(0.2)


# ------------------------------------------------------------------ one step of it

func step(delta: float) -> void:
	# A stagger can take over the rig, or a map change can remove the actor.
	if rig.clip != CLIPS[kind] or not is_instance_valid(man) or not man.is_inside_tree() or man.body.gibbed:
		cut()
		return
	r.velocity = Vector3(0.0, 0.0 if r.is_on_floor() else r.velocity.y - r.ravager.gravity * delta, 0.0)
	if kind == &"ornament" and not _wall.is_empty() and rig.at < HK50.SHEET.at(rig.clip, "slam"):
		_square_up(delta)
	r.move_and_slide()
	var real := TimeControl.real_delta(delta)
	# Land on the authored contact even after hit-stop left a fractional
	# step. The camera, the hands and the person they hit share this sample.
	var advance := delta
	var marks: Dictionary = HK50.SHEET.clips[rig.clip]
	for mark: String in marks:
		if mark == "loop":
			continue
		var at: float = marks[mark]
		if at > rig.at and at - rig.at <= advance + 0.000001:
			advance = at - rig.at
	rig.step(advance, Vector3.ZERO, 0.0, r.is_on_floor())
	_stage.xf = r.global_transform
	_stage.yaw = r.global_rotation.y
	if not _loose:
		_victim.step(advance)
	call(StringName("_" + String(kind)))
	if _cam:
		_shoot(real)
	if rig.done() or rig.at >= HK50.SHEET.at(rig.clip, "free"):
		_finish()


## Its back to nothing and the wall an arm's length off.
func _square_up(delta: float) -> void:
	var n: Vector3 = _wall["normal"]
	var at: Vector3 = _wall["position"]
	r.rotation.y = lerp_angle(r.rotation.y, atan2(-n.x, -n.z), minf(1.0, delta * 16.0))
	var off := (r.global_position - at).dot(n)
	r.velocity += n * clampf((1.60 - off) * 12.0, -7.0, 7.0)


func _wall_ahead() -> Dictionary:
	var from := r.global_position + Vector3.UP * 1.5
	var front := r.global_basis.z
	var space := r.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + front * 2.6, Ballistics.LAYER_WORLD))
	if hit.is_empty():
		return {}
	var n: Vector3 = hit["normal"]
	if absf(n.y) > 0.2 or n.dot(-front) < 0.75:
		return {}
	# As tall as he is, and as wide.
	var side := n.cross(Vector3.UP)
	for off: Vector3 in [Vector3.UP * 0.55, Vector3.DOWN * 0.75, side * 0.5, -side * 0.5]:
		var on: Vector3 = hit["position"]
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(on + off + n * 0.3, on + off - n * 0.12, Ballistics.LAYER_WORLD)).is_empty():
			return {}
	return hit


# ------------------------------------------------------------------ hands on him

## A torn-off piece is a pooled rigid body. Hold it by the point the
## fingers closed on, with physics off. Never move a recycled piece.
func _take_off(seg: StringName, v: Vector3, destroy := false, carry := false) -> void:
	if not Gore.is_maximum() or man.boss:
		return
	if not man.sever(seg, v, destroy) or not carry:
		return
	_piece = man.body.last_piece as Gore.Gib
	if is_instance_valid(_piece):
		_serial = _piece.born
		_piece.freeze = true
		_piece.collision_layer = 0
		_piece.collision_mask = 0
		_held_piece = _piece.global_transform
		_held_piece.origin -= rig.grasp(false)


func _carried() -> bool:
	return is_instance_valid(_piece) and _piece.born == _serial and _piece.visible


func _release_piece(speed: Vector3, crush := false) -> void:
	if _carried():
		if crush:
			var at := _piece.global_position
			_piece.hide()
			Gore.burst_head(at, speed)
		else:
			_piece.collision_layer = Ballistics.LAYER_DEBRIS
			_piece.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_DEBRIS
			_piece.freeze = false
			_piece.linear_velocity = speed
			_piece.angular_velocity = r.global_basis.z * 9.0
	_piece = null


func _kill(zone: StringName) -> void:
	if man.alive:
		r.grip.hurt(man, 9999.0, zone)


func _jolt(much: float, stop := 0.0) -> void:
	if _cam:
		_cam.shake(much * 0.78)
	r.impulse(minf(1.0, much))
	rig.sink(0.4 * much)
	if stop > 0.0 and r.piloted:
		TimeControl.hitstop(stop, 0.08)


func _drop(v: Vector3, spin := Vector3.ZERO) -> void:
	if _loose:
		return
	_loose = true
	_victim.release()
	if man.body.gibbed:
		return
	if man.alive:
		r.grip._let_fall(man, v)
	else:
		if kind != &"drum" and kind != &"ornament":
			r.grip._out_of_the_wall(man)
		man.body.fling_spin(v, spin)


# ------------------------------------------------------------------ the seven

## A leg in each hand, upside down, and it pulls.
func _wishbone() -> void:
	if rig.passed("take"):
		Sfx.play_at(&"hk50_grab", rig.grasp(), 3.0)
		_jolt(0.35)
	if rig.passed("lift"):
		Sfx.play_at(&"hk50_creak", r.chest_position(), 4.0)
	if rig.passed("hit"):
		var cut := man.body.bone_position(&"hips")
		_kill(&"chest")
		_take_off(&"thigh_L", -r.global_basis.x * 7.0, false, true)
		for i: int in 3:
			Gore.spray(cut, (Vector3.UP * 0.5 + r.global_basis.x * (i - 1) + r.global_basis.z * 0.4).normalized(), 2.0, 20)
		Gore.spurt(cut, Vector3.UP + r.global_basis.z * 0.3, 5.0, 26, 8)
		Gore.mist(cut, Vector3.UP, 2.0)
		Sfx.play_at(&"clinch_crunch", cut, 8.0)
		Sfx.play_at(&"hk50_grab", cut, 5.0)
		_jolt(1.0, 0.08)
	if _carried():
		var flop := smoothstep(0.0, 0.25, rig.at - HK50.SHEET.at(rig.clip, "hit"))
		_piece.global_transform = Transform3D(Basis(r.global_basis.z, -0.85 * flop), rig.grasp(false)) * _held_piece
	if rig.passed("go"):
		_release_piece(-r.global_basis.x * 9.0 + Vector3.UP * 4.0)
		_drop(r.global_basis.x * 7.0 + Vector3.UP * 3.5, r.global_basis.z * -5.0)
		Sfx.play_at(&"hk50_swing", r.chest_position(), 2.0)


## One hand over the top of his skull. A quarter turn. Up.
func _skullcap() -> void:
	var body := man.body
	var top := rig.grasp(false)
	if rig.passed("take"):
		Sfx.play_at(&"hk50_grab", top, 2.0)
	if rig.passed("crack"):
		_kill(&"head")
		Sfx.play_at(&"clinch_crunch", top, 7.0)
		r.grip.mouth_blood(man, r.global_basis.x, 1.0)
		_jolt(0.6, 0.05)
	if rig.passed("hit"):
		var neck := body.head_position() - Vector3.UP * 0.12
		_take_off(&"head", Vector3.UP * 6.0, false, true)
		Gore.spurt(neck, Vector3.UP, 6.5, 34, 9)
		Gore.spray(neck, Vector3.UP + r.global_basis.z * 0.3, 1.9, 22)
		Gore.mist(neck, Vector3.UP, 1.6)
		Sfx.play_at(&"hk50_grab", neck, 5.0)
		_jolt(0.8, 0.06)
	if _carried():
		_piece.global_position = top + _held_piece.origin
	if rig.passed("pop"):
		_release_piece(Vector3.DOWN * 3.0 + r.global_basis.z * 2.0, true)
		Sfx.play_at(&"clinch_crunch", top, 8.0)
		_jolt(0.7, 0.04)
		_drop(r.global_basis.z * 1.5)


## By one ankle, over its head: one side, the other side, and again.
func _ragdoll() -> void:
	if rig.passed("take"):
		Sfx.play_at(&"hk50_grab", rig.grasp(), 4.0)
		_jolt(0.45)
	for high: String in ["high", "high2", "high3", "sling"]:
		if rig.passed(high):
			Sfx.play_at(&"hk50_swing", rig.grasp(), 3.0)
	for mark: String in ["hit", "hit2", "hit3"]:
		if not rig.passed(mark):
			continue
		var at := man.body.chest_position()
		at.y = r.global_position.y + 0.04
		r.quake(at, 2.6, 0.75)
		WallEmbed.crack_floor(at, Vector3.UP, 1.0)
		Gore.splat(at, Vector3.UP, 1.0, r.global_basis.x * 3.0)
		Gore.spray(at + Vector3.UP * 0.2, Vector3.UP + r.global_basis.z * 0.5, 1.6, 18)
		r.grip.mouth_blood(man, Vector3.UP, 1.5)
		Sfx.play_at(&"clinch_crunch", at, 6.0)
		_jolt(1.0, 0.055)
		if mark == "hit":
			_kill(&"chest")
		elif mark == "hit3":
			_take_off(&"forearm_R" if r._rng.randf() < 0.5 else &"upper_arm_L", r.global_basis.z * 6.0 + Vector3.UP * 3.0)
	if rig.passed("go"):
		_drop(r.global_basis.z * 11.0 + Vector3.UP * 4.5, r.global_basis.x * 9.0)
		Sfx.play_at(&"hk50_swing", r.chest_position(), 4.0)


## On his back on the floor, a hand on his throat, and then both fists.
func _drum() -> void:
	var body := man.body
	var throat := r.global_position + r.global_basis.z * 1.15
	if rig.passed("slam"):
		r.quake(throat, 2.8, 0.8)
		WallEmbed.crack_floor(throat, Vector3.UP, 1.05)
		r.grip.mouth_blood(man, Vector3.UP, 1.4)
		Sfx.play_at(&"clinch_crunch", throat, 4.0)
		_jolt(0.8, 0.05)
	for i: int in BEATS.size():
		if not rig.passed(BEATS[i]):
			continue
		var side := r.global_basis.x * (0.35 if i % 2 == 0 else -0.35)
		var at := body.head_position() if i % 3 else body.chest_position()
		r.grip.hurt(man, 24.0, &"head" if i % 3 else &"chest")
		if i == 4:
			_kill(&"head")
		Gore.spray(at, Vector3.UP * 0.7 + side, 1.1, 9)
		Gore.splat(Vector3(at.x, r.global_position.y + 0.03, at.z) + side * 1.4, Vector3.UP, 0.35 + 0.07 * i, side)
		Sfx.play_at(&"hk50_blow", at, 1.0 + 0.4 * i, 0.09)
		_jolt(0.34 + 0.03 * i, 0.027 if i in [0, 4, 7] else 0.0)
	if rig.passed("end"):
		var at := body.head_position()
		_kill(&"head")
		_take_off(&"head", Vector3.UP * 3.0, true)
		r.quake(throat, 3.4, 1.0)
		WallEmbed.crack_floor(throat, Vector3.UP, 1.4)
		Gore.splat(Vector3(at.x, r.global_position.y + 0.03, at.z), Vector3.UP, 1.3)
		Sfx.play_at(&"clinch_crunch", at, 8.0)
		_jolt(1.0, 0.09)
		_drop(Vector3.ZERO)


## Into the wall by the throat, and a fist through him to keep him there.
func _ornament() -> void:
	var body := man.body
	var n: Vector3 = _wall["normal"]
	var face: Vector3 = _wall["position"]
	var at := body.chest_position()
	var flat := at - n * (at - face).dot(n)
	if rig.passed("slam"):
		var on := flat
		var it: Object = _wall["collider"]
		var surface := SurfaceLibrary.shared().for_body(it, on, n)
		var what := WallEmbed.kind_of(surface)
		if what != &"":
			Fx.craters().man(what, on, n, Vector3.UP, 0.85, Gore.lamp_light(on + n * 0.15))
		WallEmbed._break_wall(on, n, what if what != &"" else &"stone", surface.particle_color, 0.8)
		Sfx.play_at(&"hk50_slam", on, 4.0)
		_jolt(0.9, 0.06)
	if rig.passed("hit"):
		_kill(&"chest")
		body.add_wound(&"chest", at, 0.10, false)
		Gore.splat(flat + n * 0.01, n, 1.5)
		Gore.splat(flat + n * 0.01 + Vector3.DOWN * 0.5, n, 1.0, Vector3.DOWN * 4.0)
		for i: int in 3:
			Gore.spray(at, (n + Vector3.UP * 0.3 + n.cross(Vector3.UP) * (i - 1)).normalized(), 1.8, 14)
		r.grip.mouth_blood(man, n, 1.8)
		WallEmbed._break_wall(flat, n, &"stone", Color(0.5, 0.46, 0.42), 1.0)
		Sfx.play_at(&"clinch_crunch", at, 8.0)
		Sfx.play_at(&"hk50_blow", at, 7.0)
		_jolt(1.0, 0.10)
	if rig.passed("go"):
		_drop(Vector3.ZERO)
		body.crater_hold = Vector2(3.0, 3.6)
		body.embed(flat, n, Vector3.UP, false)
		Gore.spurt(at, n + Vector3.DOWN * 0.2, 3.6, 26, 9)
		Gore.smear(flat + Vector3.DOWN * 0.3, n, Vector3.DOWN * 3.0, 0.9, 0.22)
		Sfx.play_at(&"hk50_grab", at, 3.0)


## Let go of, and hit before he's fallen an inch.
func _headhunter() -> void:
	if rig.passed("release"):
		Sfx.play_at(&"hk50_swing", rig.grasp(false), 2.0)
	if rig.passed("hit"):
		var body := man.body
		var at := body.head_position()
		var front := (r.global_basis.z * 0.52 + r.global_basis.x * 0.85).normalized()
		_kill(&"head")
		_take_off(&"head", front * 24.0 + Vector3.UP * 3.5)
		Gore.spray(at, front + Vector3.UP * 0.2, 2.2, 26)
		Gore.spurt(at - Vector3.UP * 0.1, Vector3.UP + front * 0.4, 5.5, 30, 8)
		Sfx.play_at(&"hk50_blow", at, 9.0, 0.03)
		Sfx.play_at(&"clinch_crunch", at, 6.0)
		_jolt(1.0, 0.11)
		_drop(front * 2.4, -r.global_basis.z * 3.6)


## The tail has him by the neck, up where it can look at him.
func _hanging() -> void:
	if rig.passed("crack"):
		_kill(&"head")
		Sfx.play_at(&"clinch_crunch", rig.tail_grasp(), 8.0)
		r.grip.mouth_blood(man, Vector3.DOWN, 1.2)
		_jolt(0.6, 0.06)
	if rig.passed("hit"):
		Sfx.play_at(&"hk50_piston", rig.tail_grasp(), 2.0)
		_jolt(0.4)
	if rig.passed("go"):
		_drop(-r.global_basis.z * 2.0)


# ------------------------------------------------------------------ the camera

## Give the body room to travel. The same camera as the operative executions
## sweeps both sides for obstacles and only widens if the action needs it.
func _film() -> void:
	_cam = _stage.cam
	_cam.lead = 1.0
	_cam.keep_y = 0.80
	_cam.keep.append(_focus)
	var end := _at("free")
	var hit := _at("hit")
	match kind:
		&"wishbone":
			_cam.shot(0, Vector3(2.92, 1.45, 3.12), Vector3(0.0, 1.47, 0.86), 49)
			_cam.shot(0.53, Vector3(2.32, 1.10, 4.41), Vector3(0.0, 1.13, 1.18), 59)
			_cam.shot(hit, Vector3(0.72, 0.65, 4.09), Vector3(0, 1.58, 0.95), 54, -2)
			_cam.shot(end, Vector3(-0.58, 1.23, 4.24), Vector3(0.05, 1.17, 0.6), 56)
		&"skullcap":
			_cam.shot(0, Vector3(-2.7, 1.63, 2.72), Vector3(0, 1.57, 0.82), 48)
			_cam.shot(_at("crack"), Vector3(-1.82, 1.95, 1.98), Vector3(0.08, 1.78, 0.91), 39, 2)
			_cam.shot(hit + 0.20, Vector3(-1.53, 1.54, 3.08), Vector3(0, 1.88, 0.9), 58)
			_cam.shot(_at("pop"), Vector3(-0.93, 1.26, 3.04), Vector3(0, 1.68, 0.86), 50)
			_cam.shot(end, Vector3(-0.72, 1.12, 3.32), Vector3(0, 1.24, 0.79), 55)
		&"ragdoll":
			_cam.shot(0, Vector3(2.75, 1.65, 3.92), Vector3(0, 1.40, 0.87), 50)
			_cam.shot(_at("take"), Vector3(1.90, 1.35, 4.90), Vector3(0, 1.2, 1.18), 57)
			_cam.shot(_at("high"), Vector3(0.77, 1.46, 5.06), Vector3(0.16, 1.37, 0.81), 54)
			_cam.shot(hit, Vector3(0.47, 1.26, 4.99), Vector3(0.46, 1.15, 0.95), 55, 1.5)
			_cam.shot(_at("hit2"), Vector3(-0.16, 1.03, 4.93), Vector3(-0.48, 1.16, 0.9), 56, -1.5)
			_cam.shot(_at("hit3"), Vector3(-0.73, 0.94, 4.88), Vector3(0.45, 1.14, 0.9), 56, 1.5)
			_cam.shot(_at("go"), Vector3(-3.49, 1.3, 3.12), Vector3(0, 1.47, 0.84), 49)
			_cam.shot(end, Vector3(-4.02, 1.67, 2.86), Vector3(0, 1.12, 1.31), 51)
		&"drum":
			_cam.shot(0, Vector3(3.13, 1.76, 2.62), Vector3(0, 1.56, 0.78), 50)
			_cam.shot(0.20, Vector3(3.06, 1.77, 2.61), Vector3(0, 1.58, 0.81), 51)
			_cam.shot(_at("slam"), Vector3(2.68, 1.33, 2.38), Vector3(0, 0.78, 0.83), 51)
			_cam.shot(_at("hit4"), Vector3(1.87, 1.67, 2.43), Vector3(0, 0.58, 0.94), 50, -2)
			_cam.shot(_at("hit8"), Vector3(1.03, 1.91, 2.58), Vector3(0, 0.57, 1.04), 53)
			_cam.shot(_at("end") - 0.18, Vector3(1.46, 1.24, 3.38), Vector3(0, 1.15, 0.78), 54)
			_cam.shot(_at("end") + 0.08, Vector3(1.77, 0.74, 2.93), Vector3(0, 0.61, 1.08), 46, 1.5)
			_cam.shot(end, Vector3(2.20, 0.79, 3.05), Vector3(0, 0.77, 0.84), 50)
		&"ornament":
			_cam.shot(0, Vector3(-3.54, 1.13, 0.50), Vector3(0, 1.40, 0.76), 48)
			_cam.shot(_at("slam"), Vector3(-2.99, 1.68, 0.77), Vector3(0, 1.52, 0.92), 47)
			_cam.shot(hit, Vector3(-2.25, 1.31, 1.13), Vector3(0, 1.52, 1.04), 47)
			_cam.shot(end, Vector3(-2.49, 1.03, -0.4), Vector3(0, 1.46, 1.02), 49)
		&"headhunter":
			_cam.shot(0, Vector3(3.16, 1.5, 2.06), Vector3(0, 1.52, 0.72), 48)
			_cam.shot(hit, Vector3(2.16, 1.81, 2.76), Vector3(0.0, 1.81, 0.9), 42, -2)
			_cam.shot(end, Vector3(1.00, 1.05, 3.59), Vector3(0.51, 1.14, 1.09), 54)
		&"hanging":
			_cam.shot(0, Vector3(-3.53, 1.41, 1.85), Vector3(-0.51, 1.18, -0.49), 51)
			_cam.shot(0.53, Vector3(-2.78, 1.30, 2.77), Vector3(-0.54, 1.52, 0.12), 48)
			_cam.shot(hit, Vector3(-1.28, 1.37, 2.88), Vector3(-0.60, 1.82, 0.22), 44, 2)
			_cam.shot(end, Vector3(-2.32, 1.15, 3.33), Vector3(-0.46, 1.15, -0.06), 52)
	SmoothMotion.off(_cam)
	_cam.pick_side(_stage)
	_shoot(0.0)
	_cam.make_current()


func _at(mark: String) -> float:
	return HK50.SHEET.at(rig.clip, mark)


func _shoot(real: float) -> void:
	if _loose:
		_cam.keep.clear()
	else:
		_focus.offset = r.to_local(man.body.chest_position())
	_cam.update(_stage, rig.at, real)
