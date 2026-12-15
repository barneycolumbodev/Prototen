class_name WaveObjective
extends StaticBody3D
## One optional contract per themed wave at most. It never counts as an
## enemy. The director snapshots completion exactly once at settlement.

enum Kind { THEME, JAMMER, HOLD }

var kind: Kind = Kind.THEME
var cfg: SurvivalConfig
var player: Player
var theme: String
var completed: bool = false
var health: float
var held: float = 0.0
var inside: bool = false
var _hud: Marker
var _elapsed: float = 0.0


func setup(wave: int, config: SurvivalConfig, operative: Player) -> void:
	cfg = config
	player = operative
	theme = SurvivalWaves.theme(wave)
	kind = Kind.JAMMER if wave == 12 else (Kind.HOLD if wave == 16 else Kind.THEME)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_hud = Marker.new()
	_hud.objective = self
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_hud)
	if kind == Kind.THEME:
		return
	var at: Vector3 = cfg.jammer_at if kind == Kind.JAMMER else cfg.drop_at
	global_position = GrenadierLob.ground(get_world_3d().direct_space_state, at)
	if kind == Kind.JAMMER:
		collision_layer = Ballistics.LAYER_HITBOX
		set_meta(&"surface", &"armor_plate")
		set_meta(&"stops_rounds", true)
		health = cfg.jammer_health
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.82, 1.1, 0.5)
		cs.shape = shape
		cs.position.y = 0.55
		add_child(cs)
		FieldKit.fit(self, &"Relay", Vector3.UP * 0.56).scale = Vector3.ONE * 2.1
	else:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.outer_radius = cfg.hold_radius
		torus.inner_radius = cfg.hold_radius - 0.11
		torus.rings = 48
		torus.ring_segments = 6
		ring.mesh = torus
		ring.position.y = 0.08
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = RunUi.C_ACCENT
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)


func _process(delta: float) -> void:
	_elapsed += delta
	if kind == Kind.THEME or completed:
		if _elapsed > 4.0:
			_hud.hide()
			set_process(false)
		return
	var offset: Vector3 = player.global_position - global_position
	if kind == Kind.JAMMER:
		inside = offset.length() <= cfg.jammer_radius
		player.body.recharge_jammed = inside
	else:
		inside = Vector2(offset.x, offset.z).length() <= cfg.hold_radius and absf(offset.y) < 2.5
		if inside:
			held = minf(cfg.hold_seconds, held + delta)
			if held >= cfg.hold_seconds:
				_complete()
	_hud.queue_redraw()


func on_ballistic_hit(hit: BallisticHit) -> void:
	if completed or kind != Kind.JAMMER or hit.shooter != player:
		return
	health -= hit.damage.amount
	EventBus.target_hit.emit(&"armor", hit)
	if health <= 0.0:
		Fx._emit(&"sparks", global_position + Vector3.UP, Vector3.UP, FieldKit.BLUE, 18, 1.5)
		_complete()


func _complete() -> void:
	completed = true
	_elapsed = 0.0
	cleanup()
	Sfx.play_ui(&"headshot")
	_hud.queue_redraw()


func cleanup() -> void:
	collision_layer = 0
	hide()
	if is_instance_valid(player) and player.body:
		player.body.recharge_jammed = false


class Marker extends Control:
	var objective: WaveObjective

	func _draw() -> void:
		var obj: WaveObjective = objective
		var label: String = obj.theme
		var color: Color = RunUi.C_GOLD
		var font: Font = ThemeDB.fallback_font
		if obj.completed:
			label = "OBJECTIVE COMPLETE    +%d CREDS" % obj.cfg.objective_bonus
			color = RunUi.C_ACCENT
		elif obj.kind != Kind.THEME:
			if obj.kind == Kind.JAMMER:
				label += "    /    DESTROY JAMMER   ·   " + obj.cfg.landmark
				if obj.inside:
					color = FieldKit.BLUE
					label += "    /    RECHARGE BLOCKED"
			else:
				label += "    /    HOLD DROP ZONE    %.1f / %.0f s" % [obj.held, obj.cfg.hold_seconds]
				if obj.inside:
					color = RunUi.C_ACCENT
			_draw_target(font, obj.global_position + Vector3.UP * 1.35, color)
		var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28
		var x: float = (size.x - width) * 0.5
		draw_rect(Rect2(x, 119, width, 30), RunUi.C_GLASS)
		draw_string(font, Vector2(x, 140), label, HORIZONTAL_ALIGNMENT_CENTER, width, 16, color)
		if obj.kind == Kind.HOLD and not obj.completed:
			draw_rect(Rect2(x, 147, width * obj.held / obj.cfg.hold_seconds, 3), RunUi.C_ACCENT)

	func _draw_target(font: Font, at: Vector3, color: Color) -> void:
		var cam := get_viewport().get_camera_3d()
		if not cam:
			return
		var local: Vector3 = cam.to_local(at)
		var point: Vector2 = cam.unproject_position(at) if local.z < -0.01 else Vector2(size.x if local.x >= 0 else 0.0, size.y * 0.5)
		point = point.clamp(Vector2(48, 180), size - Vector2(48, 120))
		var diamond := PackedVector2Array([point + Vector2.UP * 11, point + Vector2.RIGHT * 9,
				point + Vector2.DOWN * 11, point + Vector2.LEFT * 9, point + Vector2.UP * 11])
		draw_polyline(diamond, RunUi.C_GLASS, 6.0)
		draw_polyline(diamond, color, 3.0)
		draw_rect(Rect2(point + Vector2(-26, 14), Vector2(52, 20)), RunUi.C_GLASS)
		var distance: String = "%.0f m" % cam.global_position.distance_to(at)
		draw_string(font, point + Vector2(-26, 29), distance, HORIZONTAL_ALIGNMENT_CENTER, 52, 14, color)
