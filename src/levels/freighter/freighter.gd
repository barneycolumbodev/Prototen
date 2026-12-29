class_name FreighterMap
extends ChinatownMap
## Deadweight. A moving cargo ship in the South China Sea.
signal overboard(e: Enemy)
signal splash(at: Vector3)

const DIR := "res://assets/levels/freighter/"

var cases: Array[ChipCase] = []
var broker: Enemy
var broker_dead := false
var _report: CanvasLayer
var _order: Label
var _fade: Tween


func layout_path() -> String:
	return DIR + "layout.json"


func map_scene_path() -> String:
	return DIR + "freighter.gltf"


func lightmap_path() -> String:
	return DIR + "lightmap.png"


func world_texture_prefix() -> String:
	return DIR + "ship_"


func world_shader() -> Shader:
	return preload("res://src/levels/freighter/steel.gdshader")


func survival_config_path() -> String:
	return "res://data/run/survival_freighter.tres"


func spawn_config_path() -> String:
	return "res://data/levels/freighter_spawns.tres"


func atmos_config_path() -> String:
	return "res://data/levels/freighter_night.tres"


func level_cover_regions() -> Array:
	return [[Vector3(0,0,-20), 18.0], [Vector3(0,0,14), 22.0], [Vector3(-7.65,2.6,0), 16.0]]


func nav_bounds() -> AABB:
	return AABB(Vector3(-17,-1,-39), Vector3(34,5,78))


func bench_point() -> Vector3:
	return Vector3(-7.65,2.68,0)


func _build_markers() -> void:
	super._build_markers()
	for m: Dictionary in layout["markers"]:
		if fstr(m, "kind") == "chips":
			var cargo := ChipCase.new()
			cargo.name = "Consignment%d" % cases.size()
			cargo.position = fpos(m)
			add_child(cargo)
			cargo.destroyed.connect(_update_orders)
			cases.append(cargo)


func _on_spawner(spawner: RollingSpawner) -> void:
	if spawner is SurvivalDirector:
		return
	spawner.spawned.connect(func(e: Enemy) -> void:
		if spawner.spawned_total == 1 and e.config.officer and not e.boss:
			_mark_broker(e))


