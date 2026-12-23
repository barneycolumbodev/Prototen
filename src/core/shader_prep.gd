class_name ShaderPrep
extends Node3D
## Draws everything a fight can show once, tiny and right before the camera,
## while the loading screen covers the picture (docs/polish-plan.md C2). Without it
## the renderer meets each thing for the first time in the middle of a fight:
## it draws it with a general-purpose shader that costs the phone's GPU 5 to
## 30 times as much until the right one has been built.
##
## `collect()` walks real nodes (hidden ones too: the pools for blood, smoke
## and flashes, every gun in the player's hands, a man of each kind) and keeps
## one specimen for each pair of shader and mesh layout. The finished shader
## also depends on how many lights reach a thing: none, one or more, omnis
## and spots apart, and on how many reflection probes it stands in. Lit
## specimens are therefore drawn in up to seven cells, one for each pair of
## lights that comes up in a fight on this map (measured, 2026-12-23: two
## spots and an omni at once is about 2 % on the docks, and the hotel and Red
## Teak have no spots), at up to three spots on the map (`spots_for`). The
## map's own lights are out meanwhile, so a cell has only its own.

const CELL_GAP: float = 0.24
const DISTANCE: float = 0.8
## Specimens added per frame.
const PER_FRAME: int = 10
## A specimen's longest side (m): a few pixels each.
const SIZE: float = 0.014
## Frames with nothing new built before it's over.
const QUIET: int = 6

var camera: Camera3D
var _specimens: Array[Specimen] = []
var _keys: Dictionary[String, bool] = {}
var _at: int = 0
## Omnis + 3 x spots.
var _cells: Array[int] = [0, 1, 2]


class Specimen:
	extends RefCounted
	var mesh: Mesh
	var surface: int = 0
	var material: Material
	var lit: bool = true
	## 0 a mesh, 1 a MultiMesh without extras, 2 with colours, 4 with custom data.
	var multi: int = 0


func _init() -> void:
	name = "ShaderPrep"


func size() -> int:
	return _specimens.size()


## 0 to 1.
func progress() -> float:
	return 1.0 if _specimens.is_empty() else float(_at) / _specimens.size()


## Every shader in use under `root`, hidden or not.
func collect(root: Node) -> void:
	_node(root)
	for child: Node in root.get_children(true):
		if child != self:
			collect(child)


## `shader` on the mesh of every specimen that wears `like` now: what a thing
## changes into (a wound, a burn).
func also(like: Shader, shader: Shader) -> void:
	for s: Specimen in _specimens.duplicate():
		var m: ShaderMaterial = s.material as ShaderMaterial
		if m == null or m.shader != like:
			continue
		var changed: ShaderMaterial = m.duplicate() as ShaderMaterial
		changed.shader = shader
		_add(s.mesh, s.surface, changed, s.multi)


func _node(n: Node) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			return
		for i: int in mi.mesh.get_surface_count():
			_chain(mi.mesh, i, mi.get_active_material(i), mi.material_overlay, 0)
	elif n is MultiMeshInstance3D:
		var mm: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mm.multimesh == null or mm.multimesh.mesh == null:
			return
		var kind: int = 1 + (2 if mm.multimesh.use_colors else 0) + (4 if mm.multimesh.use_custom_data else 0)
		_all(mm.multimesh.mesh, mm, kind)
	elif n is CPUParticles3D:
		_all((n as CPUParticles3D).mesh, n as GeometryInstance3D, 7)
	elif n is GPUParticles3D:
		var g: GPUParticles3D = n as GPUParticles3D
		for pass_i: int in g.draw_passes:
			_all(g.get_draw_pass_mesh(pass_i), g, 7)


func _all(mesh: Mesh, gi: GeometryInstance3D, kind: int) -> void:
	if mesh == null:
		return
	for i: int in mesh.get_surface_count():
		var m: Material = gi.material_override if gi.material_override else mesh.surface_get_material(i)
		_chain(mesh, i, m, gi.material_overlay, kind)


func _chain(mesh: Mesh, surface: int, material: Material, overlay: Material, kind: int) -> void:
	for start: Material in [material, overlay]:
		var m: Material = start
		while m:
			_add(mesh, surface, m, kind)
			m = m.next_pass


func _add(mesh: Mesh, surface: int, material: Material, kind: int) -> void:
	var layout: String = str((mesh as ArrayMesh).surface_get_format(surface)) if mesh is ArrayMesh else "primitive"
	var key: String = "%s|%s|%d" % [_look(material), layout, kind]
	if _keys.has(key):
		return
	_keys[key] = true
	var s: Specimen = Specimen.new()
	s.mesh = mesh
	s.surface = surface
	s.material = material
	s.multi = kind
	s.lit = _is_lit(material)
	_specimens.append(s)


