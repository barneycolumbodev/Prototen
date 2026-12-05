class_name JetDemo
extends Node
## Cloud captures of the jet troopers on the docks (docs/design.md §8.8f), run
## with Godot's `--fixed-fps 60` (30 for the teaser):
## - `-- --demo=jet`: a Kite drops in and lands (jet_drop, jet_land), lifts
##   off and hovers (jet_kite), a Hornet comes in and sprays (jet_hornet), then
##   flies in boots first (jet_kick_in) and kicks the operative into the
##   dive-fire stance (jet_kicked). Each moment from his eyes and from a
##   camera on the man (_cam).
## - `-- --demo=jet_fail`: three Kites, one after another, hovering; rounds
##   from behind into the fuel bottle, the left engine and the control box,
##   and the way each goes down (jet_fail_<piece>_<n>).
## - `-- --demo=jet_look`: both men held in the air, engines lit, the camera
##   round each one (jet_look_<man>_<view>): the lookdev check.
## - `-- --demo=jet_teaser`: the teaser (run under `--write-movie`): a
##   Hornet strafing and spraying both Glocks, the camera closing from a wide
##   shot to his visor, a title at the end. Quits when it's done.

var map: ChinatownMap
var mode: String = "jet"
var _dir: String = ""
var _frame: int = 0
var _done: Dictionary[String, bool] = {}
var _cam: Camera3D
var _fwd: Vector3 = Vector3.FORWARD
var _right: Vector3 = Vector3.RIGHT
var _lane: float = 12.0
var _kite: Enemy
var _hornet: Enemy
var _squad: Squad
var _hover_since: int = -1
var _hit_frame: int = -1
var _rifle: WeaponData = preload("res://data/weapons/m14p.tres")
# jet_fail
var _pieces: Array[StringName] = [&"tank", &"engine_l", &"control"]
var _piece_i: int = 0
var _man: Enemy
var _fail_frame: int = -1
var _spawn_frame: int = -1
var _log: Array[String] = []
# jet_teaser
var _t: float = 0.0
var _look: Vector3
var _cam_dist: float = 7.5
var _title: Label
var _sub: Label
var _fade: ColorRect

const TEASER_LEN: float = 8.5


func _ready() -> void:
	add_to_group(&"capture_busy")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_dir = arg.trim_prefix("--capture-dir=")
	map.player.input_enabled = false
	# Not invulnerable (a kick on an invulnerable man deals nothing and reads as a miss).
	map.player.body_config = map.player.body_config.duplicate() as PlayerBodyConfig
	map.player.body_config.max_health = 50000.0
	map.player.health = 50000.0
	_cam = Camera3D.new()
	_cam.fov = 50.0
	map.add_child(_cam)
	# Men see the operative through their squad.
	_squad = Squad.new()
	map.add_child(_squad)
	_squad.set_player(map.player)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 20:
		_pick_lane(map.player)
	if _frame < 22:
		return
	match mode:
		"jet":
			_run_arrival()
		"jet_fail":
			_run_fail()
		"jet_teaser":
			_run_teaser(1.0 / Engine.physics_ticks_per_second)
		"jet_look":
			_run_look()


# ------------------------------------------------------------------ jet_look

const LOOK_VIEWS: Array[Array] = [
	["front", 2.6, 0.2, 0.55], ["side", 2.4, 0.15, 1.57], ["back", 2.6, 0.35, 2.6],
	["rear", 2.2, 0.1, 3.14], ["helmet", 1.05, 0.55, 0.45], ["below", 3.0, -1.3, 0.3],
]


