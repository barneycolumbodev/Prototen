extends SceneTree
## Joins the parts harvest.sh wrote into data/shaders/made.tres.
## godot --headless -s tools/shaders/merge.gd -- <part.tres>...


func _initialize() -> void:
	var out: ShaderSet = ShaderSet.new()
	var keys: Dictionary[String, bool] = {}
	for path: String in OS.get_cmdline_user_args():
		var part: ShaderSet = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as ShaderSet
		if part == null:
			printerr("can't read ", path)
			quit(1)
			return
		for s: Shader in part.shaders:
			if not keys.has(s.code):
				keys[s.code] = true
				out.shaders.append(s)
		for m: Material in part.materials:
			var key: String = m.get_class()
			for p: Dictionary in m.get_property_list():
				var type: int = p["type"]
				var usage: int = p["usage"]
				var name: String = p["name"]
				if usage & PROPERTY_USAGE_STORAGE and name not in ["resource_local_to_scene", "resource_path", "script"]:
					var v: Variant = m.get(name)
					key += "|%s=%s" % [name, str(v) if type != TYPE_OBJECT else str(v != null)]
			if not keys.has(key):
				keys[key] = true
				out.materials.append(m)
	out.shaders.sort_custom(func(a: Shader, b: Shader) -> bool: return a.code < b.code)
	print("%d materials, %d shaders" % [out.materials.size(), out.shaders.size()])
	quit(ResourceSaver.save(out, "res://data/shaders/made.tres"))
