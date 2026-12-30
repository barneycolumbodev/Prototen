class_name RequisitionSight
extends CanvasLayer
## A radio key over the scanner. Keep the crosshair and the RB cues
## below it clear. The pilot has a separate sight inside the chassis.

var part: RequisitionKey
var _ink := Control.new()
var _notice := ""
var _left := 0.0


func _ready() -> void:
	layer = 5
	hide()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink.draw.connect(_draw_sight)
	add_child(_ink)


func notify(message: String) -> void:
	_notice = message
	_left = 1.0 if not message.is_empty() else 0.0


func update_sight(real: float) -> void:
	_left = maxf(0.0, _left - real)
	visible = part.player.camera().current and not part.player.piloting and part.can_input() \
			and (_left > 0.0 or is_instance_valid(part.target))
	if visible:
		_ink.queue_redraw()


func _draw_sight() -> void:
	var cfg := part.cfg
	var vp := _ink.get_viewport_rect().size
	var robot := part.target
	if _left > 0.0:
		_badge(vp * 0.5 + Vector2.UP * 75.0, _notice, cfg.lock_color)
		return
	if not is_instance_valid(robot):
		return
	var cam := part.player.camera()
	var at := robot.head_position()
	if cam.is_position_behind(at):
		return
	var pos := cam.unproject_position(at)
	if not Rect2(Vector2.ZERO, vp).has_point(pos):
		return
	var distance := cam.global_position.distance_to(at)
	var tint := cfg.lock_color
	var label := Glyphs.say("LB   HACK   %d m") % roundi(distance)
	var fraction := 0.0
	var radius := clampf(180.0 / maxf(distance, 0.1), 14.0, 38.0)
	if part.state == ActivePart.State.ACTIVE:
		var warning := robot.link_left <= cfg.warning_s
		tint = cfg.lock_color if warning else cfg.link_color
		label = ("REVERT  %.1fs" if warning else "ALLY  %.1fs") % robot.link_left
		fraction = clampf(robot.link_left / robot.link_duration, 0.0, 1.0)
	elif part.state == ActivePart.State.DEPLOYING:
		fraction = part.blend
		label = "LINK   %d%%" % roundi(fraction * 100.0)
		radius += (1.0 - fraction) * 10.0
	# Recessed split corners close onto the scanner as the cassette reads.
	for i: int in 4:
		var side := Vector2.from_angle(i * PI * 0.5)
		var down := side.orthogonal()
		var corner := pos + (side + down) * radius
		var line := PackedVector2Array([corner - side * 8.0, corner, corner - down * 8.0])
		_ink.draw_polyline(line, Color(0, 0, 0, 0.7), 4.5, true)
		_ink.draw_polyline(line, tint, 2.0, true)
	var centre := Vector2(clampf(pos.x, 86.0, vp.x - 86.0), maxf(pos.y - radius - 25.0, 22.0))
	_badge(centre, label, tint, fraction)


func _badge(centre: Vector2, label: String, tint: Color, fraction: float = 0.0) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 46.0
	var origin := centre.round() - Vector2(width * 0.5, 13.0)
	_ink.draw_rect(Rect2(origin, Vector2(width, 26)), Color(0.012, 0.023, 0.03, 0.89))
	_ink.draw_rect(Rect2(origin, Vector2(3, 26)), tint)
	var key := origin + Vector2(13, 12)
	_ink.draw_circle(key, 4, tint, false, 2.0, true)
	_ink.draw_line(key + Vector2(4, 0), key + Vector2(15, 0), tint, 2.0)
	for i: int in [9, 13]:
		_ink.draw_line(key + Vector2(i, 0), key + Vector2(i, 4), tint, 2.0)
	_ink.draw_string(font, origin + Vector2(36, 18), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tint)
	if fraction > 0.0:
		_ink.draw_rect(Rect2(origin + Vector2(0, 23), Vector2(width * fraction, 3)), tint)
