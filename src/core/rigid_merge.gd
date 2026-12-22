class_name RigidMerge
extends Node
## Draws a model built from many rigid pieces (the augment arms, the drone,
## the knife: glTFs whose fingers, coils and fan leaves are separate nodes
## moved by a clip or by code) as one skinned mesh per material, so it costs
## one draw call per material instead of one per piece per material
## (optimization overhaul C-07: the GX-4 was 107 draws, the fan shield 102).
##
## Every piece becomes a bone with weight 1 on its own vertices, so each
## moving piece stays separate. The original nodes stay where they were, with
## an empty mesh: the clip, the code that moves or hides them (coils, LEDs)
## and find_child() lookups work as before. Each frame the bones copy the
## pieces' transforms relative to the model; a hidden piece's bone is scaled
## to nothing. Runs after the parts' own _process (process_priority), and
## also while the game is paused, so a frozen capture shows the last pose.
##
## Done once when the model is built, not in the export, so the Blender
## generators and the code that drives the models stay as they are.

const PRIORITY: int = 100
const EQUIPMENT := preload("res://src/body/equipment_finish.gd")

static var _empty: ArrayMesh = ArrayMesh.new()
## Loadout rebuilds often instantiate the same arm before its predecessor
## leaves the camera. A weak reference keeps no unused meshes or rigs alive.
static var _recent: Dictionary[String, WeakRef] = {}
var _sources: Array = []

var model: Node3D
var skeleton: Skeleton3D
var merged: MeshInstance3D
## Every Node3D from the model down to the pieces, parents before children.
var _chain: Array[Node3D] = []
var _parent: PackedInt32Array = PackedInt32Array()
## Per bone: index into _chain of the piece it follows.
var _bone_node: PackedInt32Array = PackedInt32Array()
var _rel: Array[Transform3D] = []
var _vis: Array[bool] = []
var _prev_rel: Array[Transform3D] = []
var _prev_vis: Array[bool] = []
var _synced: bool = false


## Merges the rigid pieces of `root`. Returns null (and leaves the model as
## it was) when there is nothing worth merging.
static func apply(root: Node3D) -> RigidMerge:
	var pieces: Array[MeshInstance3D] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if _mergeable(mi):
			pieces.append(mi)
	if pieces.size() < 2:
		return null
	var rm: RigidMerge = RigidMerge.new()
	rm.name = "RigidMerge"
	rm.model = root
	rm.process_priority = PRIORITY
	rm.process_mode = Node.PROCESS_MODE_ALWAYS
	rm._build(pieces)
	root.add_child(rm)
	return rm


static func _mergeable(mi: MeshInstance3D) -> bool:
	var mesh: ArrayMesh = mi.mesh as ArrayMesh
	if mesh == null or mesh == _empty or mi.skin != null or mi.material_override != null:
		return false
	if mesh.get_blend_shape_count() > 0:
		return false
	for i: int in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		if mi.get_surface_override_material(i) != null:
			return false
		var fmt: int = mesh.surface_get_format(i)
		if fmt & (Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1 | Mesh.ARRAY_FORMAT_CUSTOM2 | Mesh.ARRAY_FORMAT_CUSTOM3):
			return false
	return true


func _build(pieces: Array[MeshInstance3D]) -> void:
	# The chain of transforms from the model to each piece.
	var index: Dictionary[Node3D, int] = {}
	for mi: MeshInstance3D in pieces:
		var path: Array[Node3D] = []
		var n: Node = mi
		while n != model and n != null:
			if n is Node3D:
				path.push_front(n as Node3D)
			n = n.get_parent()
		var parent_i: int = -1
		for p: Node3D in path:
			if not index.has(p):
				index[p] = _chain.size()
				_chain.append(p)
				_parent.append(parent_i)
			parent_i = index[p]
	_rel.resize(_chain.size())
	_vis.resize(_chain.size())
	_walk()

	skeleton = Skeleton3D.new()
	skeleton.name = "MergedSkeleton"
	model.add_child(skeleton)
	var skin: Skin = Skin.new()
	for mi: MeshInstance3D in pieces:
		var ci: int = index[mi]
		var rest: Transform3D = _rel[ci]
		var bone: int = skeleton.add_bone("%d_%s" % [skeleton.get_bone_count(), mi.name])
		skeleton.set_bone_rest(bone, rest)
		skin.add_bind(bone, rest.affine_inverse())
		_bone_node.append(ci)
	_prev_rel.resize(_bone_node.size())
	_prev_vis.resize(_bone_node.size())
	merged = MeshInstance3D.new()
	merged.name = "MergedMesh"
	merged.mesh = _geometry(pieces)
	for mi: MeshInstance3D in pieces:
		mi.mesh = _empty
	merged.skin = skin
	merged.layers = pieces[0].layers
	merged.cast_shadow = pieces[0].cast_shadow
	skeleton.add_child(merged)
	merged.skeleton = NodePath("..")
	sync()


