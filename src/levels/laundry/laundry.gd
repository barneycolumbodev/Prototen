class_name LaundryMap
extends ChinatownMap
## Spin Cycle: Wing Kee Laundry (永記洗衣), 04:40. The family that runs it
## washes the Golden Dragon's linen and owes the triad (docs/design.md §7.6).
## A small, close room after the freighter: a figure of eight round three banks
## of machines, six bays behind screens that the men come out of. The layout is
## docs/spin-cycle's; raw_assets/levels/laundry/ builds it.

const DIR: String = "res://assets/levels/laundry/"
## A bay's shutter is heard once for a group, not once a man (s).
const SHUTTER_GAP: float = 5.0

## Where the men of each bay stand (bay -> positions, the plan's three each).
var bays: Dictionary[String, PackedVector3Array] = {}
var steam: LaundrySteam
var _shutter_at: Dictionary[String, float] = {}


func layout_path() -> String:
	return DIR + "layout.json"


func map_scene_path() -> String:
	return DIR + "laundry.gltf"


func lightmap_path() -> String:
	return DIR + "lightmap.png"


func world_texture_prefix() -> String:
	return "res://assets/env/laundry/laundry_"


func world_shader() -> Shader:
	return preload("res://src/levels/laundry/world_laundry.gdshader")


func survival_config_path() -> String:
	return "res://data/run/survival_laundry.tres"


func spawn_config_path() -> String:
	return "res://data/levels/laundry_spawns.tres"


func atmos_config_path() -> String:
	return "res://data/levels/laundry_interior.tres"


func is_outdoor() -> bool:
	return false


func room_size() -> float:
	return 0.5


## The menu lives on Chinatown.
func wants_menu() -> bool:
	return force_menu


## The washers and the press, the truck side, and both ends.
func level_cover_regions() -> Array:
	return [[Vector3.ZERO, 14.0], [b2g([13.0, 0.0, 0.0]), 15.0], [b2g([-13.0, 0.0, 0.0]), 15.0]]


func nav_bounds() -> AABB:
	return AABB(Vector3(-23.0, -1.0, -19.0), Vector3(46.0, 4.0, 38.0))


## The turn at the end of the wet lanes: the most of the room at once.
func bench_point() -> Vector3:
	return b2g([1.6, -8.6, 0.0])


func _build_markers() -> void:
	super._build_markers()
	for m: Dictionary in layout["markers"]:
		if fstr(m, "kind") == "spawn":
			var bay: String = fstr(m, "bay")
			var there: PackedVector3Array = bays.get(bay, PackedVector3Array())
			there.append(fpos(m))
			bays[bay] = there
	var drums: Drums = Drums.new()
	drums.setup(self)
	add_child(drums)
	steam = LaundrySteam.new()
	add_child(steam)
	steam.setup(self)


func _on_spawner(spawner: RollingSpawner) -> void:
	spawner.spawned.connect(func(e: Enemy) -> void: _came_in(e))
	spawner.dog_spawned.connect(func(d: AttackDog) -> void: _came_in(d))
	spawner.hunter_spawned.connect(_came_in)


## Someone ducked in under a shutter: it's knocked, once a group.
func _came_in(who: Node3D) -> void:
	var bay: String = bay_at(who.global_position)
	var now: float = Time.get_ticks_msec() / 1000.0
	if bay.is_empty() or now - _shutter_at.get(bay, -INF) < SHUTTER_GAP:
		return
	_shutter_at[bay] = now
	Sfx.play_at(&"shutter_knock", shutter_of(bay), -9.0)


## The bay `p` is in, or "".
func bay_at(p: Vector3) -> String:
	for bay: String in bays:
		for q: Vector3 in bays[bay]:
			if q.distance_to(p) < 2.6:
				return bay
	return ""


## The middle of a bay's shutter: on the outside wall behind its men.
func shutter_of(bay: String) -> Vector3:
	var p: Vector3 = bays[bay][1]
	var out: Vector3 = Vector3(signf(p.x) * 21.8, 1.4, p.z) if bay.length() == 2 else Vector3(p.x, 1.4, signf(p.z) * 17.8)
	return out


## The boss on a boss wave: no open sky in here, so he throws a shutter up and
## walks in from the bay nearest you that you can't see into. INF if there is
## none (the director then finds him a spot itself).
func boss_arrival(p: Player, boss: Enemy) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var nav: RID = get_world_3d().navigation_map
	var eye: Vector3 = p.camera().global_position
	var best: Vector3 = Vector3.INF
	var room: CapsuleShape3D = CapsuleShape3D.new()
	room.radius = 0.55
	room.height = 2.3
	for bay: String in bays:
		for at: Vector3 in bays[bay]:
			var far: float = at.distance_to(p.global_position)
			if far < 10.0 or best.is_finite() and far >= best.distance_to(p.global_position):
				continue
			if RollingSpawner.sees(space, eye, at) or not _way_out(nav, at, p.global_position):
				continue
			var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			q.shape = room
			q.transform.origin = at + Vector3.UP * 1.3
			q.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_ENEMY
			q.exclude = [boss.get_rid()]
			if space.intersect_shape(q, 1).is_empty():
				best = at
	if best.is_finite():
		var bay: String = bay_at(best)
		_shutter_at[bay] = Time.get_ticks_msec() / 1000.0
		Sfx.play_at(&"shutter_up", shutter_of(bay), 2.0)
	return best


static func _way_out(nav: RID, from: Vector3, to: Vector3) -> bool:
	if NavigationServer3D.map_get_iteration_id(nav) == 0:
		return true
	var end: Vector3 = NavigationServer3D.map_get_closest_point(nav, to)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(nav, from, end, true)
	return not path.is_empty() and path[-1].distance_to(end) < 1.0
