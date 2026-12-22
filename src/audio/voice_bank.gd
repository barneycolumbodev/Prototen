class_name VoiceBank
extends RefCounted
## Every recorded voice in memory (about 1,600 short clips, 20-odd MB), so a
## shout never waits for the disk. Read on a background thread as the game
## starts, like SfxLoader; a map asks for the voices it needs with
## `preload_voice`, which reads one at once if the thread hasn't got to it.
## Combat only looks clips up. A missing recording is a normal cache miss.
##
## The men don't all know the same lines: `recorded` is what this one has.

const CHIRP: AudioStream = preload("res://assets/audio/radio/enemy_chirp.wav")

static var _cache: Dictionary[String, AudioStream] = {}
static var _counts: Dictionary[StringName, int] = {}
## Voice -> situation or cry -> the line numbers he recorded.
static var _known: Dictionary[StringName, Dictionary] = {}
## The last line said in each situation, by anyone: the next man says another.
static var _last: Dictionary[StringName, int] = {}
static var _mutex: Mutex = Mutex.new()
## Not a WorkerThreadPool task: see SfxLoader.
static var _thread: Thread
static var _quit: bool = false


static func start() -> void:
	if _thread == null:
		_quit = false
		_thread = Thread.new()
		_thread.start(_read_all, Thread.PRIORITY_LOW)


## Stops after the clip it's on (the game is quitting).
static func stop() -> void:
	if _thread:
		_quit = true
		_thread.wait_to_finish()
		_thread = null


static func _read_all() -> void:
	for voice: StringName in VoiceLines.CAST:
		if _quit:
			return
		preload_voice(voice)


static func preload_voice(voice: StringName) -> int:
	if voice not in VoiceLines.CAST:
		return 0
	_mutex.lock()
	var have: int = _counts.get(voice, -1)
	_mutex.unlock()
	if have >= 0:
		return have
	var clips: Dictionary[String, AudioStream] = {}
	var known: Dictionary[StringName, PackedInt32Array] = {}
	var dir: String = VoiceLines.DIR + voice
	for file: String in ResourceLoader.list_directory(dir):
		if _quit:
			return 0
		var stem: String = file.get_basename()
		var cut: int = stem.rfind("_")
		var stream: AudioStream = load(dir.path_join(file)) as AudioStream if file.get_extension() == "ogg" and cut > 0 else null
		if stream:
			clips[dir.path_join(file)] = stream
			var bank: StringName = StringName(stem.left(cut))
			var numbers: PackedInt32Array = known.get(bank, PackedInt32Array())
			numbers.append(stem.substr(cut + 1).to_int())
			known[bank] = numbers
	_mutex.lock()
	_cache.merge(clips, true)
	_known[voice] = known
	_counts[voice] = clips.size()
	_mutex.unlock()
	return clips.size()


## The everyday gunmen's voices.
static func preload_all() -> int:
	var total: int = 0
	for voice: StringName in VoiceLines.VOICES:
		total += preload_voice(voice)
	return total


## Pick only from recorded voices in a role's pool. Keep a stable default
## per enemy so a partially recorded role can still speak the common lines.
static func pick_voice(pool: Array[StringName], fallback: StringName, rng: RandomNumberGenerator) -> StringName:
	var available: Array[StringName] = []
	_mutex.lock()
	for voice: StringName in pool:
		if _counts.get(voice, 0) > 0:
			available.append(voice)
	_mutex.unlock()
	return fallback if available.is_empty() else available[rng.randi() % available.size()]


## The lines (VoiceLines.LINES) or cries (VoiceLines.VOCALS) this voice recorded.
static func recorded(voice: StringName, bank: StringName) -> PackedInt32Array:
	_mutex.lock()
	var banks: Dictionary = _known.get(voice, {})
	_mutex.unlock()
	return banks.get(bank, PackedInt32Array())


## One of the lines he recorded, not the one just heard; -1 when he has none.
static func pick_line(voice: StringName, bank: StringName, rng: RandomNumberGenerator) -> int:
	var known: PackedInt32Array = recorded(voice, bank)
	if known.is_empty():
		return -1
	var at: int = rng.randi() % known.size()
	if known.size() > 1 and known[at] == _last.get(bank, -1):
		at = (at + 1) % known.size()
	_last[bank] = known[at]
	return known[at]


static func get_clip(voice: StringName, situation: StringName, index: int) -> AudioStream:
	_mutex.lock()
	var clip: AudioStream = _cache.get(VoiceLines.path(voice, situation, index))
	_mutex.unlock()
	return clip


static func is_voice_preloaded(voice: StringName) -> bool:
	_mutex.lock()
	var there: bool = _counts.has(voice)
	_mutex.unlock()
	return there


static func cached_count() -> int:
	_mutex.lock()
	var count: int = _cache.size()
	_mutex.unlock()
	return count


static func clear_cache() -> void:
	stop()
	_quit = false
	_cache.clear()
	_counts.clear()
	_known.clear()
	_last.clear()
