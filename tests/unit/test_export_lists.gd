extends GutTest
## Godot 4.7.2 drops a packed list from every .tres in the exported game when
## its script declares it `@export var x: PackedFloat32Array = []`. The project
## itself keeps it, so every test and cloud screenshot had the R3 knife's keys
## and the phone never did (2026-12-26). `= PackedFloat32Array()` is safe.


func test_no_exported_packed_list_defaults_to_brackets() -> void:
	var bad: RegEx = RegEx.create_from_string("(?m)^\\s*@export.*\\bPacked\\w+Array\\s*=\\s*\\[.*$")
	assert_not_null(bad.search("@export var a: PackedFloat32Array = []"), "the pattern finds it")
	var found: PackedStringArray = PackedStringArray()
	for path: String in _scripts("res://src"):
		for m: RegExMatch in bad.search_all(FileAccess.get_file_as_string(path)):
			found.append("%s: %s" % [path, m.get_string().strip_edges()])
	assert_eq("\n".join(found), "", "write `= Packed...Array()` instead of `= [...]`: these are empty on the phone")


func _scripts(dir: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out
