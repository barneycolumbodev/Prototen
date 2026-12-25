class_name SnatchDemo
extends Node
## Cloud screenshots of the Snatch mechanic & first-person Melee Weapons
## (`-- --demo=snatch`, run with Godot's `--fixed-fps 60`; docs/design.md §5.7d).
## Captures:
##   sn_01_pop_prompt.png    - Collar Check pops enemy Type 56 spinning airborne + RB SNATCH prompt
##   sn_02_type56_fp.png     - Snatched Type 56 wielded in first person (single mag badge)
##   sn_03_mossberg500_fp.png   - Snatched Mossberg 500 pump shotgun wielded in first person
##   sn_04_uzi_fp.png        - Snatched Uzi SMG wielded in first person
##   sn_05_fire_axe_fp.png   - Snatched Fire Axe wielded in first person
##   sn_06_axe_embed.png     - Fire Axe overhead power strike sunk into enemy + LT WRENCH prompt
##   sn_07_axe_wrench.png    - LT wrench-out finishing enemy in a shower of blood
##   sn_08_cleaver_fp.png    - Snatched Chinese Cleaver wielded in first person
##   sn_09_throw_cock.png    - Holding LT to cock melee weapon back (RT THROW reticle)
##   sn_10_throw_impact.png  - Hurling the Fire Axe / Cleaver into an enemy with LT + RT
## `-- --demo=snatch_guns` shows only the Uzi, the Type 56 and the Mossberg 500: sn_<gun>_hip,
## _aim and _fire.png, and pump_rack_1 to _4.png (the pump's stroke). `--guns=pump` shows only that one.

var room: TestRoom
var guns_only: bool = false
var _guns: Array[StringName] = [&"smg", &"type56", &"pump"]
## The pump's stroke, photographed on the way up, at the rear, going forward and home.
const RACK_TIMES: Array[float] = [0.1, 0.34, 0.58, 0.68]
var _racks: int = 0
var _frame: int = 0
var _dir: String = ""
var _player: Player
var _men: Array[Enemy] = []
var _report: PackedStringArray = PackedStringArray()


func _ready() -> void:
	add_to_group(&"capture_busy")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_dir = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--guns="):
			_guns.assign(Array(arg.trim_prefix("--guns=").split(",")).map(func(n: String) -> StringName: return StringName(n)))
	_player = room.player
	_player.invulnerable = true
	room.shooting_range.clear_targets()
	_player.global_position = Vector3(0.0, 0.0, 6.0)
	_player.set_view(0.0, -0.02)
	_player.reset_camera_smoothing()
	# Deterministic 100% collar check pop & embed for clean screenshot staging.
	_player.snatch_config.collar_check_pop_chance = 1.0
	_spawn_man("res://data/enemies/enforcer.tres", Vector3(0.0, 0.0, 4.4), 17)


func _spawn_man(cfg_path: String, at: Vector3, seed_value: int) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load(cfg_path) as EnemyConfig
	e.passive = true
	e.look_seed = seed_value
	room.add_child(e)
	e.global_position = at
	var to: Vector3 = _player.global_position - at
	e.face(atan2(to.x, to.z))
	_men.append(e)
	return e


func _clear_men() -> void:
	for e: Enemy in _men:
		if is_instance_valid(e):
			e.queue_free()
	_men.clear()
	for n: Node in get_tree().get_nodes_in_group(&"dropped_guns"):
		if is_instance_valid(n):
			n.queue_free()


func _spawn_airborne(id: StringName, offset: Vector3 = Vector3(0.0, 1.35, -1.6)) -> SnatchableWeapon:
	var path: String = PlayerSnatch.WORLD_SCENES.get(id, "")
	var ps: PackedScene = load(path) as PackedScene
	var sw: SnatchableWeapon = SnatchableWeapon.new()
	sw.collision_layer = Ballistics.LAYER_DEBRIS
	sw.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.4, 0.12, 0.05)
	cs.shape = box
	sw.add_child(cs)
	if ps:
		sw.add_child(ps.instantiate())
	room.add_child(sw)
	sw.global_position = _player.global_position + offset
	sw.linear_velocity = Vector3(0.0, 2.2, 0.3)
	sw.angular_velocity = Vector3(4.0, 7.0, 5.0)
	sw.configure(id, _player.snatch_config, true, false)
	return sw


