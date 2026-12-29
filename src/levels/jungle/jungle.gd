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
var _terrain_far_material: ShaderMaterial
var foliage_material: ShaderMaterial
var grass_material: ShaderMaterial
var _cards: Array[MeshInstance3D] = []
var _card_centres := PackedVector3Array()
var water_material: ShaderMaterial
var far_material: ShaderMaterial
var shadow_proxies: Array[MeshInstance3D] = []
var _sun_dir: Vector3 = Vector3(0.6, 0.74, 0.22)
var _sun_shade_cur: float = 1.0
var _sun_shade_target: float = 1.0
var _sun_shade_timer: float = 1.0


func layout_path() -> String:
	return JUNGLE_LAYOUT


func map_scene_path() -> String:
	return JUNGLE_SCENE


func lightmap_path() -> String:
	return JUNGLE_LIGHTMAP


func survival_config_path() -> String:
	return "res://data/run/survival_jungle.tres"


func spawn_config_path() -> String:
	return JUNGLE_SPAWNS


func atmos_config_path() -> String:
	return JUNGLE_ATMOS


func world_texture_prefix() -> String:
	return "res://assets/env/jungle/jungle_"


func world_shader() -> Shader:
	return preload("res://src/levels/jungle/world_jungle.gdshader")


## Unshaded baked daylight world doesn't sample normal maps (saves ~25 MB VRAM).
func uses_world_normals() -> bool:
	return false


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


## Outdoor day maps built the same way (Deep Water) override these.
func look_path() -> String:
	return JUNGLE_LOOK


func materials_path() -> String:
	return "res://assets/env/jungle/materials.json"


func terrain_lightmap_path() -> String:
	return TERRAIN_LIGHTMAP


## The ground's four layers in the texture array; the last is what the painted weights leave.
func terrain_layers() -> Array[String]:
	return ["laterite", "grass", "litter", "mud"]


func terrain_shader() -> Shader:
	return preload("res://src/levels/jungle/terrain.gdshader")


# ------------------------------------------------------------------ meshes

func _build_map_meshes() -> void:
	look = load(look_path()) as JungleLookConfig
	var tex: String = world_texture_prefix()
	var albedo_arr: Resource = load(tex + "albedo.webp")
	var mats: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(materials_path()))
	var layers: Dictionary = mats["layers"]
	var sun_dir: Vector3 = Vector3(0.6, 0.74, 0.22)
	if layout.has("sun"):
		var s: Dictionary = layout["sun"]
		var sd: Array = s["dir"]
		sun_dir = b2g(sd).normalized()
	_sun_dir = sun_dir
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = terrain_shader()
	# Draw nearby trunks and buildings before the four-layer ground.
	# With eight-metre bands the first band alone barely covers a room.
	# Keep near terrain ahead of the outer terrain and water passes.
	terrain_material.render_priority = WORLD_PRIORITY + WORLD_BUCKETS - 2
	terrain_material.set_shader_parameter(&"albedo_arr", albedo_arr)
	if ResourceLoader.exists(terrain_lightmap_path()):
		terrain_material.set_shader_parameter(&"lightmap", load(terrain_lightmap_path()))
	var li: Vector4 = Vector4.ZERO
	var ti: Vector4 = Vector4.ZERO
	var names: Array[String] = terrain_layers()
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
	terrain_material.set_shader_parameter(&"sun_dir", sun_dir)
	terrain_material.set_shader_parameter(&"sky_horizon", look.water_sky_horizon)
	terrain_material.set_shader_parameter(&"sky_zenith", look.water_sky_zenith)
	terrain_material.set_shader_parameter(&"puddle_reflect", look.puddle_reflect)
	_terrain_far_material = terrain_material.duplicate() as ShaderMaterial
	_terrain_far_material.render_priority = WORLD_PRIORITY + WORLD_BUCKETS - 1
	foliage_material = _foliage(albedo_arr, sun_dir, look.foliage_fade_start, look.foliage_fade_end)
	grass_material = _foliage(albedo_arr, sun_dir, look.grass_fade_start, look.grass_fade_end)
	_on_heat()
	Settings.adaptive.heat_changed.connect(_on_heat)
	water_material = ShaderMaterial.new()
	water_material.shader = preload("res://src/levels/jungle/paddy_water.gdshader")
	water_material.render_priority = WORLD_PRIORITY + WORLD_BUCKETS
	water_material.set_shader_parameter(&"wave_normal", NightAtmosphere._noise_texture(0.05, true, 23))
	water_material.set_shader_parameter(&"mud", look.water_mud)
	water_material.set_shader_parameter(&"shade", look.water_shade)
	water_material.set_shader_parameter(&"sky_horizon", look.water_sky_horizon)
	water_material.set_shader_parameter(&"sky_zenith", look.water_sky_zenith)
	water_material.set_shader_parameter(&"sun_dir", sun_dir)
	water_material.set_shader_parameter(&"sun_color", look.sun_color)
	water_material.set_shader_parameter(&"reflect_amount", look.water_reflect)
	far_material = ShaderMaterial.new()
	far_material.shader = preload("res://src/levels/jungle/far.gdshader")
	# Draw last so opaque world, terrain, water and alpha-cut foliage reject hidden distant hills.
	far_material.render_priority = WORLD_PRIORITY + WORLD_BUCKETS + 2
	far_material.set_shader_parameter(&"albedo_arr", albedo_arr)
	far_material.set_shader_parameter(&"sun_dir", sun_dir)
	far_material.set_shader_parameter(&"sun_color", look.sun_color)
	far_material.set_shader_parameter(&"sky_color", look.sky_color)
	far_material.set_shader_parameter(&"sun_energy", look.far_sun)
	far_material.set_shader_parameter(&"sky_energy", look.far_sky)
	super._build_map_meshes()
	set_world_param(&"lm_gain", look.world_gain)
	set_world_param(&"ambient_mix", 0.0)
	set_shadow_lift(1.0)
	var dense := map_scene_path() == JUNGLE_SCENE
	for n: Node in map_root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		var nm: String = String(mi.name)
		if dense and (nm.ends_with("grass") or nm.ends_with("foliage")):
			_cards.append(mi)
			_card_centres.append(mi.global_transform * mi.get_aabb().get_center())
		if nm.ends_with("grass"):
			# Godot tests distance to the batch centre. A merged quadrant
			# can reach the player's feet even with its centre 40 m away.
			# Let the shader finish fading the nearest card before culling.
			var radius: float = mi.get_aabb().size.length() * 0.5
			mi.visibility_range_end = look.grass_fade_end + radius
			mi.visibility_range_end_margin = 2.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		elif nm.ends_with("terrain"):
			var c: Vector3 = mi.global_transform * mi.get_aabb().get_center()
			if c.x * c.x + c.z * c.z > 75.0 * 75.0:
				mi.material_override = _terrain_far_material
		elif nm.ends_with("far"):
			mi.extra_cull_margin = 0.0
			mi.lod_bias = 0.45
	if dense:
		Settings.adaptive.detail_changed.connect(_order_foliage)
	var cfg: NightAtmosphereConfig = load(atmos_config_path()) as NightAtmosphereConfig
	if cfg and cfg.sun_shadows and not ("--no-sun-shadows" in OS.get_cmdline_user_args()):
		_build_shadow_proxies()


