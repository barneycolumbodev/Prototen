class_name IronstaveReel
extends Node
## The Ironstave's demonstration film on the firing range: the staff unfolds,
## two men are nailed to the south wall (a second camera looks at the first),
## one Rhino goes through two, a hatchet man is stopped as he charges, the Call
## brings every arrow back, and the last man is executed. The trigger, the head, X and the walk are scripted;
## the rest is the game. Run under Godot's movie writer (docs/design.md §4.19):
##   GRAFT_FIXED_FPS=30 godot --fixed-fps 30 --write-movie <dir>/f.png
##     res://src/levels/test_room.tscn -- --demo=ironstave_reel
## `--stills=<dir>` instead of the movie writer: one small picture every
## twenty frames, nothing else drawn, to check the timing in about a minute.

const START: Vector3 = Vector3(0.8, 0.0, 6.6)
## How quickly the view settles on what he's looking at, 1/s.
const TURN: float = 9.0

var room: TestRoom
var _p: Player
var _w: PlayerWeapon
var _squad: Squad
var _focus: Callable
var _aiming: bool = false
var _pull: bool = false
var _was_pull: bool = false
var _yaw: float
var _pitch: float = 0.0
var _turn: float = TURN
var _stills: String = ""
var _cam: Camera3D


func _ready() -> void:
	DebugOverlay.visible = false
	Settings.adaptive.held = true
	_p = room.player
	_w = _p.weapon()
	_p.invulnerable = true
	_p.global_position = START
	_yaw = PI
	_p.set_view(_yaw, 0.0)
	_p.reset_camera_smoothing()
	_squad = Squad.new()
	room.add_child(_squad)
	_squad.set_player(_p)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--stills="):
			_stills = arg.trim_prefix("--stills=")
			RenderingServer.render_loop_enabled = false
	seed(4)
	_run.call_deferred()


func _process(_delta: float) -> void:
	if _stills == "" or Engine.get_process_frames() % 20 != 0:
		return
	RenderingServer.force_draw(false)
	var img: Image = get_viewport().get_texture().get_image()
	img.resize(960, 540)
	img.save_jpg("%s/s%05d.jpg" % [_stills, Engine.get_process_frames()])


func _physics_process(delta: float) -> void:
	if _p.execution.is_running():
		return
	if _focus.is_valid():
		var at: Vector3 = _focus.call()
		var d: Vector3 = (at - _p.camera().global_position).normalized()
		var k: float = 1.0 - exp(-_turn * delta)
		_yaw = lerp_angle(_yaw, atan2(-d.x, -d.z), k)
		_pitch = lerpf(_pitch, asin(d.y), k)
		_p.set_view(_yaw, _pitch)
	_w.script_input(_pull and not _was_pull, _aiming)
	_w.script_hold(_pull)
	_was_pull = _pull


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _man(at: Vector3, seed_value: int, file: String = "gunman", passive: bool = true) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/%s.tres" % file) as EnemyConfig
	e.passive = passive
	e.look_seed = seed_value
	room.add_child(e)
	_squad.add(e)
	e.global_position = at
	var to: Vector3 = _p.global_position - at
	e.face(atan2(-to.x, -to.z))
	return e


func _look(at: Callable, turn: float = TURN) -> void:
	_focus = at
	_turn = turn


## Looks at his chest, `up` metres above the middle of it.
func _look_man(e: Enemy, turn: float = TURN, up: float = 0.0) -> void:
	_look(func() -> Vector3: return e.body.chest_position() + Vector3.UP * up if is_instance_valid(e) else Vector3(0.0, 1.3, 14.0), turn)


## Draws for `hold` ticks and looses.
func _shoot(hold: int) -> void:
	_pull = true
	await _ticks(hold)
	_pull = false
	await _ticks(1)


## A second camera on `e`, from the side, for `n` ticks.
func _cut_to(e: Enemy, n: int) -> void:
	_cam = Camera3D.new()
	_cam.fov = 46.0
	add_child(_cam)
	_cam.make_current()
	for i: int in n:
		var chest: Vector3 = e.body.chest_position()
		var side: Vector3 = Vector3(-1.5 + 0.35 * float(i) / n, 0.12, -1.45)
		_cam.look_at_from_position(chest + side, chest + Vector3(0.0, -0.08, 0.0))
		await _ticks(1)
	_p.camera().make_current()
	_cam.queue_free()


func _walk(action: StringName, on: bool) -> void:
	if on:
		Input.action_press(action, 1.0)
	else:
		Input.action_release(action)


