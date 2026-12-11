class_name VoiceBank
extends RefCounted
## Static cache for enemy voice callout clips (Plan 2026 W1.6 / W4.1).
## Preloads the active voice banks on level/wave load so Enemy.speak() never
## performs synchronous load() hitches mid-firefight. Gracefully returns null
## for lines whose audio files are not yet on disk (pre-ElevenLabs reactive lines).

static var _cache: Dictionary[String, AudioStream] = {}
static var _preloaded_voices: Dictionary[StringName, bool] = {}


## Preloads every existing clip for `voice` into RAM. Returns clips loaded/cached.
static func preload_voice(voice: StringName) -> int:
	if voice == &"":
		return 0
	var count: int = 0
	for situation: StringName in VoiceLines.LINES:
		var lines: Array = VoiceLines.LINES[situation]
		for i: int in lines.size():
			var p: String = VoiceLines.path(voice, situation, i)
			if _cache.has(p):
				count += 1
				continue
			if ResourceLoader.exists(p):
				var s: AudioStream = load(p) as AudioStream
				if s:
					_cache[p] = s
					count += 1
	_preloaded_voices[voice] = true
	return count


## Preloads every voice in VoiceLines.VOICES (called on level/wave startup).
static func preload_all() -> int:
	var total: int = 0
	for v: StringName in VoiceLines.VOICES:
		if not _preloaded_voices.get(v, false):
			total += preload_voice(v)
		else:
			total += _count_for_voice(v)
	return total


## Returns the cached AudioStream for (voice, situation, index), or null if absent.
static func get_clip(voice: StringName, situation: StringName, index: int) -> AudioStream:
	if voice == &"":
		return null
	var p: String = VoiceLines.path(voice, situation, index)
	if _cache.has(p):
		return _cache[p]
	if ResourceLoader.exists(p):
		var s: AudioStream = load(p) as AudioStream
		if s:
			_cache[p] = s
			return s
	return null


static func is_voice_preloaded(voice: StringName) -> bool:
	return _preloaded_voices.get(voice, false)


static func cached_count() -> int:
	return _cache.size()


static func clear_cache() -> void:
	_cache.clear()
	_preloaded_voices.clear()


static func _count_for_voice(voice: StringName) -> int:
	var prefix: String = "%s%s/" % [VoiceLines.DIR, voice]
	var n: int = 0
	for k: String in _cache:
		if k.begins_with(prefix):
			n += 1
	return n
