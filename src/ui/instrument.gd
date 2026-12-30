extends RefCounted
## Common drawing tools for the operative's instruments. All geometry lives
## on the native canvas, independent of the world's adaptive render scale.

const FACE: Font = RunUi.DISPLAY
const INK := RunUi.C_INK
const GLASS := Color(INK, 0.82)
const AMBER := RunUi.C_FOCUS
const PAPER := RunUi.C_TEXT
const STEEL := RunUi.C_DIM
const SEA := RunUi.C_ACCENT
const ALERT := Color("ff795f")


static func plate(view: CanvasItem, area: Rect2, color: Color = GLASS, cut: float = 7.0) -> void:
	var a := area.position
	var b := area.end
	view.draw_colored_polygon(PackedVector2Array([a + Vector2.RIGHT * cut, Vector2(b.x, a.y),
			b + Vector2.UP * cut, b + Vector2.LEFT * cut, Vector2(a.x, b.y), a + Vector2.DOWN * cut]), color)


## A solid keycap separates the button from the verb, including on snow,
## muzzle flashes and bright sky where a hollow outline can disappear.
## `button` is a default name ("RB", or "LT+RB"); the picture is of whatever
## that action is on now (Glyphs). Ask key_width() for the room it needs.
static func key(view: CanvasItem, area: Rect2, button: String, tint: Color, px: int = 15) -> void:
	var x := area.position.x
	for part: String in button.split("+"):
		var shown := Glyphs.play(part)
		var w := Glyphs.cap_width(shown, area.size.y) if button.contains("+") else area.size.x
		Glyphs.draw_cap(view, Rect2(x, area.position.y, w, area.size.y), shown, FACE, px, tint, INK)
		x += w + 3.0


static func key_width(button: String, height: float) -> float:
	var w := -3.0
	for part: String in button.split("+"):
		w += Glyphs.cap_width(Glyphs.play(part), height) + 3.0
	return w
