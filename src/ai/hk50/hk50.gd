class_name HK50
extends HK09
## The Ravager's body (docs/design.md §8.8l). It weighs 460 kg and it has to look
## it: the clips are made from the loads on its hands and feet
## (raw_assets/characters/hunter_killer_ravager/gait.py), and what the clips can't
## know is laid over them here. The trunk leans into a start and out of a stop on
## springs, banks through a turn, and sinks when something heavy lands. Whatever
## touches the ground is heard and felt where it touches.

## One hand (0, 1: left, right) or foot (2, 3) took the weight. `load`: 0..1.
signal tread(limb: int, load: float, at: Vector3)

const SHEET: RavagerClips = preload("res://data/enemies/hk50/clips.tres")
const GAITS: Array[StringName] = [&"Stalk", &"Lope", &"Gallop"]
## The same three with a man in its left hand: up on its feet, the right hand free.
## How far the arm with a man in it goes down and out (radians).
const ASIDE := Vector2(0.10, 0.34)
const LADEN: Array[StringName] = [&"HoldWalk", &"HoldWalk", &"HoldRun"]
## Up into the next gait at this speed, back down a little under it.
const SHIFT_UP: Array[float] = [3.3, 8.6]
const SHIFT_DOWN: Array[float] = [2.7, 7.4]
const LIMBS: Array[StringName] = [&"Middle1.L", &"Middle1.R", &"Toe.L", &"Toe.R"]
## How much of the load each limb takes in the three gaits.
const LOADS: Array[float] = [0.34, 0.62, 1.0]
## The foot's path through each gait, sampled once: its place under the hips when
## the arms are busy with something else.
const SAMPLES := 24
## Ape hips over the floor, for hanging on a wall.
const CHEST := 1.05

## What it's doing: a gait, or one of the moves.
var clip := &"Idle"
## Seconds into it, and where the last step left it.
var at := 0.0
var was := 0.0
var rate := 1.0
var acting := false
## 0..1, the way through the present stride, kept from gait to gait.
var phase := 0.0
var gait := 0
## A man in its hand: other gaits, and it stands up to them.
var laden := false:
	set(v):
		if v != laden:
			laden = v
			if not acting:
				_start(_clip_now(), 0.2, phase * SHEET.length(_clip_now()) if gait >= 0 else 0.0)
## Where it looks, in the world, when its head is free.
var gaze := Vector3.INF
## 0..1: it's hanging on a wall in front of it, going up.
var wall := 0.0
## How far the wires glow, and the lamps with them.
var rage := 0.0
var lamps := 1.0

var _aside := 0.0
var _lean := Vector2.ZERO
var _lean_v := Vector2.ZERO
var _sink := 0.0
var _sink_v := 0.0
## How far round it is, on its own axis.
var whirl := 0.0
var _whirling := false
var _jolt := Vector2.ZERO
var _jolt_v := Vector2.ZERO
var _last_v := Vector3.ZERO
var _feel := Vector3.ZERO
var _head := Vector2.ZERO
var _ends: Array[int] = []
var _feet: Array[Array] = [[], []]
var _paint: RavagerPlating
var _burn := Vector2(-1.0, -1.0)

@onready var _hull: MeshInstance3D = _model.find_child("HK-50", true, false)
@onready var _reach: MeshInstance3D = _model.find_child("HK-50 Arms", true, false)


func _init() -> void:
	paces = [6.0, 0.0, 12.0, 12.0]
	_shell_name = "HK-50"
	_paint = RavagerPlating.new()
	plating = _paint


func _ready() -> void:
	plating.dress(_model)
	# Only its pilot sees this one (RavagerView).
	(_model.find_child("HK-50 Tail", true, false) as MeshInstance3D).hide()
	for part: MeshInstance3D in [_hull, _reach]:
		Settings.adaptive.track(part, AdaptiveResolution.ACTORS)
	for limb: StringName in LIMBS:
		_ends.append(_skeleton.find_bone(limb))
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for name_now: StringName in _player.get_animation_list():
		_player.get_animation(name_now).loop_mode = Animation.LOOP_LINEAR if SHEET.loops(name_now) else Animation.LOOP_NONE
	_sample_feet()
	idle(0.0)


# ------------------------------------------------------------------ clips

## One of the moves, from `blend` seconds out of whatever it was doing.
func act(move: StringName, blend := 0.07, speed := 1.0, from := 0.0) -> void:
	acting = true
	_start(move, blend, from)
	rate = speed


## Back on its hands and feet.
func rest(blend := 0.16) -> void:
	if acting:
		acting = false
		_start(_clip_now(), blend, phase * SHEET.length(_clip_now()) if gait >= 0 else 0.0)


