class_name RifleScope
extends Control
## The view through and round a variable-power rifle scope (docs/design.md
## §4.10; tuning: RifleScopeConfig). Three pictures in one:
##   the image   the game's own camera, magnified, sharp, with the reticle on it
##   the world   a second, small camera with no magnification, out of focus:
##               what the other eye sees, so a man coming from the side shows
##   the scope   its body from the eye, rendered in Blender with real depth of
##               field, lit by what's round the player
## The aim is always the middle of the screen. Sway and recoil move the scope
## round it, and the image blacks out from one side as the eye leaves the axis.

## Only the player's camera draws the blinder (scope_blinder.gdshader).
const BLINDER_LAYER: int = 1 << 18
## The small view reaches past the screen, for turns between its frames.
const OVERSCAN: float = 1.1
const DISPLAY_MIN: float = 0.004

var _view: SubViewport
var _camera: Camera3D
var _blinder: MeshInstance3D
var _pass := ShaderMaterial.new()
var _hole := ShaderMaterial.new()
var _config: RifleScopeConfig
var _age: int = 0
var _mil: float = 0.0
var _ready_shot: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_pass.shader = preload("res://src/ui/rifle_scope.gdshader")
	var glass := ColorRect.new()
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.show_behind_parent = true
	glass.material = _pass
	add_child(glass)
	resized.connect(_fit)


## Every frame, for whatever is in hand. `amount`: PlayerWeapon.scope_amount().
func refresh(w: PlayerWeapon, amount: float, eye: Camera3D) -> void:
	var config: RifleScopeConfig = w.data.rifle_scope
	if config == null or eye == null:
		_put_away()
		return
	if config != _config:
		_take_up(config)
	var showing: bool = amount > 0.001
	if visible != showing:
		visible = showing
		_age = 99
	if not showing:
		_blinder.visible = false
		if not _ready_shot:
			# One frame as the gun comes up, so the first aim doesn't pay for the small view.
			_ready_shot = true
			_look(eye)
		return
	var c: RifleScopeConfig = config
	var sway: Vector3 = w.motion.sway_shown()
	var kick: Vector3 = w.view_kick()
	var push: Vector3 = w.motion.recoil_pos.value
	var drift := Vector2(-sway.y, sway.z) * c.drift_per_deg + Vector2(-kick.y, kick.x) * c.drift_per_kick_deg
	drift += Vector2(w.motion.bob.x, -w.motion.bob.y) * c.drift_per_metre
	# Coming up to the eye it still has a little way to travel.
	drift = drift.limit_length(c.drift_max) + Vector2(0.012, 0.05) * (1.0 - smoothstep(0.3, 1.0, amount))
	var growth: float = clampf(1.0 + push.z * c.kick_growth, 0.94, 1.14) * lerpf(0.94, 1.0, smoothstep(0.2, 1.0, amount))
	_pass.set_shader_parameter(&"eye", Vector4(drift.x, drift.y, amount, growth))
	var power: float = w.optic_power()
	_pass.set_shader_parameter(&"image", Vector2(c.image_radius, c.eye_box * sqrt(power)))
	_pass.set_shader_parameter(&"glow", lerpf(c.glow, c.glow_on_target, w.enemy_amount))
	# One milliradian on this screen, from the camera as it is (mid-throw too).
	_mil = 0.001 * c.reticle_scale * 0.5 / tan(deg_to_rad(eye.fov) * 0.5)
	_pass.set_shader_parameter(&"mil", _mil * smoothstep(0.6, 0.95, amount))
	queue_redraw()
	# The rest of the screen is the scope's: the world camera needn't draw it.
	var aspect: float = size.x / maxf(size.y, 1.0)
	_blinder.visible = amount > 0.99 and eye.current
	_hole.set_shader_parameter(&"hole", Vector4(drift.x * 2.0, -drift.y * 2.0, (c.image_radius * growth + DISPLAY_MIN) * 2.0, aspect))
	_watch_round(eye)


func _watch_round(eye: Camera3D) -> void:
	_age += 1
	var turned: Vector2 = _turned(eye)
	# With the phone already short of time (AdaptiveResolution has cut the resolution), half as often.
	var every: int = _config.view_every * (2 if Settings.adaptive.scale < Settings.adaptive.max_scale else 1)
	if _age >= every or absf(turned.x) > 0.035 or absf(turned.y) > 0.035:
		_look(eye)
		turned = Vector2.ZERO
	_pass.set_shader_parameter(&"around_map", Vector4(1.0 / OVERSCAN, 1.0 / OVERSCAN, turned.x, turned.y))


