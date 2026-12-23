class_name RadioHud
extends PanelContainer
## A passive comms strip. Combat stacks the tag over the message. The
## Field Terminal places them side by side above its scrollable content.

var _body: Label
var _wave: Waveform
var _inline: bool
var _style: StyleBoxFlat


class Waveform:
	extends Control
	var t: float = 0.0

	func _process(delta: float) -> void:
		t += TimeControl.real_delta(delta)
		queue_redraw()

	func _draw() -> void:
		for i: int in 5:
			var height: float = 4.0 + 11.0 * absf(sin(t * (7.0 + i) + i * 1.7))
			draw_rect(Rect2(i * 5, (size.y - height) * 0.5, 3, height), RunUi.C_ACCENT)


func _init(inline: bool = false) -> void:
	_inline = inline
	name = "RadioHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(RunUi.C_INK, 0.9)
	_style = style
	style.border_color = RunUi.C_ACCENT
	style.border_width_left = 3
	style.set_content_margin_all(8.0)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	add_theme_stylebox_override("panel", style)
	var layout: BoxContainer = HBoxContainer.new() if inline else VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation", 16 if inline else 2)
	add_child(layout)
	var tag: HBoxContainer = HBoxContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_constant_override("separation", 10)
	layout.add_child(tag)
	_wave = Waveform.new()
	_wave.custom_minimum_size = Vector2(24, 16)
	_wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(_wave)
	tag.add_child(RunUi.heading("HANDLER   /   OVERWATCH", 16, RunUi.C_ACCENT))
	_body = RunUi.label("", 16, RunUi.C_TEXT, true)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(_body)
	if not inline:
		position.x = 24
		_body.custom_minimum_size.x = 764
		custom_minimum_size.x = 792
		minimum_size_changed.connect(reset_size)


func _ready() -> void:
	if not _inline:
		Settings.hud_insets_changed.connect(_move_panel)
		_move_panel()
	RadioDirector.subtitle_changed.connect(_update_message)
	Settings.changed.connect(_restyle)
	_restyle()
	_update_message(RadioDirector.subtitle)


## The subtitle options (HudStyle). None leaves the strip's edge and text only.
func _restyle() -> void:
	_style.bg_color.a = 0.9 if _inline else [0.0, 0.8, 0.97][HudStyle.subtitle_back]
	var bare: bool = HudStyle.subtitle_back == 0 and not _inline
	_body.add_theme_constant_override("outline_size", 5 if bare else 0)
	_body.add_theme_color_override("font_outline_color", Color.BLACK)
	_body.add_theme_font_size_override("font_size", HudStyle.subtitle_px - 2)


func fit_width(available: float) -> void:
	var w := clampf(available, 219.0, 792.0)
	_body.custom_minimum_size.x = w - 28.0
	custom_minimum_size.x = w
	reset_size()


func _move_panel() -> void:
	position.x = 24 + Settings.hud_insets.x
	position.y = (192 if Settings.overlay_visible else 172) + Settings.hud_insets.y


func _update_message(text: String) -> void:
	visible = not text.is_empty() and _inline == RadioDirector.terminal_open
	_wave.set_process(visible)
	_body.text = text
	_body.add_theme_font_size_override("font_size", HudStyle.subtitle_px - 2)
	if visible and not _inline:
		# The longest boss warning still fits two lines on the 720p canvas.
		_move_panel()
		if text.length() > 160:
			_body.add_theme_font_size_override("font_size", HudStyle.subtitle_px - 3)
		reset_size()
		modulate.a = 0.45
		create_tween().set_ignore_time_scale(true).tween_property(self, "modulate:a", 1.0, 0.12)