func idle(blend := 0.2) -> void:
	acting = false
	gait = -1
	_start(_clip_now(), blend, 0.0)


## What its legs are doing when nothing else is.
func _clip_now() -> StringName:
	if gait < 0:
		return &"Hold" if laden else &"Idle"
	return LADEN[gait] if laden else GAITS[gait]


func _start(next: StringName, blend: float, from: float) -> void:
	clip = next
	rate = 1.0
	at = from
	was = from - 0.0001
	_player.play(next, blend)
	_player.seek(from, blend <= 0.0)
	_player.advance(0.0)


## The clip has gone past this moment since the last step.
func passed(mark: String) -> bool:
	var t := SHEET.at(clip, mark, -1.0)
	return t >= 0.0 and was < t and at >= t


## The seconds left before a named moment, at the speed it's running.
func until(mark: String) -> float:
	return maxf(0.0, SHEET.at(clip, mark, 0.0) - at) / maxf(rate, 0.01)


func done() -> bool:
	return acting and not SHEET.loops(clip) and at >= SHEET.length(clip) - 0.001


## One step of it all: the clip or the gait, then the weight on top.
## `velocity` and `turn` (rad/s) in the world, `planted`: it has ground under it.
func step(delta: float, velocity: Vector3, turn: float, planted: bool) -> void:
	if delta <= 0.0:
		return
	var local := global_basis.inverse() * velocity
	var flat := Vector2(local.x, local.z)
	was = at
	if acting:
		at += delta * rate
		_player.advance(delta * rate)
		if SHEET.loops(clip) and at >= SHEET.length(clip):
			at = fmod(at, SHEET.length(clip))
			was = at - delta * rate
		if gait >= 0:
			phase = fposmod(phase + delta * _cadence(flat), 1.0)
		if planted and flat.length() > 1.2 and wall <= 0.0:
			_run_under(flat, minf(1.0, (flat.length() - 1.2) / 2.0))
	else:
		_travel(delta, flat, turn)
	_weigh(delta, local, turn, planted)
	_look(delta)
	_bear(delta)


## Strides a second. Backwards the clip runs backwards.
func _cadence(flat: Vector2) -> float:
	var steps: StringName = LADEN[maxi(gait, 0)] if laden else GAITS[maxi(gait, 0)]
	var own: float = SHEET.at(steps, "speed", 6.0)
	var pace := clampf(flat.length() / own, 0.45, 1.42)
	return pace / SHEET.length(steps) * (-1.0 if flat.y < -0.4 * absf(flat.x) - 0.1 else 1.0)


func _travel(delta: float, flat: Vector2, turn: float) -> void:
	var speed := flat.length()
	var next := gait
	if speed < 0.35:
		next = -1
	elif gait < 0:
		next = 0 if speed < SHIFT_UP[0] else (1 if speed < SHIFT_UP[1] else 2)
	elif gait < 2 and speed > SHIFT_UP[gait]:
		next = gait + 1
	elif gait > 0 and speed < SHIFT_DOWN[gait - 1]:
		next = gait - 1
	if next != gait:
		if gait < 0:
			phase = 0.0
		gait = next
		if gait >= 0:
			_start(_clip_now(), 0.17 if gait < 2 else 0.12, phase * SHEET.length(_clip_now()))
	if gait < 0:
		# Standing: shuffles round in place rather than spinning on the spot.
		var want := _clip_now()
		if not laden and absf(turn) > 0.7:
			want = &"TurnL" if turn > 0.0 else &"TurnR"
		if want != clip:
			_start(want, 0.18, 0.0)
		var pace := 1.0 if clip == _clip_now() else clampf(absf(turn) / 2.2, 0.7, 1.7)
		at += delta * pace
		_player.advance(delta * pace)
		for mark: String in ["step", "step2"]:
			if passed(mark):
				_tread(0 if mark == "step" else 1, 0.25)
				_tread(3 if mark == "step" else 2, 0.2)
		if at >= SHEET.length(clip):
			at = fmod(at, SHEET.length(clip))
		return
	var before := phase
	var turnover := _cadence(flat) * delta
	phase = fposmod(phase + turnover, 1.0)
	at = phase * SHEET.length(clip)
	_player.advance(turnover * SHEET.length(clip))
	var landings := SHEET.steps(clip)
	for limb: int in 4:
		if laden and limb == 1:
			continue  # it has three to stand on
		if _between(before, turnover, landings[limb]):
			_tread(1 if laden and limb == 0 else limb, LOADS[gait] * (1.0 if limb < 2 else 0.72))


