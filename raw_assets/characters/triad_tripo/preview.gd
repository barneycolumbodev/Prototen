extends Node3D
## Capture real EnemyBody meshes, weapons and clips, including their runtime shaders.
const CAST: Array[Array] = [
	["gun_bomber", "gun_hoodie", "gun_older", "sum_hawaii", "sum_singlet"],
	["enf_hoodie", "enf_track", "lantern_denim", "lantern_sport", "hatchet"],
	["gun_older_bandana", "sum_singlet_bandana", "red_pole", "incense_master"],
]
const ROLES := {
	"hatchet": "hatchet_man", "incense_master": "incense_master", "red_pole": "red_pole",
	"enf_hoodie": "enforcer", "enf_track": "mg42_gunner", "gun_older_bandana": "grenadier",
	"sum_singlet_bandana": "grenadier", "lantern_denim": "blue_lantern", "lantern_sport": "blue_lantern",
	"kite": "kite", "hornet": "hornet",
}
var camera := Camera3D.new()
var out := "res://screenshots/triad"
var people: Array[EnemyBody] = []


func _ready() -> void:
	DebugOverlay.hide()
	seed(89)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	add_child(camera)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	if args.size() > 1 and args[1] in ["street", "motion"]:
		await _street(args[2].to_int() if args.size() > 2 else -1, args[1] == "motion")
		TriadMeshBaker.finish_all()
		get_tree().quit()
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("252e36")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bdcfee")
	env.ambient_light_energy = 0.31
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_light(Vector3(-3, 4, 3), Color("ffe2c3"), 1.18, true)
	_light(Vector3(3, 2, -2), Color("69d9ff"), 1.66)
	_light(Vector3(-4, 1, -3), Color("f8432b"), 1.38)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("20262a")
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	if args.size() > 1 and args[1] == "flight":
		await _flight(floor_mesh)
		TriadMeshBaker.finish_all()
		get_tree().quit()
		return
	for row in CAST.size():
		if args.size() > 1 and args[1] != "all" and args[1] != str(row):
			continue
		for person in people:
			person.get_parent().free()
		people.clear()
		for i in CAST[row].size():
			var body := _actor(str(CAST[row][i]), (row * 5 + i) * 79)
			body.rotation_degrees.y = [24, -16, 6, -27, 20][i]
			body.position.x = (i - (CAST[row].size() - 1) * 0.5) * (0.97 if row == 2 else 0.76)
		var h := 2.58 if row == 2 else 2.23
		await _photo("cast%d" % row, h, h * 0.47)
		for i in people.size():
			var body := people[i]
			body.rotation_degrees.y = [20, -18, 0, 14, -25][i]
			if row == 2:
				body.position.x = -1.3 + i * 0.76 + (0.26 if i == 3 else 0.0)
			else:
				body.position.x *= 0.92
			body.position.y = 1.8 - body.config.body_scale * 1.62
		floor_mesh.hide()
		await _photo("close%d" % row, 2.06, 1.32)
		for body in people:
			body.rotation_degrees.y = 180
		await _photo("back%d" % row, 2.06, 1.32)
		for i in people.size():
			var body := people[i]
			body.position.y = 0.0
			body.rotation_degrees.y = [58, -44, -8, 36, -63][i]
			var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
			anim.play(&"aim" if body.stance == &"idle" else body.stance)
			anim.advance(0.3)
			body.look.finish_seed += 65
			body.look.apply_finish(body.material)
		await _photo("aim%d" % row, 2.12, 1.27)
		for i in people.size():
			var body := people[i]
			var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
			anim.play(&"run" if body.stance == &"idle" else (&"melee_run" if body.config.melee else &"brute_run"))
			anim.advance(0.11 * i)
		floor_mesh.show()
		await _photo("run%d" % row, h, h * 0.47)
	TriadMeshBaker.finish_all()
	get_tree().quit()


func _light(from: Vector3, color: Color, energy: float, shadows := false) -> void:
	var light := DirectionalLight3D.new()
	add_child(light)
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadows
	light.directional_shadow_max_distance = 8.0
	light.look_at(-from)


func _photo(label: String, height: float, y: float) -> void:
	camera.position = Vector3(0, y, 4)
	camera.size = height
	await _save(label, 2)


func _save(label: String, frames: int) -> void:
	for frame in frames:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(label + ".png"))


func _actor(id: String, finish: int) -> EnemyBody:
	var cfg := load("res://data/enemies/%s.tres" % ROLES.get(id, "gunman")) as EnemyConfig
	var look := TriadLook.new()
	if cfg.jet:
		look = TriadLook.pick(cfg.outfits, RandomNumberGenerator.new())
	else:
		look.garments.append(load("res://data/enemies/bodies/tp_%s.tres" % id) as Garment)
	look.finish_seed = finish
	# Build through Enemy so the Incense Master's Gauss arm and
	# diamond pendant also replace their normal parts in these shots.
	var actor := Enemy.new()
	actor.config = cfg
	actor.look = look
	actor.passive = true
	add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var body := actor.body
	if actor.jet:
		actor.jet.hw.thrust = 0.55
		if actor.jet.hw.left_gun:
			actor.jet.hw.left_gun.show()
	people.append(body)
	for node in body.find_children("*", "AnimationTree", true, false):
		(node as AnimationTree).active = false
	var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if cfg.jet:
		anim.play(&"jet_akimbo" if cfg.jet.akimbo else &"jet_hover")
	else:
		anim.play(body.stance)
	anim.advance(0.28)
	return body


