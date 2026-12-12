class_name ReconOverlay
extends Control
## One overlay for both sensor feeds. Passive optics require a clear view.
## Argus supplies the occluded contacts, bearing and role information.

const TEAL: Color = Color(0.38, 0.97, 0.92, 0.94)
const AMBER: Color = Color(1, 0.71, 0.23, 0.98)
const INK: Color = Color(0.02, 0.04, 0.06, 0.8)
var player: Player
var drone: SpotterDrone
var optics: bool
var _targets: Array[Node3D] = []
var _refresh: float = 0.0


func _process(delta: float) -> void:
	var enabled: bool = not player.dead and (optics or (drone and drone.is_running()))
	visible = enabled
	if not enabled:
		return
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.12
		_targets.clear()
		var cam: Camera3D = get_viewport().get_camera_3d()
		if not cam:
			return
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			var e: Enemy = n as Enemy
			var dog: AttackDog = n as AttackDog
			if (e and e.spot_amp > 1.0) or (dog and dog.spot_amp > 1.0):
				_targets.append(n as Node3D)
			elif optics and e and not cam.is_position_behind(e.global_position):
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
		draw_polyline(points, INK, 3.5)
		draw_polyline(points, color, 1.5)


func _draw() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam:
		return
	var font: Font = ThemeDB.fallback_font
	if drone and drone.is_running():
		var mode: String = "HOLD" if drone.hold.is_finite() else "FOLLOW"
		var status: String = "ARGUS   /   %s     %02ds     %02d HP" % [mode, ceili(drone.battery), ceili(drone.drone_hp)]
		var strip: Rect2 = Rect2(Vector2(size.x * 0.5 - 138.0, 34.0), Vector2(276.0, 28.0))
		draw_rect(strip, INK)
		var fraction: float = clampf(drone.battery / (drone.cfg.duration * drone.regen_scale()), 0.0, 1.0)
		draw_rect(Rect2(strip.position + Vector2(0, 26), Vector2(strip.size.x * fraction, 2)), TEAL if fraction > 0.2 else AMBER)
		draw_string(font, Vector2(0, 53), status, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, TEAL)
	for target: Node3D in _targets:
		if not is_instance_valid(target) or cam.is_position_behind(target.global_position):
			continue
		var e: Enemy = target as Enemy
		var dog: AttackDog = target as AttackDog
		if dog and dog.alive and dog.spot_amp > 1.0:
			_diamond(cam.unproject_position(dog.chest_position()), 13.0, TEAL)
		if not e or not e.alive:
			continue
		var tagged: bool = e.spot_amp > 1.0
		if not tagged and not optics:
			continue
		var head: Vector2 = cam.unproject_position(e.body.head_position())
		var chest: Vector2 = cam.unproject_position(e.body.chest_position())
		var r: float = clampf(head.distance_to(chest) * 1.7, 14.0, 36.0)
		if tagged:
			_diamond(chest, r, TEAL)
			if e.has_gun and e.stun_left <= 0.0:
				var start: Vector3 = e.body.muzzle_transform().origin
				var end: Vector3 = start + e.body.muzzle_direction() * 4.0
				if not cam.is_position_behind(end):
					draw_dashed_line(cam.unproject_position(start), cam.unproject_position(end), Color(TEAL, 0.52), 1.3, 5.0)
		if e.flamer and not e.flamer.can_detonated:
			_diamond(cam.unproject_position(e.flamer.can_world_position()), 7.0, AMBER)
		if e.config.mg_role == EnemyConfig.MgRole.LOADER:
			var label: Vector2 = chest + Vector2(r + 4, 4)
			draw_rect(Rect2(label - Vector2(3, 13), Vector2(58, 17)), INK)
			draw_string(font, label, "LOADER", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, AMBER)
		if e.config.plate_carrier or optics:
			draw_arc(head, 5.0, 0.0, TAU, 12, AMBER, 1.5)
