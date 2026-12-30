class_name PipelineWatch
extends Node
## Which moments of a fight make the renderer build shader pipelines
## (polish plan C2). `-- --pipelines` with the performance probe prints a line
## for each frame that built any, and what had just come into the scene.
##
## "draw" ones hold the frame up. "special" ones are built on a thread while
## the object is drawn with a general-purpose shader that costs the phone's
## GPU 5 to 30 times as much.

const KINDS: Dictionary[String, RenderingServer.RenderingInfo] = {
	"canvas": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	"mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	"surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	"draw": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	"special": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
}

var _seen: Dictionary[String, int] = {}
var _added: PackedStringArray = PackedStringArray()
var _t: float = 0.0


static func counts() -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for k: String in KINDS:
		out[k] = RenderingServer.get_rendering_info(KINDS[k])
	return out


static func total() -> int:
	var n: int = 0
	for v: int in counts().values():
		n += v
	return n


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_seen = counts()
	print("pipelines: at start ", _seen)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is VisualInstance3D and _added.size() < 400:
			_added.append(String(n.name)))


func _process(delta: float) -> void:
	_t += delta
	var now: Dictionary[String, int] = counts()
	if now != _seen:
		var line: PackedStringArray = PackedStringArray()
		for k: String in now:
			if now[k] != _seen[k]:
				line.append("+%d %s" % [now[k] - _seen[k], k])
		print("pipelines: %6.2f s  %s   after: %s" % [_t, ", ".join(line), ", ".join(_added).left(150)])
		_seen = now
	_added.clear()


func _exit_tree() -> void:
	print("pipelines: at end ", counts())
