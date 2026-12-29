@tool
extends "res://tools/import/map_post_import.gd"
## Two unusually large batches outgrew the grid used by the map exporter.
## Repartition only those at import so the normal frustum and occlusion
## tests can discard them. Leave the other surfaces and their LODs alone.

## The entire 300 m ground mesh plus room outside the clip walls, well
## beyond the play area (98 x 90 m), including airborne cameras.
const VISTA_CAMERA_EXTENTS := Vector3(160, 100, 160)


func _post_import(scene: Node) -> Object:
	var source := get_source_file().get_file()
	if source != "jungle.gltf" and source != "freighter.gltf":
		return prepare_map(scene, source == "chinatown.gltf")
	prepare_map(scene)
	var hills := source == "jungle.gltf"
	var suffix := "_far" if hills else "_main"
	var cells: Dictionary[Vector2i, Cell] = {}
	var originals: Array[MeshInstance3D] = []
	for node: Node in scene.find_children("*" + suffix, "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mesh := mi.mesh as ArrayMesh
		if not mesh or mesh.get_surface_count() != 1 or mi.transform != Transform3D.IDENTITY or mi.get_parent() != scene:
			return scene
		var arrays := mesh.surface_get_arrays(0)
		if not arrays[Mesh.ARRAY_CUSTOM0] is PackedByteArray:
			return scene
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for cell: Cell in cells.values():
			cell.remap.clear()  # indices are local to each input mesh
		for i: int in range(0, idx.size(), 3):
			var a := verts[idx[i]]
			var b := verts[idx[i + 1]]
			var c := verts[idx[i + 2]]
			if hills:
				# far.gdshader culls back faces. For a clockwise triangle,
				# even the most favourable camera corner must be in front
				# of its plane for the triangle ever to draw.
				var normal := (c - a).cross(b - a)
				if normal.dot(a) > normal.abs().dot(VISTA_CAMERA_EXTENTS):
					continue
			var key := _cell(a, b, c, hills)
			if not cells.has(key):
				cells[key] = Cell.new()
			var cell: Cell = cells[key]
			for corner: int in 3:
				cell.add(arrays, idx[i + corner])
		originals.append(mi)
	for mi: MeshInstance3D in originals:
		mi.free()
	for key: Vector2i in cells:
		var mi := MeshInstance3D.new()
		mi.name = "cell_%d_%d%s" % [key.x, key.y, suffix]
		mi.mesh = cells[key].build()
		scene.add_child(mi)
		mi.owner = scene
	return scene


static func _cell(a: Vector3, b: Vector3, c: Vector3, hills: bool) -> Vector2i:
	var centre := (a + b + c) / 3.0
	if hills:
		# The player is near the centre of a 3 km ring. Divide by bearing
		# so the mountains behind the camera don't share a box with the sky ahead.
		return Vector2i(floori(atan2(centre.z, centre.x) * 8.0 / PI), 0)
	# Deck, containers and railings run along Z. Keep the hull and other
	# long faces from inflating a local cell to the length of the ship.
	var span := a.max(b).max(c) - a.min(b).min(c)
	if span.x > 8.0 or span.z > 10.0:
		return Vector2i.MAX
	return Vector2i(floori(centre.x / 8.0), floori(centre.z / 10.0))


class Cell:
	var remap: Dictionary[int, int] = {}
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var custom := PackedByteArray()
	var indices := PackedInt32Array()

	func add(arrays: Array, i: int) -> void:
		if not remap.has(i):
			remap[i] = positions.size()
			var point: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
			var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][i]
			var color: Color = arrays[Mesh.ARRAY_COLOR][i]
			var st: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i]
			var lm: Vector2 = arrays[Mesh.ARRAY_TEX_UV2][i]
			var tan4: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			var half: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM0]
			positions.append(point)
			normals.append(normal)
			colors.append(color)
			uv.append(st)
			uv2.append(lm)
			for j: int in 4:
				tangents.append(tan4[4 * i + j])
				custom.append(half[4 * i + j])
		indices.append(remap[i])

	func build() -> ArrayMesh:
		# Shared boundary vertices must stay bit-identical on both sides.
		# Requantizing positions against each new AABB would leave cracks.
		var arrays: Array = [positions, normals, tangents, colors, uv, uv2, custom, null, null, null, null, null, indices]
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RG_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return out
