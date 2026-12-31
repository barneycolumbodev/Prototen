class_name TriadMeshBaker
extends TriadGeometry
## Fixed whole bodies come from the glTF importer ready to draw and cut.
## Only the mix-and-match wardrobe and older imports use this worker.
##
## The fallback worker merges the intact and split bodies and loose pieces
## ahead of a spawn. The main thread reads each source once and collects
## completed results without blocking. See TriadGeometry for the separation
## of body parts during LOD generation.

## Looks whose finished meshes wait to be taken. A man's are released when
## he's removed (EnemyBody); this only guards against leaks (~2 MB each).
const MAX_READY: int = 40

static var _mutex: Mutex = Mutex.new()
## Source mesh name -> [verts, normals, tangents, uvs, bones, weights, indices, aabb, weights per vertex].
static var _src: Dictionary[StringName, Array] = {}
## Main thread only. A new map can reclaim an outstanding bake of the same
## look before the old map's cleanup runs.
static var _jobs: Dictionary[String, int] = {}
static var _retired: Dictionary[String, int] = {}
## Look key -> finished results ("I", "S": ArrayMesh; "G|<group>": [ArrayMesh, centre]).
static var _ready: Dictionary[String, Dictionary] = {}
static var _ready_order: Array[String] = []
## Off in tests that want the old synchronous path.
static var enabled: bool = true


## Starts building `look`'s meshes in the background. `parts`: the body's
## source meshes by node name (triad, part_body, part_head, ...). Main thread.
static func prefetch(look: TriadLook, parts: Dictionary[StringName, Mesh]) -> void:
	if not enabled or look == null:
		return
	if look.whole_body():
		EnemyBody.request_body_textures(look.whole_body().mesh)
		if _imported(look):
			return
	var key: String = look.key()
	_retired.erase(key)
	_reap(key)
	_mutex.lock()
	var known: bool = _ready.has(key)
	_mutex.unlock()
	if known or _jobs.has(key):
		return
	var intact: Array = intact_specs(look)
	var split: Array = split_specs(look, parts)
	if not _read_specs(intact + split, parts):
		return  # something unexpected: the synchronous path still works
	var gibs: Dictionary = {}
	for seg: StringName in EnemyBody.SEGMENT_ORDER:
		var group: Array[StringName] = EnemyBody.intact_group(seg)
		gibs[",".join(PackedStringArray(group))] = gib_specs(look, group, parts)
	# A shallow snapshot shares the packed arrays and keeps new main-thread
	# reads out of the worker's dictionary.
	var id: int = WorkerThreadPool.add_task(_bake.bind(key, _src.duplicate(), intact, split, gibs), false, "triad meshes")
	# The headless renderer can lose mesh handles when a worker creates
	# ArrayMeshes while the main thread loads another outfit. Exercise the
	# same worker bake there, but finish it before loading the next body.
	if DisplayServer.get_name() == "headless":
		WorkerThreadPool.wait_for_task_completion(id)
		return
	_jobs[key] = id


## Only a single whole-body garment has exactly the imported geometry.
## Material variations (dye, insignia) all share those meshes.
static func _imported(look: TriadLook) -> ArrayMesh:
	if look.garments.size() != 1 or not look.whole_body():
		return null
	var garment: Garment = look.garments[0]
	if garment.slot != Garment.Slot.TOP:
		return null
	var mesh := EnemyBody.wardrobe_mesh(StringName("w_" + String(garment.mesh))) as ArrayMesh
	return mesh if mesh and mesh.has_meta(&"cut_meshes") else null


## The vertices of everything `look` is built from, read once and kept (the
## pieces are the same meshes the flying limbs use). Main thread.
static func read_sources(look: TriadLook, parts: Dictionary[StringName, Mesh]) -> bool:
	return _imported(look) != null or _read_specs(intact_specs(look) + split_specs(look, parts), parts)


