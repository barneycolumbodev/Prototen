extends SceneTree
## Adds what files have to data/shaders/made.tres: a material of each kind in
## the imported models and scenes, and one for every shader file. Quick; CI
## runs it before each export.
## godot --headless -s tools/shaders/files.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var script: GDScript = load("res://tools/shaders/harvest_hook.gd") as GDScript
	var hook: Object = script.new()
	var files: Array[String] = []
	_find("res://assets", files)
	_find("res://src", files)
	var shaders: Array[Material] = []
	for path: String in files:
		if path.get_extension() == "gdshader":
			var worn: ShaderMaterial = ShaderMaterial.new()
			worn.shader = load(path) as Shader
			shaders.append(worn)
			continue
		var ps: PackedScene = load(path) as PackedScene
		if ps == null or not ps.can_instantiate():
			continue
		var state: SceneState = ps.get_state()
		for n: int in state.get_node_count():
			for i: int in state.get_node_property_count(n):
				var v: Variant = state.get_node_property_value(n, i)
				if v is Mesh:
					hook.call(&"_mesh", v)
				elif v is Material:
					hook.call(&"_material", v)
	# Held things wear a copy that keeps them out of the walls (FirstPersonDepth),
	# often for a moment only, until the finish goes on.
	var found: ShaderSet = hook.get(&"_set")
	for m: Material in found.materials.duplicate():
		if m is BaseMaterial3D:
			var held: BaseMaterial3D = m.duplicate() as BaseMaterial3D
			held.use_z_clip_scale = true
			hook.call(&"_material", held)
	found.materials.append_array(shaders)
	var merge: GDScript = load("res://tools/shaders/merge.gd") as GDScript
	var parts: Array[ShaderSet] = [load(ShaderSet.MADE) as ShaderSet, found]
	var error: int = merge.call(&"join", parts)
	quit(error)


func _find(dir: String, out: Array[String]) -> void:
	for entry: String in ResourceLoader.list_directory(dir):
		var path: String = dir.path_join(entry)
		if entry.ends_with("/"):
			_find(path, out)
		elif entry.get_extension() in ["gltf", "glb", "tscn", "gdshader"]:
			out.append(path)
