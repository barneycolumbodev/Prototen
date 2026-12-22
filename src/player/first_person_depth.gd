class_name FirstPersonDepth
extends Node
## Keeps the gun, the arms and everything else held in view out of the walls
## (docs/design.md §5.7e). The capsule stops the eye 0.4 m from a wall and a
## gun is up to 1.5 m long, so drawn at its true depth the wall slices it.
## Everything under the player's camera is drawn instead in the first few
## centimetres of the depth range, nearer than any surface can get to the eye.
##
## It covers whatever enters the tree under the camera, whichever part or gun
## put it there. Shaders take it through first_person.gdshaderinc, built-in
## materials through z_clip_scale. Code that gives a held mesh a new built-in
## material later on calls `cover()` again. tests/scene/test_first_person_depth.gd
## fails for anything left out.

## Everything from the near plane (3 cm) to infinity fits in front of
## near / (1 - SCALE): 4 cm from the eye. first_person.gdshaderinc has it too.
const SCALE: float = 0.25
const PARAM: StringName = &"held_depth"
## Metadata for hands that reach behind something in the world (the boss's
## chin in the execution): set it before they go under the camera and they,
## and all below them, keep their true depth.
const TRUE_DEPTH: StringName = &"true_depth"

var _camera: Camera3D
var _new: PackedInt64Array = []


static func watch(camera: Camera3D) -> void:
	var w: FirstPersonDepth = FirstPersonDepth.new()
	w.name = "FirstPersonDepth"
	w._camera = camera
	camera.add_child(w)


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)
	cover(_camera)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is GeometryInstance3D and _is_held(node, _camera):
		# Its builder may still be handing out materials: wait for the end of the frame.
		if _new.is_empty():
			_cover_new.call_deferred()
		_new.append(node.get_instance_id())


func _cover_new() -> void:
	# One set of copies, so the pieces of a gun go on sharing a material.
	var copies: Dictionary[Material, Material] = {}
	for id: int in _new:
		var geo: GeometryInstance3D = instance_from_id(id) as GeometryInstance3D
		if geo and _is_held(geo, _camera):
			_cover_one(geo, copies)
	_new.clear()


static func _is_held(node: Node, root: Node) -> bool:
	while node and node != root:
		if node.has_meta(TRUE_DEPTH):
			return false
		node = node.get_parent()
	return node != null


## Draws `root` and everything below it in front of the world.
static func cover(root: Node) -> void:
	var copies: Dictionary[Material, Material] = {}
	if root is GeometryInstance3D:
		_cover_one(root as GeometryInstance3D, copies)
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		_cover_one(n as GeometryInstance3D, copies)


## A built-in material that only held things wear.
static func cover_material(m: Material) -> void:
	while m:
		var b: BaseMaterial3D = m as BaseMaterial3D
		if b and not b.use_z_clip_scale:
			b.use_z_clip_scale = true
			b.z_clip_scale = SCALE
		m = m.next_pass


static func _cover_one(geo: GeometryInstance3D, copies: Dictionary[Material, Material]) -> void:
	geo.set_instance_shader_parameter(PARAM, SCALE)
	cover_material(geo.material_override)
	cover_material(geo.material_overlay)
	if geo.material_override:
		return
	var mi: MeshInstance3D = geo as MeshInstance3D
	if mi == null:
		# A MultiMesh or particles built in code: the mesh is the part's own.
		var mesh: Mesh = mesh_of(geo)
		for i: int in (mesh.get_surface_count() if mesh else 0):
			cover_material(mesh.surface_get_material(i))
		return
	for i: int in mi.get_surface_override_material_count():
		var own: Material = mi.get_surface_override_material(i)
		if own:
			cover_material(own)
			continue
		var src: Material = mi.mesh.surface_get_material(i)
		if src is BaseMaterial3D:
			# Imported: the same material may be out in the world on an enemy's gun.
			if not copies.has(src):
				copies[src] = src.duplicate() as Material
				cover_material(copies[src])
			mi.set_surface_override_material(i, copies[src])


static func mesh_of(geo: GeometryInstance3D) -> Mesh:
	if geo is MeshInstance3D:
		return (geo as MeshInstance3D).mesh
	if geo is MultiMeshInstance3D:
		var mm: MultiMesh = (geo as MultiMeshInstance3D).multimesh
		return mm.mesh if mm else null
	if geo is CPUParticles3D:
		return (geo as CPUParticles3D).mesh
	return null


## What under `root` would still be cut by a wall, as "path: material" (tests).
static func uncovered(root: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var geo: GeometryInstance3D = n as GeometryInstance3D
		if not _is_held(geo, root):
			continue
		var mats: Array[Material] = [geo.material_override, geo.material_overlay]
		var mesh: Mesh = mesh_of(geo)
		if geo.material_override == null and mesh:
			for i: int in mesh.get_surface_count():
				var mi: MeshInstance3D = geo as MeshInstance3D
				mats.append(mi.get_active_material(i) if mi else mesh.surface_get_material(i))
		for m: Material in mats:
			while m:
				var sm: ShaderMaterial = m as ShaderMaterial
				var b: BaseMaterial3D = m as BaseMaterial3D
				var ok: bool = b.use_z_clip_scale if b else sm != null and sm.shader.code.contains("Z_CLIP_SCALE = " + PARAM) \
						and geo.get_instance_shader_parameter(PARAM) == SCALE
				if not ok:
					var what: String = m.resource_name if b else sm.shader.resource_path + sm.shader.code.left(90).replace("\n", " ")
					out.append("%s: %s" % [root.get_path_to(geo), what])
				m = m.next_pass
	return out
