extends SceneTree
## The materials inside imported models and scenes, one of each kind.
## GRAFT_HARVEST=<out.tres> godot --headless -s tools/shaders/files.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var script: GDScript = load("res://tools/shaders/harvest_hook.gd") as GDScript
	var hook: Object = script.new()
	var files: Array[String] = []
	_find("res://assets", files)
	_find("res://src", files)
	for path: String in files:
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
	hook.call(&"_save")
	print("%d scenes" % files.size())
	quit()


func _find(dir: String, out: Array[String]) -> void:
	for entry: String in ResourceLoader.list_directory(dir):
		var path: String = dir.path_join(entry)
		if entry.ends_with("/"):
			_find(path, out)
		elif entry.get_extension() in ["gltf", "glb", "tscn"]:
			out.append(path)