## A hot phone keeps the near grass only (HeatGuard, its last step).
func _on_heat() -> void:
	var share: float = look.grass_when_hot if Settings.adaptive.gives_up(HeatGuard.Step.FOLIAGE) else 1.0
	grass_material.set_shader_parameter(&"fade_start", look.grass_fade_start * share)
	grass_material.set_shader_parameter(&"fade_end", look.grass_fade_end * share)


func _assign_world_buckets(origin: Vector3) -> void:
	super._assign_world_buckets(origin)
	if Settings.adaptive.reduced_detail:
		_order_foliage(true)


## Unlike smoke, these cutouts write depth. Under load draw nearby leaves
## first so they cover the more distant ones. Godot sorts transparent
## batches by distance minus offset, largest first. Subtract twice the
## distance to reverse their order within the foliage priority alone.
func _order_foliage(reduced: bool) -> void:
	for i: int in _cards.size():
		_cards[i].sorting_offset = 2.0 * _card_centres[i].distance_to(_bucket_cam_pos) if reduced else 0.0


func set_shadow_lift(keep: float) -> void:
	set_world_param(&"shadow_lift", look.world_shadow_lift * keep)
	for m: ShaderMaterial in [terrain_material, _terrain_far_material]:
		m.set_shader_parameter(&"shadow_lift", look.terrain_shadow_lift * keep)
	for m: ShaderMaterial in [foliage_material, grass_material]:
		m.set_shader_parameter(&"shadow_lift", look.foliage_shadow_lift * keep)


