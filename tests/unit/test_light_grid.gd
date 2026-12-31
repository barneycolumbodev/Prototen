extends GutTest
## The light people stand in (docs/design.md §6.3): every map has a baked
## grid, and the same man looks different in different places.

const MAPS: Array[String] = ["chinatown", "hotel", "jungle", "laundry"]



func _grid(map: String) -> LightGrid:
	return load("res://assets/levels/%s/light_grid.tres" % map) as LightGrid


func test_every_map_has_light_everywhere_people_come_in() -> void:
	for map: String in MAPS:
		var g: LightGrid = _grid(map)
		assert_not_null(g, map)
		assert_eq(g.floors.size(), g.nx * g.ny * LightGrid.LEVELS, map + ": a floor per point")
		assert_eq(g.light.size(), g.floors.size() * 4, map + ": four vectors per point")
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/levels/%s/layout.json" % map))
		for m: Dictionary in layout["markers"]:
			if ChinatownMap.fstr(m, "kind") == "player_start":
				assert_true(g.sample(ChinatownMap.fpos(m)), map + ": light at the start")
				assert_gt(g.mean.length(), 0.01, map + ": and it isn't dark")


func test_the_light_differs_from_place_to_place() -> void:
	for map: String in MAPS:
		var g: LightGrid = _grid(map)
		var low: float = INF
		var high: float = 0.0
		for i: int in range(0, g.floors.size(), 7):
			if g.floors[i] > -900.0:
				var v: float = g.light[i * 4].length()
				low = minf(low, v)
				high = maxf(high, v)
		assert_gt(high, low * 6.0 + 0.1, map + ": bright and dark places")


func test_the_side_facing_the_lamp_is_brighter() -> void:
	var g: LightGrid = LightGrid.new()
	g.nx = 2
	g.ny = 2
	g.step = 2.0
	for i: int in 8:
		g.floors.append(0.0 if i % 2 == 0 else -1000.0)
		g.light.append_array([Vector3(0.4, 0.1, 0.1), Vector3(0.3, 0.0, 0.0), Vector3.ZERO, Vector3.ZERO])
	assert_true(g.sample(Vector3(1.0, 0.0, -1.0)))
	assert_almost_eq(g.mean.x, 0.4, 0.001)
	assert_almost_eq(g.slope_x.x, 0.3, 0.001, "red from the east")
	assert_false(g.sample(Vector3(1.0, 9.0, -1.0)), "another storey: nothing baked there")
