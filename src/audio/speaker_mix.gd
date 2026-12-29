class_name SpeakerMix
extends Node
## Two mixes (polish plan D7): the full one for headphones, and one for the
## phone's own speaker, which plays next to nothing under 300 Hz. On the
## speaker the bass it can't play is taken out, so it doesn't use up the level
## the rest could have; quiet things (steps, a dry trigger) come up against loud
## ones, shots and steps get more of their middle, and the music gets less.
##
## Settings.speaker chooses, or on Auto what's plugged in. MusicDirector owns it: the last of the
## buses are its own.

const LOOK_EVERY: float = 2.0
## dB per band of the whole mix: 31, 62, 125, 250, 500, 1k, 2k, 4k, 8k, 16k Hz.
const WHOLE: Array[float] = [-40.0, -30.0, -14.0, -2.0, 2.0, 3.5, 4.0, 2.5, 0.0, 0.0]
## And of the music, on top of that: it keeps its place behind the fight.
const MUSIC: Array[float] = [-40.0, -40.0, -12.0, -3.0, -4.0, -6.0, -6.5, -5.0, -2.0, -2.0]

var on_speaker: bool = false
var _effects: Dictionary[AudioEffect, StringName] = {}
var _left: float = 0.0

static var _manager: Object
static var _asked: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var quiet: AudioEffectCompressor = AudioEffectCompressor.new()
	quiet.threshold = -26.0
	quiet.ratio = 2.2
	quiet.attack_us = 3000.0
	quiet.release_ms = 140.0
	quiet.gain = 5.0
	_fit(&"Master", quiet, 0)
	_fit(&"Master", _bands(WHOLE), 0)  # before it: bass nobody hears shouldn't press the rest down
	_fit(&"Music", _bands(MUSIC))
	_fit(&"Lounge", _bands(MUSIC))
	Settings.changed.connect(_choose)
	_choose()


func _process(delta: float) -> void:
	_left -= TimeControl.real_delta(delta)
	if _left <= 0.0:
		_left = LOOK_EVERY
		_choose()


func _choose() -> void:
	_use(Settings.speaker == 1 or (Settings.speaker == 0 and not headphones()))
	set_process(Settings.speaker == 0 and _audio_manager() != null)


func _use(speaker: bool) -> void:
	on_speaker = speaker
	for fx: AudioEffect in _effects:
		var bus: int = AudioServer.get_bus_index(_effects[fx])
		for i: int in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus, i) == fx:
				AudioServer.set_bus_effect_enabled(bus, i, speaker)


## Wired or Bluetooth. Anywhere but on Android: yes, the full mix.
static func headphones() -> bool:
	var am: Object = _audio_manager()
	return am == null or am.call(&"isWiredHeadsetOn") == true or am.call(&"isBluetoothA2dpOn") == true


static func _audio_manager() -> Object:
	if _asked:
		return _manager
	_asked = true
	if Engine.has_singleton(&"AndroidRuntime"):
		var context: Object = Engine.get_singleton(&"AndroidRuntime").call(&"getApplicationContext")
		if context:
			_manager = context.call(&"getSystemService", "audio")
	return _manager


## `at` 0: first, on a bus whose limiter has to stay last.
func _fit(bus_name: StringName, fx: AudioEffect, at: int = -1) -> void:
	var bus: int = AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	AudioServer.add_bus_effect(bus, fx, at)
	_effects[fx] = bus_name


func _bands(gains: Array[float]) -> AudioEffectEQ10:
	var eq: AudioEffectEQ10 = AudioEffectEQ10.new()
	for i: int in gains.size():
		eq.set_band_gain_db(i, gains[i])
	return eq
