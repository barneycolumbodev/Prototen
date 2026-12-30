class_name ActivePreview
extends TextureRect
## A few seconds of an active part at work, on its card at the field terminal
## (docs/polish-plan.md F6): eight small frames in one sheet, filmed in the
## test range by tools/active_previews.gd. One quad; a timer steps the frame,
## nothing runs in between, and the sheet is freed with the card.

const DIR: String = "res://assets/ui/actives/"
const FRAME := Vector2(320, 180)
const COLUMNS: int = 4
const FRAMES: int = 8
const STEP: float = 0.16
## Filmed with the gore at Maximum: anyone who turned it down gets words only.
const BLOODY: Array[StringName] = [
	&"gx4_gauss_arm", &"mw7_monofilament_whip", &"sd3_shrike_drone", &"hv3_harvester_hive", &"sx8_urticating_setae",
	&"lc6_lorentz_catcher",
]
## The last frame stays a moment before it starts again.
const HOLD: float = 0.9

var frame: int = 0
var _strip := AtlasTexture.new()
var _timer := Timer.new()


static func has(id: StringName) -> bool:
	if id in BLOODY and Settings.gore_level < 2:
		return false
	return ResourceLoader.exists("%s%s.webp" % [DIR, id])


func _init(id: StringName) -> void:
	_strip.atlas = load("%s%s.webp" % [DIR, id]) as Texture2D
	_strip.region = Rect2(Vector2.ZERO, FRAME)
	texture = _strip
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer.one_shot = true
	_timer.timeout.connect(_step)
	add_child(_timer)


func _ready() -> void:
	_timer.start(HOLD)


func _step() -> void:
	frame = (frame + 1) % FRAMES
	@warning_ignore("integer_division")
	_strip.region.position = Vector2(frame % COLUMNS, frame / COLUMNS) * FRAME
	_timer.start(HOLD if frame == FRAMES - 1 else STEP)
