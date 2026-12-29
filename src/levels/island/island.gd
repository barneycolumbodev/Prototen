class_name IslandMap
extends JungleMap
## Map 4 (owner, 2026-12-24): Deep Water (深水), a private island off Hainan
## where the syndicates throw their parties: a courtyard house with a turquoise
## roof, a striped pavilion with a gold dome on the headland, a pool terrace,
## stone cabanas in the hedges, a pier with a speedboat, a helipad, a trap door
## among the rocks. The operative was sent to kill a trafficker; the house is
## empty, and it was built around him (docs/design.md §7.4).
##
## Outdoors in full sun like Red Teak, which this extends (terrain, foliage and
## vista work the same way), and built by raw_assets/levels/island/: parts
## modelled in Blender, daylight baked in Cycles.
##
## What's new is the inside. Every building has doors that move (BreachDoor):
## walk into one and it eases open and shuts behind you, sprint, slide or R3
## into it and it goes in the faces of whoever is behind it. Whole windows hide
## you from the men outside and not them from you. Lose them, go in, and they
## stop knowing where you are (HouseSearch): they gather at the doors, and
## after a while they come in. Nobody ever spawns inside a building.

const DIR: String = "res://assets/levels/island/"
const TEX: String = "res://assets/env/island/island_"
## Mouldings, handles, bottles: a pixel or two at this distance.
const FINE_RANGE: float = 18.0
## Furniture and pots: in the open the longest looks are across the pool terrace.
const FURNITURE_RANGE: float = 34.0

var doors: BreachDoors
var glass: GlassPanes
var hatch: TrapHatch
var search: HouseSearch
var sea_material: ShaderMaterial
var pool_material: ShaderMaterial


func layout_path() -> String:
	return DIR + "layout.json"


func map_scene_path() -> String:
	return DIR + "island.gltf"


func lightmap_path() -> String:
	return DIR + "lightmap.png"


func terrain_lightmap_path() -> String:
	return DIR + "terrain_lightmap.png"


func survival_config_path() -> String:
	return "res://data/run/survival_island.tres"


func spawn_config_path() -> String:
	return "res://data/levels/island_spawns.tres"


func atmos_config_path() -> String:
	return "res://data/levels/island_day.tres"


func look_path() -> String:
	return "res://data/levels/island_look.tres"


func materials_path() -> String:
	return "res://assets/env/island/materials.json"


func world_texture_prefix() -> String:
	return TEX


func world_shader() -> Shader:
	return preload("res://src/levels/island/world_island.gdshader")


func terrain_shader() -> Shader:
	return preload("res://src/levels/island/terrain_island.gdshader")


func terrain_layers() -> Array[String]:
	return ["sand", "lawn", "litter", "gravel"]


func uses_world_orm() -> bool:
	return false


## Where men look for cover: the grounds round the house, and the shore paths.
func level_cover_regions() -> Array:
	return [[b2g([0.0, 2.0, 0.0]), 58.0]]


func nav_bounds() -> AABB:
	return AABB(Vector3(-64.0, -3.0, -68.0), Vector3(128.0, 16.0, 126.0))


func bench_point() -> Vector3:
	return b2g([-14.0, -14.0, 3.1])


# ------------------------------------------------------------------ meshes

func _build_map_meshes() -> void:
	var waves: Texture2D = NightAtmosphere._noise_texture(0.045, true, 71)
	sea_material = ShaderMaterial.new()
	sea_material.shader = preload("res://src/levels/island/sea.gdshader")
	sea_material.render_priority = WORLD_PRIORITY + WORLD_BUCKETS
	pool_material = ShaderMaterial.new()
	pool_material.shader = preload("res://src/levels/island/pool.gdshader")
	pool_material.render_priority = WORLD_PRIORITY + WORLD_BUCKETS
	super._build_map_meshes()
	var cfg: IslandLookConfig = look as IslandLookConfig
	pool_material.set_shader_parameter(&"albedo_arr", load(TEX + "albedo.webp"))
	sea_material.set_shader_parameter(&"chop", cfg.sea_chop)
	sea_material.set_shader_parameter(&"reflect_amount", cfg.sea_reflect)
	var water: Array[ShaderMaterial] = [sea_material, pool_material, terrain_material, _terrain_far_material]
	for m: ShaderMaterial in water:
		m.set_shader_parameter(&"wave_normal", waves)
	var lit: Array[ShaderMaterial] = [sea_material, pool_material]
	lit.append_array(_world_buckets)
	for m: ShaderMaterial in lit:
		m.set_shader_parameter(&"sun_dir", _sun_dir)
		m.set_shader_parameter(&"sun_color", look.sun_color)
		m.set_shader_parameter(&"sky_horizon", look.water_sky_horizon)
		m.set_shader_parameter(&"sky_zenith", look.water_sky_zenith)
	var layers: Dictionary = read_layout(materials_path())["layers"]
	var brass: Dictionary = layers["brass"]
	set_world_param(&"normal_arr", load(TEX + "normal.webp"))
	set_world_param(&"relief", cfg.relief)
	set_world_param(&"layer_gloss", layer_gloss(layers))
	set_world_param(&"brass_layer", fnum(brass, "index"))
	set_world_param(&"reflect_gain", cfg.reflect_gain)
	for n: Node in map_root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.name.ends_with("fine"):
			mi.visibility_range_end = FINE_RANGE
			mi.visibility_range_end_margin = 2.0
		elif mi.name.ends_with("detail"):
			mi.visibility_range_end = FURNITURE_RANGE
			mi.visibility_range_end_margin = 2.0
	for n: Node in map_root.find_children("*sea", "MeshInstance3D", true, false):
		# One mesh out to the horizon: it's always in view.
		(n as MeshInstance3D).extra_cull_margin = 40.0


