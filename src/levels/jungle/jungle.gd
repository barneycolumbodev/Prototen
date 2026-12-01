class_name JungleMap
extends ChinatownMap
## Map 3 (owner, 2026-12-01): Red Teak (紅柚木), the triad's illegal logging
## and tin-mining camp in the hills where Vietnam, Laos and Thailand blur.
## The first daytime map and the first outdoor one with nature in it: a
## stilt longhouse, a cook tarp and a campfire in a clearing of red laterite,
## a log yard and sawmill on the logging road, an open-cast mine with a mud
## pond, rice paddies stepping down to a drop, and jungle all round, with a
## valley of terraces and karst towers in the haze below (docs/design.md §7.3).
##
## Built by raw_assets/levels/jungle/ (build.py → bake.py) like the other
## maps, with more kinds of mesh, each with its own shader: the ground
## (four blended layers, its own lightmap), foliage and grass (alpha-cut
## cards lit per vertex, wind), paddy water (the sky in it), and the vista
## (lit in the shader, out to 1.5 km). The ground's collider is a heightmap;
## trunks and logs are cylinders.
##
## Enemies come in from the woods: 22 spawn points, most of them among the
## trees north and west, out of sight, plus the road out east, the mine's
## far side and a trail up from the valley. Same rolling rule in Sandbox
## (data/levels/jungle_spawns.tres) and the same Survival waves.

const JUNGLE_LAYOUT: String = "res://assets/levels/jungle/layout.json"
const JUNGLE_SCENE: String = "res://assets/levels/jungle/jungle.gltf"
const JUNGLE_LIGHTMAP: String = "res://assets/levels/jungle/lightmap.png"
const TERRAIN_LIGHTMAP: String = "res://assets/levels/jungle/terrain_lightmap.png"
const JUNGLE_SPAWNS: String = "res://data/levels/jungle_spawns.tres"
const JUNGLE_ATMOS: String = "res://data/levels/jungle_day.tres"
const JUNGLE_LOOK: String = "res://data/levels/jungle_look.tres"
## Water and the shadow-only proxies are on this layer: the sun reaches it.
const SUNLIT_LAYER: int = 4
const CAMERA_FAR: float = 1700.0

var look: JungleLookConfig
var terrain_material: ShaderMaterial
var foliage_material: ShaderMaterial
var grass_material: ShaderMaterial
var water_material: ShaderMaterial
var far_material: ShaderMaterial
var shadow_proxies: Array[MeshInstance3D] = []


func layout_path() -> String:
	return JUNGLE_LAYOUT


func map_scene_path() -> String:
	return JUNGLE_SCENE


func lightmap_path() -> String:
	return JUNGLE_LIGHTMAP


func spawn_config_path() -> String:
	return JUNGLE_SPAWNS


func atmos_config_path() -> String:
	return JUNGLE_ATMOS


func world_texture_prefix() -> String:
	return "res://assets/env/jungle/jungle_"


func world_shader() -> Shader:
	return preload("res://src/levels/chinatown/world_dry.gdshader")


## No rain or puddles in the world shader (the atmosphere is still outdoor).
func is_outdoor() -> bool:
	return false


## Open air: a short, dry reverb.
func room_size() -> float:
	return 0.12


## The menu lives on Chinatown; Red Teak is started from it (or by tests).
func wants_menu() -> bool:
	return force_menu


func level_cover_regions() -> Array:
	return [[b2g([0.0, 2.0, 0.0]), 50.0]]


## The play area inside the clip walls: the pit floor (-4.7 m) to the top of
## the north slope (+5 m) and the hut floors.
func nav_bounds() -> AABB:
	return AABB(Vector3(-48.0, -6.0, -46.0), Vector3(98.0, 16.0, 90.0))


func bench_point() -> Vector3:
	return b2g([2.0, -2.0, 0.0])


# ------------------------------------------------------------------ meshes