func _foliage(albedo_arr: Resource, sun_dir: Vector3, fade0: float, fade1: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://src/levels/jungle/foliage.gdshader")
	# Draw after every opaque world bucket, terrain and water so Mali Early-Z
	# rejects occluded alpha-tested cards before shading them.
	m.render_priority = WORLD_PRIORITY + WORLD_BUCKETS + 1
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


## Sun shadows on the operative's gun and on the men (only built when sun_shadows
## is enabled on the atmosphere config; default daylight config uses a single
## sun-direction ray for verandah/roof shading to avoid a 125k-tri shadow pass).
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


# ------------------------------------------------------------------ occlusion

## Red Teak's longhouse walls are 2.35 m tall (just under Chinatown's 2.6 m
## threshold) and the surrounding hills rise steeply behind the woods. Build
## conservative box occluders for building walls/roofs and buried hillside
## cores (inset >= 1.5 m below the terrain surface) so interior and hillside
## views skip hidden cells behind them.
func _build_occluders() -> int:
	var root: Node3D = Node3D.new()
	root.name = "Occluders"
	add_child(root)
	var n: int = 0
	for c: Dictionary in layout["colliders"]:
		if fbool(c, "clip") or fstr(c, "shape") == "cyl":
			continue
		var surf: String = fstr(c, "surface")
		var s: Vector3 = collider_size(c)
		var upright: bool = absf(fnum(c, "rx")) <= 1.0 and absf(fnum(c, "ry")) <= 1.0
		var is_wall: bool = upright and surf not in ["glass", "thin_metal", "cardboard"] \
				and s.y >= 1.5 and maxf(s.x, s.z) >= 1.8
		var is_roof: bool = surf == "thin_metal" and s.x >= 10.0 and s.z >= 3.0
		if not (is_wall or is_roof):
			continue
		var inset: float = 0.15 if is_roof else 0.08
		var sz: Vector3 = (s - Vector3(inset, inset, inset)).max(Vector3(0.02, 0.02, 0.02))
		var box: BoxOccluder3D = BoxOccluder3D.new()
		box.size = sz
		var oi: OccluderInstance3D = OccluderInstance3D.new()
		oi.occluder = box
		oi.transform = collider_transform(c)
		root.add_child(oi)
		n += 1
	if layout.has("heightmap"):
		var hm: Dictionary = layout["heightmap"]
		var w: int = int(fnum(hm, "w"))
		var d: int = int(fnum(hm, "d"))
		var step: float = fnum(hm, "step", 1.0)
		var origin: Array = hm["origin"]
		var ox: float = origin[0]
		var oz: float = origin[1]
		var data: Array = hm["data"]
		var patch: int = 16
		for iz0: int in range(0, d - patch, patch):
			for ix0: int in range(0, w - patch, patch):
				var min_h: float = INF
				for dz: int in patch + 1:
					var row: int = (iz0 + dz) * w
					for dx: int in patch + 1:
						var h: float = data[row + ix0 + dx]
						if h < min_h:
							min_h = h
				var top_y: float = min_h - 1.5
				if top_y < 2.5:
					continue
				var bot_y: float = -6.0
				var box: BoxOccluder3D = BoxOccluder3D.new()
				box.size = Vector3(float(patch) * step - 0.5, top_y - bot_y, float(patch) * step - 0.5)
				var oi: OccluderInstance3D = OccluderInstance3D.new()
				oi.occluder = box
				oi.position = Vector3(ox + (float(ix0) + float(patch) * 0.5) * step,
						(top_y + bot_y) * 0.5,
						oz + (float(iz0) + float(patch) * 0.5) * step)
				root.add_child(oi)
				n += 1
	return n


# ------------------------------------------------------------------ colliders

## Prunes unreachable outer border-wall colliders beyond PLAY (+4 m pad) and
## builds the terrain heightmap collider (layout "heightmap": a 1 m grid).
func _build_colliders() -> void:
	var has_play: bool = layout.has("play")
	var px0: float = -50.0
	var py0: float = -44.0
	var px1: float = 52.0
	var py1: float = 48.0
	if has_play:
		var pl: Array = layout["play"]
		var x0: float = pl[0]
		var y0: float = pl[1]
		var x1: float = pl[2]
		var y1: float = pl[3]
		px0 = x0 - 4.0
		py0 = y0 - 4.0
		px1 = x1 + 4.0
		py1 = y1 + 4.0
	var shapes: Array[Dictionary] = []
	for c: Dictionary in layout["colliders"]:
		var clip: bool = fbool(c, "clip")
		if not clip and has_play:
			var cc: Array = c["c"]
			var cx: float = cc[0]
			var cy: float = cc[1]
			if cx < px0 or cx > px1 or cy < py0 or cy > py1:
				continue
		shapes.append(c)
	_add_colliders(shapes)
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

func _process(delta: float) -> void:
	super._process(delta)
	_update_player_sun_shade(delta)


## Replaces the costly real-time sun shadow map with a single sun-direction ray
## from the camera: darkens the operative's gun under the verandah, cabin roof
## or cook tarp at zero GPU cost.
func _update_player_sun_shade(delta: float) -> void:
	if player == null or atmos == null or atmos.sun == null or atmos.sun.shadow_enabled:
		return
	_sun_shade_timer += delta
	if _sun_shade_timer >= 0.1:
		var first: bool = _sun_shade_timer >= 0.99
		_sun_shade_timer = 0.0
		var origin: Vector3 = player.camera().global_position
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				origin, origin + _sun_dir * 25.0, Ballistics.LAYER_WORLD)
		q.collide_with_areas = false
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		_sun_shade_target = 0.51 if not hit.is_empty() else 1.0
		if first:
			_sun_shade_cur = _sun_shade_target
			atmos.sun.light_energy = atmos.config.sun_energy * _sun_shade_cur
			return
	if not is_equal_approx(_sun_shade_cur, _sun_shade_target):
		_sun_shade_cur = lerpf(_sun_shade_cur, _sun_shade_target, 1.0 - exp(-delta * 8.0))
		atmos.sun.light_energy = atmos.config.sun_energy * _sun_shade_cur


func _start_game(survival_mode: bool = false) -> void:
	await super._start_game(survival_mode)
	# The valley and the karst towers run out to 1.5 km.
	player.camera().far = CAMERA_FAR


func _open_menu() -> void:
	super._open_menu()
	if menu and menu.camera:
		menu.camera.far = CAMERA_FAR