## The polish of each texture layer, in layer order.
static func layer_gloss(layers: Dictionary) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(40)
	for key: String in layers:
		var l: Dictionary = layers[key]
		out[int(fnum(l, "index"))] = fnum(l, "gloss")
	return out


func mesh_material(mi: MeshInstance3D) -> Material:
	var nm: String = String(mi.name)
	if nm.ends_with("sea"):
		return sea_material
	if nm.ends_with("pool"):
		return pool_material
	return super.mesh_material(mi)


## Only the straight walls hide what's behind them: rocks are rounder than
## their colliders, and hedges have gaps.
func _build_occluders() -> int:
	var root: Node3D = Node3D.new()
	root.name = "Occluders"
	add_child(root)
	var n: int = 0
	for c: Dictionary in layout["colliders"]:
		if fbool(c, "clip") or fstr(c, "shape") == "cyl" or fstr(c, "surface") not in ["concrete", "drywall", "wood", "sheet_metal"]:
			continue
		if absf(fnum(c, "rx")) > 1.0 or absf(fnum(c, "ry")) > 1.0:
			continue
		var s: Vector3 = collider_size(c)
		if s.y < 2.0 or maxf(s.x, s.z) < 2.0 or minf(s.x, s.z) > 0.7:
			continue
		var box: BoxOccluder3D = BoxOccluder3D.new()
		box.size = (s - Vector3(0.08, 0.08, 0.08)).max(Vector3(0.02, 0.02, 0.02))
		var oi: OccluderInstance3D = OccluderInstance3D.new()
		oi.occluder = box
		oi.transform = collider_transform(c)
		root.add_child(oi)
		n += 1
	return n


# ------------------------------------------------------------------ game

## The glass goes in before the navigation bake: whole, it's a wall.
func _build_markers() -> void:
	super._build_markers()
	glass = GlassPanes.new()
	glass.name = "GlassPanes"
	glass.map = self
	add_child(glass)


## The doors and the trap door go in after the level is read for the
## navigation mesh, so paths run through them; whoever takes one opens it.
func _build_navigation() -> void:
	super._build_navigation()
	if doors != null:
		return
	doors = BreachDoors.new()
	doors.name = "Doors"
	doors.map = self
	add_child(doors)
	hatch = TrapHatch.new()
	hatch.name = "TrapHatch"
	for m: Dictionary in layout["markers"]:
		if fstr(m, "kind") == "hatch":
			hatch.setup(m)
	add_child(hatch)


func _on_spawner(spawner: RollingSpawner) -> void:
	spawner.spawned.connect(func(e: Enemy) -> void:
		_brief(spawner)
		hatch.arrived(e))
	spawner.dog_spawned.connect(func(d: AttackDog) -> void: hatch.arrived(d))
	spawner.hunter_spawned.connect(func(h: HunterKiller) -> void: hatch.arrived(h))


## Each squad knows the houses (the spawner builds a new one every start).
func _brief(spawner: RollingSpawner) -> void:
	if spawner.squad == null or spawner.squad.house != null:
		return
	var markers: Array = layout["markers"]
	search = HouseSearch.new(markers, doors)
	spawner.squad.house = search
	if LoadoutStore.enabled():
		search.gone_to_ground.connect(func(_h: HouseSearch.House) -> void: RadioDirector.queue_line(&"island_house"))


func _start_game(survival_mode: bool = false) -> void:
	await super._start_game(survival_mode)
	# The sea runs out to 2.6 km, where it meets the painted horizon.
	player.camera().far = 2700.0
	if "--demo=breach" in OS.get_cmdline_user_args():
		var demo: BreachDemo = BreachDemo.new()
		demo.map = self
		add_child(demo)
	if CaptureDirector.is_capturing() or not LoadoutStore.enabled() or BenchFight.wanted_on(scene_file_path):
		return
	add_child(DeepWaterCard.new(not survival_mode))
