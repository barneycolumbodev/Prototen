class_name SfxLoader
extends RefCounted
## Reads every sound in assets/audio/sfx on a background thread as the game
## starts (polish plan C3). A bank used to be read from storage the first time
## it was heard, in the middle of the fight: the first Magnum of the first
## Enforcer held one frame for as long as the disk took. They are small
## (about 10 MB together, compressed), so all of them stay.

## Its own thread, not a WorkerThreadPool task: a load() inside a pool task is
## handed on as another task, and those left over when the game quits abort it.
static var _thread: Thread
static var _quit: bool = false
static var _done: bool = false
static var _mutex: Mutex = Mutex.new()
## Bank -> its takes in order. Written by the worker, one whole bank at a time.
static var _banks: Dictionary[StringName, Array] = {}


static func start(dir: String) -> void:
	if _thread == null:
		_quit = false
		_thread = Thread.new()
		_thread.start(_read.bind(dir), Thread.PRIORITY_LOW)


## Everything is in: what `take` doesn't know doesn't exist.
static func is_done() -> bool:
	return _done


## The bank's streams, or nothing while the worker hasn't got to it.
static func take(bank: StringName) -> Array:
	_mutex.lock()
	var out: Array = _banks.get(bank, [])
	_mutex.unlock()
	return out


## Stops after the sound it's on (the game is quitting).
static func stop() -> void:
	if _thread:
		_quit = true
		_thread.wait_to_finish()
		_thread = null


## `<bank>_<n>.wav`, n counting from 1 without gaps, as Sfx.bank reads them.
static func _read(dir: String) -> void:
	var takes: Dictionary[StringName, int] = {}
	for file: String in ResourceLoader.list_directory(dir):
		var stem: String = file.get_basename()
		var cut: int = stem.rfind("_")
		if file.get_extension() == "wav" and cut > 0:
			var bank: StringName = StringName(stem.left(cut))
			var last: int = takes.get(bank, 0)
			takes[bank] = maxi(last, stem.substr(cut + 1).to_int())
	for bank: StringName in takes:
		var streams: Array = []
		for n: int in range(1, takes[bank] + 1):
			if _quit:
				return
			var path: String = "%s%s_%d.wav" % [dir, bank, n]
			if not ResourceLoader.exists(path):
				break
			streams.append(load(path))
		if not streams.is_empty():
			_mutex.lock()
			_banks[bank] = streams
			_mutex.unlock()
	_done = true