func _build_map_meshes() -> void:
	look = load(JUNGLE_LOOK) as JungleLookConfig
	var tex: String = world_texture_prefix()
	var albedo_arr: Resource = load(tex + "albedo.webp")
	var normal_arr: Resource = load(tex + "normal.webp")
	var mats: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/env/jungle/materials.json"))
	var layers: Dictionary = mats["layers"]
	var sun_dir: Vector3 = Vector3(0.6, 0.74, 0.22)
	var lay: Dictionary = read_layout(JUNGLE_LAYOUT)
	if lay.has("sun"):
		var s: Dictionary = lay["sun"]
		var sd: Array = s["dir"]
		sun_dir = b2g(sd).normalized()
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = preload("res://src/levels/jungle/terrain.gdshader")
	terrain_material.render_priority = WORLD_PRIORITY
	terrain_material.set_shader_parameter(&"albedo_arr", albedo_arr)
	terrain_material.set_shader_parameter(&"normal_arr", normal_arr)
	if ResourceLoader.exists(TERRAIN_LIGHTMAP):
		terrain_material.set_shader_parameter(&"lightmap", load(TERRAIN_LIGHTMAP))
	var li: Vector4 = Vector4.ZERO
	var ti: Vector4 = Vector4.ZERO
	var names: Array[String] = ["laterite", "grass", "litter", "mud"]
	for i: int in 4:
		var L: Dictionary = layers[names[i]]
		var idx: float = L["index"]
		var tile: float = L["tile_m"]
		li[i] = idx
		ti[i] = tile
	terrain_material.set_shader_parameter(&"layers", li)
	terrain_material.set_shader_parameter(&"tiles", ti)
	terrain_material.set_shader_parameter(&"lm_gain", look.terrain_gain)
	terrain_material.set_shader_parameter(&"shadow_lift", look.terrain_shadow_lift)
	foliage_material = _foliage(albedo_arr, sun_dir, look.foliage_fade_start, look.foliage_fade_end)
	grass_material = _foliage(albedo_arr, sun_dir, look.grass_fade_start, look.grass_fade_end)
	water_material = ShaderMaterial.new()
	water_material.shader = preload("res://src/levels/jungle/paddy_water.gdshader")
	water_material.render_priority = WORLD_PRIORITY + WORLD_BUCKETS
	water_material.set_shader_parameter(&"wave_normal", NightAtmosphere._noise_texture(0.05, true, 23))
	water_material.set_shader_parameter(&"mud", look.water_mud)
	water_material.set_shader_parameter(&"shade", look.water_shade)
	water_material.set_shader_parameter(&"sky_horizon", look.water_sky_horizon)
	water_material.set_shader_parameter(&"sky_zenith", look.water_sky_zenith)
	water_material.set_shader_parameter(&"reflect_amount", look.water_reflect)
	far_material = ShaderMaterial.new()
	far_material.shader = preload("res://src/levels/jungle/far.gdshader")
	far_material.render_priority = WORLD_PRIORITY + WORLD_BUCKETS + 1
	far_material.set_shader_parameter(&"albedo_arr", albedo_arr)
	far_material.set_shader_parameter(&"sun_dir", sun_dir)
	far_material.set_shader_parameter(&"sun_color", look.sun_color)
	far_material.set_shader_parameter(&"sky_color", look.sky_color)
	far_material.set_shader_parameter(&"sun_energy", look.far_sun)
	far_material.set_shader_parameter(&"sky_energy", look.far_sky)
	super._build_map_meshes()
	set_world_param(&"lm_gain", look.world_gain)
	set_world_param(&"ambient_mix", 0.0)
	set_world_param(&"shadow_lift", look.world_shadow_lift)
	for n: Node in map_root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		var nm: String = String(mi.name)
		if nm.ends_with("water"):
			mi.layers = SUNLIT_LAYER
		elif nm.ends_with("far"):
			mi.extra_cull_margin = 0.0
	_build_shadow_proxies()


