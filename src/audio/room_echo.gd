class_name RoomEcho
extends RefCounted
## What the place around the operative gives back when a gun goes off
## (docs/design.md §4.14c). Two reverbs sit on one bus and only one is on,
## except for the moment it takes to walk from one kind of place into another:
## then the next comes up as the last goes down. The bus sleeps when nothing
## feeds it, so a quiet street costs nothing.

## The idle reverb still holds the end of whatever it last heard, and starts
## with that silenced and forgotten (longest first reflection: 0.3 s).
const FLUSH: float = 0.32
const FADE: float = 0.5

## The place heard now, or being faded to.
var space: SoundSpace
var _bus: int = -1
var _fx: Array[AudioEffectReverb] = []
var _on: int = 0
var _wanted: SoundSpace
var _t: float = -1.0
## How loud the outgoing echo was when the fade began.
var _from_wet: float = 0.0


func setup(bus: StringName) -> void:
	_bus = AudioServer.get_bus_index(bus)
	for i: int in 2:
		var fx: AudioEffectReverb = AudioEffectReverb.new()
		fx.dry = 1.0
		fx.wet = 0.0
		_fx.append(fx)
		AudioServer.add_bus_effect(_bus, fx, i)
		AudioServer.set_bus_effect_enabled(_bus, i, i == _on)


## Walks into `to`. `at_once`: a new map, nothing to fade from.
func enter(to: SoundSpace, at_once: bool = false) -> void:
	if to == null or (to == space and _wanted == null and not at_once):
		return
	if at_once:
		_t = -1.0
		_wanted = null
		space = to
		_shape(_fx[_on], to)
		_fx[_on].wet = db_to_linear(to.echo_db)
		AudioServer.set_bus_effect_enabled(_bus, _on, true)
		AudioServer.set_bus_effect_enabled(_bus, 1 - _on, false)
		return
	if fading():
		_wanted = to  # One doorway at a time.
		return
	space = to
	_t = 0.0
	_from_wet = _fx[_on].wet
	_flush(_fx[1 - _on])
	AudioServer.set_bus_effect_enabled(_bus, 1 - _on, true)


func fading() -> bool:
	return _t >= 0.0


## One frame of a cross-fade; false when there's none.
func step(delta: float) -> bool:
	if not fading():
		return false
	var before: float = _t
	_t += delta
	var next: AudioEffectReverb = _fx[1 - _on]
	if _t < FLUSH:
		return true
	if before < FLUSH:
		_shape(next, space)
	# Equal power: the two echoes have nothing in common.
	var k: float = clampf((_t - FLUSH) / FADE, 0.0, 1.0) * PI * 0.5
	next.wet = db_to_linear(space.echo_db) * sin(k)
	_fx[_on].wet = _from_wet * cos(k)
	if _t < FLUSH + FADE:
		return true
	AudioServer.set_bus_effect_enabled(_bus, _on, false)
	_on = 1 - _on
	_t = -1.0
	var then: SoundSpace = _wanted
	_wanted = null
	enter(then)
	return fading()


func _shape(fx: AudioEffectReverb, to: SoundSpace) -> void:
	fx.room_size = to.room_size
	fx.damping = to.damping
	fx.predelay_msec = to.predelay_msec
	fx.predelay_feedback = to.flutter
	fx.spread = to.spread
	fx.hipass = to.hipass


## Dead walls: what the reverb still held is gone in a few passes.
func _flush(fx: AudioEffectReverb) -> void:
	fx.wet = 0.0
	fx.room_size = 0.0
	fx.damping = 1.0
	fx.predelay_msec = 20.0
	fx.predelay_feedback = 0.0
