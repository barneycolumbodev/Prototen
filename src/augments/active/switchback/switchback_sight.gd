class_name SwitchbackSight
extends CanvasLayer
## What the cuff shows while LB is held: two chevrons on the marked man, the
## hazard you'd be leaving him in, and for the first few swaps the word for
## what letting go does. Nothing is drawn while LB is up. The reticle and the
## man's outline stay clear (docs/polish-plan.md B7).

const Instrument := preload("res://src/ui/instrument.gd")
const CYAN := Color(0.38, 0.94, 1)
const AMBER := Color(1.0, 0.72, 0.3)
## Swaps before the words fade to the chevrons.
const TEACH := 3
const WORD_S := 0.7

static var swaps := 0

var part: Switchback
var _ink := Control.new()
var _shown: CharacterBody3D
var _word := 0.0
var _miss := 0.0
var _miss_text := ""
var _t := 0.0


func _ready() -> void:
	layer = 5
	hide()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink.draw.connect(_draw_sight)
	add_child(_ink)


## Let go with nobody to swap with.
func miss(no_room: bool) -> void:
	_miss = 0.8
	_miss_text = "NO ROOM" if no_room else "NOBODY MARKED"


func _process(delta: float) -> void:
	var real := TimeControl.real_delta(delta)
	_t += real
	_miss = maxf(0.0, _miss - real)
	_word = maxf(0.0, _word - real)
	if part.target != _shown:
		_shown = part.target
		_word = WORD_S
	visible = part.player.camera().current and (part.is_running() or _miss > 0.0)
	if visible:
		_ink.queue_redraw()


func _draw_sight() -> void:
	var centre := _ink.get_viewport_rect().size * 0.5
	if not part.is_running():
		_badge(centre + Vector2.DOWN * 62.0, "", _miss_text, Color(AMBER, minf(1.0, _miss * 3.0)))
		return
	var cam := part.player.camera()
	var who := part.target
	if not is_instance_valid(who):
		# Searching: the pair waits either side of the reticle.
		_chevrons(centre, 46.0 + 3.0 * sin(_t * 6.0), 0.55)
		if part.no_room:
			_badge(centre + Vector2.DOWN * 62.0, "", "NO ROOM", AMBER)
		return
	var points: PackedVector3Array = who.call(&"aim_points")
	if points.size() < 2 or cam.is_position_behind(points[1]):
		return
	var at := cam.unproject_position(points[1])
	_chevrons(at, clampf(at.distance_to(cam.unproject_position(points[0])) * 0.94, 20.0, 65.0) + 2.0 * sin(_t * 6.0), 1.0)
	var alert := part.hazard()
	var words := swaps < TEACH or _word > 0.0
	if not alert.is_empty():
		_badge(centre + Vector2.DOWN * 62.0, Glyphs.of(Augments.USE) if words else "", "LET GO   /   " + alert if words else alert, AMBER)
	elif words:
		_badge(centre + Vector2.DOWN * 62.0, Glyphs.of(Augments.USE), "LET GO TO SWAP", CYAN)


## Cyan goes, amber comes: the colours on the cuff's own dial.
func _chevrons(at: Vector2, radius: float, alpha: float) -> void:
	for side: int in [-1, 1]:
		var tip := at + Vector2(side * radius, 0.0)
		var line := PackedVector2Array([tip + Vector2(side * 6.0, -7.0), tip, tip + Vector2(side * 6.0, 7.0)])
		_ink.draw_polyline(line, Color(0, 0, 0, 0.72 * alpha), 5.0, true)
		_ink.draw_polyline(line, Color(CYAN if side < 0 else AMBER, alpha), 2.5, true)


func _badge(at: Vector2, button: String, words: String, ink: Color) -> void:
	var font: Font = Instrument.FACE
	var text := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var key := 0.0 if button.is_empty() else 36.0
	var x := roundf(at.x - (text + key) * 0.5)
	Instrument.plate(_ink, Rect2(x - 9.0, at.y - 13.0, text + key + 18.0, 26.0), Color(Instrument.INK, 0.8 * ink.a))
	if key > 0.0:
		Instrument.key(_ink, Rect2(x, at.y - 10.0, key - 8.0, 20.0), button, ink, 14)
	_ink.draw_string(font, Vector2(x + key, at.y + 6.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
