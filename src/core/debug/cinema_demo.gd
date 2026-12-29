class_name CinemaDemo
extends Node
## Contact sheets of the scenes (docs/design.md §5.9), for checking them in
## the cloud. Run with Godot's `--fixed-fps 30`:
##   `-- --demo=cinema --moves=pistol_chin,shotgun_boot`
## With --write-movie, add --reel=1 to log frame ranges instead of sheets.
## Use --moves=new for 2.5, --moves=all for the whole library.
## Options: `--body=ghost|default|juggernaut`, `--victim=surrender|cower|crawl|gut`, `--gun=<weapon>`,
## `--blade=fire_axe|cleaver`, `--frames=12`, `--cols=4`, `--from=0.0`,
## `--to=9.0`, `--place=x,y,z,yaw`. Only the pictures it keeps are drawn, so a
## scene costs about as many seconds as it has pictures.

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
	if _opts.has("reel"):
		MusicDirector.disarm()
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	var ids: PackedStringArray = _opt("moves", "pistol_chin").split(",")
	if ids[0] in ["all", "new"]:
		var reel: Array[ExecMove] = PlayerExecution.moves() if ids[0] == "all" else ExecGrapples.moves() + ExecArsenal.moves()
		ids.clear()
		for m: ExecMove in reel:
			ids.append(m.id)
	for id: String in ids:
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
	"magnum": "magnum44", "slagger": "slagger", "bolter": "bolter", "amr": "kestrel", "m32": "m32", "flame": "flamethrower", "ironstave": "ironstave",
}


## The game preview and the playback test use the same loadout for a move.
static func equip(p: Player, id: StringName, opts: Dictionary[String, String] = {}) -> bool:
	var preset: String = opts.get("body", {&"flash_flurry": "ghost", &"choke_slam": "juggernaut", &"ear_box": "default"}.get(id, ""))
	if preset != "":
		var path: String = "res://data/body/loadout_default.tres" if preset == "default" else "res://data/body/presets/%s.tres" % preset
		if not ResourceLoader.exists(path):
			push_warning("cinema: no body preset %s" % preset)
			return false
		p.apply_loadout((load(path) as BodyLoadout).copy())
	var move: ExecMove = PlayerExecution.find(id)
	if move and move.part_id != &"" and not p.augments.find(move.part_id):
		var lo: BodyLoadout = p.loadout.copy()
		lo.install(LoadoutStore.LIBRARY.find(move.part_id))
		p.apply_loadout(lo)
	var kind: String = String(id).get_slice("_", 0)
	var usual: String = "fire_axe" if kind == "axe" else ("cleaver" if kind == "cleaver" else "")
	var blade: String = opts.get("blade", usual)
	p.melee_weapon.unequip()
	if blade != "":
		p.melee_weapon.equip(load("res://data/weapons/snatched/%s.tres" % blade) as MeleeWeaponData)
		return true
	var gun: String = opts.get("gun", GUNS.get(kind, "pistol_57"))
	var w: PlayerWeapon = p.weapon()
	for i: int in w.slots.size():
		if w.slots[i].data.resource_path.get_file().get_basename() == gun:
			w.select_now(i)
			return true
	push_warning("cinema: no gun %s" % gun)
	return false


## Whose moves start behind him, or with him on the floor.
static func starts_behind(id: StringName) -> bool:
	return id in [&"pistol_nape", &"long_back", &"cleaver_throat", &"neck_snap", &"german_suplex", &"prone_hoist", &"shotgun_yoke", &"rifle_vault", &"axe_crook"]


static func starts_prone(id: StringName) -> bool:
	return String(id).begins_with("prone") or id in [&"axe_log", &"cleaver_spine", &"rifle_vault"]


static func starts_flank(id: StringName) -> bool:
	return id in [&"heel_arc", &"smg_slide", &"shotgun_snap"]


static func entry_state(id: StringName, override: String = "") -> Enemy.State:
	var usual: String = "crawl" if starts_prone(id) else "surrender"
	if id in [&"front_lock", &"rifle_charge", &"cleaver_rise"]:
		usual = "gut"
	elif id in [&"pistol_wrist", &"shotgun_snap", &"ear_box"]:
		usual = "cower"
	match override if override != "" else usual:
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
	if not equip(_player, id, _opts):
		return
	var ahead: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var e: Enemy = _man(_player.global_position + ahead * 1.5, 31 + id.hash() % 40)
	var state: Enemy.State = entry_state(id, _opt("victim", ""))
	var away: float = 1.0 if _opts.has("behind") or starts_behind(id) or state == Enemy.State.CRAWL else -1.0
	e.face(yaw + PI / 2 if starts_flank(id) else atan2(ahead.x * away, ahead.z * away))
	await _wait(4 if _opts.has("reel") else 20)
	e._enter(state)
	await _wait(8 if _opts.has("reel") else 24)
	var ex: PlayerExecution = _player.execution
	if not ex.begin(e, id):
		print("capture: cannot play ", id)
		e.queue_free()
		return
	if _opts.has("reel"):
		var start: int = Engine.get_process_frames()
		RenderingServer.render_loop_enabled = true
		await ex.stage.finished
		RenderingServer.render_loop_enabled = false
		print("reel ", id, " ", start, " ", Engine.get_process_frames())
	else:
		await _sheet(ex.stage, String(id))
	await _wait(4 if _opts.has("reel") else 20)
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
	while is_instance_valid(stage) and not stage.done and shots.size() < n:
		var due: float = lerpf(from, to, (shots.size() + 0.5) / n)
		if stage.t >= due:
			shots.append(await _picture())
			times.append("%.2f" % stage.t if is_instance_valid(stage) else "end")
		else:
			await get_tree().process_frame
	while is_instance_valid(stage) and not stage.done:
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
