class_name ActiveReloadView
extends Control
## Temporary top-right meter. White cursor, seaglass fast zone, violet core.
## The confirmation can outlive the bar on a short reload.

const Instrument := preload("res://src/ui/instrument.gd")
const WIDTH: float = 324.0
const BAR: float = WIDTH - 32.0
const SEA: Color = RunUi.C_ACCENT
const VIOLET: Color = Color("d5abff")
const RED: Color = Color("ff745d")

var _gun: GunMechanism
var _flash: float = 0.0
var _icon: TextureRect
var _title: FontVariation


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(WIDTH, 94)
	set_anchors_preset(PRESET_TOP_RIGHT)
	position = Vector2(get_parent_area_size().x - WIDTH - 24.0, 24.0)
	visible = false
	add_to_group(&"reload_meter")
	_title = RunUi.title_font()
	_title.spacing_glyph = 1
	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.position = Vector2(WIDTH - 112, 10)
	_icon.size = Vector2(96, 38)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/ui/reload_icon.gdshader")
	_icon.material = mat
	add_child(_icon)


func flash() -> void:
	_flash = GunMechanism.ACTIVE.banner_seconds


func refresh(weapon: PlayerWeapon, delta: float) -> void:
	var m: GunMechanism = weapon.mechanism
	if m != _gun or m.timing != GunMechanism.Timing.PERFECT:
		_flash = 0.0
		_gun = m
	var show_bar: bool = weapon.is_reloading() and weapon.hold_fire == &"none"
	visible = (show_bar or _flash > 0.0) and not weapon.stowed and not weapon.is_switching() and not weapon.is_melee_stowed()
	if not visible:
		_flash = 0.0
		return
	_flash = maxf(0.0, _flash - TimeControl.real_delta(delta))
	modulate.a = 1.0 if show_bar else smoothstep(0.0, 0.2, _flash)
	_icon.visible = show_bar
	_icon.texture = m.data.icon
	_icon.modulate = _accent()
	queue_redraw()


func _accent() -> Color:
	match _gun.timing:
		GunMechanism.Timing.PERFECT:
			return VIOLET
		GunMechanism.Timing.MISSED:
			return RED
	return SEA


func _draw() -> void:
	var accent: Color = _accent()
	var bar: bool = _icon.visible
	var h: float = size.y if bar else 58.0
	var pulse: float = smoothstep(GunMechanism.ACTIVE.banner_seconds - 0.20, GunMechanism.ACTIVE.banner_seconds, _flash)
	Instrument.plate(self, Rect2(0, 0, WIDTH, h), RunUi.C_GLASS.lerp(Color(0.33, 0.12, 0.58, 0.95), pulse), 12.0)
	draw_line(Vector2(13, 1), Vector2(WIDTH, 1), Color(accent, 0.55), 2)
	draw_line(Vector2(1, 13), Vector2(1, 46), accent, 3)
	var title: String = "ACTIVE RELOAD"
	var sub: String = _gun.data.display_name
	match _gun.timing:
		GunMechanism.Timing.PERFECT:
			title = "NANITE OVERDRIVE"
			sub = _gun.data.overdrive_name if _gun.data.overdrive_name != "" else "Perfect reload"
		GunMechanism.Timing.FAST:
			title = "FAST RELOAD"
		GunMechanism.Timing.MISSED:
			title = "RELOAD STALLED" if _gun.stall_left > 0.0 else "RECOVERING"
			if _gun.stall_left > 0.0:
				sub = "%.1f s" % (ceilf(_gun.stall_left * 10.0) * 0.1)
	var waiting := _gun.timing == GunMechanism.Timing.WAITING and bar
	var key_w := Instrument.key_width("X", 24)
	var title_x := 24 + key_w if waiting else 16.0
	if waiting:
		Instrument.key(self, Rect2(16, 6, key_w, 24), "X", SEA, 17)
	draw_string(_title, Vector2(title_x, 25), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, accent.lerp(Color.WHITE, pulse))
	draw_string(ThemeDB.fallback_font, Vector2(16, 45), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, RunUi.C_TEXT)
	if not bar:
		return
	var x: float = 16.0 + BAR * _gun.reload_progress()
	draw_rect(Rect2(15, 60, BAR + 2, 15), Color.BLACK)
	draw_rect(Rect2(16, 61, BAR, 13), Color("424c54"))
	draw_rect(Rect2(16, 61, x - 16, 13), Color(accent, 0.4))
	if waiting:
		var fast: float = BAR * _gun.fast_window()
		var perfect: float = BAR * _gun.perfect_window()
		draw_rect(Rect2(WIDTH * 0.5 - fast, 61, fast * 2, 13), SEA)
		draw_rect(Rect2(WIDTH * 0.5 - perfect, 58, perfect * 2, 19), Color("9953db"))
		draw_rect(Rect2(WIDTH * 0.5 - perfect + 2, 60, perfect * 2 - 4, 15), Color("f4e4ff"))
	for i: int in 11:
		var tx: float = 16.0 + BAR * i / 10.0
		draw_line(Vector2(tx, 79), Vector2(tx, 84 if i % 5 == 0 else 81), Color(accent, 0.7), 1)
	draw_rect(Rect2(x - 3, 55, 6, 25), Color.BLACK)
	draw_rect(Rect2(x - 1.5, 55, 3, 25), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 6, 51), Vector2(x + 6, 51), Vector2(x, 58)]), Color.WHITE)