## What decides which shader a material gets.
static func _look(material: Material) -> String:
	var sm: ShaderMaterial = material as ShaderMaterial
	if sm:
		return str(sm.shader.get_rid().get_id()) if sm.shader else "none"
	var b: BaseMaterial3D = material as BaseMaterial3D
	if b == null:
		return str(material.get_rid().get_id())
	# The switches of a built-in material that change its code; colours don't.
	var bits: PackedInt32Array = [b.transparency, b.shading_mode, b.blend_mode, b.cull_mode, b.depth_draw_mode,
		b.diffuse_mode, b.specular_mode, b.billboard_mode, b.texture_filter]
	for f: int in BaseMaterial3D.FEATURE_MAX:
		bits.append(int(b.get_feature(f as BaseMaterial3D.Feature)))
	for f: int in BaseMaterial3D.FLAG_MAX:
		bits.append(int(b.get_flag(f as BaseMaterial3D.Flags)))
	return "%s %d" % [bits, int(b.distance_fade_mode) + (10 if b.grow else 0) + (20 if b.proximity_fade_enabled else 0)]


static func _is_lit(material: Material) -> bool:
	var sm: ShaderMaterial = material as ShaderMaterial
	if sm and sm.shader:
		return not sm.shader.code.contains("unshaded")
	var b: BaseMaterial3D = material as BaseMaterial3D
	return b == null or b.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED


## Points of the map in no reflection probe, in one, and in several: one
## `candidate` for each case there is.
static func spots_for(candidates: Array[Vector3], probes: Array[ReflectionProbe]) -> Array[Vector3]:
	var found: Dictionary[int, Vector3] = {}
	for at: Vector3 in candidates:
		var n: int = 0
		for p: ReflectionProbe in probes:
			if AABB(p.global_position - p.size * 0.5, p.size).grow(-0.8).has_point(at):
				n += 1
		if not found.has(mini(n, 2)):
			found[mini(n, 2)] = at
	return found.values()


## Draws it all at each spot, a few more every frame. A coroutine; at most
## `limit` seconds.
func run(spots: Array[Vector3], limit: float) -> void:
	var before: Camera3D = get_viewport().get_camera_3d()
	camera = Camera3D.new()
	camera.fov = 60.0
	camera.near = 0.05
	add_child(camera)
	camera.make_current()
	if not get_tree().root.find_children("*", "SpotLight3D", true, false).is_empty():
		_cells.append_array([3, 4, 5, 6])
	for cell: int in _cells:
		_light_cell(cell)
	var dark: Array[Light3D] = []
	for n: Node in get_tree().root.find_children("*", "Light3D", true, false):
		var l: Light3D = n as Light3D
		if l.visible and l is not DirectionalLight3D and not is_ancestor_of(l):
			l.visible = false
			dark.append(l)
	var ends: int = Time.get_ticks_msec() + int(limit * 1000.0)
	for spot: Vector3 in spots:
		global_position = spot
		await _settle(ends)
	for l: Light3D in dark:
		if is_instance_valid(l):
			l.visible = true
	if is_instance_valid(before) and before.is_inside_tree():
		before.make_current()


func _settle(ends: int) -> void:
	var quiet: int = 0
	var built: int = PipelineWatch.total()
	while quiet < QUIET and Time.get_ticks_msec() < ends:
		for i: int in PER_FRAME:
			if _at < _specimens.size():
				_show(_specimens[_at])
				_at += 1
		await get_tree().process_frame
		var now: int = PipelineWatch.total()
		quiet = quiet + 1 if now == built and _at >= _specimens.size() else 0
		built = now


static func _cell_at(cell: int) -> Vector3:
	return Vector3((cell % 3 - 1) * CELL_GAP, (cell / 3 - 1) * CELL_GAP, -DISTANCE)


func _light_cell(cell: int) -> void:
	for i: int in cell % 3:
		var o: OmniLight3D = OmniLight3D.new()
		o.omni_range = 0.1
		_place_light(o, cell)
	for i: int in cell / 3:
		var s: SpotLight3D = SpotLight3D.new()
		s.spot_range = 0.11
		s.spot_angle = 60.0
		_place_light(s, cell)


func _place_light(l: Light3D, cell: int) -> void:
	l.shadow_enabled = false
	add_child(l)
	l.position = _cell_at(cell) + Vector3(0.0, 0.0, 0.05)


func _show(s: Specimen) -> void:
	var alone: Mesh = s.mesh
	var box: AABB = alone.get_aabb()
	var k: float = SIZE / maxf(box.get_longest_axis_size(), 0.001)
	for cell: int in (_cells if s.lit else _cells.slice(0, 1)):
		var gi: GeometryInstance3D
		if s.multi > 0:
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = (s.multi - 1) & 2 != 0
			mm.use_custom_data = (s.multi - 1) & 4 != 0
			mm.mesh = alone
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = s.material
			gi = mmi
		else:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = alone
			for i: int in alone.get_surface_count():
				mi.set_surface_override_material(i, s.material)
			gi = mi
		add_child(gi)
		gi.scale = Vector3.ONE * k
		gi.position = _cell_at(cell) - box.get_center() * k + Vector3((_at % 5 - 2) * 0.012, (_at / 5 % 5 - 2) * 0.012, 0.0)
		gi.extra_cull_margin = 0.05
