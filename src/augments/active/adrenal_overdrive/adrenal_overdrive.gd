class_name AdrenalOverdrive
extends ActivePart

var cfg: AdrenalOverdriveData
var _pulse: ColorRect
var _beat: float = 0.0


func _ready() -> void:
	super._ready()
	cfg = data as AdrenalOverdriveData
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_pulse = ColorRect.new()
	_pulse.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://src/augments/active/adrenal_overdrive/pulse.gdshader")
	_pulse.material = mat
	_pulse.hide()
	layer.add_child(_pulse)


func offline_reason() -> String:
	return "overheated" if body and body.overheated() else super.offline_reason()


func _on_start() -> void:
	body.set_stat_scale(&"move_speed", cfg.speed_mul)
	body.set_stat_scale(&"handling", cfg.handling_mul)
	body.set_stat_scale(&"reload_speed", cfg.reload_mul)
	player.fire_rate_scale = cfg.fire_rate_mul
	player.flinch_scale = cfg.flinch_mul
	_beat = 0.0
	_pulse.show()
	_on_active(0.0)


func _on_active(real: float) -> void:
	if body.overheated() or body.brownout():
		stop()
		return
	_beat -= real
	if _beat <= 0.0:
		_beat = 0.41
		Sfx.play_ui(&"ad9_beat", -7.0, 0.02)
	_pulse.modulate.a = 0.38 + 0.62 * pow(_beat / 0.41, 3.0)


func _on_stop() -> void:
	for key: StringName in [&"move_speed", &"handling", &"reload_speed"]:
		body.set_stat_scale(key, 1.0)
	player.fire_rate_scale = 1.0
	player.flinch_scale = 1.0
	_pulse.hide()
