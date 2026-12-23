class_name GunCrowd
extends AudioStreamPlayer3D
## Six rifles firing at once are twenty voices saying the same thing. The
## nearest are heard one by one; the rest run into this one bed, placed between
## them and as loud as they are busy.

## Rounds from within this many metres are one man's gun.
const SAME_GUN: float = 2.0

var _mix: SoundMix
## Who fired lately: x, y, z, and when.
var _guns: PackedVector4Array = []
var _rate: float = 0.0


func setup(mix: SoundMix, bus_name: StringName, loop: AudioStream) -> void:
	name = "GunCrowd"
	_mix = mix
	bus = bus_name
	stream = loop
	unit_size = 6.0
	max_distance = 100.0
	attenuation_filter_cutoff_hz = 9000.0


## A round fired at `at`, `far` metres from `ear`. True if the bed takes it.
func takes(at: Vector3, ear: Vector3, far: float) -> bool:
	if stream == null:
		return false  # No bed recorded: every gun keeps its own voice.
	var now: float = TimeControl.now_ms() * 0.001
	var nearer: int = 0
	var known: bool = false
	for i: int in range(_guns.size() - 1, -1, -1):
		var g: Vector4 = _guns[i]
		if now - g.w > _mix.gun_window:
			_guns.remove_at(i)
			continue
		var p: Vector3 = Vector3(g.x, g.y, g.z)
		if not known and p.distance_squared_to(at) < SAME_GUN * SAME_GUN:
			known = true
			_guns[i] = Vector4(at.x, at.y, at.z, now)
		elif p.distance_squared_to(ear) < far * far:
			nearer += 1
	if not known:
		_guns.append(Vector4(at.x, at.y, at.z, now))
	if far < _mix.guns_near or nearer < _mix.guns_heard:
		return false
	var share: float = 1.0 / maxf(_rate * _mix.bed_fade, 1.0)
	global_position = global_position.lerp(at, share) if playing else at
	_rate += 1.0 / _mix.bed_fade
	return true


## Returns false once it has died away.
func step(dt: float) -> bool:
	_rate *= exp(-dt / _mix.bed_fade)
	if _rate < 0.4:
		_rate = 0.0
		if playing:
			stop()
		return false
	volume_db = _mix.bed_db + 10.0 * log(minf(_rate / _mix.bed_rate, 3.0)) / log(10.0)
	pitch_scale = clampf(Engine.time_scale, 0.25, 1.0)
	if not playing:
		play(randf() * stream.get_length())
	return true


func clear() -> void:
	_guns.clear()
	_rate = 0.0
	stop()