## How far the head has turned since the small view was drawn, in its uv.
func _turned(eye: Camera3D) -> Vector2:
	var f: Vector3 = _camera.global_basis.inverse() * -eye.global_basis.z
	if f.z > -0.2:
		return Vector2.ONE
	var up: float = tan(deg_to_rad(_camera.fov) * 0.5)
	var aspect: float = float(_view.size.x) / float(_view.size.y)
	return Vector2(f.x / (-f.z * up * aspect), f.y / (f.z * up)) * 0.5


func _look(eye: Camera3D) -> void:
	_age = 0
	_camera.global_transform = eye.global_transform
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(Settings.vertical_fov) * 0.5) * OVERSCAN))
	_camera.cull_mask = eye.cull_mask & ~BLINDER_LAYER
	_camera.near = eye.near
	_camera.far = eye.far
	_camera.attributes = eye.attributes
	_camera.environment = eye.environment
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _take_up(config: RifleScopeConfig) -> void:
	_config = config
	_ready_shot = false
	if _view == null:
		_view = SubViewport.new()
		_view.name = "RoundTheScope"
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_view.handle_input_locally = false
		_view.gui_disable_input = true
		_view.positional_shadow_atlas_size = 0
		add_child(_view)
		_camera = Camera3D.new()
		# _look copies the eye on a draw frame. A second interpolation
		# would put the background behind the head on turns.
		SmoothMotion.off(_camera)
		_view.add_child(_camera)
		_camera.make_current()
		_blinder = MeshInstance3D.new()
		_blinder.mesh = _ring()
		_hole.shader = preload("res://src/ui/scope_blinder.gdshader")
		_hole.render_priority = Material.RENDER_PRIORITY_MIN  # before anything it hides
		_blinder.material_override = _hole
		_blinder.layers = BLINDER_LAYER
		_blinder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_blinder.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
		_blinder.visible = false
		add_child(_blinder)
	_fit()
	_pass.set_shader_parameter(&"around", _view.get_texture())
	_pass.set_shader_parameter(&"art", config.surround_art)
	_pass.set_shader_parameter(&"etched", config.etched)
	_pass.set_shader_parameter(&"lit", config.lit)


func _put_away() -> void:
	visible = false
	if _blinder:
		_blinder.visible = false


## The small view draws with the main one's settings, so both share every
## compiled shader; only its size and its models' detail are lower.
func _fit() -> void:
	if _view == null or size.y < 1.0:
		return
	var aspect: float = size.x / size.y
	_view.size = Vector2i(roundi(_config.view_height * aspect * 0.5) * 2, _config.view_height)
	var main: Viewport = get_tree().root
	_view.msaa_3d = main.msaa_3d
	_view.scaling_3d_mode = main.scaling_3d_mode
	_view.scaling_3d_scale = main.scaling_3d_scale
	_view.mesh_lod_threshold = _config.view_lod
	_pass.set_shader_parameter(&"around_look", Vector4(_config.blur, _config.brightness, _config.art_height, _config.housing_light))


static func _ring() -> ArrayMesh:
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	const N: int = 64
	for i: int in N:
		var a: float = TAU * i / N
		# The straight sides run outside the circle, never across it.
		var k: float = 1.0 / cos(PI / N)
		verts.append(Vector3(cos(a) * k, sin(a) * k, 0.0))
		verts.append(Vector3(cos(a), sin(a), 1.0))
		var j: int = (i + 1) % N
		index.append_array([i * 2, i * 2 + 1, j * 2, j * 2, i * 2 + 1, j * 2 + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The reticle's numbers, once the power makes room for them.
func _draw() -> void:
	var u: float = _mil * size.y
	var a: float = smoothstep(5.2, 6.8, u)
	if a <= 0.0 or _config == null:
		return
	var c: Vector2 = size * 0.5
	var ink := Color(_config.etched, 0.9 * a)
	var px: int = maxi(9, roundi(u * 1.5))
	for row: int in range(5, 21, 5):
		var x: float = 4.0 + row / 5.0
		draw_string(RunUi.DISPLAY, (c + Vector2(x + 0.7, row + 0.62) * u).round(), str(row), HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	for s: float in [-20.0, -10.0, 10.0, 20.0]:
		draw_string(RunUi.DISPLAY, (c + Vector2(s - 2.5, 2.7) * u).round(), str(absi(int(s))), HORIZONTAL_ALIGNMENT_CENTER, 5.0 * u, px, ink)
