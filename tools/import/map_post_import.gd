@tool
extends EditorScenePostImport
## Post-import for the map glTFs (assets/levels/<map>, optimization overhaul
## W-10). The importer stores TEXCOORD_2 (the world shader's data: emission
## strength and the outdoor flag) as CUSTOM0 in two 32-bit floats a vertex;
## half floats hold both exactly enough (a 0/1 flag and a strength of a few
## units), so every surface is rebuilt with CUSTOM0 as RG_HALF. Chinatown
## also drops collapsed faces and keeps the lit faces in every LOD. Shadow
## meshes are switched off in the .import file: nothing casts shadows here.


const LodFaces = preload("res://tools/import/lod_faces.gd")


func _post_import(scene: Node) -> Object:
	return prepare_map(scene)


static func prepare_map(scene: Node, chinatown := false) -> Node:
	var done: int = 0
	for n: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		var src: ArrayMesh = mi.mesh as ArrayMesh
		if src == null:
			continue
		var out: ArrayMesh = slim(src, chinatown and mi.name.ends_with("_main"))
		if out:
			mi.mesh = out
			done += 1
	print("map_post_import: CUSTOM0 to half floats on %d meshes" % done)
	return scene


## A copy of `src` with CUSTOM0 as RG_HALF, or null if it has no RG_FLOAT CUSTOM0.
static func slim(src: ArrayMesh, street := false) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	out.resource_name = src.resource_name
	for s: int in src.get_surface_count():
		var fmt: int = src.surface_get_format(s)
		var custom: int = (fmt >> Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
		if not (fmt & Mesh.ARRAY_FORMAT_CUSTOM0) or custom != Mesh.ARRAY_CUSTOM_RG_FLOAT:
			return null
		var arrays: Array = src.surface_get_arrays(s)
		var data: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		var half: PackedByteArray = PackedByteArray()
		half.resize(data.size() * 2)
		for i: int in data.size():
			half.encode_half(i * 2, data[i])
		arrays[Mesh.ARRAY_CUSTOM0] = half
		var lights: LodFaces
		if street:
			arrays[Mesh.ARRAY_INDEX] = _street_faces(arrays)
			lights = _street_lights(arrays, data)
		var lods: Dictionary = {}
		var surf: Dictionary = RenderingServer.mesh_get_surface(src.get_rid(), s)
		var vcount: int = surf.get("vertex_count", 0)
		var lod_list: Array = surf.get("lods", [])
		for lod: Variant in lod_list:
			var ld: Dictionary = lod
			var bytes: PackedByteArray = ld.get("index_data", PackedByteArray())
			var idx: PackedInt32Array = PackedInt32Array()
			if vcount <= 65535:
				idx.resize(bytes.size() / 2)
				for k: int in idx.size():
					idx[k] = bytes.decode_u16(k * 2)
			else:
				idx = bytes.to_int32_array()
			var edge: float = ld.get("edge_length", 0.0)
			if lights:
				idx = lights.restore(idx)
			lods[edge] = idx
		var keep: int = fmt & (Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | Mesh.ARRAY_FLAG_USE_2D_VERTICES | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		var flags: int = keep | (Mesh.ARRAY_CUSTOM_RG_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.add_surface_from_arrays(src.surface_get_primitive_type(s), arrays, [], lods, flags)
		out.surface_set_material(s, src.surface_get_material(s))
		out.surface_set_name(s, src.surface_get_name(s))
	return out


## Simplifying an entire block can erase a lantern and leave its halo floating.
## Keep the signs and bulbs intact. Give the lantern shells their own LOD.
static func _street_lights(arrays: Array, data: PackedFloat32Array) -> LodFaces:
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var lit := PackedByteArray()
	lit.resize(data.size() / 2)
	var paper := PackedInt32Array()
	var fixed := PackedInt32Array()
	for i: int in range(0, full.size(), 3):
		var emission := data[full[i] * 2]
		if emission <= 0.0:
			continue
		# Lantern paper has emission 2.6 in raw_assets/levels/chinatown/props.py.
		var faces := paper if is_equal_approx(emission, 2.6) else fixed
		for j: int in 3:
			lit[full[i + j]] = 1
			faces.append(full[i + j])
	if not paper.is_empty():
		fixed.append_array(_distant_paper(arrays, paper))
	return LodFaces.new(fixed, lit)


## Optimize for shape. Following the small changes in normal along the ribs
## instead can pinch the middle of a shell. Only use the generated indices,
## so the shader still gets the original normals, UVs and baked lighting.
static func _distant_paper(arrays: Array, paper: PackedInt32Array) -> PackedInt32Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var work := []
	work.resize(Mesh.ARRAY_MAX)
	work[Mesh.ARRAY_VERTEX] = vertices
	work[Mesh.ARRAY_NORMAL] = normals
	work[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
	work[Mesh.ARRAY_INDEX] = paper
	var gen := ImporterMesh.new()
	gen.add_surface(Mesh.PRIMITIVE_TRIANGLES, work)
	gen.generate_lods(25.0, 60.0, [])
	if gen.get_surface_lod_count(0) > 0:
		var reduced := gen.get_surface_lod_indices(0, 0)
		if reduced.size() * 2 >= paper.size():
			return reduced
	return paper


## The street export contains triangles with two coincident corners.
## The LOD generator skips them, but the full mesh still submits them.
## Keep even very small triangles when all three positions are distinct.
static func _street_faces(arrays: Array) -> PackedInt32Array:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	for i: int in range(0, indices.size(), 3):
		var a := positions[indices[i]]
		var b := positions[indices[i + 1]]
		var c := positions[indices[i + 2]]
		if a == b or b == c or c == a:
			continue
		out.append(indices[i])
		out.append(indices[i + 1])
		out.append(indices[i + 2])
	# A non-indexed surface would draw consecutive triples of vertices.
	return out if not out.is_empty() else indices
