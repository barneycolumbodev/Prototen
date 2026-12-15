extends Node
## Survival Handler. All optional recordings are resolved before combat.
## The queue holds only current context, with urgent traffic ahead of banter.

signal subtitle_changed(text: String)

enum Priority { BANTER, REVIEW, DEBUT, INTRO, BOSS }
enum Phase { IDLE, OPEN, SPEECH, CLOSE }

const OPEN: AudioStream = preload("res://assets/audio/radio/radio_open.wav")
const CLOSE: AudioStream = preload("res://assets/audio/radio/radio_close.wav")
const CARRIER: AudioStream = preload("res://assets/audio/radio/carrier.wav")
const GAP: float = 14.0
const DEBUTS: Dictionary[String, StringName] = {
	"hatchet_man": &"debut_hatchet", "attack_dog": &"debut_dogs",
	"grenadier": &"debut_grenadier", "flamer": &"debut_flamer",
	"mg42_gunner": &"debut_mg42", "emp_specialist": &"debut_emp",
}

class Transmission:
	var key: StringName
	var id: StringName
	var text: String
	var priority: Priority

var played_this_run: Dictionary[StringName, bool] = {}
var subtitle: String = ""
var terminal_open: bool = false
var _audio: AudioStreamPlayer
var _clips: Dictionary[StringName, AudioStream] = {}
var _queue: Array[Transmission] = []
var _current: Transmission
var _phase: Phase = Phase.IDLE
var _remaining: float = 0.0
var _gap: float = 0.0
var _blocked: bool = false
var _map: String = ""
var _seen_roles: Dictionary[String, bool] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audio = AudioStreamPlayer.new()
	_audio.bus = &"Radio"
	add_child(_audio)
	EventBus.player_died.connect(reset)
	for key: StringName in RadioLines.LINES:
		for i: int in RadioLines.LINES[key].size():
			var id: StringName = RadioLines.clip_id(key, i)
			var path: String = RadioLines.DIR + id + ".ogg"
			if ResourceLoader.exists(path):
				_clips[id] = load(path) as AudioStream
	set_process(false)


func begin_run(map: String) -> void:
	reset()
	_map = map


func reset() -> void:
	set_process(false)
	_audio.stop()
	_audio.stream_paused = false
	_current = null
	_phase = Phase.IDLE
	_gap = 0.0
	terminal_open = false
	_blocked = false
	_map = ""
	_queue.clear()
	_seen_roles.clear()
	played_this_run.clear()
	_show("")
	MusicDirector.set_radio_duck(0.0)


func wave_started(wave: int, roles: Array[String], boss: String) -> void:
	_queue.clear()
	_close_current()
	if wave == 1:
		queue_line(StringName("intro_" + _map), Priority.INTRO)
	if boss == "incense_master":
		queue_line(&"boss_incense_warn", Priority.BOSS)
	for role: String in roles:
		if DEBUTS.has(role) and not _seen_roles.has(role):
			_seen_roles[role] = true
			queue_line(DEBUTS[role], Priority.DEBUT)


func boss_defeated() -> void:
	_queue.clear()
	_close_current()
	queue_line(&"boss_incense_dead", Priority.BOSS)


func wave_finished(breather: StringName, next_wave: int) -> void:
	# A fast clear can beat a queued debut. Never announce it in the shop.
	if _current and _current.key != &"boss_incense_dead":
		_close_current()
	for i: int in range(_queue.size() - 1, -1, -1):
		if _queue[i].key != &"boss_incense_dead":
			_queue.remove_at(i)
	if breather != &"":
		queue_line(breather, Priority.REVIEW, next_wave)


func set_terminal_open(open: bool) -> void:
	terminal_open = open
	subtitle_changed.emit(subtitle)
	if open:
		queue_line(&"terminal_open")
	else:
		_queue.clear()


## Deduplicate pending situations and individual spoken variants. Keep the
## order in which equally urgent events arrived.
func queue_line(key: StringName, priority: Priority = Priority.BANTER, next_wave: int = 0) -> bool:
	if not RadioLines.LINES.has(key) or (_current and _current.key == key):
		return false
	var at: int = 0
	for pending: Transmission in _queue:
		if pending.key == key:
			return false
		if pending.priority >= priority:
			at += 1
	var lines: Array = RadioLines.LINES[key]
	for i: int in lines.size():
		var id: StringName = RadioLines.clip_id(key, i)
		if played_this_run.has(id):
			continue
		var tx: Transmission = Transmission.new()
		tx.key = key
		tx.id = id
		tx.text = lines[i]
		if "%d" in tx.text:
			tx.text = tx.text % next_wave
		tx.priority = priority
		_queue.insert(at, tx)
		set_process(true)
		return true
	return false


func _process(delta: float) -> void:
	# The terminal intentionally pauses the world but has its own comms row.
	var blocked: bool = (get_tree().paused and not terminal_open) or get_tree().has_group(&"boss_cinematic")
	if _blocked != blocked:
		_blocked = blocked
		_audio.stream_paused = blocked
		if _current:
			MusicDirector.set_radio_duck(0.0 if blocked else -6.0, 0.5 if blocked else 0.0)
		if _phase == Phase.SPEECH:
			_show("" if blocked else _current.text)
	if blocked:
		return
	_advance(TimeControl.real_delta(delta))


func _advance(dt: float) -> void:
	_gap = maxf(0.0, _gap - dt)
	if _phase == Phase.IDLE:
		if _queue.is_empty():
			if _gap == 0.0:
				set_process(false)
			return
		if _gap > 0.0 and _queue[0].priority < Priority.DEBUT:
			return
		_current = _queue.pop_front()
		MusicDirector.set_radio_duck(-6.0)
		_play(Phase.OPEN, OPEN, OPEN.get_length())
		return
	_remaining -= dt
	if _remaining > 0.0:
		return
	match _phase:
		Phase.OPEN:
			played_this_run[_current.id] = true
			_show(_current.text)
			var clip: AudioStream = _clips.get(_current.id)
			var hold: float = clampf(subtitle.length() * 0.055, 2.5, 5.5)
			_play(Phase.SPEECH, clip if clip else CARRIER, clip.get_length() if clip else hold)
		Phase.SPEECH:
			_close_current()
		Phase.CLOSE:
			if _current.priority < Priority.DEBUT:
				_gap = GAP
			_audio.stop()
			_current = null
			_phase = Phase.IDLE
			MusicDirector.set_radio_duck(0.0, 0.5)


func _close_current() -> void:
	if _phase in [Phase.OPEN, Phase.SPEECH]:
		_show("")
		_play(Phase.CLOSE, CLOSE, CLOSE.get_length())
		_audio.stream_paused = _blocked


func _play(phase: Phase, stream: AudioStream, length: float) -> void:
	_phase = phase
	_remaining = length
	_audio.stream = stream
	_audio.play()


func _show(text: String) -> void:
	subtitle = text
	subtitle_changed.emit(text)
