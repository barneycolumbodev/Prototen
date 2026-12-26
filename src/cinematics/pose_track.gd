class_name PoseTrack
extends RefCounted
## One actor's keys in a scene (docs/design.md §5.9). Every channel (a hand,
## the hips, where the gun points) has its own keys; a key says where the
## channel arrives, when, and how it gets there from the key before.

## Named ways of getting there.
## io: ease both ends. in: slow then fast (a blow). out: fast then slow (a
## recoil). hit: hangs back, then whips through the last third. over: past the
## mark and back. lin: constant. cut: at once.
const EASES: Array[StringName] = [&"io", &"in", &"out", &"hit", &"over", &"lin", &"cut", &"rise", &"fall"]


class Knot:
	var t: float
	var value: Variant
	var ease: StringName


class Sample:
	var a: Variant
	var b: Variant
	var w: float = 1.0


var channels: Dictionary[StringName, Array] = {}


## The pose at `t`: `pose` maps channels to values.
func key(t: float, pose: Dictionary, ease: StringName = &"io") -> PoseTrack:
	for ch: StringName in pose:
		_add(ch, t, pose[ch], ease)
	return self


## Holds what each channel of `pose` was doing until `from`, then moves to
## `pose`, arriving at `to`.
func move(from: float, to: float, pose: Dictionary, ease: StringName = &"io") -> PoseTrack:
	for ch: StringName in pose:
		var keys: Array = channels.get(ch, [])
		if keys.is_empty():
			_add(ch, from, Puppet.DEFAULTS.get(ch), &"cut")
		else:
			var last: Knot = keys[keys.size() - 1]
			if last.t < from:
				_add(ch, from, last.value, &"cut")
		_add(ch, to, pose[ch], ease)
	return self


## A step: the boot (`foot_l` or `foot_r`) comes up and goes down at `at`.
func step(from: float, to: float, foot: StringName, at: Variant, lift: float = 0.12) -> PoseTrack:
	move(from, to, {foot: at}, &"io")
	var arc: StringName = &"lift_l" if foot == &"foot_l" else &"lift_r"
	_add(arc, from, 0.0, &"cut")
	_add(arc, lerpf(from, to, 0.45), lift, &"out")
	_add(arc, to, 0.0, &"in")
	return self


## Walks him from where his `root` last was to `to` (stage), facing `yaw`,
## boots planted between steps. `pose` is the rest of him while he does it
## (hips and feet are taken care of). `stride` is one step in metres.
func walk(from: float, until: float, to: Vector3, yaw: float, stride: float = 0.75, hips: float = 0.95) -> PoseTrack:
	var keys: Array = channels.get(&"root", [])
	var start: Vector3 = to
	if not keys.is_empty():
		var last: Knot = keys[keys.size() - 1]
		start = last.value
	var facing: Basis = Basis(Vector3.UP, deg_to_rad(yaw))
	var way: Vector3 = to - start
	var n: int = maxi(1, roundi(way.length() / stride))
	var dt: float = (until - from) / n
	move(from, until, {&"root": to}, &"lin")
	move(from, minf(from + 0.25, until), {&"yaw": yaw})
	for i: int in n:
		var left: bool = i % 2 == 0
		var foot: StringName = &"foot_l" if left else &"foot_r"
		var side: Vector3 = facing * Vector3(0.12 if left else -0.12, 0.0, 0.0)
		var ahead: float = 0.18 if i == n - 1 else 0.5 * stride
		var at: Vector3 = start + way * (float(i + 1) / n) + side + facing * Vector3(0.0, 0.0, ahead if i < n - 1 or left else -0.12)
		var t0: float = from + dt * i
		if i == 0:
			key(from, {&"foot_l": CineRef.at(start + facing * Vector3(0.12, 0.0, 0.0)), &"foot_r": CineRef.at(start + facing * Vector3(-0.12, 0.0, 0.0))}, &"cut")
		step(t0, t0 + dt * 0.92, foot, CineRef.at(at), 0.1)
		var toe: StringName = &"toe_l" if left else &"toe_r"
		var out: float = 10.0 if left else -10.0
		move(t0, t0 + dt * 0.35, {toe: Vector3(30.0, out, 0.0)}, &"out")
		move(t0 + dt * 0.35, t0 + dt * 0.9, {toe: Vector3(0.0, out, 0.0)})
		move(t0, t0 + dt * 0.5, {&"hips": Vector3(0.015 if left else -0.015, hips + 0.015, 0.03)})
		move(t0 + dt * 0.5, t0 + dt, {&"hips": Vector3(0.0, hips - 0.025, 0.03)})
	return self


func _add(ch: StringName, t: float, value: Variant, ease: StringName) -> void:
	assert(Puppet.DEFAULTS.has(ch), "no such channel: %s" % ch)
	assert(ease in EASES, "no such ease: %s" % ease)
	var k: Knot = Knot.new()
	k.t = t
	k.value = value
	k.ease = ease
	if not channels.has(ch):
		channels[ch] = []
	var keys: Array = channels[ch]
	var i: int = keys.size()
	while i > 0:
		var before: Knot = keys[i - 1]
		if before.t <= t:
			break
		i -= 1
	keys.insert(i, k)


func has(ch: StringName) -> bool:
	return channels.has(ch)


## The two keys around `t` and how far between them.
func sample(ch: StringName, t: float) -> Sample:
	var keys: Array = channels.get(ch, [])
	var out: Sample = Sample.new()
	if keys.is_empty():
		out.a = Puppet.DEFAULTS[ch]
		out.b = out.a
		return out
	var prev: Knot = keys[0]
	for k: Knot in keys:
		if k.t > t:
			out.a = prev.value
			out.b = k.value
			var span: float = k.t - prev.t
			out.w = curve(k.ease, (t - prev.t) / span if span > 0.0 and t > prev.t else 0.0)
			return out
		prev = k
	out.a = prev.value
	out.b = prev.value
	return out


func last_time() -> float:
	var end: float = 0.0
	for ch: StringName in channels:
		var keys: Array = channels[ch]
		var last: Knot = keys[keys.size() - 1]
		end = maxf(end, last.t)
	return end


static func curve(ease: StringName, x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	match ease:
		&"lin":
			return x
		# The two halves of a ballistic arc, with constant acceleration.
		&"rise":
			return x * (2.0 - x)
		&"fall":
			return x * x
		&"cut":
			return 1.0 if x >= 1.0 else 0.0
		&"in":
			return x * x * x
		&"out":
			return 1.0 - pow(1.0 - x, 3.0)
		&"hit":
			# A little back, then through.
			return x * x * x * (3.2 * x - 2.2) if x < 1.0 else 1.0
		&"over":
			var y: float = x - 1.0
			return 1.0 + y * y * (2.7 * y + 1.7)
	return x * x * (3.0 - 2.0 * x)
