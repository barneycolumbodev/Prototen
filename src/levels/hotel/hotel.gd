class_name HotelMap
extends ChinatownMap
## Map 2 (owner, 2026-11-18): the Golden Dragon Grand Hotel, an abandoned
## five-star lobby, still lit. Built by raw_assets/levels/hotel/ (build.py →
## bake.py) the same way as Chinatown, which this extends: the glTF and baked
## lightmap, colliders, spawn points, lights and cameras from layout.json, its
## own texture array (assets/env/hotel), the atmosphere indoors.
##
## Where the enemy comes from (docs/design.md §7.2): the six lifts in the
## lift hall, and the street, through the porte-cochère and the glass doors.
## A man (or dog) who spawns in a car waits behind its doors; the car chimes,
## the doors roll open and let them out, and close again once the car is
## empty (never on the operative). Closed doors hide a car from the player,
## so the spawner's "out of sight" rule picks cars the player isn't watching
## open.

const HOTEL_LAYOUT: String = "res://assets/levels/hotel/layout.json"
const HOTEL_SCENE: String = "res://assets/levels/hotel/hotel.gltf"
const HOTEL_LIGHTMAP: String = "res://assets/levels/hotel/lightmap.png"
const HOTEL_SPAWNS: String = "res://data/levels/hotel_spawns.tres"
const HOTEL_ATMOS: String = "res://data/levels/hotel_interior.tres"

var lifts: Array[Lift] = []
## The breakable glass: the gallery balustrade and the glass front.
var glass: GlassPanes


## What the rooms' walls are faced with (raw_assets/levels/hotel/build.py,
## TYPES and wall_style): silk and damask over a rosewood dado, painted
## plaster behind the scenes, rosewood in the bar. Marble and stone aren't here.
const PAPERED: String = "acgtfpS"
const PAINTED: String = "sk"
const PANELLED: String = "b"
const DADO: float = 1.0
const CARPETED: String = "Secgtf"


func _enter_tree() -> void:
	SurfaceLibrary.facing = wall_facing
	SurfaceLibrary.laid = floor_laid


func _exit_tree() -> void:
	SurfaceLibrary.facing = Callable()
	SurfaceLibrary.laid = Callable()


## The face of the wall at `at`, looking out along `normal` (a surface id).
func wall_facing(at: Vector3, normal: Vector3) -> StringName:
	if absf(normal.y) > 0.5:
		return &""
	var up: bool = at.y > fnum(layout, "floor2", 4.5) - 0.3
	var room: String = _room_at(at + normal * 0.4)
	if room == "":
		return &""
	if room in PAINTED:
		return &"drywall"
	if room in PAPERED:
		return &"wood" if at.y - (fnum(layout, "floor2", 4.5) if up else 0.0) < DADO and room != "S" else &"drywall"
	return &"wood" if room in PANELLED else &""


## What's on the floor at `at`.
func floor_laid(at: Vector3) -> StringName:
	var room: String = _room_at(at)
	if room == "":
		return &""
	return &"carpet" if room in CARPETED else &"wood" if room in PANELLED else &""


## The cell type at `p` on its storey (build.py, TYPES), or "" off the plan.
func _room_at(p: Vector3) -> String:
	if not layout.has("cells"):
		return ""
	var cells: Dictionary = layout["cells"]
	var up: bool = p.y > fnum(layout, "floor2", 4.5) - 0.3
	var rows: Array = cells["l2" if up else "l1"]
	var origin: Array = cells["origin"]
	var x0: float = origin[0]
	var y1: float = origin[1]
	var col: int = floori(p.x - x0)
	var row: int = floori(y1 + p.z)
	if row < 0 or row >= rows.size():
		return ""
	var line: String = rows[row]
	return line[col] if col >= 0 and col < line.length() else ""


func layout_path() -> String:
	return HOTEL_LAYOUT


func map_scene_path() -> String:
	return HOTEL_SCENE


func lightmap_path() -> String:
	return HOTEL_LIGHTMAP


func survival_config_path() -> String:
	return "res://data/run/survival_hotel.tres"


func spawn_config_path() -> String:
	return HOTEL_SPAWNS


func atmos_config_path() -> String:
	return HOTEL_ATMOS


func world_texture_prefix() -> String:
	return "res://assets/env/hotel/hotel_"


func world_shader() -> Shader:
	return preload("res://src/levels/chinatown/world_dry.gdshader")


func is_outdoor() -> bool:
	return false


func room_size() -> float:
	return 0.6


## The menu lives on Chinatown; the hotel is always started from it (or directly by tests).
func wants_menu() -> bool:
	return force_menu


## Cover everywhere on the ground floor, and up on the mezzanine.
func level_cover_regions() -> Array:
	return [[b2g([0.0, 2.5, 0.0]), 40.0], [b2g([0.0, 6.0, 4.5]), 34.0]]


## Both storeys (the mezzanine floor is at 4.5 m), the street outside.
func nav_bounds() -> AABB:
	return AABB(Vector3(-40.0, -1.0, -34.0), Vector3(80.0, 9.0, 63.0))


func bench_point() -> Vector3:
	return b2g([0.0, -6.0, 0.0])


## The glass goes in with the markers (before the navigation bake: whole,
## it's a wall to the men's paths).
func _build_markers() -> void:
	super._build_markers()
	add_child(preload("res://src/levels/hotel/gallery.gd").new())
	glass = GlassPanes.new()
	glass.name = "GlassPanes"
	glass.map = self
	add_child(glass)


## The lifts go in after the navigation mesh is baked from the level, so the
## mesh runs into the cars (their doors would cut them off).
func _build_navigation() -> void:
	super._build_navigation()
	if lifts.is_empty():
		_build_lifts()


func _build_lifts() -> void:
	for m: Dictionary in layout["markers"]:
		if fstr(m, "kind") != "lift":
			continue
		var lift: Lift = Lift.new()
		lift.name = "Lift%d" % int(fnum(m, "index"))
		lift.door_centre = fpos(m)
		lift.width = fnum(m, "width", 2.0)
		lift.height = fnum(m, "height", 2.6)
		var car: Array = m["car"]
		lift.car_centre = b2g(car)
		add_child(lift)
		lifts.append(lift)


func _on_spawner(spawner: RollingSpawner) -> void:
	spawner.spawned.connect(func(e: Enemy) -> void: _arrived(e))
	spawner.dog_spawned.connect(func(d: AttackDog) -> void: _arrived(d))
	spawner.hunter_spawned.connect(_arrived)


## The boss on a boss wave, when there's no open sky in front of the
## operative to drop in from (SurvivalDirector): he comes down in the lift
## nearest the operative; the car chimes and opens on him. Returns where he
## stands (the car), INF if there's no lift.
func boss_arrival(p: Player, boss: Enemy) -> Vector3:
	var best: Lift = null
	for l: Lift in lifts:
		if l.state == Lift.State.CLOSED and (best == null or l.car_centre.distance_to(p.global_position) < best.car_centre.distance_to(p.global_position)):
			best = l
	if best == null:
		return Vector3.INF
	var lift: Lift = best
	# Once he's in the car: the chime, and the doors open on him.
	(func() -> void:
		await get_tree().physics_frame
		if is_instance_valid(boss):
			lift.call_down()).call()
	return lift.car_centre


## Someone appeared: if it was in a car, that car comes down and opens.
func _arrived(who: Node3D) -> void:
	var lift: Lift = lift_at(who.global_position)
	if lift:
		lift.call_down()


## The lift whose car holds `p`, or null.
func lift_at(p: Vector3) -> Lift:
	for l: Lift in lifts:
		if l.contains(p):
			return l
	return null
