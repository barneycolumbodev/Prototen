class_name WhipHUD
extends Control
## Two ticks show the crossing plane, a hollow ring marks handle direction.
## Range is advisory. No target or distance is passed back to the solver.
const LIGHT := Color(0.87, 0.95, 1)
const AMBER := Color(1, 0.73, 0.33)
const EDGE := Color(0.01, 0.035, 0.05, 0.9)

var part: Whip
var _font: FontVariation
var _probe := PhysicsRayQueryParameters3D.new()
var _timer: float
var _range: int
var _hint: float
var _owner: String
var _previous: ActivePart.State = ActivePart.State.IDLE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = RunUi.title_font()
	_font.spacing_glyph = 2
	_probe.collision_mask = WhipSimulation.SOLID | Ballistics.LAYER_HITBOX
	hide()


func refresh(w: Whip, delta: float) -> void:
	if w == null or not w.is_running() or not w.can_input():
		hide()
		part = null
		return
	if part != w or _previous != w.state:
		_hint = 5.0
		_timer = 0.0
		_previous = w.state
	part = w
	show()
	var real: float = TimeControl.real_delta(delta)
	_timer -= real
	_hint -= real
	var player: Player = w.player
	var left: ActivePart = player.hands[&"left"] as ActivePart if player.hands.has(&"left") else null
	_owner = ""
	if left and left.is_running() and (left is MeshArm or left is Setae):
		var rt: String = w.data.short_name if w.owns_fire() else left.data.short_name
		var lt: String = w.data.short_name if player.augments.owns_trigger(w, &"aim") else left.data.short_name
		_owner = Glyphs.say("LT  %s    RT  %s") % [lt, rt]
	if _timer <= 0.0:
		_timer = 0.1
		var cam: Camera3D = player.camera()
		_probe.from = cam.global_position
		_probe.to = _probe.from - cam.global_basis.z * 24.0
		var res: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(_probe)
		_range = 0
		if not res.is_empty():
			var collider: Object = res.collider
			if collider is HitboxPart or collider is AerosolCan:
				var at: Vector3 = res.position
				_range = 1 if w.root().distance_to(at) <= w.cfg.length else -1
	queue_redraw()


func _tick(a: Vector2, b: Vector2, color: Color) -> void:
	draw_line(a, b, EDGE, 4.0, true)
	draw_line(a, b, color, 2.0, true)


func _draw() -> void:
	if not is_instance_valid(part) or not part.is_running():
		return
	var center: Vector2 = size * 0.5
	var direction: Vector2 = part.attack_direction()
	var color: Color = ReticleStyle.SEAGLASS if _range == 1 else LIGHT
	if part.controller.buffered:
		color = AMBER
	elif not part.lash_ready():
		color.a = 0.52
	var gap: float = lerpf(16.0, 6.0, part.lash_progress())
	draw_circle(center, 2.6, EDGE)
	draw_circle(center, 1.5, color)
	for sign_dir: float in [-1.0, 1.0]:
		var side: Vector2 = direction * sign_dir
		_tick(center + gap * side, center + (gap + (3 if _range < 0 else 7)) * side, color)
		if _range < 0:
			_tick(center + (gap + 6) * side, center + (gap + 8) * side, color)
	if part.is_steering():
		var cam: Camera3D = part.player.camera()
		var angle: Vector2 = part.controller.aim
		var scale_px: float = center.y / tan(deg_to_rad(cam.fov * 0.5))
		var at: Vector2 = center + Vector2(tan(angle.x), -tan(angle.y) / cos(angle.x)) * scale_px
		draw_circle(at, 6, EDGE, false, 3.0, true)
		draw_circle(at, 6, color, false, 1.4, true)
	if part.state == ActivePart.State.ACTIVE and (part.is_steering() or part.controller.damaging()):
		_bead_arrow(center)
	var pad := Settings.hud_insets
	var edge := size - Vector2(30 + pad.z, 30 + pad.w)
	var font: Font = _font
	var legend: String = "MW-7    %.1f m" % part.cfg.length
	draw_string_outline(font, edge - Vector2(360, 0), legend, HORIZONTAL_ALIGNMENT_RIGHT, 360, 25, 4, EDGE)
	draw_string(font, edge - Vector2(360, 0), legend, HORIZONTAL_ALIGNMENT_RIGHT, 360, 25, LIGHT)
	var hint: String = _owner
	if hint.is_empty() and _hint > 0.0:
		hint = Glyphs.say("LT  STEER    RT  LASH" if not part.is_steering() else "RT  LASH FROM STICK SIDE")
	if not hint.is_empty():
		var pos: Vector2 = edge - Vector2(360, 34)
		draw_string_outline(font, pos, hint, HORIZONTAL_ALIGNMENT_RIGHT, 360, 15, 4, EDGE)
		draw_string(font, pos, hint, HORIZONTAL_ALIGNMENT_RIGHT, 360, 15, ReticleStyle.SEAGLASS)


func _bead_arrow(center: Vector2) -> void:
	var cam: Camera3D = part.player.camera()
	var bead: Vector3 = part.pts[-1]
	var direction: Vector2 = cam.unproject_position(bead) - center
	if cam.is_position_behind(bead):
		direction = -direction
	elif Rect2(Vector2.ZERO, size).has_point(center + direction):
		return
	var pad := Settings.hud_insets
	var boundary := center - Vector2(26, 28) - Vector2(pad.z if direction.x > 0 else pad.x, pad.w if direction.y > 0 else pad.y)
	var tip: Vector2 = center + direction * minf(boundary.x / maxf(absf(direction.x), 0.01), boundary.y / maxf(absf(direction.y), 0.01))
	var col := Color(LIGHT, clampf(part.tip_speed() / 40.0, 0.45, 1.0))
	for angle: float in [-0.48, 0.48]:
		_tick(tip, tip - direction.normalized().rotated(angle) * 11.0, col)
