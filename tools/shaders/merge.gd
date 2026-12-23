extends SceneTree
## Joins the parts harvest.sh wrote (and what's there) into data/shaders/made.tres.
## godot --headless -s tools/shaders/merge.gd -- <part.tres>...


func _initialize() -> void:
	var parts: Array[ShaderSet] = [load(ShaderSet.MADE) as ShaderSet]
	for path: String in OS.get_cmdline_user_args():
		var part: ShaderSet = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as ShaderSet
		if part == null:
			printerr("can't read ", path)
			quit(1)
			return
		parts.append(part)
	quit(join(parts))


static func join(parts: Array[ShaderSet]) -> int:
	var by_key: Dictionary[String, Material] = {}
	for part: ShaderSet in parts:
		for m: Material in part.materials:
			by_key.get_or_add(key_of(m), m)
	var keys: Array[String] = by_key.keys()
	keys.sort()
	var out: ShaderSet = ShaderSet.new()
	for i: int in keys.size():
		# The same names every time, so the file only changes where it has to.
		var m: Material = by_key[keys[i]]
		m.resource_scene_unique_id = "m%s" % keys[i].sha1_text().left(10)
		if m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.contains("::") or m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.is_empty():
			(m as ShaderMaterial).shader.resource_scene_unique_id = "s%s" % keys[i].sha1_text().left(10)
		out.materials.append(m)
	print("made.tres: %d kinds of material" % keys.size())
	return ResourceSaver.save(out, ShaderSet.MADE)


static func key_of(m: Material) -> String:
	if m is ShaderMaterial:
		var s: Shader = (m as ShaderMaterial).shader
		var own: bool = s.resource_path.is_empty() or s.resource_path.contains("::")
		return "shader|" + (s.code if own else s.resource_path)
	var key: String = m.get_class()
	for p: Dictionary in m.get_property_list():
		var type: int = p["type"]
		var usage: int = p["usage"]
		var name: String = p["name"]
		if usage & PROPERTY_USAGE_STORAGE and name not in ["resource_local_to_scene", "resource_path", "resource_name", "script"] and not name.begins_with("metadata/"):
			var v: Variant = m.get(name)
			key += "|%s=%s" % [name, str(v) if type != TYPE_OBJECT else str(v != null)]
	return key