func _foliage(albedo_arr: Resource, sun_dir: Vector3, fade0: float, fade1: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://src/levels/jungle/foliage.gdshader")
	# After the opaque world (alpha-tested pixels can't be rejected early anyway).
	m.render_priority = WORLD_PRIORITY + WORLD_BUCKETS - 1
	m.set_shader_parameter(&"albedo_arr", albedo_arr)
	m.set_shader_parameter(&"sun_dir", sun_dir)
	m.set_shader_parameter(&"sun_color", look.sun_color)
	m.set_shader_parameter(&"sky_color", look.sky_color)
	m.set_shader_parameter(&"light_gain", look.foliage_gain)
	m.set_shader_parameter(&"shadow_lift", look.foliage_shadow_lift)
	m.set_shader_parameter(&"wind_strength", look.wind_strength)
	m.set_shader_parameter(&"fade_start", fade0)
	m.set_shader_parameter(&"fade_end", fade1)
	return m


func mesh_material(mi: MeshInstance3D) -> Material:
	var nm: String = String(mi.name)
	if nm.ends_with("terrain"):
		return terrain_material
	if nm.ends_with("foliage"):
		return foliage_material
	if nm.ends_with("grass"):
		return grass_material
	if nm.ends_with("water"):
		return water_material
	if nm.ends_with("far"):
		return far_material
	return null


## Sun shadows on the operative's gun and on the men: the map's meshes are
## lit by their bake and left out of the sun, so the shade under the canopy
## and the roofs reaches characters through these shadow-only copies of the
## foliage and the opaque world near the play area (the same meshes, drawn
## only into the sun's shadow map, which reaches 30 m).
func _build_shadow_proxies() -> void:
	var root: Node3D = Node3D.new()
	root.name = "ShadowProxies"
	add_child(root)
	for n: Node in map_root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		var nm: String = String(mi.name)
		if not (nm.ends_with("foliage") or nm.ends_with("main")):
			continue
		var c: Vector3 = mi.global_transform * mi.get_aabb().get_center()
		if absf(c.x) > 70.0 or absf(c.z) > 70.0:
			continue
		var p: MeshInstance3D = MeshInstance3D.new()
		p.mesh = mi.mesh
		p.material_override = mi.material_override if nm.ends_with("foliage") else null
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		p.layers = SUNLIT_LAYER
		p.transform = mi.global_transform
		root.add_child(p)
		shadow_proxies.append(p)


# ------------------------------------------------------------------ colliders

## The ground is a heightmap (layout "heightmap": a 1 m grid, rows by Godot z).
func _build_colliders() -> void:
	super._build_colliders()
	if not layout.has("heightmap"):
		return
	var hm: Dictionary = layout["heightmap"]
	var w: int = int(fnum(hm, "w"))
	var d: int = int(fnum(hm, "d"))
	var step: float = fnum(hm, "step", 1.0)
	var origin: Array = hm["origin"]
	var ox: float = origin[0]
	var oz: float = origin[1]
	var data: Array = hm["data"]
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(data.size())
	for i: int in data.size():
		var v: float = data[i]
		heights[i] = v
	var shape: HeightMapShape3D = HeightMapShape3D.new()
	shape.map_width = w
	shape.map_depth = d
	shape.map_data = heights
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Ground"
	cs.shape = shape
	# The shape is centred on its node; scaled by the grid step.
	cs.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(step, 1.0, step)),
			Vector3(ox + (w - 1) * step * 0.5, 0.0, oz + (d - 1) * step * 0.5))
	_body("earth", false).add_child(cs)


# ------------------------------------------------------------------ game

func _start_game(survival_mode: bool = false) -> void:
	super._start_game(survival_mode)
	# The valley and the karst towers run out to 1.5 km.
	player.camera().far = CAMERA_FAR


func _open_menu() -> void:
	super._open_menu()
	if menu and menu.camera:
		menu.camera.far = CAMERA_FAR
