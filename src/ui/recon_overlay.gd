class_name ReconOverlay
extends Control
## Salvage optics highlight visible weak points and loaders.

const AMBER: Color = Color(1, 0.71, 0.23, 0.98)
const INK: Color = Color(0.02, 0.04, 0.06, 0.8)
var player: Player
var _targets: Array[Node3D] = []
var _refresh: float = 0.0
var _jammed: bool = false


func _process(delta: float) -> void:
	var enabled: bool = not player.dead
	visible = enabled
	if not enabled:
		return
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.12
		_targets.clear()
		var cam: Camera3D = get_viewport().get_camera_3d()
		_jammed = cam != null and player.augments.link_jammed(cam.global_position)
		if not cam or _jammed:
			queue_redraw()
			return
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			var e: Enemy = n as Enemy
			if e and not cam.is_position_behind(e.global_position):
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(cam.global_position,
						e.body.head_position(), Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
				if cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
					_targets.append(e)
	queue_redraw()


func _diamond(c: Vector2, r: float, color: Color) -> void:
	for i: int in 4:
		var tip: Vector2 = Vector2.RIGHT.rotated(PI * 0.5 * i) * r
		var side: Vector2 = tip.orthogonal() * 0.32
		var points: PackedVector2Array = PackedVector2Array([c + tip * 0.68 + side, c + tip, c + tip * 0.68 - side])
		draw_polyline(points, INK, 4.0, true)
		draw_polyline(points, color, 1.8, true)


func _draw() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam:
		return
	var font: Font = RunUi.DISPLAY
	if _jammed:
		var vp: Vector2 = get_viewport_rect().size
		var tick: int = floori(Time.get_ticks_msec() * 0.02)
		for i: int in 12:
			var y: float = fposmod(float((i * 181 + tick) * 37), vp.y)
			draw_rect(Rect2(0, y, vp.x, 2.0 + i % 4), Color(FieldKit.BLUE, 0.12))
		draw_string(font, Vector2(0, vp.y * 0.74), "OPTICS JAMMED", HORIZONTAL_ALIGNMENT_CENTER, vp.x, 16, FieldKit.BLUE)
		return
	for target: Node3D in _targets:
		if not is_instance_valid(target) or cam.is_position_behind(target.global_position):
			continue
		var e: Enemy = target as Enemy
		if not e or not e.alive:
			continue
		var head: Vector2 = cam.unproject_position(e.body.head_position())
		var chest: Vector2 = cam.unproject_position(e.body.chest_position())
		var r: float = clampf(head.distance_to(chest) * 1.7, 14.0, 36.0)
		if e.flamer and not e.flamer.can_detonated:
			_diamond(cam.unproject_position(e.flamer.can_world_position()), 7.0, AMBER)
		if e.config.mg_role == EnemyConfig.MgRole.LOADER:
			var label: Vector2 = chest + Vector2(r + 4, 4)
			draw_rect(Rect2(label - Vector2(3, 13), Vector2(58, 17)), INK)
			draw_string(font, label, "LOADER", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, AMBER)
		draw_arc(head, 5.0, 0.0, TAU, 20, INK, 3.6, true)
		draw_arc(head, 5.0, 0.0, TAU, 20, AMBER, 1.6, true)