func _run_look() -> void:
	var p: Player = map.player
	if _frame == 22:
		_kite = _hold("kite", p.global_position + _fwd * 6.0 + _right * 1.8)
		_hornet = _hold("hornet", p.global_position + _fwd * 6.0 - _right * 1.8)
	if _frame < 60:
		return
	var men: Array[Enemy] = [_kite, _hornet]
	var names: Array[String] = ["kite", "hornet"]
	var i: int = (_frame - 60) / 10
	if (_frame - 60) % 10 != 0:
		return
	if i >= men.size() * LOOK_VIEWS.size():
		_aim_view_at(_hornet)
		_snap("look_eye", false)
		_finish()
		return
	var m: int = i / LOOK_VIEWS.size()
	var v: Array = LOOK_VIEWS[i % LOOK_VIEWS.size()]
	var e: Enemy = men[m]
	e.visible = true
	men[1 - m].visible = false
	var view: String = v[0]
	var dist: float = v[1]
	var lift: float = v[2]
	var swing: float = v[3]
	if view == "helmet":
		var head: Vector3 = e.body.bone_position(&"head")
		var face: Vector3 = _flat(e.global_basis.z).normalized().rotated(Vector3.UP, swing)
		_cam.look_at_from_position(head + face * dist + Vector3.UP * 0.12, head + Vector3.UP * 0.05)
	else:
		_frame_on(e, dist, lift, swing)
	_snap("look_%s_%s" % [names[m], view], true, false)


## A man held still in the air, engines lit, for the lookdev views.
func _hold(role: String, at: Vector3) -> Enemy:
	var e: Enemy = _spawn(role, at)
	e.passive = true
	e.set_physics_process(false)
	e.global_position += Vector3.UP * 1.4
	var j: JetBrain = e.jet
	j.phase = JetBrain.Phase.HOVER
	j._show_left_gun()
	j.hw.thrust = 1.0
	e.body.set_stance(j.air_stance())
	var to: Vector3 = map.player.global_position - e.global_position
	e.face(atan2(to.x, to.z))
	return e


# ------------------------------------------------------------------ jet

func _run_arrival() -> void:
	var p: Player = map.player
	if _frame == 22:
		_kite = _spawn("kite", p.global_position + _fwd * minf(_lane - 2.0, 14.0))
		p.set_view(atan2(-_fwd.x, -_fwd.z), 0.25)
		var land: Vector3 = _kite.global_position
		_place_cam(land - _fwd * 6.5 + _right * 1.6 + Vector3.UP * 1.1, land + Vector3.UP * 2.0)
	if _kite == null or not is_instance_valid(_kite):
		_finish()
		return
	var kj: JetBrain = _kite.jet
	if kj.phase == JetBrain.Phase.DROP and _kite.global_position.y - p.global_position.y < 6.0 and kj._arrived \
			and not _done.has("drop"):
		_aim_view_at(_kite)
		var land: Vector3 = Vector3(_kite.global_position.x, p.global_position.y, _kite.global_position.z)
		_place_cam(land - _fwd * 7.0 + _right * 1.6 + Vector3.UP * 1.2, _kite.body.chest_position() + Vector3.DOWN * 1.0)
		_snap("drop", true)
	if kj.phase == JetBrain.Phase.LAND and kj._t >= 0.12:
		_snap("land", true)
	if kj.phase == JetBrain.Phase.HOVER and _hover_since < 0:
		_hover_since = _frame
	if _hover_since > 0 and _frame == _hover_since + 70:
		_aim_view_at(_kite)
		_frame_on(_kite, 3.4, 0.55, 0.15)
		_snap("kite", true)
	if _hover_since > 0 and _frame == _hover_since + 80:
		_hornet = _spawn("hornet", p.global_position + _fwd * minf(_lane - 4.0, 9.0))
		_hornet.jet._kick_wait = 999.0
		_hornet.jet._dive_wait = 999.0
	if _hornet == null or not is_instance_valid(_hornet):
		if _frame > 1500:
			_finish()
		return
	var hj: JetBrain = _hornet.jet
	if hj.phase == JetBrain.Phase.HOVER and hj._t > 1.6 and hj.shots > 4 and not _done.has("hornet"):
		_aim_view_at(_hornet)
		_frame_on(_hornet, 2.6, 0.45, 0.1)
		_snap("hornet", true)
	if _done.has("hornet") and hj.kicks == 0 and hj.phase == JetBrain.Phase.HOVER and _frame % 30 == 0:
		hj._kick_wait = 0.0
	if hj.phase == JetBrain.Phase.KICK and hj._boots().distance_to(p.global_position + Vector3.UP) < 4.5:
		_aim_view_at(_hornet)
		# Side-on to his flight: boots first.
		var across: Vector3 = _flat(hj._kick_dir).cross(Vector3.UP).normalized()
		var c: Vector3 = _hornet.body.chest_position()
		_place_cam(c + across * 4.2 + Vector3.UP * 0.3 - hj._kick_dir * 0.8, c)
		_snap("kick_in", true)
	if hj.kick_hits > 0 and _hit_frame < 0:
		_hit_frame = _frame
	if _hit_frame > 0 and _frame == _hit_frame + 14:
		# His eyes only (the operative has no body for an outside camera).
		_snap("kicked", false)
	if (_hit_frame > 0 and _frame > _hit_frame + 40) or _frame > 2400:
		print("jet demo: kite lands %d lifts %d shots %d | hornet shots %d kicks %d hits %d | player %.0f hp, dive %s" % [
			kj.landings, kj.lifts, kj.shots, hj.shots, hj.kicks, hj.kick_hits, p.health, str(p.in_dive_stance())])
		_finish()