static func _between(from: float, moved: float, mark: float) -> bool:
	var ahead := fposmod(mark - from, 1.0) if moved >= 0.0 else fposmod(from - mark, 1.0)
	return ahead > 0.0 and ahead <= absf(moved)


func _tread(limb: int, load: float) -> void:
	var on := end(limb)
	tread.emit(limb, load, on)
	footfall.emit(Mode.SPRINT if load > 0.8 else Mode.WALK, limb % 2 == 0, on)


## A hand or a foot, in the world.
func end(limb: int) -> Vector3:
	return _skeleton.to_global(_skeleton.get_bone_global_pose(_ends[limb]).origin)


## Where a hand closes: between the thumb and the middle finger.
func grasp(left := true) -> Vector3:
	var side := ".L" if left else ".R"
	return (bone(StringName("Middle2" + side)).origin + bone(StringName("Thumb2" + side)).origin) * 0.5


## Where the tail closes.
func tail_grasp() -> Vector3:
	return bone(&"TailGrip2").origin


func bone(which: StringName) -> Transform3D:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(which))


# ------------------------------------------------------------------ the legs keep running

func _sample_feet() -> void:
	for g: int in GAITS.size():
		var path: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
		var turns: Array[Array] = [[], []]
		_player.play(GAITS[g], 0.0)
		for i: int in SAMPLES:
			_player.seek(SHEET.length(GAITS[g]) * i / SAMPLES, true)
			for side: int in 2:
				var ankle := _skeleton.get_bone_global_pose(_skeleton.find_bone("Spring.L" if side == 0 else "Spring.R"))
				path[side].append(ankle.origin)
				turns[side].append(ankle.basis.get_rotation_quaternion())
		_feet[0].append(path)
		_feet[1].append(turns)


## A blow thrown on the run: the arms have the clip, the legs go on with the
## stride under it, turned the way it's actually going.
func _run_under(flat: Vector2, much: float) -> void:
	var g := clampi(gait, 0, 2)
	var f := phase * SAMPLES
	var i := int(f) % SAMPLES
	var j := (i + 1) % SAMPLES
	var heading := Basis(Vector3.UP, atan2(flat.x, absf(flat.y) + 0.001) if flat.y >= 0.0 else 0.0)
	var path: Array = _feet[0][g]
	var turns: Array = _feet[1][g]
	for side: int in 2:
		var spring := _skeleton.find_bone("Spring.L" if side == 0 else "Spring.R")
		var line: PackedVector3Array = path[side]
		var spin: Array = turns[side]
		var ankle := _skeleton.get_bone_global_pose(spring)
		var want := heading * line[i].lerp(line[j], f - floorf(f))
		var a: Quaternion = spin[i]
		var b: Quaternion = spin[j]
		var set_to := Basis(a.slerp(b, f - floorf(f)))
		LimbPose.reach(_skeleton, spring, ankle.origin.lerp(want, much), Vector3(0.45 if side == 0 else -0.45, 0.1, 1.0))
		var there := _skeleton.get_bone_global_pose(spring)
		there.basis = Basis(there.basis.get_rotation_quaternion().slerp(set_to.get_rotation_quaternion(), much))
		_skeleton.set_bone_global_pose(spring, there)


# ------------------------------------------------------------------ weight

## Right round on the spot, tail first: `share` 0..1 of the turn. Let go of, it
## finishes the turn by itself.
func spin_round(share: float) -> void:
	whirl = clampf(share, 0.001, 0.999) * TAU
	_whirling = true


## Something hit it, or it hit something: `push` in its own space.
func jolt(push: Vector3) -> void:
	_jolt_v += Vector2(push.z, -push.x) * 2.6
	_sink_v -= absf(push.y) * 0.7


func sink(speed: float) -> void:
	_sink_v -= speed


static func _spring(x: float, v: float, goal: float, hz: float, damp: float, delta: float) -> Vector2:
	var w := TAU * hz
	v += (w * w * (goal - x) - 2.0 * damp * w * v) * delta
	return Vector2(x + v * delta, v)


