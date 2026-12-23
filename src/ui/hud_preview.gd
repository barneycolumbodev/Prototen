class_name HudPreview
extends Control
## A strip of HUD on the options page that shows what each choice does
## (docs/polish-plan.md F4): the colours, the text size, a subtitle on its
## background, over a light and a dark half. Drawn when an option changes.

const Instrument := preload("res://src/ui/instrument.gd")
const LINE: String = "Gunman:  He's behind the crates!"


func _init() -> void:
	custom_minimum_size = Vector2(0, 176)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _draw() -> void:
	var font: Font = Instrument.FACE
	draw_rect(Rect2(Vector2.ZERO, size), Color("22313a"))
	draw_rect(Rect2(size.x * 0.5, 0, size.x * 0.5, size.y), Color("a9a48f"))
	# The four hits and the marker over a man.
	var kinds: Array[StringName] = [&"hit", &"headshot", &"kill", &"armor"]
	var words: Array[String] = ["HIT", "HEAD", "KILL", "ARMOUR"]
	for i: int in kinds.size():
		var c := Vector2(size.x * (0.07 + 0.12 * i), 40)
		_cross(c, 11.0, HudStyle.mark(kinds[i]))
		_centred(font, c + Vector2(0, 44), words[i], HudStyle.px(16), Color.WHITE)
	var at := Vector2(size.x * 0.68, 50)
	var tip := PackedVector2Array([at + Vector2(-15, -18), at + Vector2(0, -10), at + Vector2(15, -18), at + Vector2(0, 2)])
	draw_colored_polygon(tip, HudStyle.enemy)
	tip.append(tip[0])
	draw_polyline(tip, Color(0, 0, 0, 0.75), 2.0, true)
	_centred(font, at + Vector2(0, 34), "14 m", HudStyle.px(22), Color.WHITE)
	# A prompt.
	var cap := 22.0 * HudStyle.text
	var w := Instrument.key_width("RB", cap)
	var words_w := font.get_string_size("CLINCH", HORIZONTAL_ALIGNMENT_LEFT, -1, HudStyle.px(18)).x
	var x := size.x * 0.87 - (w + words_w + 8) * 0.5
	Instrument.plate(self, Rect2(x - 6, 46 - cap * 0.68, w + words_w + 20, cap * 1.36))
	Instrument.key(self, Rect2(x, 46 - cap * 0.5, w, cap), "RB", Instrument.PAPER, HudStyle.px(16))
	draw_string(font, Vector2(x + w + 8, 46 + HudStyle.px(18) * 0.34), "CLINCH", HORIZONTAL_ALIGNMENT_LEFT, -1, HudStyle.px(18), Instrument.PAPER)
	# A subtitle, as CombatHud writes it.
	var px := HudStyle.subtitle_px
	var said: Font = ThemeDB.fallback_font
	var tw := said.get_string_size(LINE, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var base := Vector2((size.x - tw) * 0.5, size.y - 22)
	draw_style_box(HudStyle.subtitle_box(), Rect2(base - Vector2(14, px * 1.07), Vector2(tw + 28, px * 1.36 + 2)))
	if HudStyle.subtitle_back == 0:
		draw_string_outline(said, base, LINE, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color.BLACK)
	draw_string(said, base, LINE, HORIZONTAL_ALIGNMENT_LEFT, -1, px, RunUi.C_GOLD)


func _cross(c: Vector2, r: float, col: Color) -> void:
	for i: int in 4:
		var d := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
		draw_line(c + d * r * 0.45, c + d * r * 1.3, Color(0, 0, 0, 0.8), 5.0, true)
		draw_line(c + d * r * 0.45, c + d * r * 1.3, col, 2.6, true)


func _centred(font: Font, at: Vector2, text: String, px: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.75))
	draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
