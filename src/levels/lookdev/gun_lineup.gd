class_name GunLineup
extends Node3D
## Weapons on one stage, one at a time, with the finish layer the game adds at
## runtime (EquipmentFinish), so they can be judged against each other.
## Run through tools/gun_lineup.sh. Saves per gun:
##   side   the whole gun from its left (muzzle on the left of the picture): shapes and materials
##   eye    from behind and above on the left, roughly the player's side of it
##   close  the middle of the gun filling the frame: what the surface is made of
##   right  the same from its right side (only when asked for)

const EquipmentFinish := preload("res://src/body/equipment_finish.gd")

var _dir: String = ""
var _guns: PackedStringArray = []
var _views: PackedStringArray = ["side", "eye", "close"]
var _wear: float = -1.0
var _hide: PackedStringArray = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--guns="):
			_guns = arg.trim_prefix("--guns=").split(",", false)
		elif arg.begins_with("--views="):
			_views = arg.trim_prefix("--views=").split(",", false)
		elif arg.begins_with("--wear="):
			_wear = arg.trim_prefix("--wear=").to_float()
		elif arg.begins_with("--hide="):
			_hide = arg.trim_prefix("--hide=").split(",", false)
	DebugOverlay.visible = false
	Settings.adaptive.held = true
	_light()
	_run.call_deferred()


func _run() -> void:
	var cam: Camera3D = Camera3D.new()
	cam.near = 0.005
	cam.fov = 24.0
	add_child(cam)
	cam.make_current()
	# Loading a gun before the first frames are out can deadlock the software renderer.
	for i: int in 10:
		await get_tree().process_frame
	for path: String in _guns:
		var gun: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		add_child(gun)
		EquipmentFinish.apply_weapon(gun)
		if _wear >= 0.0:
			_set_wear(gun)
		for part: String in _hide:
			var node: Node3D = gun.find_child(part, true, false) as Node3D
			if node:
				node.free()
		var box: AABB = _bounds(gun)
		var fit: float = maxf(box.size.x, box.size.y * 1.78) * 1.12 / (2.0 * tan(deg_to_rad(12.0)) * 1.78)
		for view: String in _views:
			var at: Vector3 = box.get_center()
			var from: Vector3 = Vector3(0.0, 0.0, -1.0)
			match view:
				"eye":
					from = Vector3(-0.72, 0.42, -0.56)
					fit *= 0.86
				"close", "right":
					at = Vector3(clampf(0.02, box.position.x, box.end.x), clampf(0.0, box.position.y, box.end.y), 0.0)
					from = Vector3(-0.25, 0.22, -0.94) if view == "close" else Vector3(0.12, 0.22, 0.96)
					fit = 0.52
			cam.look_at_from_position(at + from.normalized() * fit, at)
			for i: int in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var shot: String = "%s_%s.png" % [path.get_file().get_basename(), view]
			get_viewport().get_texture().get_image().save_png(_dir.path_join(shot))
			print("lineup: ", shot)
		gun.queue_free()
		await get_tree().process_frame
	get_tree().quit()


## Tries another strength of the shared scratch layer (EquipmentFinish.PAINTED sets it per gun).
func _set_wear(gun: Node3D) -> void:
	for n: Node in gun.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		for i: int in mi.get_surface_override_material_count():
			var m: ShaderMaterial = mi.get_surface_override_material(i) as ShaderMaterial
			if m:
				m.set_shader_parameter(&"service_wear", _wear)


func _bounds(gun: Node3D) -> AABB:
	var out: AABB = AABB()
	for n: Node in gun.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out


func _light() -> void:
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.20, 0.22, 0.25)
	sky_mat.sky_horizon_color = Color(0.55, 0.53, 0.50)
	sky_mat.ground_horizon_color = Color(0.20, 0.19, 0.17)
	sky_mat.ground_bottom_color = Color(0.03, 0.03, 0.03)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.058, 0.063)
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_sun(Vector3(-0.5, 0.9, -0.8), Color(1.0, 0.95, 0.88), 2.0)
	_sun(Vector3(0.9, 0.35, -0.35), Color(0.78, 0.87, 1.0), 0.7)
	_sun(Vector3(0.1, 0.5, 0.9), Color(1.0, 0.86, 0.7), 1.0)


func _sun(from: Vector3, colour: Color, energy: float) -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = colour
	sun.light_energy = energy
	add_child(sun)
	sun.look_at_from_position(from, Vector3.ZERO)
