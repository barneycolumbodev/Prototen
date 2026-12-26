extends SceneTree
## Does the phone get what the project has? Run by tools/check_apk.sh, twice:
##   in the project:      -- --write=<file>   every value in data/**/*.tres
##   in the unpacked APK: -- --check=<file>   the same files, compared, and the
##                                            player built with his knife
## Written after the R3 knife was missing from every APK for weeks while every
## test passed: the export had emptied its keys (2026-12-26).

const DEEPEST: int = 6


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var file: String = ""
	var check: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--write=") or a.begins_with("--check="):
			file = a.get_slice("=", 1)
			check = a.begins_with("--check=")
	if not check:
		var all: Dictionary[String, Dictionary] = {}
		for path: String in _files("res://data"):
			all[path] = _values(load(path) as Resource, 0)
		FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify(all))
		print("check_apk: %d data files in the project" % all.size())
		quit(0 if all.size() > 100 else 1)
		return
	var bad: PackedStringArray = PackedStringArray()
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	for path: String in want:
		var res: Resource = load(path) as Resource if ResourceLoader.exists(path) else null
		if res == null:
			bad.append("%s is missing" % path)
			continue
		var kept: Dictionary = want[path]
		_compare(path, kept, _values(res, 0), bad)
	# By name: a script run with --script compiles before the autoloads its classes need.
	var player: Node = (load("res://src/player/player.tscn") as PackedScene).instantiate()
	root.add_child(player)
	for i: int in 5:
		await process_frame
	var melee: Node = player.get("melee")
	if melee == null or melee.get("knife") == null:
		bad.append("the player has no R3 knife")
	for line: String in bad:
		print("check_apk: BAD ", line)
	print("check_apk: %d data files compared, %d wrong in the APK" % [want.size(), bad.size()])
	quit(1 if not bad.is_empty() else 0)


func _files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".tres"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(d)))
	return out


## What a resource holds: plain values as text, other files by path, its own sub-resources in full.
func _values(res: Resource, depth: int) -> Dictionary:
	var out: Dictionary = {}
	if res == null:
		return out
	for p: Dictionary in res.get_property_list():
		var usage: int = p["usage"]
		var key: String = p["name"]
		if usage & PROPERTY_USAGE_STORAGE and usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out[key] = _text(res.get(key), depth)
	return out


func _text(v: Variant, depth: int) -> Variant:
	if v is Resource:
		var r: Resource = v
		if not r.resource_path.is_empty() and not r.resource_path.contains("::"):
			return r.resource_path
		return _values(r, depth + 1) if depth < DEEPEST else {}
	if v is Object or v is Callable:
		return ""
	if v is Array:
		var list: Array = []
		var items: Array = v
		for x: Variant in items:
			list.append(_text(x, depth))
		return list
	if v is Dictionary:
		var d: Dictionary = {}
		var from: Dictionary = v
		for k: Variant in from:
			d[str(_text(k, depth))] = _text(from[k], depth)
		return d
	return var_to_str(v)


func _compare(at: String, want: Dictionary, got: Dictionary, bad: PackedStringArray) -> void:
	for key: String in want:
		var a: String = JSON.stringify(want[key])
		var b: String = JSON.stringify(got.get(key))
		if a != b:
			bad.append("%s: %s is %s, the project has %s" % [at, key, b.left(80), a.left(80)])