func _flight(floor_mesh: MeshInstance3D) -> void:
	for i in 3:
		var body := _actor("hornet" if i == 0 else "kite", i)
		body.position = Vector3(1.20 * (i - 1), 0.20, 0)
		body.rotation_degrees.y = [-22, 21, 163][i]
	await _photo("flight", 2.25, 1.19)
	floor_mesh.hide()
	for i in 3:
		people[i].position.x = [-0.90, -0.065, 0.94][i]
		people[i].rotation_degrees.y = [-10, 13, 180][i]
	await _photo("helmets", 1.63, 1.60)
	people[2].hide()
	for i in 2:
		people[i].rotation_degrees.y = [-73, 88][i]
		people[i].position.x = [-0.84, 0.25][i]
	await _photo("profile", 2.25, 1.19)
	floor_mesh.show()
	for i in 2:
		var body := people[i]
		body.position = Vector3(-0.86 if i == 0 else 0.51, 0.0, 0)
		body.rotation_degrees.y = [-29, 67][i]
		var hw := (body.get_parent() as Enemy).jet.hw
		hw.thrust = 0.0
		if hw.left_gun:
			hw.left_gun.hide()
		var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		anim.play(&"jet_land")
		anim.advance(0.15 + 0.8 * i)
	await _photo("landing", 1.96, 0.55)
	for i in 2:
		var body := people[i]
		body.rotation_degrees.y = [12, -72][i]
		body.position.x = [0.99, -0.53][i]
		body.position.y = 0.75
		var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		anim.play(&"jet_kick")
		anim.advance(0.4)
	await _photo("kick", 2.16, 2.22)


# The same map meshes, dynamic lights, fog and rain as a Chinatown encounter.
# Skip navigation and the menu so we can place the actors and advance their clips by hand.
class Street extends ChinatownMap:
	func _ready() -> void:
		layout = _read_layout()
		_build_map_meshes()
		_build_colliders()
		_build_markers()
		_assign_world_buckets(player_start)
		atmos = NightAtmosphere.new()
		atmos.config = load(atmos_config_path()) as NightAtmosphereConfig
		atmos.map = self
		add_child(atmos)


func _street(only: int, motion: bool) -> void:
	var map := Street.new()
	add_child(map)
	map.atmos.follow(camera)
	var stagger: Array[float] = [0.9, 0.0, 0.69]
	var finishes: Array[int] = [3, 0, 4]
	var groups := [
		["lantern_denim", "gun_bomber", "enf_track"],
		["enf_hoodie", "hatchet", "lantern_sport"],
		["gun_older", "incense_master", "red_pole"],
		["gun_hoodie", "sum_hawaii", "sum_singlet"],
		["gun_older_bandana", "sum_singlet_bandana", "gun_bomber"],
	]
	var points := [Vector3(-18.4, -0.15, -8.5), Vector3(-9.9, -0.15, -8.1),
				   Vector3(-29.1, -0.15, -9.9), Vector3(18.1, -0.15, -8.5), Vector3(0.5, -0.15, -8.2)]
	var yaw: Array[float] = [19, 26, -10, -21, 11]
	for row in groups.size():
		if only >= 0 and row != only:
			continue
		for person in people:
			person.get_parent().free()
		people.clear()
		var base: Vector3 = points[row]
		var side := 1.0 if row < 3 else -1.0
		for i in 3:
			var body := _actor(str(groups[row][i]), finishes[i] + row * 64)
			if i == 1:
				body.rotation_degrees.y = -90 * side + yaw[row]
			else:
				body.rotation_degrees.y = -90 * side + (17 if i == 0 else -28)
				var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
				anim.play(&"aim" if i == row % 2 * 2 else &"walk_f")
				anim.advance(0.17 + 0.04 * i)
			body.position = base + Vector3(stagger[i] * side, 0, (i - 1) * side * 0.94)
		var boss := row == 2
		camera.position = base + Vector3(-2.6 * side, 1.25, 0.08 * side)
		camera.look_at(base + Vector3(0, 1.73 if boss else 1.39, 0))
		camera.fov = 38 if boss else 31
		map._assign_world_buckets(camera.position)
		if motion:
			await _motion(row, base, side)
			continue
		await _save("street%d" % row, 5 if row == 0 or row == only else 3)
		var focus := people[1].config.body_scale * (1.46 if boss else 1.48)
		camera.position = base + Vector3(-1.53 * side, focus - 0.11, -0.32 * side)
		camera.look_at(base + Vector3(0, focus, 0))
		camera.fov = 36 if boss else 32
		await _save("portrait%d" % row, 2)
		camera.position = base + Vector3(-4.4 * side, 1.48, 0.1)
		camera.look_at(base + Vector3(0, 1.22 if boss else 1.01, 0))
		camera.fov = 34
		await _save("wide%d" % row, 2)
	if only < 0 or only == groups.size():
		for person in people:
			person.get_parent().free()
		people.clear()
		await _flyby(map, motion)
	# Let the renderer retire the map's probes before shutting down.
	map.queue_free()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _flyby(map: Street, motion: bool) -> void:
	var base := Vector3(-18.4, 0, -8.5)
	var pilots: Array[AnimationPlayer] = []
	for i in 2:
		var pilot := _actor("kite" if i == 0 else "hornet", i)
		pilot.rotation_degrees.y = -54 if i == 0 else -109
		pilots.append(pilot.find_child("AnimationPlayer", true, false) as AnimationPlayer)
	camera.position = base - Vector3(3, -1.6, 0)
	map._assign_world_buckets(camera.position)
	var frames := 66 if motion else 3
	for f in frames:
		var t := float(f) / (frames - 1)
		var distance := lerpf(4.30, 2.14, t)
		var y := lerpf(1.97, 2.46, t) + sin(t * PI) * 0.13
		camera.fov = lerpf(38.5, 35.0, t)
		people[0].position = base + Vector3(0.04, 1.05 + sin(4 * t) * 0.09, -0.82)
		people[1].position = base + Vector3(0.20, 0.80 - sin(5 * t) * 0.07, 0.80)
		if not motion and f == 2:
			people[0].rotation_degrees.y += 180
			people[1].rotation_degrees.y += 180
			distance = 2.94
		camera.position = base + Vector3(-distance, lerpf(1.06, 2.23, t), lerpf(-0.59, 0.24, t))
		camera.look_at(base + Vector3(0, y, lerpf(-0.08, 0.06, t)))
		for anim in pilots:
			anim.advance(1.0 / 24.0)
		var label := "shot5_%03d" % f if motion else "air%d" % f
		await _save(label, 5 if f == 0 else (1 if motion else 2))