func _process(_delta: float) -> void:
	_frame += 1
	if guns_only:
		_show_guns()
		return
	var sn: PlayerSnatch = _player.snatch
	var mw: PlayerMeleeWeapon = _player.melee_weapon
	var w: PlayerWeapon = _player.weapon()
	match _frame:
		10:
			# 1. Collar check on braced enemy -> pops his weapon spinning airborne!
			var e0: Enemy = _men[0]
			if is_instance_valid(e0) and e0.body and e0.body.gun:
				e0.body.gun.queue_free()
				e0.body.gun = null
			# Give him a classic Type 56 to pop cleanly in front of the camera.
			var sw0: SnatchableWeapon = _spawn_airborne(&"type56", Vector3(0.05, 1.48, -1.75))
			sw0.linear_velocity = Vector3(0.0, 1.5, 0.2)
		16:
			_shoot("01_pop_prompt")
		22:
			# 2. Snatch the Type 56 out of midair!
			sn.script_snatch()
		40:
			_shoot("02_type56_fp")
		46:
			# 3. Chain directly into a Mossberg 500 pump shotgun!
			var sw_p: SnatchableWeapon = _spawn_airborne(&"pump")
			sn.script_snatch(sw_p)
		66:
			_shoot("03_mossberg500_fp")
		72:
			# 4. Chain directly into an Uzi SMG!
			var sw_u: SnatchableWeapon = _spawn_airborne(&"smg")
			sn.script_snatch(sw_u)
		92:
			_shoot("04_uzi_fp")
		98:
			# 5. Chain into a Fire Axe!
			_clear_men()
			_spawn_man("res://data/enemies/gunman.tres", Vector3(0.0, 0.0, 4.35), 23)
			var sw_a: SnatchableWeapon = _spawn_airborne(&"hatchet")
			sn.script_snatch(sw_a)
		118:
			_shoot("05_fire_axe_fp")
		124:
			# 6. Hold RT to charge Fire Axe overhead power strike!
			if mw.data:
				mw.data.power_embed_chance = 1.0
			mw.script_input(true, false)
		152:
			# Release RT -> overhead strike embeds deep into enemy shoulder blade!
			mw.script_input(false, false)
		174:
			_shoot("06_axe_embed")
		180:
			# 7. Press LT to WRENCH the Fire Axe out in a blood shower!
			mw.script_wrench()
		196:
			_shoot("07_axe_wrench")
		220:
			# 8. Chain into Chinese Cleaver!
			mw.end_script_input()
			_clear_men()
			_spawn_man("res://data/enemies/gunman.tres", Vector3(0.0, 0.0, 3.2), 29)
			var sw_c: SnatchableWeapon = _spawn_airborne(&"cleaver")
			sn.script_snatch(sw_c)
		242:
			_shoot("08_cleaver_fp")
		248:
			# 9. Hold LT to cock the cleaver back for a throw!
			mw.script_input(false, true)
		264:
			_shoot("09_throw_cock")
		268:
			# 10. Press RT while holding LT to hurl the cleaver into the enemy!
			mw.script_input(true, true)
		280:
			_shoot("10_throw_impact")
		296:
			mw.end_script_input()
			_report.append("snatch demo: snatches=%d chains=%d embeds=%d wrenches=%d throws=%d gun=%s" % [
				sn.snatches, sn.chains, mw.embeds, mw.wrenches, mw.throws, w.data.display_name])
			_finish()


func _show_guns() -> void:
	var w: PlayerWeapon = _player.weapon()
	var step: int = _frame % 100
	var id: StringName = _guns[mini(_frame / 100, _guns.size() - 1)]
	if id == &"pump" and step > 62 and _racks < RACK_TIMES.size() and w.pump_t >= RACK_TIMES[_racks]:
		_racks += 1
		_shoot("pump_rack_%d" % _racks)
	match step:
		10:
			_clear_men()
			_player.snatch.script_snatch(_spawn_airborne(id))
		34:
			_shoot("%s_hip" % id)
		36:
			w.script_input(false, true)
		58:
			_shoot("%s_aim" % id)
		62:
			w.script_input(true, true)
		64:
			_shoot("%s_fire" % id)
		66:
			w.script_input(false, false)
		99:
			if _frame / 100 >= _guns.size() - 1:
				_finish()


func _finish() -> void:
	for line: String in _report:
		print(line)
	set_process(false)
	remove_from_group(&"capture_busy")


func _shoot(tag: String) -> void:
	if _dir.is_empty():
		return
	_save.call_deferred(tag)


func _save(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join("sn_%s.png" % tag))
