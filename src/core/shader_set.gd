class_name ShaderSet
extends Resource
## Materials and shaders the game makes in code, one of each kind. Nothing
## reads it: it's here so the export finds them and ships their compiled
## shaders with the rest (docs/performance-pass.md, "Shaders in the APK").
## Written by tools/shaders/harvest.sh.

@export var materials: Array[Material] = []
@export var shaders: Array[Shader] = []
