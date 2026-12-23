class_name ShaderSet
extends Resource
## Every shader in the game, made before anything is drawn and kept for good
## (docs/performance-pass.md, "Shaders"). `data/shaders/made.tres` has one of
## each kind of material the game uses and each shader its code makes; the
## export compiles them into the APK. Written by tools/shaders/harvest.sh.
##
## This is not only for speed. Godot 4.7.2 locks up for good when a shader is
## compiled while all its worker threads are building pipelines: the compiler
## waits for a free thread, holding what those threads wait for. A new phone
## with an empty shader cache could meet that while a map loaded.

const MADE: String = "res://data/shaders/made.tres"
const FOLDERS: Array[String] = ["res://src", "res://assets"]

static var _kept: Array[Resource] = []

@export var materials: Array[Material] = []
@export var shaders: Array[Shader] = []


## Jobs that make them all, a few each. Nothing to do the second time.
static func jobs() -> Array[Callable]:
	var out: Array[Callable] = []
	if not _kept.is_empty():
		return out
	out.append(func() -> void:
		var made: ShaderSet = load(MADE) as ShaderSet
		_kept.append(made)
		for s: Shader in made.shaders:
			_wear(s))
	var files: Array[String] = []
	for folder: String in FOLDERS:
		_find(folder, files)
	for i: int in range(0, files.size(), 6):
		out.append(func() -> void:
			for path: String in files.slice(i, i + 6):
				_wear(load(path) as Shader))
	return out


## A shader is only compiled for a material that has it.
static func _wear(s: Shader) -> void:
	if s == null or s.get_mode() != Shader.MODE_SPATIAL:
		_kept.append(s)
		return
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = s
	_kept.append(m)


static func _find(dir: String, out: Array[String]) -> void:
	for entry: String in ResourceLoader.list_directory(dir):
		var path: String = dir.path_join(entry)
		if entry.ends_with("/"):
			_find(path, out)
		elif entry.get_extension() == "gdshader":
			out.append(path)
