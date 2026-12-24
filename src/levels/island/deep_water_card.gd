class_name DeepWaterCard
extends CanvasLayer
## How Deep Water begins (owner, 2026-12-24): you came to kill a trafficker,
## the house is empty, and it was never his party. The name of the place over
## the first seconds, and three transmissions from the Handler while the boat
## unloads. The game doesn't wait for any of it.

const HOLD: float = 5.2
const FOLLOW_UPS: Array[StringName] = [&"island_bait", &"island_deep"]

## Sandbox has nobody else to call the Handler (a Survival run opens the
## channel itself, on its first wave).
var _opens_channel: bool = false
var _asked: bool = false


func _init(opens_channel: bool = false) -> void:
	_opens_channel = opens_channel
	name = "DeepWaterCard"
	layer = 6


func _ready() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	box.position = Vector2(84.0 + Settings.hud_insets.x, 290.0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var mark: TextureRect = TextureRect.new()
	mark.texture = preload("res://assets/levels/island/title.png")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	mark.custom_minimum_size = Vector2(210.0, 105.0)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(mark)
	var title: Label = RunUi.label("DEEP WATER", 58)
	title.add_theme_font_override("font", RunUi.title_font())
	box.add_child(title)
	var rule: ColorRect = ColorRect.new()
	rule.color = RunUi.C_FOCUS
	rule.custom_minimum_size = Vector2(0.0, 3.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	box.add_child(RunUi.label("Private island off Hainan, 14:20", 20, RunUi.C_TEXT))
	for l: Node in box.get_children():
		if l is Label:
			(l as Label).add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
			(l as Label).add_theme_constant_override("shadow_offset_y", 2)
	box.modulate.a = 0.0
	var tw: Tween = create_tween().set_ignore_time_scale(true)
	tw.tween_interval(0.7)
	tw.tween_property(box, "modulate:a", 1.0, 0.7)
	tw.tween_interval(HOLD)
	tw.tween_property(box, "modulate:a", 0.0, 1.1)
	tw.tween_callback(box.hide)
	RadioDirector.subtitle_changed.connect(_on_radio)
	if _opens_channel:
		RadioDirector.begin_run("island")
		RadioDirector.queue_line(&"intro_island", RadioDirector.Priority.INTRO)


## The rest of the story goes out right behind the first line.
func _on_radio(text: String) -> void:
	if text == "" or _asked:
		return
	_asked = true
	for key: StringName in FOLLOW_UPS:
		RadioDirector.queue_line(key, RadioDirector.Priority.INTRO)
