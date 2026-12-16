extends Node3D
## Local motion and sound study. Use Godot movie writer at 60 fps from the project root.

const WALL := -1.58
var bot: HK09
var camera := Camera3D.new()
var mic := AudioListener3D.new()

var shock := 0.0
var impulse := 0.0


func _ready() -> void:
	call_deferred("_film")


func _plate(at: Vector3, size: Vector3, material: Material) -> void:
	var panel := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	panel.mesh = shape
	panel.material_override = material
	add_child(panel)
	panel.position = at


func _lane() -> void:
	var surface := ShaderMaterial.new()
	surface.shader = Shader.new()
	surface.shader.code = """
shader_type spatial;
varying vec3 p;
varying vec3 n;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = MODEL_NORMAL_MATRIX * NORMAL;
}
float line(float d, float w) {
	float a = max(0.0001, fwidth(d) * 0.55);
	return 1.0 - smoothstep(w-a, w+a, abs(d));
}
float hash(vec2 s) {
	vec3 v = fract(s.xyx * vec3(.1031,.1030,.0973));
	v += dot(v, v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
void fragment() {
	bool wall = abs(n.y) < .5;
	vec2 uv = vec2(p.z, wall ? p.y : p.x);
	float grit = hash(floor(uv*154.0));
	vec2 grid = vec2(3.0, wall ? 1.48 : 2.1);
	vec2 a = uv + vec2(.65,.34);
	vec2 d = abs(mod(a,grid)-.5*grid);
	vec2 edge = .5*grid-d;
	vec3 plate = wall ? vec3(.18,.22,.245) : vec3(.097,.113,.122);
	plate *= .96+.1*hash(floor(a/grid)) + .09*(grit-.5);
	float seam = min(edge.x,edge.y);
	plate *= 1.0-.77*line(seam,.008)+.24*line(seam-.014,.004);
	plate *= 1.0-.78*line(length(edge-.077),.018);
	float stripe = wall ? .22 : 1.06;
	float dashed = step(.38,mod(p.z,1.5));
	float paint = line(uv.y-stripe,.04) + .74*line(uv.y-stripe-.09,.009);
	paint *= wall ? 1.0 : dashed;
	float stencil = line(uv.y-stripe+.13,.04)*step(.88,fract(p.z*4.0));
	plate = mix(plate, vec3(.91,.35,.058), min(1.0,paint+stencil*.68) * smoothstep(.02,.16,grit));
	if (wall) {
		plate *= .45+.55*smoothstep(.0,.7,p.y);
		plate *= 1.0-.63*smoothstep(3.2,4.3,p.y);
		plate *= 1.0-.64*line(p.y-3.52,.12);
		EMISSION = vec3(.64,.83,1.)*line(p.y-3.52,.032)*step(.55,mod(p.z+.46,3.0));
	} else {
		plate *= .42+.58*smoothstep(-1.58,-.99,p.x);
	}
	ALBEDO = plate;
	SPECULAR = .15;
	METALLIC = .025;
	ROUGHNESS = .81+.10*grit;
}
"""
	_plate(Vector3(0,-.1,35),Vector3(50,.2,190),surface)
	_plate(Vector3(WALL-.1,6,35),Vector3(.2,18,190),surface)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("597b9e")
	sky.sky_horizon_color = Color("fff1d7")
	sky.ground_horizon_color = Color("a6bed1")
	sky.ground_bottom_color = Color("1c293a")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfe0f7")
	env.ambient_light_energy = .78
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.4
	env.fog_enabled = true
	env.fog_light_color = Color("93b2c5")
	env.fog_density = .0013
	camera.environment = env
	var key := DirectionalLight3D.new()
	add_child(key)
	key.rotation_degrees = Vector3(-49,42,0)
	key.light_color = Color("fff2dc")
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 15
	key.light_energy = 1.95
	var rim := DirectionalLight3D.new()
	add_child(rim)
	rim.rotation_degrees = Vector3(-21,-128,0)
	rim.light_color = Color("bddfff")
	rim.light_energy = 2.1


func _shake(gait: HK09.Mode, _left: bool, _point: Vector3) -> void:
	impulse = .013 if gait == HK09.Mode.WALK else .047
	shock = 0.0


func _shot(i: int, dt: float) -> void:
	var aim := Vector3(0,1.28,.11)
	var offset := Vector3.ZERO
	if i < 75:
		# Low-angle detail of the leaf loading.
		aim.y = .61
		offset = Vector3(2.13,.01,.94-i*.009)
	elif i < 155:
		offset = Vector3(2.25+(i-75)*.021,-.39,4.1-(i-75)*.012)
	elif i < 282:
		offset = Vector3(4.74,-.37,1.44-1.2*smoothstep(178,275,i))
		aim.y -= .19*(smoothstep(160,205,i)-smoothstep(210,223,i))
	elif i < 359:
		offset = Vector3(1.87+(i-282)*.019,-.84,4.43)
	elif i < 497:
		var w := smoothstep(367,403,i)-smoothstep(463,495,i)
		offset = Vector3(4.63-2.51*w,-.22-1.16*w,2.51+1.64*w)
		aim.y += w*.79
	elif i < 610:
		aim.y = .86
		offset = Vector3(3.31,-.29,.71)
	else:
		offset = Vector3(4.62,-.41,2.5-(i-610)*.018)
	shock += dt
	var jolt := impulse*sin(87*shock)*exp(-21*shock)
	aim += bot.position
	camera.position = aim+offset
	camera.look_at(aim+Vector3(0,jolt,0))
	camera.rotate_object_local(Vector3.BACK,jolt*.081)


func _film() -> void:
	(get_tree().root.get_node("DebugOverlay") as CanvasLayer).hide()
	bot = (load("res://src/ai/hk09/hk09.tscn") as PackedScene).instantiate() as HK09
	add_child(bot)
	add_child(camera)
	camera.fov = 37
	# Keep the microphone at the same distance across camera cuts.
	add_child(mic)
	mic.make_current()
	var room := AudioEffectReverb.new()
	room.predelay_msec = 24
	room.room_size = .44
	room.damping = .62
	room.wet = .13
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), room)
	_lane()
	bot.footfall.connect(_shake)
	bot.set_physics_process(false)
	for i: int in 708:
		if i == 160:
			bot.prepare_sprint()
		if i == 371:
			bot.wall_run(Vector3(WALL,2.1,bot.position.z))
		if i == 473:
			bot.leave_wall()
		Engine.time_scale = 0.4 if i >= 497 and i < 610 else 1.0
		var dt := Engine.time_scale / 60.0
		bot._physics_process(dt)
		mic.position = bot.position + Vector3(3.8,1.24,2.6)
		mic.look_at(bot.position + Vector3.UP * 1.12)
		_shot(i,dt)
		await RenderingServer.frame_post_draw
	Engine.time_scale = 1.0
	for voice: AudioStreamPlayer3D in Sfx.find_children("*", "AudioStreamPlayer3D", false, false):
		voice.stop()
	await get_tree().process_frame
	get_tree().quit()