static func _read_specs(specs: Array, parts: Dictionary[StringName, Mesh]) -> bool:
	for spec: Array in specs:
		var nm: StringName = spec[0]
		if not _src.has(nm):
			var m: Mesh = parts[nm] if parts.has(nm) else EnemyBody.wardrobe_mesh(nm)
			if m == null or not _read_source(nm, m):
				return false
	return true


## Is `look`'s background build finished (or never started)? Main thread.
static func is_settled(look: TriadLook) -> bool:
	var id: int = _jobs.get(look.key(), -1)
	return id < 0 or WorkerThreadPool.is_task_completed(id)


## A finished mesh for `look`, or null if it isn't ready (never blocks).
## `what`: "I" intact, "S" split, or "G|<segments>" a flying piece; for a
## piece `centre` gets where its middle was in the rest pose. Main thread.
static func take(look: TriadLook, what: String, centre: Array[Vector3] = []) -> ArrayMesh:
	var whole := _imported(look)
	if whole:
		var mesh := whole
		if what != "I":
			var pieces: Dictionary = whole.get_meta(&"cut_meshes")
			mesh = _unpack(pieces.get(what), centre)
		if mesh and RenderingServer.get_current_rendering_method() == "gl_compatibility":
			return _for_gl(mesh)
		return mesh
	var key: String = look.key()
	_retired.erase(key)
	_reap(key)
	_mutex.lock()
	var res: Dictionary = _ready.get(key, {})
	var item: Variant = res.get(what)
	# Whole bodies come from a small fixed bank. The 24-entry cache of
	# loose pieces can turn over during one wave. Keep these results here
	# until the map changes so a repeat cut never has to merge on impact.
	if item != null and (item is ArrayMesh or look.whole_body() == null):
		res.erase(what)
	_mutex.unlock()
	return _unpack(item, centre)


## Godot 4.7 GLES reads the RGBA_HALF attribute as a constant segment 1
## (head) across the whole mesh. A head cut then hides the entire man and
## even the loose piece. Expand just this attribute on the GL path. The
## Mobile renderer keeps the compact import and never reads the mesh back.
static func _for_gl(mesh: ArrayMesh) -> ArrayMesh:
	var fmt := mesh.surface_get_format(0)
	const MASK := Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if (fmt & MASK) != (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT):
		return mesh
	if mesh.has_meta(&"gl_mesh"):
		return mesh.get_meta(&"gl_mesh")
	var arrays := mesh.surface_get_arrays(0)
	var half: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM0]
	# Use native buffer conversions once per mesh, outside the pose loop.
	var rest := Image.create_from_data(half.size() / 8, 1, false, Image.FORMAT_RGBAH, half)
	rest.convert(Image.FORMAT_RGBAF)
	arrays[Mesh.ARRAY_CUSTOM0] = rest.get_data().to_float32_array()
	# Imported bodies have 16-bit LOD indices. Pad each with a zero
	# high word (integer channels, no normalization) for Godot’s int32s.
	var surface := RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
	var lods := {}
	for lod: Dictionary in surface.get("lods", []):
		var data: PackedByteArray = lod["index_data"]
		var indices := Image.create_from_data(data.size() / 2, 1, false, Image.FORMAT_R16I, data)
		indices.convert(Image.FORMAT_RG16I)
		lods[lod["edge_length"]] = indices.get_data().to_int32_array()
	var out := ArrayMesh.new()
	var flags := (fmt & ~MASK) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, flags)
	mesh.set_meta(&"gl_mesh", out)
	return out


static func _unpack(item: Variant, centre: Array[Vector3]) -> ArrayMesh:
	if item == null:
		return null
	if item is ArrayMesh:
		return item
	var g: Array = item
	var c: Vector3 = g[1]
	centre.append(c)
	return g[0]


## Drops what's left of `look`'s meshes (the man is gone). Main thread.
static func release(look: TriadLook) -> void:
	if look == null:
		return
	var key: String = look.key()
	_retire(key)
	_drop(key)


static func _drop(key: String) -> void:
	_mutex.lock()
	_ready.erase(key)
	_ready_order.erase(key)
	_mutex.unlock()