func _run() -> void:
	await _ticks(4)
	room.shooting_range.clear_targets()
	_w.select_now(0)
	var a: Enemy = _man(Vector3(3.6, 0.0, 14.2), 3)
	var b: Enemy = _man(Vector3(-1.2, 0.0, 14.4), 12)
	var c: Enemy = _man(Vector3(0.75, 0.0, 11.8), 21)
	var d: Enemy = _man(Vector3(0.92, 0.0, 14.0), 34)
	var last: Enemy = _man(Vector3(-2.3, 0.0, 12.3), 47)
	_look(func() -> Vector3: return Vector3(0.7, 1.45, 15.9))
	await _ticks(56)
	print("ironstave reel: starts at frame %d" % Engine.get_process_frames())
	await _ticks(24)
	_w.select_now(_w.index_of("WB-4 Ironstave"))
	await _ticks(70)
	# Two onto the wall.
	_look_man(a)
	await _ticks(10)
	_aiming = true
	await _ticks(10)
	await _shoot(48)
	await _ticks(26)
	print("ironstave reel: first alive %s, frame %d" % [a.alive, Engine.get_process_frames()])
	await _cut_to(a, 66)
	_aiming = false
	_look_man(b, TURN, 0.06)
	_walk(&"move_left", true)
	await _ticks(20)
	_walk(&"move_left", false)
	_aiming = true
	await _ticks(10)
	await _shoot(46)
	await _ticks(12)
	_aiming = false
	await _ticks(48)
	print("ironstave reel: second alive %s, frame %d" % [b.alive, Engine.get_process_frames()])
	# The Rhino, through two of them.
	_w.select_ammo(1)
	_look_man(c, TURN, 0.17)
	_walk(&"move_right", true)
	for i: int in 60:
		await _ticks(1)
		if _p.global_position.x <= 0.8:
			break
	_walk(&"move_right", false)
	_aiming = true
	await _ticks(20)
	await _shoot(46)
	await _ticks(12)
	_aiming = false
	await _ticks(50)
	print("ironstave reel: Rhino, health %.0f %.0f, from x %.2f, frame %d" % [c.health, d.health, _p.global_position.x, Engine.get_process_frames()])
	# One comes running with a hatchet.
	_w.select_ammo(3)
	var rush: Enemy = _man(Vector3(6.4, 0.0, 12.2), 8, "hatchet_man", false)
	rush.awareness = 1.0
	rush.last_known = _p.global_position
	rush._enter(Enemy.State.COMBAT)
	_look_man(rush, 7.0)
	for i: int in 240:
		await _ticks(1)
		if _far(rush) < 8.0 and not _pull:
			_pull = true
		if _far(rush) < 3.4:
			break
	print("ironstave reel: loosed at %.1f m, frame %d" % [_far(rush), Engine.get_process_frames()])
	_pull = false
	await _ticks(28)
	for i: int in 4:
		if not rush.alive:
			break
		await _shoot(12)
		await _ticks(26)
	print("ironstave reel: rusher alive %s at %.1f m, frame %d" % [rush.alive, _far(rush), Engine.get_process_frames()])
	await _ticks(24)
	# The Call.
	_look(func() -> Vector3: return Vector3(0.5, 1.25, 15.9), 6.0)
	last._enter(Enemy.State.SURRENDER)
	await _ticks(30)
	var out: int = _w.bow.waiting()
	_w.bow.on_x()
	print("ironstave reel: called %d, frame %d" % [out, Engine.get_process_frames()])
	await _ticks(76)
	# The last of them has given up.
	_look_man(last, 5.0)
	await _ticks(20)
	_walk(&"move_forward", true)
	for i: int in 240:
		await _ticks(1)
		if _far(last) < 1.7:
			break
	_walk(&"move_forward", false)
	await _ticks(14)
	print("ironstave reel: at him %s %.1f m, state %s, frame %d" % [_p.execution.target() == last, _far(last), Enemy.State.keys()[last.state],
			Engine.get_process_frames()])
	_p.execution.begin(last, &"ironstave_stake")
	while _p.execution.is_running():
		await _ticks(1)
	_focus = Callable()
	print("ironstave reel: execution over, alive %s, frame %d" % [is_instance_valid(last) and last.alive, Engine.get_process_frames()])
	await _ticks(50)
	print("ironstave reel: ends at frame %d" % Engine.get_process_frames())
	get_tree().quit()


func _far(e: Enemy) -> float:
	return Vector2(e.global_position.x - _p.global_position.x, e.global_position.z - _p.global_position.z).length()