func _start_game(survival_mode: bool = false) -> void:
	await super._start_game(survival_mode)
	if CaptureDirector.is_capturing() or not LoadoutStore.enabled() or BenchFight.wanted_on(scene_file_path):
		return
	_report = CanvasLayer.new()
	_report.layer = 6
	add_child(_report)
	var box := VBoxContainer.new()
	box.position = Vector2(62.0 + Settings.hud_insets.x, 244.0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_report.add_child(box)
	box.add_child(RunUi.label("SOUTH CHINA SEA    /    02:17", 18, RunUi.C_FOCUS))
	var title := RunUi.label("DEADWEIGHT", 53)
	title.add_theme_font_override("font", RunUi.title_font())
	box.add_child(title)
	_order = RunUi.label("", 20, RunUi.C_TEXT)
	box.add_child(_order)
	for child: Node in box.get_children():
		var l := child as Label
		l.add_theme_color_override("font_shadow_color", Color.BLACK)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("outline_size", 4)
	_orders("M/V Hai Long   /   Triad freighter", 4.0)


func _orders(message: String, seconds: float) -> void:
	if not _order:
		return
	_order.text = message
	if _fade:
		_fade.kill()
	var box := _order.get_parent() as Control
	box.modulate.a = 1.0
	_fade = box.create_tween().set_ignore_time_scale(true)
	_fade.tween_interval(seconds)
	_fade.tween_property(box, "modulate:a", 0.0, .65)


func _mark_broker(e: Enemy) -> void:
	broker = e
	broker_dead = false
	for c: ChipCase in cases:
		c.reset()
	var tag := Label3D.new()
	tag.text = "◆  LAM"
	tag.font = RunUi.DISPLAY
	tag.pixel_size = .0026
	tag.font_size = 62
	tag.modulate = RunUi.C_FOCUS
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.26
	e.add_child(tag)
	e.died.connect(func(_who: Enemy) -> void:
		tag.hide()
		broker_dead = true
		_update_orders())
	_orders("Eliminate Lam, the Triad broker.\nDestroy both chip cases at the bow.", 6.5)


func _update_orders() -> void:
	if not is_instance_valid(broker) and not broker_dead:
		return
	var count := 0
	for c: ChipCase in cases:
		count += int(not c.intact)
	if broker_dead and count == cases.size():
		_orders("Lam is dead. Shipment destroyed.\nHold the deck.", 4.5)
	else:
		_orders(("Lam is dead." if broker_dead else "Eliminate Lam.") +
				"\nChip cases destroyed at bow   %d / %d" % [count, cases.size()], 3.0)


func _physics_process(_delta: float) -> void:
	if not player:
		return
	# The normal enemies list loses men in the Clinch and the mesh arm.
	# Triad retains them through release, death and subsequent corpse throws.
	var rail: StaticBody3D = static_bodies["clip_rail"]
	for node: Node in get_tree().get_nodes_in_group(&"triad"):
		var e := node as Enemy
		if not e or e.is_queued_for_deletion() or e.boss or e.body.gibbed:
			continue
		# Physical bones already ignore player clips. Only the capsule fallback
		# (jet troops or a full living ragdoll budget) needs an exception.
		var capsule_flight := e.in_air() and not e.body.ragdolling
		if capsule_flight != e.has_meta(&"clear_rail"):
			if capsule_flight:
				e.add_collision_exception_with(rail)
				e.set_meta(&"clear_rail", true)
			else:
				e.remove_collision_exception_with(rail)
				e.remove_meta(&"clear_rail")
		if e.held or e.clinched or (not capsule_flight and not e.body.ragdolling):
			continue
		# Follow the same bone through a living tumble and a midair death.
		var at := e.body.chest_position()
		if absf(at.x) < 16.32 and absf(at.z) < 38.32:
			# A glancing throw can tip back on board. Let it settle normally.
			if e.has_meta(&"overboard"):
				e.remove_meta(&"overboard")
				e.body.hold_awake = false
			continue
		if not e.has_meta(&"overboard"):
			e.set_meta(&"overboard", true)
			e.body.hold_awake = true
			if e.alive and not e.is_hurled():
				e.vocal(&"death_scream", 2.0, 0.06)
			overboard.emit(e)
		var waterline := (atmos.water as StormSea).height_at(at)
		if at.y > waterline:
			continue
		at.y = waterline
		_water_hit(at)
		if e.alive:
			e.die(null, &"chest", &"impact", player)
		if e.mouth:
			Sfx.cut_voice(e.mouth)
		e.queue_free()


func _water_hit(at: Vector3) -> void:
	splash.emit(at)
	Sfx.play_at(&"impact_water", at, 6.0, 0.1)
	var spray := CPUParticles3D.new()
	spray.emitting = false
	spray.one_shot = true
	spray.amount = 76
	spray.lifetime = 1.05
	spray.explosiveness = 0.94
	spray.direction = Vector3.UP
	spray.spread = 47.0
	spray.initial_velocity_min = 3.1
	spray.initial_velocity_max = 8.8
	spray.gravity = Vector3(1.6, -15, 1.4)
	spray.scale_amount_min = 0.35
	spray.scale_amount_max = 1.25
	var drop := SphereMesh.new()
	drop.radial_segments = 5
	drop.rings = 2
	drop.radius = 0.116
	drop.height = 0.41
	var foam := StandardMaterial3D.new()
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.albedo_color = Color(0.78,0.9,1)
	drop.material = foam
	spray.mesh = drop
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.position = at
	add_child(spray)
	spray.finished.connect(spray.queue_free)
	spray.emitting = true