## Five short inspection shots. Advance each clip once per captured frame,
## even on a machine where a frame takes longer than the animation step.
func _motion(row: int, base: Vector3, side: float) -> void:
	var animators: Array[AnimationPlayer] = []
	for i in people.size():
		var person := people[i]
		var anim := person.find_child("AnimationPlayer", true, false) as AnimationPlayer
		animators.append(anim)
		if i != 1:
			anim.play(&"idle" if i == 0 else &"aim")
			anim.advance(0.14 * i)
	if row == 4:
		# Face both heraldic prints towards the camera.
		for i in people.size():
			people[i].rotation_degrees.y = 90 * side + (i - 1) * 12
			people[i].position.x = base.x + absf(i - 1) * side * 0.15
		people[0].look.finish_seed = 64
		people[1].look.finish_seed = 0
		people[2].look.finish_seed = 64
		for person in people:
			person.look.apply_finish(person.material)
	if row == 2:
		animators[1].play(&"cannon", 0.23)
	var count := 60 if row == 0 else 48
	for frame in count:
		var t := float(frame) / (count - 1)
		var distance := 2.6
		var height := 1.29
		var offset := 0.0
		var focus := 1.39
		camera.fov = 31
		match row:
			0:
				distance = lerpf(1.55, 2.75, t)
				offset = lerpf(-0.4, 0.38, t)
				focus = lerpf(1.59, 1.35, t)
				height = lerpf(1.55, 1.21, t)
				if frame == 41:
					animators[0].play(&"aim", 0.45)
			1:
				distance = lerpf(2.71, 1.88, t)
				offset = lerpf(-0.36, 0.40, t)
				camera.fov = 36
				focus = 1.34
				if frame == 16:
					animators[1].play(&"chop", 0.16)
			2:
				distance = lerpf(2.92, 2.22, t)
				height = lerpf(1.62, 1.42, t)
				offset = lerpf(-0.5, 0.34, t)
				focus = lerpf(1.68, 1.90, t)
				camera.fov = 40
			3:
				distance = lerpf(2.4, 2.02, t)
				offset = lerpf(0.78, -0.31, t)
				focus = lerpf(1.36, 1.44, t)
				height = lerpf(1.22, 1.54, t)
				if frame == 23:
					animators[1].play(&"aim", 0.42)
			4:
				distance = lerpf(1.67, 2.78, t)
				height = lerpf(1.52, 1.26, t)
				offset = lerpf(-0.27, 0.29, t)
				focus = 1.42
		camera.position = base + Vector3(-side * distance, height, side * offset)
		camera.look_at(base + Vector3(0, focus, 0))
		for anim in animators:
			anim.advance(1.0 / 24.0)
		await _save("shot%d_%03d" % [row, frame], 3 if frame == 0 else 1)