func _weigh(delta: float, local: Vector3, turn: float, planted: bool) -> void:
	# How it's being thrown about, smoothed over a few steps.
	var push := (local - _last_v) / delta
	_last_v = local
	_feel = _feel.lerp(push.limit_length(60.0), 1.0 - exp(-delta * 9.0))
	var want := Vector2.ZERO
	if planted and wall <= 0.0:
		# Into a start, back off a stop; over into a turn, as far as the grip needs.
		want.x = clampf(_feel.z * 0.0085, -0.20, 0.17)
		want.y = clampf(-turn * local.z * 0.0105 - _feel.x * 0.004, -0.26, 0.26)
	elif wall <= 0.0:
		want.x = clampf(-local.y * 0.012, -0.12, 0.20)
	for axis: int in 2:
		var s := _spring(_lean[axis], _lean_v[axis], want[axis], 1.9, 0.62, delta)
		_lean[axis] = s.x
		_lean_v[axis] = s.y
		s = _spring(_jolt[axis], _jolt_v[axis], 0.0, 3.4, 0.36, delta)
		_jolt[axis] = clampf(s.x, -0.5, 0.5)
		_jolt_v[axis] = s.y
	var dip := _spring(_sink, _sink_v, 0.0, 2.6, 0.55, delta)
	_sink = clampf(dip.x, -0.26, 0.10)
	_sink_v = dip.y
	var tip := Basis.from_euler(Vector3(_lean.x + _jolt.x, 0.0, _lean.y + _jolt.y))
	# On a wall its floor is the wall: belly to the brick, the head up.
	var hang := smoothstep(0.0, 1.0, wall)
	var climb := Basis(Vector3.RIGHT, -PI * 0.5 * hang)
	if whirl > 0.0 and not _whirling:
		whirl = whirl + delta * 15.0 if whirl < TAU else 0.0
	_whirling = false
	_model.transform = Transform3D(climb * tip * Basis(Vector3.UP, whirl), Vector3(0.0, _sink * (1.0 - hang) + CHEST * 0.35 * hang, 0.44 * hang))


## A man it's only carrying goes out to the side, clear of what it's looking at.
func _bear(delta: float) -> void:
	_aside = lerpf(_aside, 1.0 if laden and not acting else 0.0, 1.0 - exp(-delta * 9.0))
	if _aside < 0.01:
		return
	var i := _skeleton.find_bone(&"Biceps.L")
	var pose := _skeleton.get_bone_global_pose(i)
	pose.basis = Basis.from_euler(Vector3(ASIDE.x, ASIDE.y, 0.0) * _aside) * pose.basis
	_skeleton.set_bone_global_pose(i, pose)


## The neck follows what it's looking at, as far as a neck goes.
func _look(delta: float) -> void:
	var want := Vector2.ZERO
	if gaze.is_finite() and not (acting and clip != &"Idle"):
		var way := to_local(gaze) - Vector3(0.0, 1.5, 0.2)
		if way.z > 0.1:
			want = Vector2(clampf(atan2(way.x, way.z), -0.95, 0.95), clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -0.5, 0.6))
	_head = _head.lerp(want, 1.0 - exp(-delta * 7.5))
	if _head.length_squared() < 0.0001:
		return
	const SHARES: Dictionary[StringName, float] = {&"Cervical": 0.55, &"Scanner": 0.45}
	for joint: StringName in SHARES:
		var i := _skeleton.find_bone(joint)
		var k := SHARES[joint]
		var pose := _skeleton.get_bone_global_pose(i)
		pose.basis = Basis.from_euler(Vector3(_head.y * k, _head.x * k, 0.0)) * pose.basis
		_skeleton.set_bone_global_pose(i, pose)


# ------------------------------------------------------------------ power

func _process(_delta: float) -> void:
	var now := Vector2(lamps, rage)
	if not now.is_equal_approx(_burn):
		_burn = now
		_paint.power(lamps, rage)


## The brow goes dark, and the reactor under the plates with it.
func blackout() -> void:
	lamps = 0.0
	rage = 0.0
	healing(false)


func healing(active: bool, progress := 0.0) -> void:
	if active and _scan == null:
		_scan = ShaderMaterial.new()
		_scan.shader = preload("res://src/ai/hk09/nanites.gdshader")
	if active:
		_scan.set_shader_parameter(&"progress", progress)
	for part: MeshInstance3D in [_hull, _reach]:
		part.material_overlay = _scan if active else null


## The back opens and lets the heat out: four gills beside the spine.
func vent(strength := 1.0) -> void:
	var back := bone(&"Thorax")
	for side: float in [-1.0, 1.0]:
		var from := back.origin + global_basis * Vector3(side * 0.16, 0.30, -0.24)
		Fx.vent_steam(from, (global_basis * Vector3(side * 0.55, 0.7, -0.6)).normalized(), strength)


# What the older machines need and this one hasn't got.

func shell() -> MeshInstance3D:
	return _hull


func set_reserves(_chest: HitboxPart, _remaining: int) -> void:
	pass


func busy() -> bool:
	return false


func walk() -> void:
	pass


func prepare_sprint() -> void:
	pass


func collapse() -> void:
	blackout()


func fold(_delta: float) -> void:
	pass


func rise(_progress: float) -> void:
	pass


func advance_gait(delta: float, _forward: bool = false) -> void:
	step(delta, Vector3.ZERO, 0.0, true)