# ------------------------------------------------------------------ jet_fail

func _run_fail() -> void:
	var p: Player = map.player
	if _man == null:
		if _piece_i >= _pieces.size():
			print("jet fail demo: ", " | ".join(_log))
			_finish()
			return
		_man = _spawn("kite", p.global_position + _fwd * minf(_lane - 2.0, 12.0))
		_man.jet._kick_wait = 999.0
		_spawn_frame = _frame
		_fail_frame = -1
		p.set_view(atan2(-_fwd.x, -_fwd.z), 0.3)
		return
	var j: JetBrain = _man.jet
	var piece: StringName = _pieces[_piece_i]
	var tag: String = "fail_%s" % piece
	if _fail_frame < 0 and j.phase == JetBrain.Phase.HOVER and j._t > 1.2:
		# Rounds from behind and a little above into the piece, until it gives.
		var at: Vector3 = j.hw.piece_position(piece)
		var back: Vector3 = -_man.global_basis.z
		var from: Vector3 = at + back * 3.0 + Vector3.UP * 0.4 + _man.global_basis.x * (0.0 if piece == &"tank" else 0.3 * signf(at.x - _man.global_position.x))
		var dir: Vector3 = (at - from).normalized()
		Ballistics.fire(_rifle, from, dir, p)
		if j.pack_dead:
			_fail_frame = _frame
			_frame_on(_man, 7.0, 0.2, 0.6)
			_snap(tag + "_1", true)
	if _fail_frame > 0:
		var since: int = _frame - _fail_frame
		if since == 30:
			_frame_on(_man, 7.5, 0.0, 0.7)
			_snap(tag + "_2", true)
		if since == 75:
			_frame_on(_man, 8.0, -0.1, 0.8)
			_snap(tag + "_3", true)
		if since == 200 or (not _man.alive and since > 80 and since == 150):
			_log.append("%s: failure %s, phase %s, alive %s, blowups %d crashes %d, y %.1f" % [
				piece, j.failure, JetBrain.Phase.keys()[j.phase], str(_man.alive), j.blowups, j.crashes,
				_man.global_position.y - p.global_position.y])
			_frame_on(_man, 6.0, -0.2, 0.8)
			_snap(tag + "_4", true)
		if since > 210:
			if is_instance_valid(_man):
				_man.queue_free()
			_man = null
			_piece_i += 1
	elif _frame - _spawn_frame > 900:
		_log.append("%s: never hovered (phase %s)" % [piece, JetBrain.Phase.keys()[j.phase]])
		_man.queue_free()
		_man = null
		_piece_i += 1


# ------------------------------------------------------------------ jet_teaser

