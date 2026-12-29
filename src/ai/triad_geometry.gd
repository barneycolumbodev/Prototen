@tool
class_name TriadGeometry
extends RefCounted
## Stateless geometry builder shared by the importer and the wardrobe worker.
## Keep free of gameplay dependencies so it also runs on a clean import.

## How far apart segments are pushed while the LODs are generated (m).
const SEPARATE: float = 50.0
const FLAGS_CUSTOM: int = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)

## Severable segments: name -> [mesh node, bone the gib follows, parent
## segment (&"" = the body), cut: bone and child bone it lies between and
## how far along, zones it takes, ragdoll bones it takes]. The cut positions
## match raw_assets/characters/triad/build.py cut_specs().
const SEGMENTS: Dictionary[StringName, Array] = {
	&"head": [&"part_head", &"head", &"", &"neck", &"head", 0.57, [&"head", &"neck"], [&"head"]],
	&"upper_arm_L": [&"part_upper_arm_L", &"upper_arm.L", &"", &"upper_arm.L", &"forearm.L", 0.6, [&"l_forearm", &"l_hand"], [&"forearm.L"]],
	&"forearm_L": [&"part_forearm_L", &"forearm.L", &"upper_arm_L", &"forearm.L", &"hand.L", 0.35, [&"l_forearm", &"l_hand"], [&"forearm.L"]],
	&"hand_L": [&"part_hand_L", &"hand.L", &"forearm_L", &"hand.L", &"fingers.L", -0.13, [&"l_hand"], []],
	&"upper_arm_R": [&"part_upper_arm_R", &"upper_arm.R", &"", &"upper_arm.R", &"forearm.R", 0.6, [&"r_forearm", &"r_hand"], [&"forearm.R"]],
	&"forearm_R": [&"part_forearm_R", &"forearm.R", &"upper_arm_R", &"forearm.R", &"hand.R", 0.35, [&"r_forearm", &"r_hand"], [&"forearm.R"]],
	&"hand_R": [&"part_hand_R", &"hand.R", &"forearm_R", &"hand.R", &"fingers.R", -0.13, [&"r_hand"], []],
	&"thigh_L": [&"part_thigh_L", &"thigh.L", &"", &"thigh.L", &"shin.L", 0.65, [&"l_shin", &"l_foot"], [&"shin.L"]],
	&"shin_L": [&"part_shin_L", &"shin.L", &"thigh_L", &"shin.L", &"foot.L", 0.3, [&"l_shin", &"l_foot"], [&"shin.L"]],
	&"thigh_R": [&"part_thigh_R", &"thigh.R", &"", &"thigh.R", &"shin.R", 0.65, [&"r_shin", &"r_foot"], [&"shin.R"]],
	&"shin_R": [&"part_shin_R", &"shin.R", &"thigh_R", &"shin.R", &"foot.R", 0.3, [&"r_shin", &"r_foot"], [&"shin.R"]],
}
## Bit order of the segments in the merged mesh (CUSTOM0.w = index + 1).
const SEGMENT_ORDER: Array[StringName] = [&"head", &"upper_arm_L", &"forearm_L", &"hand_L", &"upper_arm_R", &"forearm_R",
		&"hand_R", &"thigh_L", &"shin_L", &"thigh_R", &"shin_R"]


static func intact_group(segment: StringName) -> Array[StringName]:
	var out: Array[StringName] = [segment]
	var i: int = 0
	while i < out.size():
		for seg: StringName in SEGMENT_ORDER:
			var sp: Array = SEGMENTS[seg]
			if sp[2] == out[i]:
				out.append(seg)
		i += 1
	return out


## Reads `mesh`'s vertex arrays once (a GPU readback on some drivers, so
## never from a worker thread).
static func source(mesh: Mesh) -> Array:
	if mesh.get_surface_count() < 1:
		return []
	var a: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if not (a[Mesh.ARRAY_NORMAL] is PackedVector3Array and a[Mesh.ARRAY_TANGENT] is PackedFloat32Array
			and a[Mesh.ARRAY_TEX_UV] is PackedVector2Array and a[Mesh.ARRAY_BONES] is PackedInt32Array
			and a[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array and a[Mesh.ARRAY_INDEX] is PackedInt32Array):
		return []
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var per: int = bones.size() / maxi(verts.size(), 1)
	if per != 4 and per != 8:
		return []
	return [verts, a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_TANGENT], a[Mesh.ARRAY_TEX_UV], bones,
			a[Mesh.ARRAY_WEIGHTS], a[Mesh.ARRAY_INDEX], mesh.get_aabb(), per]


