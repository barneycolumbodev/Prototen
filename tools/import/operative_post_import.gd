@tool
extends EditorScenePostImport
## Keep the exact GS-2 skin, UVs and binds for looking down. The weapon rigs
## already supply the arms, so strip those triangles and the neck at import,
## never by reading a GPU mesh back during gameplay. The full mesh and its
## generated distance LODs remain intact for external views and the menus.


func _post_import(scene: Node) -> Object:
	var suit: MeshInstance3D = scene.find_child("operative", true, false) as MeshInstance3D
	if not suit or not suit.skin or not suit.mesh:
		push_error("Expected the skinned operative mesh.")
		return scene
	var keep: PackedByteArray = PackedByteArray()
	for i: int in suit.skin.get_bind_count():
		var bone: String = String(suit.skin.get_bind_name(i)).get_slice(".", 0)
		keep.append(int(bone in ["root", "hips", "spine", "chest", "thigh", "shin", "foot"]))
	var mesh: ArrayMesh = ArrayMesh.new()
	for s: int in suit.mesh.get_surface_count():
		var arrays: Array = suit.mesh.surface_get_arrays(s)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var src: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var used: PackedByteArray = PackedByteArray()
		for v: int in range(0, bones.size(), 4):
			var weight: float = 0.0
			for j: int in 4:
				if keep[bones[v + j]]:
					weight += weights[v + j]
			used.append(int(weight > 0.5))
		var dst: PackedInt32Array = PackedInt32Array()
		for t: int in range(0, src.size(), 3):
			if used[src[t]] and used[src[t + 1]] and used[src[t + 2]]:
				dst.append(src[t])
				dst.append(src[t + 1])
				dst.append(src[t + 2])
		arrays[Mesh.ARRAY_INDEX] = dst
		var cropped: ArrayMesh = ArrayMesh.new()
		cropped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		# Drop unused vertices as well. Keep normals, tangents and skin weights.
		var tool: SurfaceTool = SurfaceTool.new()
		tool.create_from(cropped, 0)
		tool.deindex()
		tool.index()
		tool.set_material(suit.mesh.surface_get_material(s))
		tool.commit(mesh)
	suit.set_meta(&"first_person_mesh", mesh)
	return scene
