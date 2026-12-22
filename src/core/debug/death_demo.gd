class_name DeathDemo
extends CinemaDemo
## Contact sheets of the operative's deaths (docs/design.md §5.11). Run with
## Godot's `--fixed-fps 30`:
##   `-- --demo=death --deaths=riddled+burst,headshot+none`
## Each is `<fall>+<finisher>`; either can be `any` (the game picks) and the
## finisher `none`. Options: `--enemy=<config>`, `--mate=1`, `--dist=6`,
## `--kind=shot|melee|fire|blast|dog|saw`, `--off=<degrees he looks away>`,
## `--move=x,y,z` (his speed), and CinemaDemo's `--frames`, `--cols`,
## `--from`, `--to`, `--place`, `--gun`.


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	if room:
		room.shooting_range.clear_targets()
	for id: String in _opt("deaths", "riddled+burst").split(","):
		await _death(id)
	RenderingServer.render_loop_enabled = true
	remove_from_group(&"capture_busy")
	get_tree().quit()


func _death(id: String) -> void:
	Gore.clear()
	var p: Vector4 = _place()
	var yaw: float = deg_to_rad(p.w)
	_player.global_position = Vector3(p.x, p.y, p.z)
	_player.set_view(yaw + deg_to_rad(_opt("off", "0").to_float()), 0.0)
	_player.reset_camera_smoothing()
	_arm(&"death")
	var ahead: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var from: Node3D = _killer(_player.global_position + ahead * _opt("dist", "6").to_float(), 31 + id.hash() % 40)
	var mate: Enemy = null
	if _opt("mate", "") != "":
		mate = _dressed("gunman", _player.global_position + ahead * 5.0 + Vector3(1.2, 0.0, 0.0), 7)
		mate.face(atan2(-ahead.x, -ahead.z))
	if from is Enemy and ((from as Enemy).jet or (from as Enemy).mg):
		await _set_up(from as Enemy)
	await _wait(26)
	var d: PlayerDeath = _player.death
	d.cfg = d.cfg.duplicate() as DeathConfig
	d.cfg.mate_chance = 1.0 if mate else 0.0
	d.cfg.longest = 30.0
	d.cfg.linger = 60.0
	var parts: PackedStringArray = id.split("+")
	d.only_fall = &"" if parts[0] == "any" else StringName(parts[0])
	d.only_finisher = &"" if parts.size() < 2 or parts[1] == "any" else StringName(parts[1])
	var v: PackedStringArray = _opt("move", "0,0,0").split(",")
	_player.velocity = Vector3(v[0].to_float(), v[1].to_float(), v[2].to_float())
	var gun: WeaponData = (from as Enemy).config.weapon if from is Enemy else null
	var up: float = {"head": 0.0, "neck": 0.17, "chest": 0.4, "belly": 0.75, "legs": 1.1}.get(_opt("zone", "chest"), 0.4)
	var eye: Vector3 = _player.camera().global_position
	for i: int in 4:
		_player.note_hurt(StringName(_opt("kind", "shot")), from, eye + Vector3.DOWN * up, ahead * -1.0, 10.0, gun)
	_player.take_damage(9999.0, ahead)
	await get_tree().process_frame
	if d.stage == null:
		print("capture: no scene for ", id)
		return
	print("capture: %s plays %s + %s, killer %s, %.2f s" % [id, d.fall.id, d.finisher.id if d.finisher else &"none", from.name if from else &"nobody", d.stage.length])
	await _sheet(d.stage, "death_" + id.replace("+", "_"))
	_player.respawn()
	await _wait(4)
	print("capture: back: alive=%s input=%s scene=%s eye=%s hud=%s speed=%.2f" % [not _player.dead, _player.input_enabled, _player.scene,
			_player.camera().current, get_viewport().canvas_cull_mask != CineStage.CINEMA_LAYER, Engine.time_scale])
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		n.queue_free()
	if is_instance_valid(from):
		from.queue_free()
	await _wait(2)


## A machine gun on its tripod with its second man, or a jet trooper up in the air.
func _set_up(e: Enemy) -> void:
	_player.invulnerable = true
	if room:
		room.wave_mode._build_navigation()
	var team: Squad = Squad.new()
	add_child(team)
	team.set_player(_player)
	var men: Array[Enemy] = [e]
	if e.mg:
		var l: Enemy = _dressed("mg42_loader", e.global_position + e.global_basis.x * 0.9, 23)
		l.face(e.rotation.y)
		MgTeam.link(e, l)
		men.append(l)
	for m: Enemy in men:
		team.add(m)
		m.passive = false
		m.awareness = 1.0
		m.last_known = _player.global_position
		m._enter(Enemy.State.COMBAT)
	for i: int in 600:
		if (e.mg and e.mg.is_deployed()) or (e.jet and e.jet.phase == JetBrain.Phase.HOVER):
			break
		await get_tree().physics_frame
	print("capture: set up: %s" % ["deployed" if e.mg and e.mg.is_deployed() else ("in the air" if e.jet and e.jet.flying() else "no")])
	_player.invulnerable = false


## `--blade=hatchet|cleaver` picks what a Hatchet Man carries.
func _man(at: Vector3, seed_value: int) -> Enemy:
	return _dressed(_opt("enemy", "gunman"), at, seed_value)


func _dressed(who: String, at: Vector3, seed_value: int) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/%s.tres" % who) as EnemyConfig
	var blade: String = _opt("blade", "")
	if blade != "" and e.config.melee:
		e.config = e.config.duplicate() as EnemyConfig
		e.config.melee_scenes = e.config.melee_scenes.filter(func(ps: PackedScene) -> bool: return SnatchableWeapon.id_from_scene_path(ps.resource_path) == StringName(blade))
	e.passive = true
	e.look_seed = seed_value
	_host().add_child(e)
	e.global_position = at
	return e


func _killer(at: Vector3, seed_value: int) -> Node3D:
	var who: String = _opt("enemy", "gunman")
	if who == "none":
		return null
	var to: Vector3 = _player.global_position - at
	var level: Node3D = get_tree().current_scene as Node3D
	if who == "dog":
		var dog: AttackDog = AttackDog.new()
		dog.player = _player
		level.add_child(dog)
		dog.global_position = at
		return dog
	if who.begins_with("hk"):
		var team: Squad = Squad.new()
		add_child(team)
		team.set_player(_player)
		return HunterKiller.spawn(level, team, at, HunterKiller.HEAVY_ROLE if who == "hk12" else HunterKiller.ROLE)
	var e: Enemy = _man(at, seed_value)
	e.face(atan2(to.x, to.z))
	return e
