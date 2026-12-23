extends CanvasLayer
## The screen between maps (docs/polish-plan.md F1, autoload `Loading`). The
## map's name over a view of it, one thing worth knowing, and a bar that
## moves: files load on a thread, the map is put together a job a frame, and
## the shaders a fight needs are built behind the picture (ShaderPrep).
##
## `go(path)` changes maps. A map that can open in steps (ChinatownMap) asks
## `active`, calls `next()` between its jobs and `finish()` when it's ready to
## be seen; any other scene is shown once it's in.
##
## This autoload loads before the game's classes, so it names none of them.

signal finished

const PICTURES: String = "res://assets/ui/loading/%s.webp"
const PLACES: Dictionary[String, String] = {
	"chinatown": "Chinatown docks",
	"hotel": "Golden Dragon hotel",
	"jungle": "Red Teak camp",
	"test_room": "Test range",
}
## One a load, in turn. Buttons as in all prompts (Glyphs).
const TIPS: Array[String] = [
	"Jump, then press A again in the air to dropkick.",
	"Press RB to grab the man in front of you. Press it again to throw him.",
	"Knock a weapon loose and RB takes it out of the air.",
	"Slide with B. It sends the men in your way into the air.",
	"Hold Y for the weapon wheel. Tap it for your last gun.",
	"The D-pad picks an active part. LB uses it.",
	"Shoot the can in a Flamer's hand, not the Flamer.",
	"An attack dog can be knocked out of its leap with R3.",
	"The MG42 can't turn all the way round. Go at it from the side.",
	"A red ring on the ground is where a grenade will land.",
	"Health comes back once you stop taking hits. Break the line of sight.",
	"When a boss drops to one knee, walk up to him and press RB.",
]
const FADE_IN: float = 0.16
const FADE_OUT: float = 0.55
## Small jobs go on in one frame until they've had this long.
const SHARE_US: int = 12000
## The longest the fight's shaders may hold the screen up (s).
const PREP_LIMIT: float = 9.0

## The word over the map's name.
var mode: String = "SANDBOX"
## Between `go` (or `cover`) and the moment the picture starts to fade.
var active: bool = false

static var _tip: int = -1
var _root: Control
var _picture: TextureRect
var _title: Label
var _kicker: Label
var _hint: Label
var _bar: ColorRect
var _track: ColorRect
var _shown: float = 0.0
var _target: float = 0.0
var _held: Array[Resource] = []
var _t: float = 0.0
var _frame_began: int = 0


func _ready() -> void:
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)


## Changes to the scene at `path` behind the loading screen.
## `p_mode` "" is the main menu; `at_once` comes up without a fade.
func go(path: String, p_mode: String = "SANDBOX", at_once: bool = false) -> void:
	if active:
		return
	mode = p_mode
	await cover(path, at_once)
	var tree: SceneTree = get_tree()
	# The old map goes first: two at once don't fit in the phone's memory.
	if tree.current_scene:
		tree.unload_current_scene()
	await tree.process_frame
	await tree.process_frame
	var shaders: Array[Callable] = ShaderSet.jobs()
	for i: int in shaders.size():
		shaders[i].call()
		await next(0.02 + 0.1 * (i + 1) / shaders.size())
	var packed: PackedScene = (await _fetch([path], maxf(0.08, _target + 0.02)))[0] as PackedScene
	var scene: Node = packed.instantiate()
	var in_steps: bool = scene.has_method(&"load_list")
	if in_steps:
		var files: PackedStringArray = scene.call(&"load_list")
		_held = await _fetch(files, 0.45)
	_target = 0.45
	tree.change_scene_to_node(scene)
	if not in_steps:
		for i: int in 4:
			await tree.process_frame
		await prepare(scene, [Vector3.UP], [], {})
		finish()


## The screen comes up over what's there. Returns once it covers it.
func cover(path: String, at_once: bool = false) -> void:
	active = true
	_held.clear()
	_shown = 0.0
	_target = 0.02
	_t = 0.0
	_build(path.get_file().get_basename())
	visible = true
	set_process(true)
	if not at_once:
		_root.modulate.a = 0.0
		var tw: Tween = _tween()
		tw.tween_property(_root, "modulate:a", 1.0, FADE_IN)
		await tw.finished
	if not _headless():
		await RenderingServer.frame_post_draw
	# No 3D until everything is made: the phone needn't draw half a map.
	get_viewport().disable_3d = true


## A job of the map's is done: the bar goes to `at` (0 to 1), one frame passes.
func next(at: float) -> void:
	_target = maxf(_target, at)
	await get_tree().process_frame


## The same for a small job: a frame passes only once this one has had its share.
func breathe(at: float) -> void:
	_target = maxf(_target, at)
	if Time.get_ticks_usec() - _frame_began > SHARE_US:
		await get_tree().process_frame