## Only the geometry is shared. The new rig owns its skeleton, skin and all
## material overrides, including the player's suit colours and charge LEDs.
func _geometry(pieces: Array[MeshInstance3D]) -> ArrayMesh:
	var path: String = model.scene_file_path
	if path.ends_with(".gltf") or path.ends_with(".glb"):
		for bone: int in pieces.size():
			# Lazily loaded scenes can get fresh resource IDs on each equip.
			# Match imported subresources by path and order, runtime pieces
			# by identity, and require the exact same bind transforms.
			var mesh: Mesh = pieces[bone].mesh
			_sources.append(mesh.get_instance_id() if mesh.resource_path.is_empty() else mesh.resource_path)
			_sources.append(_rel[_bone_node[bone]])
		var last: WeakRef = _recent.get(path)
		_recent[path] = weakref(self)
		var prior: RigidMerge = last.get_ref() if last else null
		if prior and is_instance_valid(prior.merged) and _sources == prior._sources:
			return prior.merged.mesh as ArrayMesh

	var groups: Dictionary[Material, Surface] = {}
	var order: Array[Material] = []
	var null_key: Material = StandardMaterial3D.new()  # stands in for "no material"
	for bone: int in pieces.size():
		var mi: MeshInstance3D = pieces[bone]
		var rest: Transform3D = _rel[_bone_node[bone]]
		var mesh: ArrayMesh = mi.mesh as ArrayMesh
		for s: int in mesh.get_surface_count():
			var mat: Material = mesh.surface_get_material(s)
			var key: Material = mat if mat else null_key
			if not groups.has(key):
				var group := Surface.new()
				group.project_finish = EQUIPMENT.is_hardware(mat as BaseMaterial3D)
				groups[key] = group
				order.append(key)
			groups[key].append(mesh.surface_get_arrays(s), mesh.surface_get_format(s), rest, bone)
	var out: ArrayMesh = ArrayMesh.new()
	for key: Material in order:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, groups[key].finish())
		var surf: int = out.get_surface_count() - 1
		if key != null_key:
			out.surface_set_material(surf, key)
			out.surface_set_name(surf, key.resource_name)
	return out


