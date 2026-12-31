extends Node
## Optional, headless check of the proposed floor. Run from the repository root.
## godot --headless docs/spin-cycle/check_layout.tscn

const LAYOUT := "res://docs/spin-cycle/layout.json"
const MIN_DISTANCE := 12.0
const TARGET := Vector3(1.6, 0, -6)
const STOP := BallisticHit.Result.STOPPED
const THROUGH := BallisticHit.Result.PENETRATED

var failed := false
var first_hits: Dictionary[int, BallisticHit] = {}


# Exercise the same Jolt compounds, markers and async navigation bake as the game.
# The design snapshot has no exported scene, atmosphere, HUD or player.
class FloorPlan extends ChinatownMap:
	func _ready() -> void:
		_register_colliders()
		_build_markers()
		_build_navigation()

	func nav_bounds() -> AABB:
		return AABB(Vector3(-23, -1, -19), Vector3(46, 4, 38))

	func _process(_delta: float) -> void:
		pass


func _ready() -> void:
	var plan := FloorPlan.new()
	plan.layout = ChinatownMap.read_layout(LAYOUT)
	var bays: Array[String] = []
	var starts := 0
	for marker: Dictionary in plan.layout["markers"]:
		if marker.kind == "spawn":
			bays.append(marker.bay)
		if marker.kind == "player_start":
			starts += 1
	_check(starts == 1 and bays.size() == 18, "Expected one player start and 18 enemy starts")
	add_child(plan)
	for frame: int in 300:
		await get_tree().physics_frame
		if plan.spawns_fixed >= 0:
			break
	_check(plan.spawns_fixed == 0 and plan.spawn_points.size() == bays.size(),
			"Navigation timed out or moved/dropped a marker")
	if not failed:
		var nav := plan.get_world_3d().navigation_map
		var space := plan.get_world_3d().direct_space_state
		_check_paths(plan, nav)
		_check_sightlines(space)
		_check_coverage(plan, nav, space, bays)
		await _check_materials()
	plan.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("Spin Cycle layout check ", "FAILED" if failed else "passed")
	get_tree().quit(1 if failed else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _check_paths(plan: FloorPlan, nav: RID) -> void:
	var points := plan.spawn_points.duplicate()
	# Wash entry, turn, test target, objectives and both ends of Dispatch.
	for p: Array in [[1.6, -9, 0], [-1.6, -4, 0], [-1.6, 4, 0], [1.6, 6, 0],
			[-12, -3, 0], [11, 5, 0], [14, 11.5, 0], [14, -11.5, 0]]:
		points.append(ChinatownMap.b2g(p))
	for point: Vector3 in points:
		var path := NavigationServer3D.map_get_path(nav, plan.player_start, point, true)
		_check(not path.is_empty() and path[0].distance_to(plan.player_start) < 0.6
				and path[-1].distance_to(point) < 0.6, "Path missed %s" % point)
	print("Checked paths to %d enemy starts and 8 landmarks" % plan.spawn_points.size())


func _check_sightlines(space: PhysicsDirectSpaceState3D) -> void:
	_check(RollingSpawner.sees(space, Vector3(1.6, 1.65, 9), TARGET), "Intake view blocked")
	_check(RollingSpawner.sees(space, Vector3(14, 1.65, 11.5), Vector3(14, 0, -11.5)),
			"Dispatch view blocked")
	# Bracket the reveal to 10 cm to allow for the edge of the collider.
	for north: float in [-4.0, 0.0, 3.3, 3.4, 4.0]:
		var eye := Vector3(-1.6, 1.65, -north)
		_check(RollingSpawner.sees(space, eye, TARGET) == (north >= 3.4),
				"Unexpected visibility at north %.1f m" % north)


func _check_coverage(plan: FloorPlan, nav: RID, space: PhysicsDirectSpaceState3D,
		bays: Array[String]) -> void:
	var spawner := RollingSpawner.new()
	for height: float in [1.65, 0.95, 3.05]:
		var samples := 0
		var min_hidden := 18
		var min_tall := 18
		var min_bays := 6
		for x: int in range(-43, 44):
			for z: int in range(-35, 36):
				var feet := Vector3(x * 0.5, 0, z * 0.5)
				var nearest := NavigationServer3D.map_get_closest_point(nav, feet)
				# Floor polygons sit two 0.1 m cells above the collision plane.
				if nearest.distance_to(feet + Vector3.UP * 0.2) > 0.02:
					continue
				samples += 1
				var eye := feet + Vector3.UP * height
				var hidden := 0
				var tall := 0
				var covered := {}
				for i: int in plan.spawn_points.size():
					var p: Vector3 = plan.spawn_points[i]
					if p.distance_to(feet) < MIN_DISTANCE or RollingSpawner.sees(space, eye, p):
						continue
					hidden += 1
					covered[bays[i]] = true
					if spawner._hunter_fits(space, eye, p):
						tall += 1
				min_hidden = mini(min_hidden, hidden)
				min_tall = mini(min_tall, tall)
				min_bays = mini(min_bays, covered.size())
		print("Eye %.2f m, %d samples, minima %d hidden, %d tall, %d bays" % [
				height, samples, min_hidden, min_tall, min_bays])
		_check(samples > 4000 and min_hidden >= 10 and min_tall >= 10 and min_bays >= 4,
				"Review coverage against the draft at eye height %.2f" % height)
	# The probe never starts the spawner, so its shadow batch has no parent.
	spawner.blobs.free()
	spawner.free()


func _on_hit(hit: BallisticHit) -> void:
	if not first_hits.has(hit.shot_id):
		first_hits[hit.shot_id] = hit


func _check_materials() -> void:
	EventBus.ballistic_hit.connect(_on_hit)
	for gun: String in ["pistol_57", "mp5", "aug", "snatched/type56"]:
		var weapon := load("res://data/weapons/%s.tres" % gun) as WeaponData
		var broad := THROUGH if gun in ["aug", "snatched/type56"] else STOP
		# Blue A broadside, Blue A end, then the west side of Wash 02.
		_check_shot(weapon, Vector3(9, 0.75, 1), Vector3.FORWARD, &"crate", broad)
		_check_shot(weapon, Vector3(6.65, 0.75, -2.6), Vector3.RIGHT, &"crate", STOP)
		_check_shot(weapon, Vector3(-2.4, 1.4, 0), Vector3.RIGHT, &"steel_post", STOP)
	EventBus.ballistic_hit.disconnect(_on_hit)
	print("Checked %d first contacts" % first_hits.size())
	first_hits.clear()
	for frame: int in 10:
		await get_tree().physics_frame


func _check_shot(weapon: WeaponData, at: Vector3, direction: Vector3, surface: StringName,
		result: BallisticHit.Result) -> void:
	# These shots reach the first surface on fire()'s synchronous first tick.
	var shot := Ballistics.fire(weapon, at, direction)
	var hit: BallisticHit = first_hits.get(shot)
	_check(hit != null and hit.surface.id == surface and hit.result == result,
			"Unexpected first contact for %s from %s" % [weapon.display_name, at])
