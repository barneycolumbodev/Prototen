class_name VoiceBank
extends RefCounted
## Populate on map / wave prep only. A missing recording is a normal cache miss.

const CHIRP: AudioStream = preload("res://assets/audio/radio/enemy_chirp.wav")

static var _cache: Dictionary[String, AudioStream] = {}
static var _counts: Dictionary[StringName, int] = {}


static func preload_voice(voice: StringName) -> int:
	if voice == &"":
		return 0
	if _counts.has(voice):
		return _counts[voice]
	var count: int = 0
	for situation: StringName in VoiceLines.LINES:
		var lines: Array = VoiceLines.LINES[situation]
		for i: int in lines.size():
			var path: String = VoiceLines.path(voice, situation, i)
			if ResourceLoader.exists(path):
				var stream: AudioStream = load(path) as AudioStream
				if stream:
					_cache[path] = stream
					count += 1
	_counts[voice] = count
	return count


static func preload_all() -> int:
	var total: int = 0
	for voice: StringName in VoiceLines.VOICES:
		total += preload_voice(voice)
	return total


## Pick only from recorded voices in a role's pool. Keep a stable default
## per enemy so a partially recorded role can still speak legacy lines.
static func pick_voice(pool: Array[StringName], fallback: StringName, rng: RandomNumberGenerator) -> StringName:
	var available: Array[StringName] = []
	for voice: StringName in pool:
		if _counts.get(voice, 0) > 0:
			available.append(voice)
	return fallback if available.is_empty() else available[rng.randi() % available.size()]


static func get_clip(voice: StringName, situation: StringName, index: int) -> AudioStream:
	return _cache.get(VoiceLines.path(voice, situation, index))


static func is_voice_preloaded(voice: StringName) -> bool:
	return _counts.has(voice)


static func cached_count() -> int:
	return _cache.size()


static func clear_cache() -> void:
	_cache.clear()
	_counts.clear()