func _run_teaser(delta: float) -> void:
	var p: Player = map.player
	if _hornet == null:
		_hornet = _spawn("hornet", p.global_position + _fwd * minf(_lane - 2.0, 7.0))
		var j0: JetBrain = _hornet.jet
		j0._kick_wait = 999.0
		j0._dive_wait = 999.0
		# For the camera: he strafes to and fro across the open lane rather
		# than circling into the buildings.
		j0.cfg = j0.cfg.duplicate() as JetConfig
		j0.cfg.orbit_deg_per_s = 16.0
		j0.cfg.orbit_flip_time = Vector2(1.1, 1.8)
		j0.cfg.kick = false
		p.invulnerable = true
		# The operative's gun and arms stay out of the shot.
		for c: Node in p.camera().get_children():
			if c is Node3D:
				(c as Node3D).visible = false
		_cam.make_current()
		_cam.fov = 46.0
		_build_titles()
		return
	_hide_layers()
	var j: JetBrain = _hornet.jet
	if j.phase == JetBrain.Phase.DROP or j.phase == JetBrain.Phase.LAND or (j.phase == JetBrain.Phase.LIFT and j._t < 1.0):
		# Wait in the dark until he's up: the clip starts on him flying.
		_fade.color.a = 1.0
		_look = _hornet.body.chest_position()
		_cam_dist = 7.5
		return
	if _t == 0.0:
		print("jet teaser: starts at frame %d" % Engine.get_frames_drawn())
	_t += delta
	var chest: Vector3 = _hornet.body.chest_position()
	var head: Vector3 = _hornet.body.bone_position(&"head")
	# Closing: wide and low, then in to the visor, swinging round to his front.
	var k: float = smoothstep(0.0, TEASER_LEN - 1.5, _t)
	var to_p: Vector3 = _flat(p.global_position - chest).normalized()
	var side: Vector3 = to_p.rotated(Vector3.UP, lerpf(-0.75, -0.3, k))
	var aim_at: Vector3 = chest.lerp(head + Vector3.UP * 0.02, k * 0.9)
	var lift: float = lerpf(-1.5, -0.12, k)
	var want: float = lerpf(7.5, 1.45, k)
	# Never through a wall: the distance eases in short of anything between.
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var dir: Vector3 = (side * want + Vector3.UP * lift).normalized()
	var r: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(aim_at, aim_at + dir * (want + 0.4), Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS))
	if not r.is_empty():
		var hit: Vector3 = r["position"]
		want = minf(want, aim_at.distance_to(hit) - 0.4)
	_cam_dist = lerpf(_cam_dist, want, clampf(delta * 6.0, 0.0, 1.0))
	var cam_pos: Vector3 = aim_at + dir * _cam_dist
	_look = _look.lerp(aim_at, clampf(delta * 12.0, 0.0, 1.0))
	_cam.fov = lerpf(46.0, 32.0, k)
	_cam.look_at_from_position(cam_pos, _look)
	_fade.color.a = maxf(0.0, 1.0 - _t / 0.4)
	_title.modulate.a = clampf((_t - (TEASER_LEN - 2.3)) / 0.45, 0.0, 1.0)
	_sub.modulate.a = clampf((_t - (TEASER_LEN - 1.85)) / 0.45, 0.0, 1.0)
	if _t > TEASER_LEN - 0.35:
		_fade.color.a = clampf((_t - (TEASER_LEN - 0.35)) / 0.35, 0.0, 1.0)
	if _t >= TEASER_LEN:
		print("jet teaser: hornet shots %d, phase %s, frame %d" % [j.shots, JetBrain.Phase.keys()[j.phase], Engine.get_frames_drawn()])
		set_physics_process(false)
		get_tree().quit()


## Every 2D layer but the titles stays out of the teaser (the HUD, callouts).
func _hide_layers() -> void:
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if _title == null or n != _title.get_parent():
			(n as CanvasLayer).visible = false


func _build_titles() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = Label.new()
	_title.text = "HORNET"
	var ts: LabelSettings = LabelSettings.new()
	ts.font_size = 96
	ts.font_color = Color(1.0, 0.72, 0.22)
	ts.outline_size = 16
	ts.outline_color = Color(0.3, 0.02, 0.05)
	ts.shadow_size = 10
	ts.shadow_color = Color(0, 0, 0, 0.6)
	ts.shadow_offset = Vector2(3, 5)
	_title.label_settings = ts
	_title.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_title.position = Vector2(-220.0, -230.0)
	_title.size = Vector2(440.0, 120.0)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	_sub = Label.new()
	_sub.text = "TRIAD JET TROOPER  ·  TWIN SWITCHED GLOCKS"
	var ss: LabelSettings = LabelSettings.new()
	ss.font_size = 26
	ss.font_color = Color(0.92, 0.88, 0.8)
	ss.outline_size = 8
	ss.outline_color = Color(0, 0, 0)
	_sub.label_settings = ss
	_sub.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sub.position = Vector2(-400.0, -115.0)
	_sub.size = Vector2(800.0, 40.0)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.modulate.a = 0.0
	layer.add_child(_title)
	layer.add_child(_sub)
	layer.add_child(_fade)


