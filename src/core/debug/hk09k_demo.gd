class_name HK09KDemo
extends Node
## --demo=hk09k on the docks. Two live passes, the first from outside
## and the second through the operative's eyes. Use --fixed-fps for recording.

const START := Vector3(1, 0.1, 18.4)
var map: ChinatownMap
var _cam := Camera3D.new()
var _hunter: HunterKiller
var _time := 0.0
var _layers: Array[CanvasLayer] = []


func _ready() -> void:
	Settings.adaptive.held = true
	get_tree().root.scaling_3d_scale = 1.0
	DebugOverlay.hide()
	map.player.invulnerable = true
	map.player.input_enabled = false
	map.player.global_position = START
	map.player.set_view(0.0, 0.0)
	map.player.reset_camera_smoothing()
	add_child(_cam)
	_cam.make_current()


func _physics_process(delta: float) -> void:
	var p := map.player
	if not _hunter:
		for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if layer.visible:
				layer.hide()
				_layers.append(layer)
		var squad := Squad.new()
		map.add_child(squad)
		squad.set_player(p)
		_hunter = HunterKiller.spawn(map, squad, START + Vector3(0, 0.2, -16), HunterKiller.AIR_ROLE)
	_time += delta
	var t := _time
	var center := _hunter.global_position + Vector3.UP * 1.66
	if t < 1.63:
		var a := lerpf(0.46, -0.26, t / 1.63)
		_cam.fov = 61.0
		var eye := center + Vector3(sin(a), 0, cos(a)) * 3.22
		eye.y += smoothstep(0.2, 1.28, t) * 1.18 - 0.24
		_cam.look_at_from_position(eye, center)
	elif t < 3.68:
		_cam.fov = 50.0
		_cam.look_at_from_position(Vector3(-15.0 + t, 10.5, 34.0), Vector3(-5.9, 1.3, 15))
	elif t < 5.43:
		var a := lerpf(-0.65, 0.44, (t - 3.68) / 1.75)
		_cam.fov = 36.0
		var toward := _hunter.global_basis.z.rotated(Vector3.UP, a)
		_cam.look_at_from_position(center + toward * (10.0 - t) + Vector3.UP * (t - 4.7), center)
	else:
		if _cam.current:
			p.camera().make_current()
			for layer: CanvasLayer in _layers:
				layer.show()
		if t >= 6.08 and t - delta < 6.08:
			p.input_enabled = true
			Input.action_press(&"move_back")
		if t >= 7.92 and t - delta < 7.92:
			Input.action_release(&"move_back")
			p.input_enabled = false
		var dir := center - p.camera().global_position
		p.set_view(atan2(-dir.x, -dir.z), 0.12 - 0.28 * smoothstep(5.55, 6.1, t)
				+ 0.31 * smoothstep(6.32, 6.9, t) - 0.23 * smoothstep(7.0, 7.27, t))
	if t >= 9.25:
		set_physics_process(false)
		# Let the movie writer mix out the last active voices before quitting.
		for voice: Node in Sfx.get_children():
			if voice is AudioStreamPlayer:
				(voice as AudioStreamPlayer).stop()
			elif voice is AudioStreamPlayer3D:
				(voice as AudioStreamPlayer3D).stop()
		map.queue_free()
		get_tree().create_timer(0.35).timeout.connect(get_tree().quit)
