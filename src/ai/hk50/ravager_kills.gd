class_name RavagerKills
extends RefCounted
## Seven ways it finishes a man (docs/design.md §8.8l), seen from outside. Each
## is one clip with moments in it (data/enemies/hk50/clips.tres). He is the same
## limp body the grip had, only now the parts of him the clip has hold of are
## pinned to its real hands, step by step, so he bends, swings and comes apart
## where it pulls. With gore below Maximum nothing comes off him.

## Where the camera starts and ends round it, in its own frame: degrees off its
## front, metres away, metres up. Then what it looks at, and its lens.
class Shot:
	var turn: Vector2
	var away: Vector2
	var high: Vector2
	var look: float
	var lens: float

	func _init(from_to: Vector2, near: Vector2, up: Vector2, at: float, fov: float) -> void:
		turn = from_to
		away = near
		high = up
		look = at
		lens = fov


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
var _cam: Camera3D
var _shot: Shot
var _mirror := 1.0
var _wall := {}
var _legs := {}
var _piece: RigidBody3D
var _clock := 0.0
var _jar := 0.0
var _floor_y := 0.0
var _dead := false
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
	if busy() or who == null or not is_instance_valid(who):
		return
	if not r.grip.has(who) and not r.grip.take(who):
		return
	_wall = _wall_ahead()
	kind = _pick(who == r.grip.tail and r.grip.hand != who)
	last = kind
	man = who
	r.grip.lend(who)
	_recent.append(kind)
	if _recent.size() > 4:
		_recent.pop_front()
	_clock = 0.0
	_jar = 0.0
	_dead = false
	_loose = false
	_piece = null
	_legs.clear()
	_floor_y = r.global_position.y
	r.moves.still()
	rig.act(CLIPS[kind], 0.12)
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
	var who := man
	_end()
	if is_instance_valid(who) and not who.body.gibbed and not _loose:
		r.grip._lose(who)
		r.grip._let_fall(who, Vector3.ZERO)


func _end() -> void:
	kind = &""
	man = null
	_piece = null
	if is_instance_valid(_cam):
		_cam.queue_free()
		_cam = null
		if is_instance_valid(r.player):
			r.player.camera().make_current()


func _finish() -> void:
	var who := man
	var spent := _loose
	_end()
	if is_instance_valid(who) and not spent:
		r.grip._lose(who)
		r.grip._let_fall(who, Vector3.ZERO)
	# Fed: the nanites get the metal back out of what's left of him.
	r._set_health(r.health + r.ravager.feeds_hull * r.config.health)
	r.link_left = minf(r.link_duration, r.link_left + r.ravager.feeds_link) if r.hacked else r.link_left
	if r.pilot is RavagerPilot:
		(r.pilot as RavagerPilot).face(r.rotation.y + PI)
		r.pilot.frame(0.0)
	r.moves._free(0.2)


# ------------------------------------------------------------------ one step of it

func step(delta: float) -> void:
	_clock += delta
	if man and not is_instance_valid(man):
		man = null
	r.velocity = Vector3(0.0, 0.0 if r.is_on_floor() else r.velocity.y - r.ravager.gravity * delta, 0.0)
	if kind == &"ornament" and not _wall.is_empty() and rig.at < HK50.SHEET.at(rig.clip, "slam"):
		_square_up(delta)
	r.move_and_slide()
	rig.step(delta, Vector3.ZERO, 0.0, r.is_on_floor())
	if man:
		if not man.alive and man.body.tumbling:
			man.body.let_tumble_go()
		if not _loose:
			man.body.hold_awake = true
			if man.body.frozen:
				man.body.unfreeze()
		call(StringName("_" + String(kind)), delta)
	_jar *= exp(-delta * 7.0)
	if is_instance_valid(_cam):
		_shoot(delta)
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

## Pulls the point `held` of him, on this bone, to `goal` over the step.
func _pin(bone: StringName, held: Vector3, goal: Vector3, delta: float, k := 0.9) -> void:
	var pb := man.body.ragdoll_body(bone)
	if pb and pb.collision_layer != 0:
		pb.linear_velocity = ((goal - held) / maxf(delta, 0.001) * k).limit_length(42.0)
		pb.angular_velocity *= 0.86


