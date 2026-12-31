class_name LaundrySteam
extends Node3D
## Steam where the plan has machines that make it (the layout's "steam"
## markers), and the press letting go every so often: a clunk, a hiss, a puff.
## Small, few and near the machines: never enough to hide a man.

const SHADER: Shader = preload("res://src/levels/chinatown/steam.gdshader")
## Seconds between two sighs of the press.
const SIGH_MIN: float = 7.0
const SIGH_MAX: float = 15.0

var vents: Array[GPUParticles3D] = []
var _puff: GPUParticles3D
var _press: Vector3 = Vector3.INF
var _clock: Timer
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(map: ChinatownMap) -> void:
	name = "LaundrySteam"
	_rng.seed = 440
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"tint", Color(0.40, 0.37, 0.33))
	var quad: QuadMesh = QuadMesh.new()
	quad.material = mat
	var rise: ParticleProcessMaterial = _air(Vector3.UP, 0.35, 0.65, 1.6)
	for m: Dictionary in map.layout["markers"]:
		if ChinatownMap.fstr(m, "kind") != "steam":
			continue
		var p: Vector3 = ChinatownMap.fpos(m)
		if ChinatownMap.fnum(m, "up", 1.0) < 0.5:
			_press = p
			continue
		var vent: GPUParticles3D = _emitter(quad, rise, p, 5, 3.6)
		vent.preprocess = 3.6
		vents.append(vent)
	if _press.is_finite():
		_puff = _emitter(quad, _air(Vector3(1.0, 0.25, 0.0), 0.9, 1.7, 1.2), _press, 7, 1.5)
		_puff.one_shot = true
		_puff.explosiveness = 0.55
		_puff.emitting = false
		_clock = Timer.new()
		_clock.one_shot = true
		_clock.timeout.connect(sigh)
		add_child(_clock)
		_clock.start(_rng.randf_range(2.0, SIGH_MIN))


## The press lets go.
func sigh() -> void:
	_puff.restart()
	Sfx.play_at(&"press_hiss", _press, -13.0)
	_clock.start(_rng.randf_range(SIGH_MIN, SIGH_MAX))


func _emitter(quad: QuadMesh, air: ParticleProcessMaterial, at: Vector3, amount: int, life: float) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.process_material = air
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-1.6, -0.6, -1.6), Vector3(3.2, 3.8, 3.2))
	p.position = at
	add_child(p)
	return p


static func _air(way: Vector3, slow: float, fast: float, grow: float) -> ParticleProcessMaterial:
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16
	pm.direction = way
	pm.spread = 14.0
	pm.initial_velocity_min = slow
	pm.initial_velocity_max = fast
	pm.damping_min = 0.5
	pm.damping_max = 0.9
	pm.gravity = Vector3(0.05, 0.22, 0.04)
	pm.scale_min = 0.5
	pm.scale_max = 0.85
	pm.angle_max = 360.0
	var cv: Curve = Curve.new()
	cv.add_point(Vector2(0.0, 0.4))
	cv.add_point(Vector2(1.0, grow))
	var curve: CurveTexture = CurveTexture.new()
	curve.curve = cv
	pm.scale_curve = curve
	return pm
