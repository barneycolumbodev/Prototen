class_name ShieldView
extends Node3D
## The flying assembly uses only the deployed leaves and hub from the
## viewmodel. The mount, hand and sleeve stay on the camera rig.

var _parts: Array[Node3D] = []
var _glow: StandardMaterial3D
var _glow_held: StandardMaterial3D
var _disc: Node3D
var _trail: ImmediateMesh = ImmediateMesh.new()
var _points: PackedVector3Array = PackedVector3Array()
var _spin: float = 0.0
var _launch_dir: Vector3
var _tint: Color
var _sight: Control
var _wind: float
var _guide: Vector2
var _assisted: bool


func setup(rig: ArmRig, cfg: FanShieldData, glow: StandardMaterial3D, colors: BodyColors) -> void:
	top_level = true
	_tint = cfg.glow_color
	_disc = Node3D.new()
	add_child(_disc)
	var source: Node = cfg.scene.instantiate()
	rig.seek(1.0)
	var hub: Node3D = rig.part("hub")
	for i: int in 8:
		var piece: Node3D = rig.part("leaf_%d" % i) if i else hub
		_parts.append(piece)
		var mesh: Node3D = source.find_child(piece.name, true, false) as Node3D
		mesh.owner = null
		mesh.get_parent().remove_child(mesh)
		_disc.add_child(mesh)
		mesh.transform = piece.transform
		mesh.position -= hub.position
	source.free()
	rig.seek(0.0)
	var merged: MeshInstance3D = RigidMerge.apply(_disc).merged
	for i: int in merged.mesh.get_surface_count():
		if merged.mesh.surface_get_material(i).resource_name == "glow":
			# Thrown, it's out in the world: the arm's lights, at ordinary depth.
			_glow_held = glow
			_glow = glow.duplicate() as StandardMaterial3D
			_glow.use_z_clip_scale = false
			merged.set_surface_override_material(i, _glow)
	add_to_group(&"suit_painted")
	repaint(colors)
	var ribbon: MeshInstance3D = MeshInstance3D.new()
	ribbon.mesh = _trail
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	ribbon.material_override = mat
	add_child(ribbon)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_sight = Control.new()
	_sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_sight)
	_sight.draw.connect(_draw_sight)
	dock()


func repaint(colors: BodyColors) -> void:
	if colors:
		colors.apply_to_model(_disc, true)


func dock() -> void:
	visible = false
	_sight.hide()
	_points.clear()
	_trail.clear_surfaces()
	for piece: Node3D in _parts:
		if is_instance_valid(piece):
			piece.show()


func launch(dir: Vector3) -> void:
	_launch_dir = dir
	for piece: Node3D in _parts:
		piece.hide()
	_sight.hide()
	visible = true


func fly(at: Vector3, dir: Vector3, dt: float) -> void:
	_spin += dt * 36.0
	if _glow:
		_glow.emission = _glow_held.emission
		_glow.emission_energy_multiplier = _glow_held.emission_energy_multiplier
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	# Cant into a turn. A side-on rebound still shows the lit inner
	# face instead of vanishing into a thin line against the ground.
	var bank: float = dir.cross(_launch_dir).y * 0.85
	var tilt: Basis = Basis(Vector3.FORWARD, bank) * Basis(Vector3.RIGHT, -1.1) * Basis(Vector3.BACK, _spin)
	_disc.transform = Transform3D(Basis.looking_at(dir, up) * tilt, at)
	_points.push_back(at)
	if _points.size() > 7:
		_points.remove_at(0)
	_trail.clear_surfaces()
	if _points.size() < 2:
		return
	_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in _points.size():
		var t: float = float(i) / (_points.size() - 1)
		_trail.surface_set_color(Color(_tint, t * 0.75))
		_trail.surface_add_vertex(_points[i] + Vector3.UP * 0.065 * t)
		_trail.surface_add_vertex(_points[i] - Vector3.UP * 0.065 * t)
	_trail.surface_end()


func sight(cam: Camera3D, wind: float, hit: ShieldPath.Contact) -> void:
	_sight.visible = wind > 0.0
	if not _sight.visible:
		return
	_wind = wind
	_guide = Vector2.ZERO
	_assisted = hit != null and hit.assisted
	if hit:
		var end: Vector3 = hit.point + hit.outgoing * minf(hit.distance * 0.6, 3.0)
		if not cam.is_position_behind(end):
			_guide = cam.unproject_position(end) - cam.unproject_position(hit.point)
	_sight.queue_redraw()


func _draw_sight() -> void:
	var mid: Vector2 = _sight.get_viewport_rect().size * 0.5
	var r: float = mid.y * 0.066
	var tint: Color = Color.WHITE if _wind >= 1.0 else _tint
	_sight.draw_arc(mid, r, -PI * 0.5, TAU - PI * 0.5, 48, Color(0, 0, 0, 0.5), 4.0, true)
	_sight.draw_arc(mid, r, -PI * 0.5, TAU * _wind - PI * 0.5, 48, tint, 2.5, true)
	if _guide.length() > 4.0:
		var dir: Vector2 = _guide.normalized()
		var tip: Vector2 = mid + dir * clampf(_guide.length(), r * 2.0, r * 5.0)
		var col: Color = Color.WHITE if _assisted else _tint
		_sight.draw_dashed_line(mid + dir * (r + 4.0), tip, col, 2.0, 5.0, true, true)
		for side: float in [-1.0, 1.0]:
			_sight.draw_line(tip, tip - dir.rotated(side * 0.55) * 9.0, col, 2.5, true)
