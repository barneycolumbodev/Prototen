extends Node
## The first autoload: every shader is made before the next script (and the
## models it preloads) is read. See ShaderSet. It must not name game classes.

## How long it took, for the debug overlay and the benchmark.
static var made_ms: int = 0


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var began: int = Time.get_ticks_msec()
	ShaderSet.make()
	made_ms = Time.get_ticks_msec() - began
	print("Shaders made in %d ms" % made_ms)