## Only the custom wardrobe and asset checks request an individual skinned
## source. Extract it on demand, leaving the complete bank off this path.
## with_lods keeps the split mesh's original vertex and base index order.
static func source_piece(whole: ArrayMesh, key: StringName) -> ArrayMesh:
	var ranges: Dictionary = whole.get_meta(&"source_ranges", {})
	if not ranges.has(key):
		return null
	var span: Vector4i = ranges[key]
	var baked: Dictionary = whole.get_meta(&"cut_meshes")
	var split: ArrayMesh = baked["S"]
	var data := source(split)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var start := span.x
	var end := span.x + span.y
	var verts: PackedVector3Array = data[0]
	var normals: PackedVector3Array = data[1]
	var tangents: PackedFloat32Array = data[2]
	var uvs: PackedVector2Array = data[3]
	var bones: PackedInt32Array = data[4]
	var weights: PackedFloat32Array = data[5]
	var tris: PackedInt32Array = data[6]
	var per: int = data[8]
	arrays[Mesh.ARRAY_VERTEX] = verts.slice(start, end)
	arrays[Mesh.ARRAY_NORMAL] = normals.slice(start, end)
	arrays[Mesh.ARRAY_TANGENT] = tangents.slice(start * 4, end * 4)
	arrays[Mesh.ARRAY_TEX_UV] = uvs.slice(start, end)
	arrays[Mesh.ARRAY_BONES] = bones.slice(start * per, end * per)
	arrays[Mesh.ARRAY_WEIGHTS] = weights.slice(start * per, end * per)
	var indices: PackedInt32Array = tris.slice(span.z, span.z + span.w)
	for i: int in indices.size():
		indices[i] -= start
	arrays[Mesh.ARRAY_INDEX] = indices
	var piece := ArrayMesh.new()
	piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	return piece


## Both callers use the same positions, separation and LOD errors. Only a
## custom outfit needs to do this work on the phone.
static func bake(sources: Dictionary[StringName, Array], intact: Array, split: Array, gibs: Dictionary, pack := Callable()) -> Dictionary:
	var res: Dictionary = {}
	var whole_im: ImporterMesh
	var a_i: Array = merge(sources, intact, Vector3.ZERO)
	if not a_i.is_empty():
		whole_im = with_lods(a_i, false)
		res["I"] = pack.call(whole_im) if pack.is_valid() else whole_im.get_mesh()
	var a_s: Array = merge(sources, split, Vector3.ZERO)
	if not a_s.is_empty():
		var cut := with_lods(a_s, true, whole_im)
		res["S"] = pack.call(cut) if pack.is_valid() else cut.get_mesh()
	for gk: String in gibs:
		var specs: Array = gibs[gk]
		if specs.is_empty():
			continue
		var whole: AABB = AABB()
		var first: bool = true
		for spec: Array in specs:
			var sname: StringName = spec[0]
			var entry: Array = sources[sname]
			var box: AABB = entry[7]
			whole = box if first else whole.merge(box)
			first = false
		var centre: Vector3 = whole.get_center()
		# Loose pieces ride a single RigidBody3D, with no skeleton. Keep
		# both rest-space attributes but omit the unused skinning stream.
		var a_g: Array = merge(sources, specs, -centre, false)
		if not a_g.is_empty():
			var piece: ArrayMesh
			if pack.is_valid():
				var rigid := ImporterMesh.new()
				rigid.add_surface(Mesh.PRIMITIVE_TRIANGLES, a_g, [], {}, null, "", FLAGS_CUSTOM)
				rigid.generate_lods(25.0, 60.0, [])
				piece = pack.call(rigid)
			else:
				piece = ArrayMesh.new()
				piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a_g, [], {}, FLAGS_CUSTOM)
			res["G|" + gk] = [piece, centre]
	return res


static func flags_for(arrays: Array) -> int:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	return FLAGS_CUSTOM | (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bones.size() == verts.size() * 8 else 0)


