class_name HudStyle
extends RefCounted
## What the options do to the HUD (docs/polish-plan.md F4): how big its text
## is, what colour hits and enemies are marked in, how subtitles look.
## Settings.apply() works it out once; the HUD only reads.

## Settings.mark_colors: a hit, a headshot, a kill, armour, and an enemy
## (his marker, and the crosshair on him). The second set keeps its two hues
## apart for red-green colour blindness, the third is the brightest.
const MARKS: Array[Dictionary] = [
	{&"hit": Color.WHITE, &"headshot": Color(1.0, 0.78, 0.25), &"kill": Color(1.0, 0.22, 0.18), &"armor": Color(0.55, 0.75, 1.0),
			&"enemy": Color(1.0, 0.16, 0.12), &"sight": Color(0.86, 0.08, 0.24)},
	{&"hit": Color.WHITE, &"headshot": Color(0.36, 0.74, 1.0), &"kill": Color(1.0, 0.56, 0.08), &"armor": Color(0.68, 0.74, 0.82),
			&"enemy": Color(1.0, 0.56, 0.08), &"sight": Color(1.0, 0.5, 0.05)},
	{&"hit": Color.WHITE, &"headshot": Color(0.2, 0.96, 1.0), &"kill": Color(1.0, 0.94, 0.1), &"armor": Color(0.8, 0.8, 0.8),
			&"enemy": Color(1.0, 0.94, 0.1), &"sight": Color(1.0, 0.94, 0.1)},
]
const TEXT_SCALES: Array[float] = [1.0, 1.2, 1.4]
const SUBTITLE_PX: Array[int] = [18, 23, 28]

static var marks: Dictionary = MARKS[0]
static var enemy: Color = MARKS[0][&"enemy"]
static var sight: Color = MARKS[0][&"sight"]
static var text: float = 1.0
static var subtitle_px: int = SUBTITLE_PX[0]
static var subtitle_back: int = 1


static func apply(mark_colors: int, hud_text: int, subtitle_size: int, back: int) -> void:
	marks = MARKS[mark_colors]
	enemy = marks[&"enemy"]
	sight = marks[&"sight"]
	text = TEXT_SCALES[hud_text]
	subtitle_px = SUBTITLE_PX[subtitle_size]
	subtitle_back = back


## A HUD font size at the text size the player picked.
static func px(size: int) -> int:
	return roundi(size * text)


static func mark(kind: StringName) -> Color:
	return marks.get(kind, Color.WHITE)


## What's behind a subtitle: nothing, a soft plate, or a solid one.
static func subtitle_box() -> StyleBox:
	if subtitle_back == 0:
		return StyleBoxEmpty.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(RunUi.C_INK, 0.62 if subtitle_back == 1 else 0.96)
	box.set_corner_radius_all(3)
	box.content_margin_left = 14
	box.content_margin_right = 14
	# Two lines have to fit over the weapon wheel.
	box.content_margin_top = 0
	box.content_margin_bottom = 2
	return box
