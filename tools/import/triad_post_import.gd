@tool
extends EditorScenePostImport
## Bake the fixed body bank before export. Store each skinned segment once,
## inside the combined split mesh. Keep rigid pieces for follow-up cuts too.

const LodFaces = preload("res://tools/import/lod_faces.gd")
const Geometry = preload("res://src/ai/triad_geometry.gd")
const SLOT := 2  # Garment.Slot.TOP in data/enemies/bodies


func _post_import(scene: Node) -> Object:
	var base := "w_tp_" + get_source_file().get_file().get_basename()
	var whole: MeshInstance3D = scene.find_child(base, true, false) as MeshInstance3D
	var sources: Dictionary[StringName, Array] = {}
	var split: Array = []
	var gibs: Dictionary = {}
	var ranges: Dictionary[StringName, Vector4i] = {}
	var segments: Array[MeshInstance3D] = []
	var vertex := 0
	var index := 0
	for i: int in Geometry.SEGMENT_ORDER.size() + 1:
		var part: StringName = &"body" if i == 0 else Geometry.SEGMENT_ORDER[i - 1]
		var key := StringName(base + "__" + String(part))
		var node := scene.find_child(key, true, false) as MeshInstance3D
		if not node or not whole or not node.mesh is ArrayMesh:
			push_error("Incomplete triad mesh bank for " + base)
			return scene
		sources[key] = Geometry.source(node.mesh)
		var mesh := node.mesh as ArrayMesh
		var count := mesh.surface_get_array_len(0)
		var size := mesh.surface_get_array_index_len(0)
		ranges[key] = Vector4i(vertex, count, index, size)
		vertex += count
		index += size
		segments.append(node)
		split.append([key, i, SLOT])
		if i > 0:
			# Each limb is a chain. If its end was already cut, any prefix
			# can come off (e.g. upper arm + forearm without the hand).
			var group: Array[StringName] = []
			var specs: Array = []
			for seg: StringName in Geometry.intact_group(part):
				group.append(seg)
				specs.append([StringName(base + "__" + String(seg)), 0, SLOT])
				gibs[",".join(PackedStringArray(group))] = specs.duplicate()
	sources[StringName(base)] = Geometry.source(whole.mesh)
	for key: StringName in sources:
		if sources[key].is_empty():
			push_error("Unusable body surface " + String(key))
			return scene
	var baked: Dictionary = Geometry.bake(sources, [[StringName(base), 0, SLOT]], split, gibs, _packed)
	var intact: ArrayMesh = baked["I"]
	baked.erase("I")
	intact.set_meta(&"cut_meshes", baked)
	intact.set_meta(&"source_ranges", ranges)
	whole.mesh = intact
	for node: MeshInstance3D in segments:
		node.free()
	return scene


## The two extra attributes used for painting wounds take 12 bytes per
## vertex here instead of 28. Only quantize the copy used by the shader.
## The actual positions, skinning, normals, UVs and indices stay unchanged.
static func _packed(src: ImporterMesh) -> ArrayMesh:
	var arrays := src.get_surface_arrays(0)
	var rest: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var normal: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1]
	var half := PackedByteArray()
	var snorm := PackedByteArray()
	half.resize(rest.size() * 2)
	snorm.resize(rest.size())
	for i: int in rest.size():
		half.encode_half(i * 2, rest[i])
	for i: int in normal.size() / 3:
		for k: int in 3:
			snorm.encode_s8(i * 4 + k, roundi(normal[i * 3 + k] * 127.0))
	arrays[Mesh.ARRAY_CUSTOM0] = half
	arrays[Mesh.ARRAY_CUSTOM1] = snorm
	var flags := (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
			| (Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	if arrays[Mesh.ARRAY_BONES] is PackedInt32Array:
		flags |= Geometry.flags_for(arrays) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var preserve := _lenses_and_lights(arrays)
	var lods: Dictionary = {}
	for i: int in src.get_surface_lod_count(0):
		lods[src.get_surface_lod_size(0, i)] = preserve.restore(src.get_surface_lod_indices(0, i))
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, flags)
	return out


## Keep the few distinctive faces the simplifier can lose entirely. The
## second UV square indexes the gear atlas in triad_finish.gdshaderinc.
static func _lenses_and_lights(arrays: Array) -> LodFaces:
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var mask := PackedByteArray()
	mask.resize(uv.size())
	for i: int in uv.size():
		if uv[i].x > 1.0:
			var tile := floori(uv[i].x * 8.0) + 8 * floori(uv[i].y * 8.0) - 40
			if tile == 6 or tile == 7 or tile == 15:  # glass, signal, white
				mask[i] = 1
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	return LodFaces.new(full, mask)