## Concatenates sources into one surface, with CUSTOM0 = rest position and
## segment + 16 × slot, CUSTOM1 = rest normal (as EnemyBody.prepared does).
## `shift` moves the vertices, not their rest positions. Empty on a mismatch.
static func merge(sources: Dictionary[StringName, Array], specs: Array, shift: Vector3, skinned: bool = true) -> Array:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var tangents: PackedFloat32Array = PackedFloat32Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var bones: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	var rest: PackedVector4Array = PackedVector4Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var per: int = 0
	for spec: Array in specs:
		var spec_name: StringName = spec[0]
		var s: Array = sources.get(spec_name, [])
		if s.is_empty():
			return []
		var sp: int = s[8]
		if per == 0:
			per = sp
		elif sp != per:
			return []
		var seg_i: int = spec[1]
		var slot_i: int = spec[2]
		var code: float = float(seg_i + 16 * slot_i)
		var sv: PackedVector3Array = s[0]
		var sn: PackedVector3Array = s[1]
		var st: PackedFloat32Array = s[2]
		var su: PackedVector2Array = s[3]
		var si: PackedInt32Array = s[6]
		var base: int = verts.size()
		verts.append_array(sv)
		normals.append_array(sn)
		tangents.append_array(st)
		uvs.append_array(su)
		if skinned:
			var sb: PackedInt32Array = s[4]
			var sw: PackedFloat32Array = s[5]
			bones.append_array(sb)
			weights.append_array(sw)
		append_rest(rest, sv, code)
		var i0: int = indices.size()
		indices.append_array(si)
		if base > 0:
			for i: int in si.size():
				indices[i0 + i] += base
	if verts.is_empty():
		return []
	if shift != Vector3.ZERO:
		verts = Transform3D(Basis.IDENTITY, shift) * verts
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TANGENT] = tangents
	out[Mesh.ARRAY_TEX_UV] = uvs
	if skinned:
		out[Mesh.ARRAY_BONES] = bones
		out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_CUSTOM0] = rest.to_byte_array().to_float32_array()
	out[Mesh.ARRAY_CUSTOM1] = normals.to_byte_array().to_float32_array()
	out[Mesh.ARRAY_INDEX] = indices
	return out


## The standard Godot builds store packed vectors as consecutive 32-bit
## components. Write a single vector per vertex, then copy both buffers
## directly into the shader's RGBA / RGB float attributes.
static func append_rest(rest: PackedVector4Array, vertices: PackedVector3Array, code: float) -> void:
	var start: int = rest.size()
	rest.resize(start + vertices.size())
	for i: int in vertices.size():
		var v: Vector3 = vertices[i]
		rest[start + i] = Vector4(v.x, v.y, v.z, code)


## An ImporterMesh of `arrays` with index LODs. `separate`: generate them
## with each segment (CUSTOM0.w % 16) moved SEPARATE m apart, so no LOD
## triangle joins two pieces; the vertices themselves are left as they are.
static func with_lods(arrays: Array, separate: bool, reference: ImporterMesh = null) -> ImporterMesh:
	var flags: int = flags_for(arrays)
	var work: Array = arrays
	if separate:
		work = arrays.duplicate()
		var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var verts: PackedVector3Array = src_v.duplicate()
		var c0: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		for i: int in verts.size():
			var seg: int = int(c0[i * 4 + 3] + 0.5) % 16
			verts[i].x += SEPARATE * seg
		work[Mesh.ARRAY_VERTEX] = verts
	var gen: ImporterMesh = ImporterMesh.new()
	gen.add_surface(Mesh.PRIMITIVE_TRIANGLES, work, [], {}, null, "", flags)
	gen.generate_lods(25.0, 60.0, [])
	if not separate:
		return gen
	var gen_arrays: Array = gen.get_surface_arrays(0)
	var gen_verts: PackedVector3Array = gen_arrays[Mesh.ARRAY_VERTEX]
	var src_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out: ImporterMesh = ImporterMesh.new()
	var lods: Dictionary = {}
	if gen_verts.size() == src_verts.size():
		var all_idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var full: float = all_idx.size() / 3.0
		for li: int in gen.get_surface_lod_count(0):
			var idx: PackedInt32Array = gen.get_surface_lod_indices(0, li)
			# Sizes measured on the spread-out mesh come out inflated (its
			# extent is hundreds of metres): take the intact man's error at
			# the same share of triangles instead. Without one, keep them
			# (too cautious, never too coarse).
			var size: float = gen.get_surface_lod_size(0, li)
			if reference:
				size = _error_at(reference, idx.size() / 3.0 / full)
				if size < 0.0:
					continue
			lods[size] = idx
	out.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, null, "", flags)
	return out


## The reference mesh's LOD error at `ratio` of its triangles (log-linear
## between its LODs; 0 at full detail). -1 below its coarsest LOD.
static func _error_at(ref: ImporterMesh, ratio: float) -> float:
	var ref_arrays: Array = ref.get_surface_arrays(0)
	var ref_idx: PackedInt32Array = ref_arrays[Mesh.ARRAY_INDEX]
	var full: float = ref_idx.size() / 3.0
	var prev_r: float = 1.0
	var prev_e: float = 0.0
	for li: int in ref.get_surface_lod_count(0):
		var r: float = ref.get_surface_lod_indices(0, li).size() / 3.0 / full
		var e: float = ref.get_surface_lod_size(0, li)
		if ratio >= r:
			var t: float = clampf(log(prev_r / ratio) / maxf(log(prev_r / r), 1e-4), 0.0, 1.0)
			return lerpf(prev_e, e, t)
		prev_r = r
		prev_e = e
	return -1.0
