class_name StormSea
extends MeshInstance3D
## The wave phase belongs to this map. Physics samples the same swells as
## the vertex shader, so a man can disappear into a trough or meet a crest.

# Wave vector in radians/metre, angular speed, amplitude in metres.
const SWELL: Array[Vector4] = [
	Vector4(0.245, 0.19, 1.74, 0.86),
	Vector4(-0.16, 0.46, 2.19, 0.57),
	Vector4(0.64, 0.39, 2.72, 0.32),
	Vector4(-1.15, 0.67, 3.62, 0.17),
]
var mat: ShaderMaterial
var phase: float = 0.0
var _thunder := AudioStreamPlayer.new()
var _storm: NightAtmosphere
var _next: float = 12.0


static func install(atmos: NightAtmosphere) -> void:
	var ocean := StormSea.new()
	ocean.name = "Squall"
	ocean._storm = atmos
	ocean.position.y = ChinatownMap.fnum(atmos.map.layout, "water_z")
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/levels/freighter/squall.gdshader")
	material.render_priority = ChinatownMap.WORLD_PRIORITY + ChinatownMap.WORLD_BUCKETS
	material.set_shader_parameter(&"waves", PackedVector4Array(SWELL))
	material.set_shader_parameter(&"chop", NightAtmosphere._noise_texture(0.061, true, 927))
	material.set_shader_parameter(&"froth", NightAtmosphere._noise_texture(0.061, false, 927))
	ocean.mat = material
	ocean._build_tiles()
	atmos.water_material = material
	atmos.water = ocean
	atmos.add_child(ocean)


## Keep the original 160 x 200 intervals and the same local sample positions.
## One horizon-wide box made every camera run all four waves on the entire
## sea, including the water behind the player. Only the outer tiles stretch
## to the horizon in squall.gdshader (beyond x = ±41 and z = ±57).
func _build_tiles() -> void:
	var xs: Array[float] = [-900.0, -32.0, 0.0, 32.0, 900.0]
	var zs: Array[float] = [-900.0, -48.0, -16.0, 16.0, 48.0, 900.0]
	for x: int in 4:
		for z: int in 5:
			var plane := PlaneMesh.new()
			plane.size = Vector2(32, 32)
			plane.subdivide_width = 39
			plane.subdivide_depth = 39
			plane.center_offset = Vector3(-48 + 32 * x, 0, -64 + 32 * z)
			var tile := MeshInstance3D.new()
			tile.mesh = plane
			tile.custom_aabb = AABB(Vector3(xs[x], -2, zs[z]), Vector3(xs[x + 1] - xs[x], 4, zs[z + 1] - zs[z]))
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.material_override = mat
			add_child(tile)


func _ready() -> void:
	_thunder.stream = load("res://assets/levels/freighter/thunder.ogg") as AudioStream
	_thunder.bus = &"Ambience"
	_thunder.volume_db = -5.0
	add_child(_thunder)


func height_at(at: Vector3) -> float:
	var h: float = position.y
	for w: Vector4 in SWELL:
		h += w.w * sin(w.x * at.x + w.y * at.z - w.z * phase)
	return h


func _physics_process(delta: float) -> void:
	phase += delta
	mat.set_shader_parameter(&"clock", phase)
	_next -= delta
	if _next > 0.0:
		return
	_next = randf_range(24.0, 54.0)
	# Cloud illumination, then the sound travels a kilometre to the ship.
	var tw := create_tween()
	tw.tween_method(_flash, 0.0, 1.0, 0.12)
	tw.tween_method(_flash, 1.0, 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(randf_range(1.7, 3.8))
	tw.tween_callback(func() -> void:
		_thunder.pitch_scale = randf_range(0.86, 1.08)
		_thunder.play())


func _flash(amount: float) -> void:
	_storm.env.background_energy_multiplier = 1.0 + amount * 2.4
	_storm.env.fog_light_energy = 1.0 + amount * 1.2
	mat.set_shader_parameter(&"flash", amount)
