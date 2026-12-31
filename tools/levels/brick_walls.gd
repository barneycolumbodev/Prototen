extends SceneTree
## Finds the brick walls in the maps' meshes: data/levels/brick_walls.tres.
## godot --headless -s tools/levels/brick_walls.gd

## The map's folder: its materials, and which of them are brick underneath.
const MAPS: Dictionary[String, Array] = {
	"chinatown": ["res://assets/env/world/materials.json", "brick"],
	"laundry": ["res://assets/env/laundry/materials.json", "brick", "plasterbrick", "limewash"],
}


func _init() -> void:
	var out := BrickWalls.new()
	for map: String in MAPS:
		var path: String = MAPS[map][0]
		var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var kinds: Dictionary = file["layers"]
		var bricks := PackedInt32Array()
		for kind: String in MAPS[map].slice(1):
			var entry: Dictionary = kinds[kind]
			var index: int = entry["index"]
			bricks.append(index)
		var level: Node = (load("res://assets/levels/%s/%s.gltf" % [map, map]) as PackedScene).instantiate()
		var planes: Dictionary[String, Array] = {}
		for node: Node in level.find_children("*", "MeshInstance3D", true, false):
			_read(node as MeshInstance3D, bricks, planes)
		var all := PackedFloat32Array()
		for key: String in planes:
			for box: AABB in _joined(planes[key]):
				if box.size.y > 0.6:
					all.append_array([box.position.x, box.position.y, box.position.z, box.end.x, box.end.y, box.end.z])
		out.walls[map] = all
		print(map, ": ", all.size() / 6, " walls of brick")
		level.free()
	ResourceSaver.save(out, BrickWalls.FILE)
	quit()


func _read(m: MeshInstance3D, bricks: PackedInt32Array, planes: Dictionary[String, Array]) -> void:
	var place := Transform3D.IDENTITY
	var up: Node = m
	while up is Node3D:
		place = (up as Node3D).transform * place
		up = up.get_parent()
	for s: int in m.mesh.get_surface_count():
		var a: Array = m.mesh.surface_get_arrays(s)
		if a[Mesh.ARRAY_COLOR] == null or a[Mesh.ARRAY_INDEX] == null:
			continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t: int in range(0, ix.size(), 3):
			if not bricks.has(roundi(c[ix[t]].a * 255.0)):
				continue
			var p: Array[Vector3] = []
			for k: int in 3:
				p.append(place * v[ix[t + k]])
			var n := (p[1] - p[0]).cross(p[2] - p[0]).normalized()
			if maxf(absf(n.x), absf(n.z)) < 0.99:
				continue
			var x := absf(n.x) > absf(n.z)
			var key := "%s%d" % ["x" if x else "z", roundi((p[0].x if x else p[0].z) * 50.0)]
			var box := AABB(p[0], Vector3.ZERO).expand(p[1]).expand(p[2])
			if not planes.has(key):
				planes[key] = []
			planes[key].append(box)


## Pieces of the same wall put together.
func _joined(pieces: Array) -> Array[AABB]:
	var out: Array[AABB] = []
	for piece: AABB in pieces:
		var box := piece.grow(0.03)
		var i := 0
		while i < out.size():
			if out[i].intersects(box):
				box = box.merge(out[i])
				out.remove_at(i)
				i = 0
			else:
				i += 1
		out.append(box)
	return out