# ------------------------------------------------------------------ helpers

func _spawn(role: String, at: Vector3) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/%s.tres" % role) as EnemyConfig
	e.look_seed = 4100 + _frame
	_squad.add(e)
	map.add_child(e)
	e.global_position = _ground(at) + Vector3.UP * 0.05
	var to: Vector3 = map.player.global_position - e.global_position
	e.face(atan2(to.x, to.z))
	# As the spawners send them: they know where he is.
	e.awareness = 1.0
	e.last_known = map.player.global_position
	e._enter(Enemy.State.COMBAT)
	return e


func _ground(at: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = map.player.get_world_3d().direct_space_state
	var r: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 4.0, Ballistics.LAYER_WORLD))
	if r.is_empty():
		return at
	var hit: Vector3 = r["position"]
	return hit


## The camera on a man: `dist` m out in front of him (turned `swing` rad round
## toward the operative's right), `lift` m above his chest.
func _frame_on(e: Enemy, dist: float, lift: float, swing: float) -> void:
	var chest: Vector3 = e.body.chest_position()
	var face: Vector3 = e.global_basis.z
	face.y = 0.0
	face = face.normalized().rotated(Vector3.UP, swing)
	_place_cam(chest + face * dist + Vector3.UP * lift, chest + Vector3.UP * 0.1)


## The camera at `pos` looking at `at`, pulled in short of any wall between.
func _place_cam(pos: Vector3, at: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = map.player.get_world_3d().direct_space_state
	var r: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at, pos, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS))
	if not r.is_empty():
		var hit: Vector3 = r["position"]
		pos = hit + (at - hit).normalized() * 0.3
	_cam.look_at_from_position(pos, at)


func _aim_view_at(e: Enemy) -> void:
	var p: Player = map.player
	var to: Vector3 = e.body.chest_position() - p.camera().global_position
	p.set_view(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))


## The longest open stretch from the operative: no wall in the way, ground
## under it, and sky over it (they fly).
func _pick_lane(p: Player) -> void:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var from: Vector3 = p.global_position + Vector3.UP * 0.5
	var best: float = -1.0
	for i: int in 36:
		var dir: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 36.0)
		var run: float = 0.0
		for m: int in range(1, 17):
			var at: Vector3 = from + dir * float(m)
			var wall: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS))
			var floor_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 1.5, Ballistics.LAYER_WORLD))
			var roof: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * 10.0, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS))
			if not wall.is_empty() or floor_hit.is_empty() or not roof.is_empty():
				break
			run = float(m)
		if run > best:
			best = run
			_fwd = dir
	_right = _fwd.cross(Vector3.UP).normalized()
	_lane = maxf(best, 6.0)
	print("jet demo: lane %.0f m" % best)


func _snap(moment: String, with_cam: bool, with_eye: bool = true) -> void:
	if _done.has(moment):
		return
	_done[moment] = true
	_shoot.call_deferred(moment, with_cam, with_eye)


func _shoot(moment: String, with_cam: bool, with_eye: bool) -> void:
	if _dir.is_empty():
		return
	get_tree().paused = true
	await RenderingServer.frame_post_draw
	if with_eye:
		get_viewport().get_texture().get_image().save_png(_dir.path_join("jet_%s.png" % moment))
	if with_cam:
		# The outside camera without the HUD and the overlay.
		var shown: Array[CanvasLayer] = []
		for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if (n as CanvasLayer).visible:
				shown.append(n as CanvasLayer)
				(n as CanvasLayer).visible = false
		_cam.make_current()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_dir.path_join("jet_%s_cam.png" % moment))
		map.player.camera().make_current()
		for cl: CanvasLayer in shown:
			cl.visible = true
	get_tree().paused = false
	print("capture jet_%s" % moment)


func _finish() -> void:
	set_physics_process(false)
	await get_tree().create_timer(0.5).timeout
	remove_from_group(&"capture_busy")


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