func _by_the_neck(at: Vector3, delta: float) -> void:
	r.grip._hang(man, at, delta, true)


func _by_the_foot(foot: StringName, shin: StringName, at: Vector3, delta: float) -> void:
	_pin(shin, man.body.bone_position(foot), at, delta, minf(0.9, 0.2 + _clock * 1.6))


## Turned to lie or stand this way: his spine along `up`, his chest to `face`.
func _set_way(up: Vector3, face: Vector3, much: float) -> void:
	var pb := man.body.ragdoll_body(&"chest")
	if pb == null:
		return
	var want := Basis(up.cross(face).normalized(), up, face).orthonormalized()
	var sk := man.body.skeleton
	var rest := sk.get_bone_global_rest(sk.find_bone(&"chest")).basis.orthonormalized()
	var turn := (want * rest * pb.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	if turn.w < 0.0:
		turn = -turn
	pb.angular_velocity = turn.get_axis() * turn.get_angle() * 24.0 * much if turn.get_angle() > 0.001 else Vector3.ZERO


## The bit that came off goes with the hand that took it.
func _carry(at: Vector3, delta: float) -> void:
	if is_instance_valid(_piece) and _piece.visible:
		_piece.linear_velocity = ((at - _piece.global_position) / maxf(delta, 0.001) * 0.9).limit_length(40.0)
		_piece.angular_velocity *= 0.8


func _take_off(seg: StringName, v: Vector3, destroy := false) -> void:
	if not Gore.is_maximum() or man.boss:
		return
	if man.sever(seg, v, destroy) and not destroy:
		_piece = man.body.last_piece


func _kill(zone: StringName) -> void:
	if _dead:
		return
	_dead = true
	r.grip.hurt(man, 9999.0, zone)


func _jolt(much: float, stop := 0.0) -> void:
	_jar = maxf(_jar, much)
	r.impulse(minf(1.0, much))
	rig.sink(0.4 * much)
	if stop > 0.0 and r.piloted:
		TimeControl.hitstop(stop, 0.08)


func _drop(v: Vector3, spin := Vector3.ZERO) -> void:
	if _loose:
		return
	_loose = true
	r.grip._lose(man)
	if man.body.gibbed:
		return
	if man.alive:
		r.grip._let_fall(man, v)
	else:
		man.body.fling_spin(v, spin)


# ------------------------------------------------------------------ the seven

## A leg in each hand, upside down, and it pulls.
func _wishbone(delta: float) -> void:
	var body := man.body
	if rig.at < HK50.SHEET.at(rig.clip, "take"):
		_by_the_neck(rig.grasp(true), delta)
		return
	if _legs.is_empty():
		# Whichever leg is nearer each hand.
		var here := (body.bone_position(&"foot.L") - body.bone_position(&"foot.R")).dot(r.global_basis.x) >= 0.0
		_legs = {"near": ".L" if here else ".R", "far": ".R" if here else ".L"}
		_clock = 0.0
	var near: String = _legs["near"]
	var far: String = _legs["far"]
	if not _loose:
		_by_the_foot(StringName("foot" + near), StringName("shin" + near), rig.grasp(true), delta)
	if not _dead:
		_by_the_foot(StringName("foot" + far), StringName("shin" + far), rig.grasp(false), delta)
	else:
		_carry(rig.grasp(false), delta)
	if rig.at > 0.62 and not _dead and fmod(_clock, 0.12) < delta:
		Sfx.play_at(&"hk50_creak", r.chest_position(), -2.0)
		_jar = maxf(_jar, 0.25)
	if rig.passed("hit"):
		var cut := body.bone_position(&"hips")
		_kill(&"chest")
		_take_off(StringName("thigh_" + far.right(1)), -r.global_basis.x * 7.0)
		for i: int in 3:
			Gore.spray(cut, (Vector3.UP * 0.5 + r.global_basis.x * (i - 1) + r.global_basis.z * 0.4).normalized(), 2.0, 20)
		Gore.spurt(cut, Vector3.UP + r.global_basis.z * 0.3, 5.0, 26, 8)
		Gore.mist(cut, Vector3.UP, 2.0)
		Sfx.play_at(&"clinch_crunch", cut, 8.0)
		Sfx.play_at(&"hk50_grab", cut, 5.0)
		_jolt(1.0, 0.08)
	if rig.passed("go"):
		if is_instance_valid(_piece):
			_piece.linear_velocity = -r.global_basis.x * 9.0 + Vector3.UP * 4.0
			_piece = null
		_drop(r.global_basis.x * 7.0 + Vector3.UP * 3.5, r.global_basis.z * -5.0)
		Sfx.play_at(&"hk50_swing", r.chest_position(), 2.0)


## One hand over the top of his skull. A quarter turn. Up.
func _skullcap(delta: float) -> void:
	var body := man.body
	if not _loose:
		_by_the_neck(rig.grasp(true), delta)
	var head := body.ragdoll_body(&"head")
	var top := rig.grasp(false)
	if not body.severed.has(&"head") and rig.at > HK50.SHEET.at(rig.clip, "take") and head:
		_pin(&"head", body.head_position() + Vector3.UP * 0.06, top, delta, 0.35)
	if rig.passed("crack"):
		_kill(&"head")
		if head:
			head.angular_velocity = Vector3.UP * 26.0
		Sfx.play_at(&"clinch_crunch", top, 7.0)
		r.grip.mouth_blood(man, r.global_basis.x, 1.0)
		_jolt(0.6, 0.05)
	if rig.passed("hit"):
		var neck := body.head_position() - Vector3.UP * 0.12
		_take_off(&"head", Vector3.UP * 6.0)
		Gore.spurt(neck, Vector3.UP, 6.5, 34, 9)
		Gore.spray(neck, Vector3.UP + r.global_basis.z * 0.3, 1.9, 22)
		Gore.mist(neck, Vector3.UP, 1.6)
		Sfx.play_at(&"hk50_grab", neck, 5.0)
		_jolt(0.8, 0.06)
	_carry(top, delta)
	if rig.passed("pop"):
		if is_instance_valid(_piece):
			Gore.burst_head(_piece.global_position, Vector3.DOWN * 3.0 + r.global_basis.z * 2.0)
			_piece.hide()
			_piece = null
		Sfx.play_at(&"clinch_crunch", top, 8.0)
		_jolt(0.7, 0.04)
		_drop(r.global_basis.z * 1.5)


## By one ankle, over its head: one side, the other side, and again.
func _ragdoll(delta: float) -> void:
	if rig.at < HK50.SHEET.at(rig.clip, "take"):
		_by_the_neck(rig.grasp(true), delta)
		return
	if _legs.is_empty():
		_legs = {"near": ".L"}
		_clock = 0.0
	if not _loose:
		_by_the_foot(&"foot.L", &"shin.L", rig.grasp(true), delta)
	for mark: String in ["hit", "hit2", "hit3"]:
		if not rig.passed(mark):
			continue
		var body := man.body
		var at := body.mass_centre()
		at.y = _floor_y + 0.04
		# He hits all along his length, not just where the hand is.
		for bone: StringName in [&"chest", &"head", &"hips", &"spine"]:
			var pb := body.ragdoll_body(bone)
			if pb and pb.collision_layer != 0:
				pb.linear_velocity = Vector3(pb.linear_velocity.x * 0.2, minf(-6.0, (_floor_y + 0.12 - pb.global_position.y) / maxf(delta, 0.001) * 0.7), pb.linear_velocity.z * 0.2)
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
func _drum(delta: float) -> void:
	var body := man.body
	if rig.at < HK50.SHEET.at(rig.clip, "slam"):
		_by_the_neck(rig.grasp(true), delta)
		return
	var front := r.global_basis.z
	var throat := r.global_position + front * 0.95
	throat.y = _floor_y
	if not _loose:
		_pin(&"chest", body.bone_position(&"chest"), throat - front * 0.16 + Vector3.UP * 0.15, delta, 0.6)
		_pin(&"hips", body.bone_position(&"hips"), throat - front * 0.62 + Vector3.UP * 0.13, delta, 0.5)
		_set_way(front, Vector3.UP, 0.6)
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
		var pb := body.ragdoll_body(&"head" if i % 3 else &"chest")
		if pb:
			pb.angular_velocity += front * (9.0 if i % 2 == 0 else -9.0)
		r.grip.hurt(man, 24.0, &"head")
		if i == 4:
			_kill(&"head")
		Gore.spray(at, Vector3.UP * 0.7 + side, 1.1, 9)
		Gore.splat(Vector3(at.x, _floor_y + 0.03, at.z) + side * 1.4, Vector3.UP, 0.35 + 0.07 * i, side)
		Sfx.play_at(&"hk50_blow", at, 1.0 + 0.4 * i, 0.09)
		_jolt(0.4 + 0.03 * i)
	if rig.passed("end"):
		var at := body.head_position()
		_kill(&"head")
		_take_off(&"head", Vector3.UP * 3.0, true)
		r.quake(throat, 3.4, 1.0)
		WallEmbed.crack_floor(throat, Vector3.UP, 1.4)
		Gore.splat(Vector3(at.x, _floor_y + 0.03, at.z), Vector3.UP, 1.3)
		Sfx.play_at(&"clinch_crunch", at, 8.0)
		_jolt(1.0, 0.09)
		_drop(Vector3.ZERO)


## Into the wall by the throat, and a fist through him to keep him there.
func _ornament(delta: float) -> void:
	var body := man.body
	if rig.at < HK50.SHEET.at(rig.clip, "slam") or _wall.is_empty():
		_by_the_neck(rig.grasp(true), delta)
		return
	var n: Vector3 = _wall["normal"]
	if rig.passed("slam"):
		var on := rig.grasp(true)
		var face: Vector3 = _wall["position"]
		on -= n * (on - face).dot(n)
		on -= Vector3.UP * RavagerGrip.NECK_UP
		var it: Object = _wall["collider"]
		var surface := SurfaceLibrary.shared().for_body(it, on, n)
		var what := WallEmbed.kind_of(surface)
		if what != &"":
			Fx.craters().man(what, on, n, Vector3.UP, 0.85, Gore.lamp_light(on + n * 0.15))
		WallEmbed._break_wall(on, n, what if what != &"" else &"stone", surface.particle_color, 0.8)
		_loose = true
		r.grip._lose(man)
		body.crater_hold = Vector2(3.6, 4.4)
		body.embed(on, n, Vector3.UP, false)
		_jolt(0.9, 0.06)
	if rig.passed("hit"):
		var at := rig.grasp(false)
		_kill(&"chest")
		body.add_wound(&"chest", at, 0.10, false)
		var flat := at - n * (at - body._in_at).dot(n)
		Gore.splat(flat + n * 0.01, n, 1.5)
		Gore.splat(flat + n * 0.01 + Vector3.DOWN * 0.5, n, 1.0, Vector3.DOWN * 4.0)
		for i: int in 3:
			Gore.spray(at, (n + Vector3.UP * 0.3 + n.cross(Vector3.UP) * (i - 1)).normalized(), 1.8, 14)
		r.grip.mouth_blood(man, n, 1.8)
		WallEmbed._break_wall(flat, n, &"stone", Color(0.5, 0.46, 0.42), 1.0)
		Sfx.play_at(&"clinch_crunch", at, 8.0)
		Sfx.play_at(&"hk50_blow", at, 7.0)
		body.drive_deeper(3.0)
		_jolt(1.0, 0.10)
	if rig.passed("go"):
		var at := body.chest_position()
		Gore.spurt(at, n + Vector3.DOWN * 0.2, 3.6, 26, 9)
		Gore.smear(at - n * (at - body._in_at).dot(n) + Vector3.DOWN * 0.3, n, Vector3.DOWN * 3.0, 0.9, 0.22)
		Sfx.play_at(&"hk50_grab", at, 3.0)


## Let go of, and hit before he's fallen an inch.
func _headhunter(delta: float) -> void:
	if not _loose:
		_by_the_neck(rig.grasp(true), delta)
	if rig.passed("hit"):
		var body := man.body
		var at := body.head_position()
		var front := r.global_basis.z
		_kill(&"head")
		_take_off(&"head", front * 24.0 + Vector3.UP * 3.5)
		_piece = null
		Gore.spray(at, front + Vector3.UP * 0.2, 2.2, 26)
		Gore.spurt(at - Vector3.UP * 0.1, Vector3.UP + front * 0.4, 5.5, 30, 8)
		Sfx.play_at(&"hk50_blow", at, 9.0, 0.03)
		Sfx.play_at(&"clinch_crunch", at, 6.0)
		_jolt(1.0, 0.11)
	if rig.passed("go"):
		_drop(r.global_basis.z * 1.0 + Vector3.UP * 0.4)


## The tail has him by the neck, up where it can look at him.
func _hanging(delta: float) -> void:
	if not _loose:
		_by_the_neck(rig.tail_grasp(), delta)
	if rig.passed("crack"):
		var head := man.body.ragdoll_body(&"head")
		if head:
			head.angular_velocity = r.global_basis.z * 30.0
		_kill(&"head")
		Sfx.play_at(&"clinch_crunch", rig.tail_grasp(), 8.0)
		r.grip.mouth_blood(man, Vector3.DOWN, 1.2)
		_jolt(0.6, 0.06)
	if rig.passed("go"):
		_drop(-r.global_basis.z * 2.0)


# ------------------------------------------------------------------ the camera

func _film() -> void:
	match kind:
		&"wishbone":
			_shot = Shot.new(Vector2(34, 12), Vector2(3.5, 3.0), Vector2(1.0, 1.5), 1.55, 52.0)
		&"skullcap":
			_shot = Shot.new(Vector2(58, 40), Vector2(3.0, 2.5), Vector2(1.7, 2.1), 1.75, 48.0)
		&"ragdoll":
			_shot = Shot.new(Vector2(30, -8), Vector2(3.6, 3.3), Vector2(0.7, 1.2), 1.25, 60.0)
		&"drum":
			_shot = Shot.new(Vector2(64, 40), Vector2(3.7, 3.0), Vector2(1.5, 1.0), 0.9, 56.0)
		&"ornament":
			_shot = Shot.new(Vector2(112, 78), Vector2(3.2, 2.7), Vector2(1.7, 1.4), 1.45, 52.0)
		&"headhunter":
			_shot = Shot.new(Vector2(78, 62), Vector2(3.6, 3.2), Vector2(1.6, 1.5), 1.6, 50.0)
		_:
			_shot = Shot.new(Vector2(146, 118), Vector2(3.6, 3.1), Vector2(1.8, 2.0), 1.8, 50.0)
	# Whichever side has the room.
	_mirror = 1.0
	if _room(1.0) < _room(-1.0) - 0.3:
		_mirror = -1.0
	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.fov = _shot.lens
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	r.get_parent().add_child(_cam)
	_shoot(0.0)
	_cam.make_current()


func _focus() -> Vector3:
	return r.global_position + r.global_basis.z * 0.55 + Vector3.UP * _shot.look


func _spot(side: float, k: float) -> Vector3:
	var turn := deg_to_rad(lerpf(_shot.turn.x, _shot.turn.y, k)) * side
	return r.global_position + (r.global_basis.z.rotated(Vector3.UP, turn)) * lerpf(_shot.away.x, _shot.away.y, k) \
			+ Vector3.UP * lerpf(_shot.high.x, _shot.high.y, k)


func _room(side: float) -> float:
	var from := _focus()
	var to := _spot(side, 0.5)
	return _short_of(from, to).distance_to(from)


func _short_of(from: Vector3, to: Vector3) -> Vector3:
	var hit := r.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, RavagerMoves.SOLID))
	if hit.is_empty():
		return to
	var on: Vector3 = hit["position"]
	return on + (from - on).normalized() * 0.22


func _shoot(_delta: float) -> void:
	var k := smoothstep(0.0, 1.0, clampf(rig.at / HK50.SHEET.at(rig.clip, "free", 2.0), 0.0, 1.0))
	var from := _focus()
	var at := _short_of(from, _spot(_mirror, k))
	var shake := Vector3(sin(_clock * 71.0), cos(_clock * 83.0), sin(_clock * 97.0)) * 0.05 * _jar * Settings.motion_scale()
	_cam.global_transform = Transform3D(Basis.IDENTITY, at + shake).looking_at(from + shake * 0.4, Vector3.UP)
	_cam.rotate_object_local(Vector3.BACK, sin(_clock * 60.0) * 0.012 * _jar * Settings.motion_scale())
	_cam.fov = _shot.lens - 5.0 * k + 3.0 * _jar
