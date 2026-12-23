class_name ShaderSet
extends Resource
## Every shader in the game, made before anything is drawn and kept for good
## (docs/performance-pass.md, "Shaders"). `data/shaders/made.tres` has a
## material of each kind the game uses and one for each shader, those made in
## code too. The export compiles a shader into the APK when it finds it on a
## material. Written by tools/shaders/harvest.sh; CI adds new files itself.
##
## This is not only for speed. Godot 4.7.2 locks up for good when a shader is
## compiled while all its worker threads are building pipelines: the compiler
## waits for a free thread, holding what those threads wait for. Every mesh
## that loads asks for pipelines, so a new phone with an empty shader cache
## could meet that from the first script that preloads a model. The `Shaders`
## autoload (shaders_first.gd) runs before all others for that reason.

const MADE: String = "res://data/shaders/made.tres"
const FOLDERS: Array[String] = ["res://src", "res://assets"]

static var _kept: Array[Resource] = []

@export var materials: Array[Material] = []


## Makes them all. Returns how many there are.
static func make() -> int:
	if _kept.is_empty():
		var made: ShaderSet = load(MADE) as ShaderSet
		_kept.append(made)
		for m: Material in made.materials:
			m.get_rid()  # Built-in materials only choose their shader when asked.
		var files: Array[String] = []
		for folder: String in FOLDERS:
			_find(folder, files)
		for path: String in files:
			_wear(load(path) as Shader)
	return _kept.size()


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
