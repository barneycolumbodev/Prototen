class_name SplatterDemo
extends Node
## Cloud screenshots of a short, one-sided fight from the player's own eye, on
## any map (`-- --demo=splatter`, with Godot's `--fixed-fps 60`): how much
## blood a player sees at Maximum (docs/design.md §5.5, "Splatter and
## spurts"). Four men stand 4 to 8 m ahead and take ordinary fire in turn:
## three Five-seveN rounds, an MP5 burst, a shell of buckshot, an M14 pair.
## Saves splatter_f<frame>.png, then prints peak counts and the time
## Gore's hit code took. `--splatter-frames=70,90` saves only those;
## `--splatter-clean` hides the HUD.

const START: int = 40
## [man, weapon, first frame after START, rounds, frames between them, zone]
const SHOTS: Array = [
	[0, "pistol_57", 0, 3, 9, &"chest"],
	[1, "mp5", 34, 7, 5, &"stomach"],
	[2, "mossberg500", 80, 1, 1, &"chest"],
	[3, "m14p", 104, 2, 12, &"chest"],
]
const PLACES: Array[Vector2] = [Vector2(-1.5, 4.2), Vector2(-0.35, 5.6), Vector2(1.0, 4.6), Vector2(2.4, 6.4)]
var _frames: Array[int] = [4, 14, 24, 42, 56, 70, 83, 90, 107, 120, 140, 180]

var player: Player
var _men: Array[Enemy] = []
var _frame: int = 0
var _dir: String = ""
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _peak_drops: int = 0
var _fire_us: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	add_to_group(&"capture_busy")
	Settings.gore_level = Gore.Level.MAXIMUM
	_rng.seed = 7
	for r: RandomNumberGenerator in [Gore._rng, Gore.drops._rng, Gore.bursts_fx._rng]:
		r.seed = 7
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_dir = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--splatter-frames="):
			_frames.clear()
			for f: String in arg.trim_prefix("--splatter-frames=").split(","):
				_frames.append(f.to_int())
		elif arg == "--splatter-clean":
			for c: Node in player.find_children("*", "CanvasLayer", true, false):
				(c as CanvasLayer).visible = false
	player.invulnerable = true
	_stand.call_deferred()


func _stand() -> void:
	await get_tree().physics_frame
	var fwd: Vector3 = -player.global_basis.z
	var right: Vector3 = player.global_basis.x
	for i: int in PLACES.size():
		var e: Enemy = Enemy.new()
		e.config = load("res://data/enemies/gunman.tres") as EnemyConfig
		e.passive = true
		e.look_seed = 1000 + i
		get_parent().add_child(e)
		e.global_position = player.global_position + fwd * PLACES[i].y + right * PLACES[i].x
		var to: Vector3 = player.global_position - e.global_position
		e.face(atan2(to.x, to.z))
		_men.append(e)


func _physics_process(_delta: float) -> void:
	_frame += 1
	for s: Array in SHOTS:
		var man: int = s[0]
		var gun: String = s[1]
		var first: int = s[2]
		var after: int = _frame - START - first
		var rounds: int = s[3]
		var gap: int = s[4]
		var zone: StringName = s[5]
		if after >= 0 and after % gap == 0 and after / gap < rounds:
			_shoot(_men[man], gun, zone)
	_peak_drops = maxi(_peak_drops, Gore.drop_count())
	# The cloud renders in software: draw only the frames that are kept.
	var after_start: int = _frame - START
	var draw: bool = _frame < 3
	for f: int in _frames:
		draw = draw or (after_start >= f - 2 and after_start <= f + 1)
	RenderingServer.render_loop_enabled = draw


func _process(_delta: float) -> void:
	var after: int = _frame - START
	if after in _frames and not FileAccess.file_exists(_dir.path_join("splatter_f%03d.png" % after)):
		var path: String = _dir.path_join("splatter_f%03d.png" % after)
		if DisplayServer.get_name() != "headless":  # headless: only the numbers
			get_viewport().get_texture().get_image().save_png(path)
	if after > _frames[-1]:
		var total: int = 0
		var worst: int = 0
		for us: int in _fire_us:
			total += us
			worst = maxi(worst, us)
		print("splatter: peak drops %d, stains %d, rays %d, a round's hit code %d us mean, %d us worst" % [_peak_drops,
				Gore.splat_count(), Gore.drops.rays_cast, total / maxi(_fire_us.size(), 1), worst])
		RenderingServer.render_loop_enabled = true
		remove_from_group(&"capture_busy")
		set_process(false)
		set_physics_process(false)


func _shoot(e: Enemy, gun: String, zone: StringName) -> void:
	var w: WeaponData = load("res://data/weapons/%s.tres" % gun) as WeaponData
	var from: Vector3 = player.camera().global_position
	var at: Vector3 = e.body.hitboxes[zone].global_position + Vector3(_rng.randf_range(-0.08, 0.08), _rng.randf_range(-0.05, 0.12), 0)
	var dir: Vector3 = from.direction_to(at)
	var volley: int = 0
	var start: int = Time.get_ticks_usec()
	for n: int in maxi(w.pellets, 1):
		var d: Vector3 = dir if w.pellets <= 1 else Ballistics.pattern_dir(dir, w.pattern_deg, n, w.pellets, 0.0, _rng)
		var id: int = Ballistics.fire(w, from, d, player, Vector3.INF, volley)
		if volley == 0:
			volley = id
	_fire_us.append(Time.get_ticks_usec() - start)
