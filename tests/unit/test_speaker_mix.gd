extends GutTest
## The phone speaker's own mix (polish plan D7).

var _was: int


func before_each() -> void:
	_was = Settings.speaker


func after_each() -> void:
	Settings.speaker = _was
	Settings.changed.emit()


func _on(bus: StringName) -> Array[String]:
	var out: Array[String] = []
	var b: int = AudioServer.get_bus_index(bus)
	for i: int in AudioServer.get_bus_effect_count(b):
		if AudioServer.is_bus_effect_enabled(b, i):
			out.append(AudioServer.get_bus_effect(b, i).get_class())
	return out


func test_the_setting_chooses_the_mix() -> void:
	Settings.speaker = 1
	Settings.changed.emit()
	assert_has(_on(&"Master"), "AudioEffectEQ10", "phone speaker")
	assert_has(_on(&"Music"), "AudioEffectEQ10")
	var master: Array[String] = _on(&"Master")
	assert_true(master[master.size() - 1] == "AudioEffectHardLimiter", "the limiter stays last")
	for other: int in [2, 0]:  # headphones, and Auto anywhere but on a phone
		Settings.speaker = other
		Settings.changed.emit()
		assert_does_not_have(_on(&"Master"), "AudioEffectEQ10")
		assert_does_not_have(_on(&"Master"), "AudioEffectCompressor")
		assert_does_not_have(_on(&"Music"), "AudioEffectEQ10")