## Drops unconsumed baked meshes between maps without disturbing running jobs. Main thread.
static func clear_ready() -> void:
	for key: String in _jobs.keys():
		_retire(key)
	_mutex.lock()
	_ready.clear()
	_ready_order.clear()
	_mutex.unlock()


## A worker may publish after the cache was cleared. Collect its task and
## release those meshes too, unless another spawn has claimed the look.
static func _retire(key: String) -> void:
	if not _jobs.has(key) or _retired.has(key):
		return
	var id: int = _jobs[key]
	_retired[key] = id
	while _retired.get(key, -1) == id:
		if WorkerThreadPool.is_task_completed(id):
			_finish(key)
			return
		await (Engine.get_main_loop() as SceneTree).process_frame


## Waits for every build in flight (tests, and before quitting).
static func finish_all() -> void:
	for key: String in _jobs.keys():
		_finish(key)


static func _reap(key: String) -> void:
	if _jobs.has(key) and WorkerThreadPool.is_task_completed(_jobs[key]):
		_finish(key)


static func _finish(key: String) -> void:
	WorkerThreadPool.wait_for_task_completion(_jobs[key])
	_jobs.erase(key)
	if _retired.erase(key):
		_drop(key)


# ------------------------------------------------------------------ specs ([name, segment, slot])

static func intact_specs(look: TriadLook) -> Array:
	var out: Array = [] if look.whole_body() else [[&"triad", 0, 0]]
	for g: Garment in look.garments:
		var name: StringName = StringName("w_" + String(g.mesh))
		if EnemyBody.wardrobe_mesh(name) != null:
			out.append([name, 0, int(g.slot)])
	return out


static func split_specs(look: TriadLook, parts: Dictionary[StringName, Mesh]) -> Array:
	var out: Array = []
	for i: int in EnemyBody.SEGMENT_ORDER.size() + 1:
		var part: String = "body" if i == 0 else String(EnemyBody.SEGMENT_ORDER[i - 1])
		var pn: StringName = StringName("part_" + part)
		if parts.has(pn) and look.whole_body() == null:
			out.append([pn, i, 0])
		for g: Garment in look.garments:
			var name: StringName = StringName("w_%s__%s" % [g.mesh, part])
			if EnemyBody.wardrobe_mesh(name) != null:
				out.append([name, i, int(g.slot)])
	return out


static func gib_specs(look: TriadLook, group: Array[StringName], parts: Dictionary[StringName, Mesh]) -> Array:
	var out: Array = []
	for seg: StringName in group:
		var pn: StringName = EnemyBody.SEGMENTS[seg][0]
		if parts.has(pn) and look.whole_body() == null:
			out.append([pn, 0, 0])  # segment 0: never masked, it's the flying piece
		for g: Garment in look.garments:
			var name: StringName = StringName("w_%s__%s" % [g.mesh, seg])
			if EnemyBody.wardrobe_mesh(name) != null:
				out.append([name, 0, int(g.slot)])
	return out


# ------------------------------------------------------------------ sources (main thread)

## Reads `mesh`'s vertex arrays once (a GPU readback on some drivers, so
## never from a worker thread).
static func _read_source(name: StringName, mesh: Mesh) -> bool:
	var entry: Array = source(mesh)
	if entry.is_empty():
		return false
	_src[name] = entry
	return true


static func concat(specs: Array, shift: Vector3, skinned: bool = true) -> Array:
	return merge(_src, specs, shift, skinned)


# ------------------------------------------------------------------ worker

static func _bake(key: String, sources: Dictionary[StringName, Array], intact: Array, split: Array, gibs: Dictionary) -> void:
	var res: Dictionary = bake(sources, intact, split, gibs)
	_mutex.lock()
	_ready[key] = res
	_ready_order.append(key)
	while _ready_order.size() > MAX_READY:
		_ready.erase(_ready_order.pop_front())
	_mutex.unlock()