## Own the packed arrays for the entire build. Fetching them from a Dictionary
## each piece used to copy the entire accumulated surface on first write.
class Surface:
	var project_finish: bool = false
	var vertices: PackedVector3Array
	var normals: PackedVector3Array
	var tangents: PackedFloat32Array
	var colors: PackedColorArray
	var uv: PackedVector2Array
	var uv2: PackedVector2Array
	var bones: PackedInt32Array
	var weights: PackedFloat32Array
	var indices: PackedInt32Array

	func append(a: Array, fmt: int, rest: Transform3D, bone: int) -> void:
		var src: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var base: int = vertices.size()
		var end: int = base + src.size()
		vertices.append_array(rest * src)
		if fmt & Mesh.ARRAY_FORMAT_NORMAL:
			var nb: Basis = rest.basis.inverse().transposed()
			var src_n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for n: Vector3 in src_n:
				normals.append((nb * n).normalized())
		else:
			for i: int in src.size():
				normals.append(Vector3.UP)
		# Four slots per vertex, only the first carries weight. resize()
		# initializes the unused slots to zero without allocating temporary
		# four-element arrays for every vertex.
		bones.resize(end * 4)
		weights.resize(end * 4)
		for i: int in range(base * 4, end * 4, 4):
			bones[i] = bone
			weights[i] = 1.0

		# Backfill an optional attribute if a later piece introduces it.
		if fmt & Mesh.ARRAY_FORMAT_COLOR:
			if colors.is_empty() and base:
				colors.resize(base)
				colors.fill(Color.WHITE)
			var src_c: PackedColorArray = a[Mesh.ARRAY_COLOR]
			colors.append_array(src_c)
		elif not colors.is_empty():
			for i: int in src.size():
				colors.append(Color.WHITE)
		if project_finish:
			# Unbaked metal and weave can have absent, constant or stretched
			# UVs. Project bind positions once before the plates move. Use
			# the same 96 mm repeat as equipment_finish.gdshaderinc.
			uv.resize(end)
			for i: int in range(base, end):
				var p: Vector3 = vertices[i]
				uv[i] = Vector2(p.x + 0.54 * p.z, p.y - 0.83 * p.z) / 0.096
		elif fmt & Mesh.ARRAY_FORMAT_TEX_UV:
			uv.resize(base)
			var src_uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			uv.append_array(src_uv)
		elif not uv.is_empty():
			uv.resize(end)
		if fmt & Mesh.ARRAY_FORMAT_TEX_UV2:
			uv2.resize(base)
			var src_uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
			uv2.append_array(src_uv2)
		elif not uv2.is_empty():
			uv2.resize(end)
		var mirrored: bool = rest.basis.determinant() < 0.0
		if fmt & Mesh.ARRAY_FORMAT_TANGENT:
			if tangents.is_empty() and base:
				_default_tangents(base)
			var src_t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
			var sign_w: float = -1.0 if mirrored else 1.0
			for i: int in range(0, src_t.size(), 4):
				var t: Vector3 = (rest.basis * Vector3(src_t[i], src_t[i + 1], src_t[i + 2])).normalized()
				tangents.append(t.x)
				tangents.append(t.y)
				tangents.append(t.z)
				tangents.append(src_t[i + 3] * sign_w)
		elif not tangents.is_empty():
			_default_tangents(src.size())

		# Reverse the winding when baking a mirrored piece into the surface.
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if fmt & Mesh.ARRAY_FORMAT_INDEX else PackedInt32Array()
		if idx.is_empty():
			for i: int in src.size():
				idx.append(i)
		if mirrored:
			for i: int in range(0, idx.size() - 2, 3):
				indices.append(base + idx[i])
				indices.append(base + idx[i + 2])
				indices.append(base + idx[i + 1])
		else:
			for index: int in idx:
				indices.append(base + index)

	func _default_tangents(count: int) -> void:
		var start: int = tangents.size()
		tangents.resize(start + count * 4)
		for i: int in range(start, tangents.size(), 4):
			tangents[i] = 1.0
			tangents[i + 3] = 1.0

	func finish() -> Array:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		if not tangents.is_empty():
			arrays[Mesh.ARRAY_TANGENT] = tangents
		if not colors.is_empty():
			arrays[Mesh.ARRAY_COLOR] = colors
		if not uv.is_empty():
			arrays[Mesh.ARRAY_TEX_UV] = uv
		if not uv2.is_empty():
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = indices
		return arrays


## Transforms and visibility of every chain node relative to the model.
func _walk() -> void:
	for i: int in _chain.size():
		var n: Node3D = _chain[i]
		var p: int = _parent[i]
		if p < 0:
			_rel[i] = n.transform
			_vis[i] = n.visible
		else:
			_rel[i] = _rel[p] * n.transform
			_vis[i] = _vis[p] and n.visible


## Copies the pieces' current transforms to the bones (skipping unchanged bones).
func sync() -> void:
	if skeleton == null:
		return
	_walk()
	var n: int = _bone_node.size()
	for b: int in n:
		var ci: int = _bone_node[b]
		var vis: bool = _vis[ci]
		var rel: Transform3D = _rel[ci]
		if _synced and vis == _prev_vis[b] and (not vis or rel.is_equal_approx(_prev_rel[b])):
			continue
		_prev_vis[b] = vis
		_prev_rel[b] = rel
		if vis:
			skeleton.set_bone_pose(b, rel)
		else:
			skeleton.set_bone_pose_position(b, rel.origin)
			skeleton.set_bone_pose_scale(b, Vector3.ZERO)
	_synced = true


func _process(_delta: float) -> void:
	if model and model.is_visible_in_tree():
		sync()