## Builds the shaders for all that's in the tree and in `extra` (freed after).
## `turns`: a shader, and what it's swapped for later (ShaderPrep.also).
func prepare(scene: Node, spots: Array[Vector3], extra: Array[Node], turns: Dictionary[Shader, Shader]) -> void:
	if not _headless() and is_instance_valid(scene) and scene.is_inside_tree():
		var prep: ShaderPrep = ShaderPrep.new()
		prep.collect(get_tree().root)
		for n: Node in extra:
			prep.collect(n)
		for from: Shader in turns:
			prep.also(from, turns[from])
		scene.add_child(prep)
		get_viewport().disable_3d = false
		await prep.run(spots, PREP_LIMIT)
		if is_instance_valid(prep):
			prep.queue_free()
	for n: Node in extra:
		n.free()


## Ready to be seen.
func finish() -> void:
	if not active:
		return
	_target = 1.0
	_held.clear()
	get_viewport().disable_3d = false
	Settings.adaptive.reset()
	active = false
	finished.emit()
	# Two frames of the real view under the picture before it goes.
	await get_tree().process_frame
	await get_tree().process_frame
	_shown = 1.0
	_place_bar()
	var tw: Tween = _tween()
	tw.tween_property(_root, "modulate:a", 0.0, FADE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if active:
		return  # already on the way somewhere else
	visible = false
	set_process(false)
	_root.queue_free()
	_root = null


## Files, read on a thread. The bar goes to `to` on the way.
func _fetch(paths: PackedStringArray, to: float) -> Array[Resource]:
	var from: float = _target
	for p: String in paths:
		ResourceLoader.load_threaded_request(p)
	var out: Array[Resource] = []
	for i: int in paths.size():
		var part: Array = [0.0]
		while ResourceLoader.load_threaded_get_status(paths[i], part) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var done: float = part[0]
			_target = lerpf(from, to, (i + done) / paths.size())
			await get_tree().process_frame
		out.append(ResourceLoader.load_threaded_get(paths[i]))
	_target = to
	return out


func _process(_delta: float) -> void:
	_frame_began = Time.get_ticks_usec()
	var dt: float = minf(Settings.adaptive.frame_seconds, 0.05)
	_t += dt
	# Never stands still: it leans a little past what's done.
	var lean: float = _target + (1.0 - _target) * 0.06 * (1.0 - exp(-_t * 0.3))
	_shown = maxf(_shown, lerpf(_shown, lean, 1.0 - exp(-dt * 5.0)))
	_place_bar()
	if _picture:
		_picture.scale = Vector2.ONE * (1.02 + 0.006 * _t)


func _place_bar() -> void:
	if _bar:
		_bar.size.x = _track.size.x * _shown


func _tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)


## Is anything drawn at all?
static func draws() -> bool:
	return not _headless()


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _build(map: String) -> void:
	if _root:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var back: ColorRect = RunUi.wash(1.0)
	_root.add_child(back)
	_picture = null
	if ResourceLoader.exists(PICTURES % map):
		_picture = TextureRect.new()
		_picture.texture = load(PICTURES % map)
		_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
		_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_picture)
		_picture.pivot_offset = _root.get_viewport_rect().size * 0.5
	# Dark at the bottom, where the words are.
	var shade: TextureRect = TextureRect.new()
	var fade: Gradient = Gradient.new()
	fade.offsets = [0.35, 0.72, 1.0]
	fade.colors = [Color("050b1100"), Color("050b11b0"), Color("050b11f5")]
	var ramp: GradientTexture2D = GradientTexture2D.new()
	ramp.gradient = fade
	ramp.width = 4
	ramp.fill_to = Vector2(0.0, 1.0)
	shade.texture = ramp
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	var safe: RunUi.SafeArea = RunUi.SafeArea.new(56, 30, 34)
	_root.add_child(safe)
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 6)
	safe.add_child(column)
	_kicker = RunUi.heading(mode, 20, RunUi.C_ACCENT)
	column.add_child(_kicker)
	var place: String = PLACES.get(map, "") if mode != "" else ProjectSettings.get_setting("application/config/name")
	_title = RunUi.heading(place.to_upper(), 64)
	column.add_child(_title)
	_tip = (_tip + 1) % TIPS.size() if _tip >= 0 else randi() % TIPS.size()
	_hint = RunUi.label(Glyphs.say(TIPS[_tip]), 22, RunUi.C_TEXT)
	column.add_child(_hint)
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 14
	column.add_child(gap)
	_track = ColorRect.new()
	_track.color = Color(RunUi.C_LINE, 0.8)
	_track.custom_minimum_size.y = 4
	_track.clip_contents = true
	column.add_child(_track)
	_bar = ColorRect.new()
	_bar.color = RunUi.C_ACCENT
	_bar.size = Vector2(0, 4)
	_track.add_child(_bar)
