class_name Ambience
extends Node3D
## What a map sounds like with nobody in it: rain or birds everywhere (`bed`)
## and machines, radios and frogs where they stand (`spot`). A spot out of
## earshot is paused where it is, so only the few you can hear are mixed.

const CHECK_EVERY: float = 0.4
const REACH: float = 40.0

var _spots: Array[AudioStreamPlayer3D] = []


func _init() -> void:
	name = "Ambience"


func _ready() -> void:
	var clock: Timer = Timer.new()
	clock.wait_time = CHECK_EVERY
	clock.ignore_time_scale = true
	clock.autostart = true
	clock.timeout.connect(_check)
	add_child(clock)
	_check.call_deferred()


func spot(sound: String, at: Vector3, volume_db: float) -> AudioStreamPlayer3D:
	var stream: AudioStream = _load(sound)
	if stream == null:
		return null
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.bus = &"Ambience"
	p.stream = stream
	p.volume_db = volume_db
	p.unit_size = 4.0
	p.max_distance = REACH
	p.area_mask = 0
	p.autoplay = true
	add_child(p)
	p.global_position = at
	_spots.append(p)
	return p


func bed(sound: String, volume_db: float) -> void:
	var stream: AudioStream = _load(sound)
	if stream == null:
		return
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.bus = &"Ambience"
	p.stream = stream
	p.volume_db = volume_db
	p.autoplay = true
	add_child(p)


static func _load(sound: String) -> AudioStream:
	var path: String = "res://assets/audio/sfx/amb_%s.wav" % sound
	return load(path) as AudioStream if ResourceLoader.exists(path) else null


func _check() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var ear: Vector3 = camera.global_position
	for p: AudioStreamPlayer3D in _spots:
		# A little further out than it can be heard, so walking in finds it going.
		p.stream_paused = p.global_position.distance_to(ear) > REACH + 3.0
