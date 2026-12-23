extends GutHookScript
## GUT pre-run hook (tools/shaders/harvest.sh): notes every material and
## shader that code makes while the tests run, one of each kind, and saves
## them to $GRAFT_HARVEST when the run ends.

var _seen: Dictionary[int, bool] = {}
var _keys: Dictionary[String, bool] = {}
var _set: ShaderSet = ShaderSet.new()
var _fresh: Array[Node] = []
var _tree: SceneTree
var _frame: int = 0


func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	_tree.node_added.connect(func(n: Node) -> void: _fresh.append(n))
	_tree.process_frame.connect(_look)
	_tree.root.tree_exiting.connect(_save)


func _look() -> void:
	_frame += 1
	# New nodes once now and all of them now and then: materials come later too.
	var now: Array[Node] = _fresh
	_fresh = []
	for n: Node in now:
		if is_instance_valid(n):
			_node(n)
	if _frame % 40 == 0:
		_walk(_tree.root)
	if _frame % 600 == 0:
		_save()


func _walk(n: Node) -> void:
	_node(n)
	for c: Node in n.get_children(true):
		_walk(c)


func _node(n: Node) -> void:
	if n is GeometryInstance3D:
		var gi: GeometryInstance3D = n as GeometryInstance3D
		_material(gi.material_override)
		_material(gi.material_overlay)
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh:
			for i: int in mi.mesh.get_surface_count():
				_material(mi.get_active_material(i))
	elif n is MultiMeshInstance3D:
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		_mesh(mm.mesh if mm else null)
	elif n is CPUParticles3D:
		_mesh((n as CPUParticles3D).mesh)
	elif n is GPUParticles3D:
		var g: GPUParticles3D = n as GPUParticles3D
		_material(g.process_material)
		for i: int in g.draw_passes:
			_mesh(g.get_draw_pass_mesh(i))
	elif n is CanvasItem:
		_material((n as CanvasItem).material)
	elif n is WorldEnvironment:
		var e: Environment = (n as WorldEnvironment).environment
		if e and e.sky:
			_material(e.sky.sky_material)


func _mesh(m: Mesh) -> void:
	if m:
		for i: int in m.get_surface_count():
			_material(m.surface_get_material(i))


func _material(m: Material) -> void:
	if m == null or _seen.has(m.get_instance_id()):
		return
	_seen[m.get_instance_id()] = true
	_material(m.next_pass)
	if m is ShaderMaterial:
		var s: Shader = (m as ShaderMaterial).shader
		if s and s.resource_path.is_empty() and not _keys.has(s.code):
			_keys[s.code] = true
			var copy: Shader = Shader.new()
			copy.code = s.code
			_set.shaders.append(copy)
		return
	if not m.resource_path.is_empty():
		return  # in a file: the export finds it
	var bare: Material = m.duplicate() as Material
	bare.next_pass = null
	bare.render_priority = 0
	bare.resource_name = ""
	# What picks the shader are the switches, not the values or the pictures.
	var key: String = m.get_class()
	var made: Object = ClassDB.instantiate(m.get_class())
	var plain: Material = made as Material
	for p: Dictionary in m.get_property_list():
		var name: String = p["name"]
		var usage: int = p["usage"]
		var type: int = p["type"]
		if not usage & PROPERTY_USAGE_STORAGE or name in ["next_pass", "render_priority", "resource_name", "script"]:
			continue
		var v: Variant = bare.get(name)
		if type == TYPE_BOOL or type == TYPE_INT:
			key += "|%s=%s" % [name, v]
		elif m is ParticleProcessMaterial:
			key += "|%s:%s" % [name, v != null if type == TYPE_OBJECT else true]
		elif type == TYPE_OBJECT or not v == plain.get(name):
			bare.set(name, plain.get(name))
	if not _keys.has(key):
		_keys[key] = true
		_set.materials.append(bare)


func _save() -> void:
	ResourceSaver.save(_set, OS.get_environment("GRAFT_HARVEST"))
