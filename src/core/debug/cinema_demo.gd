class_name CinemaDemo
extends Node
## Contact sheets of the scenes (docs/design.md §5.9), for checking them in
## the cloud. Run with Godot's `--fixed-fps 30`:
##   `-- --demo=cinema --moves=pistol_chin,shotgun_boot`
## Options: `--victim=surrender|cower|crawl|gut`, `--gun=<weapon>`,
## `--part=<id>` (an active to install; by default from the move's name),
## `--blade=hatchet|cleaver`, `--frames=12`, `--cols=4`, `--from=0.0`,
## `--to=9.0`, `--place=x,y,z,yaw`. Only the pictures it keeps are drawn, so a
## scene costs about as many seconds as it has pictures.
## `--reel` with Godot's `--write-movie` films them instead, from the eyes and
## back, and prints each one's frames; `tools/reel.py` cuts them together.

var room: TestRoom
var map: ChinatownMap
var _dir: String = ""
var _opts: Dictionary[String, String] = {}
var _player: Player


func _ready() -> void:
	add_to_group(&"capture_busy")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_dir = arg.trim_prefix("--capture-dir=")
		elif arg == "--reel":
			_opts["reel"] = ""
		elif arg.begins_with("--") and arg.contains("="):
			_opts[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	_player = room.player if room else map.player
	_run.call_deferred()


func _opt(key: String, other: String) -> String:
	return _opts.get(key, other)


func _host() -> Node:
	if room:
		return room
	return map


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	if room:
		room.shooting_range.clear_targets()
	_player.invulnerable = true
	for id: String in _opt("moves", "pistol_chin").split(","):
		await _execution(StringName(id))
	RenderingServer.render_loop_enabled = true
	remove_from_group(&"capture_busy")
	get_tree().quit()


func _place() -> Vector4:
	var p: PackedStringArray = _opt("place", "0,0,4,0").split(",")
	return Vector4(p[0].to_float(), p[1].to_float(), p[2].to_float(), p[3].to_float())


## The gun each move was made for, by the start of its name.
const GUNS: Dictionary[String, String] = {
	"shotgun": "spas12", "rifle": "aug", "long": "aug", "heavy": "mg42", "mg": "mg42", "smg": "mp5",
	"magnum": "magnum44", "slagger": "slagger", "bolter": "bolter", "amr": "kestrel", "m32": "m32",
}


func _arm(id: StringName) -> void:
	var kind: String = String(id).get_slice("_", 0)
	var usual: String = "fire_axe" if kind == "axe" else ("cleaver" if kind == "cleaver" else "")
	var blade: String = _opt("blade", usual)
	_player.melee_weapon.unequip()
	if blade != "":
		_player.melee_weapon.equip(load("res://data/weapons/snatched/%s.tres" % blade) as MeleeWeaponData)
		return
	var gun: String = _opt("gun", GUNS[kind] if GUNS.has(kind) else "pistol_57")
	var w: PlayerWeapon = _player.weapon()
	for i: int in w.slots.size():
		if w.slots[i].data.resource_path.get_file().get_basename() == gun:
			w.select_now(i)
			return
	push_warning("cinema: no gun %s" % gun)


## Puts the active a move is about in the operative (its name starts with
## the part's: `gx4_breach`).
func _install(id: StringName) -> void:
	var want: String = _opt("part", String(id).get_slice("_", 0))
	for p: PartData in LoadoutStore.LIBRARY.parts:
		if p.is_active() and String(p.id).begins_with(want):
			var lo: BodyLoadout = _player.loadout.copy()
			for need: String in ActivesDemo.NEEDS.get(String(p.id), []):
				lo.install(LoadoutStore.LIBRARY.find(StringName(need)))
			lo.install(p)
			_player.apply_loadout(lo)
			return


## Whose moves start behind him, or with him on the floor.
func _behind(id: StringName) -> bool:
	return _opts.has("behind") or id in [&"pistol_nape", &"long_back", &"cleaver_throat", &"neck_snap"]


func _state(id: StringName) -> Enemy.State:
	var usual: String = "crawl" if String(id).begins_with("prone") or id in [&"axe_log", &"cleaver_spine"] else "surrender"
	match _opt("victim", usual):
		"crawl":
			return Enemy.State.CRAWL
		"gut":
			return Enemy.State.GUT
		"cower":
			return Enemy.State.COWER
	return Enemy.State.SURRENDER


func _man(at: Vector3, seed_value: int) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/%s.tres" % _opt("enemy", "gunman")) as EnemyConfig
	e.passive = true
	e.look_seed = seed_value
	_host().add_child(e)
	e.global_position = at
	return e


func _execution(id: StringName) -> void:
	Gore.clear()
	var p: Vector4 = _place()
	var yaw: float = deg_to_rad(p.w)
	_player.global_position = Vector3(p.x, p.y, p.z)
	_player.set_view(yaw, 0.0)
	_player.reset_camera_smoothing()
	_arm(id)
	_install(id)
	var ahead: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var e: Enemy = _man(_player.global_position + ahead * 1.5, 31 + id.hash() % 40)
	var away: float = 1.0 if _behind(id) or _state(id) == Enemy.State.CRAWL else -1.0
	e.face(atan2(ahead.x * away, ahead.z * away))
	await _wait(20)
	e._enter(_state(id))
	await _wait(24)
	var ex: PlayerExecution = _player.execution
	var first: int = 0
	if _opts.has("reel"):
		_player.set_view(yaw, deg_to_rad(-14.0))
		await _wait(40)
		RenderingServer.render_loop_enabled = true
		first = Engine.get_process_frames()
		await _wait(12)
	if not ex.begin(e, id):
		print("capture: no such move ", id)
		return
	if _opts.has("reel"):
		await ex.finished
		await _wait(8)
		RenderingServer.render_loop_enabled = false
		print("reel: %s %d %d" % [id, first, Engine.get_process_frames()])
	else:
		await _sheet(ex.stage, String(id))
	await _wait(20)
	print("capture: %s alive=%s input=%s at=%s" % [id, is_instance_valid(e) and e.alive, _player.input_enabled, _player.global_position])
	if is_instance_valid(e):
		e.queue_free()
	await _wait(2)


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


## Plays `stage` out and saves evenly spaced pictures as one sheet.
func _sheet(stage: CineStage, id: String) -> void:
	var from: float = _opt("from", "0.0").to_float()
	var to: float = minf(_opt("to", "99.0").to_float(), stage.length)
	var n: int = _opt("frames", "12").to_int()
	var cols: int = _opt("cols", "4").to_int()
	var shots: Array[Image] = []
	var times: PackedStringArray = PackedStringArray()
	var misses: Array[Puppet] = stage.actors.duplicate()
	# A death holds its last shot: it's over when its length is.
	while is_instance_valid(stage) and not stage.done and shots.size() < n:
		var due: float = lerpf(from, to, (shots.size() + 0.5) / n)
		if stage.t >= due:
			shots.append(await _picture())
			times.append("%.2f" % stage.t if is_instance_valid(stage) else "end")
		else:
			await get_tree().process_frame
	while is_instance_valid(stage) and not stage.done and not (stage.holds and stage.t >= stage.length):
		await get_tree().process_frame
	for a: Puppet in misses:
		for ch: StringName in a.worst_miss:
			if a.worst_miss[ch].x > 0.04:
				print("capture: %s %s %s misses by %.2f at %.2f" % [id, "operative" if a.player else "enemy", ch, a.worst_miss[ch].x, a.worst_miss[ch].y])
	if shots.is_empty():
		return
	var size: Vector2i = shots[0].get_size()
	var rows: int = ceili(float(shots.size()) / cols)
	var sheet: Image = Image.create(size.x * cols, size.y * rows, false, shots[0].get_format())
	for i: int in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % cols * size.x, i / cols * size.y))
	sheet.save_png(_dir.path_join("cine_%s.png" % id))
	print("capture: cine_%s.png at %s" % [id, ", ".join(times)])


func _picture() -> Image:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	return get_viewport().get_texture().get_image()
