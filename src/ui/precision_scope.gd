class_name PrecisionScope
extends Control
## One eye-box overlay and a first-focal-plane graticule. Sway moves the
## occlusion, never the zero. Cache the drawing between changes to the sight.

const GLASS := preload("res://src/ui/scope_glass.gdshader")
const INK := Color(0.014, 0.019, 0.022, 0.94)
const EDGE := Color(0.86, 0.92, 0.92, 0.38)
const PHOSPHOR := Color(0.63, 0.93, 0.83)
var _glass := ShaderMaterial.new()
var _offset := Vector4.ZERO
var _fov := 0.0
var _power := 0.0
var _metres := -1
var _dot := Color.WHITE
var _reveal := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mask := ColorRect.new()
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.show_behind_parent = true
	_glass.shader = GLASS
	mask.material = _glass
	add_child(mask)
	resized.connect(queue_redraw)


func refresh(w: PlayerWeapon, amount: float, fov: float, lit: Color) -> void:
	var active: bool = amount > 0.001 and w.data.scope_reticle == &"mil"
	visible = active
	if not active:
		return
	var sway: Vector3 = w.motion.sway.value
	var kick: Vector3 = w.cam_recoil.value
	var drift := Vector2(-sway.y, sway.z) * 0.16 + Vector2(-kick.y, kick.x) * 0.046
	drift += Vector2(w.motion.bob.x, -w.motion.bob.y) * 6.0
	drift = drift.limit_length(0.16)
	var eye := Vector4(drift.x, drift.y, amount, w.data.scope_eyepiece)
	var reveal := smoothstep(0.62, 0.98, amount)
	var metres: int = roundi(w.sight_range)
	var redraw: bool = absf(_fov - fov) > 0.01 or _power != w.data.optic_magnification \
			or _metres != metres or _dot != lit or _reveal != reveal or _offset.w != eye.w
	if _offset.distance_squared_to(eye) > 0.000001 or _offset.z != amount:
		_glass.set_shader_parameter(&"eye", eye)
		_offset = eye
	if redraw:
		_fov = fov
		_power = w.data.optic_magnification
		_metres = metres
		_dot = lit
		_reveal = reveal
		queue_redraw()


func _draw() -> void:
	if _reveal <= 0.0:
		return
	var c := size * 0.5
	var r := size.y * _offset.w
	var focal := c.y / tan(deg_to_rad(_fov) * 0.5)
	var ink := Color(INK, INK.a * _reveal)
	var edge := Color(EDGE, EDGE.a * _reveal)
	var lit := Color(_dot, _reveal)
	var reach := r * 0.78
	var gap := maxf(6.0, r * 0.023)
	var lines := PackedVector2Array()
	# Four tapered posts, fine open centre. Ticks at true angular intervals
	# stay readable on a 720p display even when the player changes the power.
	var step: int = 2 if focal * 0.001 >= 2.8 else 5
	for axis: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var side: Vector2 = axis.orthogonal()
		var shoulder: Vector2 = c + axis * reach
		var tip: Vector2 = c + axis * (reach - 10.0)
		var end: Vector2 = c + axis * r * 0.91
		draw_colored_polygon(PackedVector2Array([tip, shoulder + side * 3.0, end + side * 3.0,
				end - side * 3.0, shoulder - side * 3.0]), ink)
		lines.append(c + axis * gap)
		lines.append(tip)
		for i: int in range(step, 101, step):
			var x := focal * tan(i * 0.001)
			if x >= reach - 16.0:
				break
			if x < gap + 3.0:
				continue
			var tick := c + axis * x
			var h: float = 7.0 if i % 10 == 0 else 3.0
			lines.append(tick + side * h)
			lines.append(tick - side * h)
			if axis == Vector2.DOWN and i % 10 == 0:
				_text(tick + Vector2(18, 4), str(i), 11, Color(PHOSPHOR, _reveal))
	draw_multiline(lines, edge, 2.4, true)
	draw_multiline(lines, ink, 1.15, true)
	draw_circle(c, 4.2, Color(lit, 0.21 * _reveal), true, -1.0, true)
	draw_circle(c, 2.8, ink, true, -1.0, true)
	draw_circle(c, 1.8, lit, true, -1.0, true)
	for s: float in [-1.0, 1.0]:
		draw_line(c + Vector2(s * gap, 0), c + Vector2(s * (gap + 6.0), 0), lit, 1.6, true)
	# A pair of small readouts in the lower quadrants keeps the centre clear.
	var range_text := "%03d M" % _metres if _metres >= 0 else "--- M"
	var zoom_text := "%.1f×" % _power
	for s: float in [-1.0, 1.0]:
		var at := c + Vector2(s * 0.36, 0.51) * r
		draw_rect(Rect2(at - Vector2(39, 12), Vector2(78, 24)), Color(0.015, 0.036, 0.04, 0.64 * _reveal))
		draw_line(at + Vector2(-39, 12), at + Vector2(39, 12), Color(PHOSPHOR, 0.56 * _reveal), 1.0)
		_text(at + Vector2(0, 5), zoom_text if s < 0 else range_text, 15, Color(PHOSPHOR, _reveal))


func _text(at: Vector2, value: String, px: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var pos := (at - Vector2(36, 0)).round()
	draw_string_outline(font, pos, value, HORIZONTAL_ALIGNMENT_CENTER, 72, px, 3, Color(INK, _reveal))
	draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_CENTER, 72, px, color)
