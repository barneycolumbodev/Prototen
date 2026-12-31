extends SceneTree
@warning_ignore_start("unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "unsafe_method_access", "untyped_declaration")
## The moves on the real body, on a bare floor, as one contact sheet a clip.
##   godot --path . -s raw_assets/characters/hunter_killer_ravager/review.gd -- --glb=<body> --moves=<moves> --out=<dir>
##     --clips=Gallop,PunchR --view=side|front|quarter|eyes --frames=12 [--from=0 --to=1] [--film=1] [--man=1]

const VIEWS := {
	"side": [Vector3(5.6, 1.05, 0.25), Vector3(0, 1.05, 0.25), 36.0],
	"front": [Vector3(0.5, 0.9, 6.4), Vector3(0, 1.05, 0), 32.0],
	"quarter": [Vector3(3.9, 1.0, 4.6), Vector3(0, 1.05, 0.15), 34.0],
	"rear": [Vector3(-3.4, 1.9, -4.6), Vector3(0, 1.0, 0), 34.0],
	"high": [Vector3(3.4, 3.6, 3.8), Vector3(0, 0.9, 0.2), 36.0],
}
var _a := {}
var _bot: Node3D
var _clips: AnimationPlayer
var _cam := Camera3D.new()


func _init() -> void:
	for a: String in OS.get_cmdline_user_args():
		_a[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_go.call_deferred()


func _scene(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(path, state)
	return doc.generate_scene(state, 60.0) as Node3D


func _go() -> void:
	await process_frame
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	root.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.34, 0.37, 0.41)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.8)
	env.environment.ambient_light_energy = 0.7
	root.add_child(env)
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	floor.mesh = plane
	var grid := ShaderMaterial.new()
	grid.shader = Shader.new()
	grid.shader.code = "shader_type spatial; varying vec2 p; void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;} void fragment(){vec2 g=abs(fract(p)-.5);float l=smoothstep(.485,.495,max(g.x,g.y));ALBEDO=mix(vec3(.26,.27,.27),vec3(.42),l);ROUGHNESS=.9;}"
	floor.material_override = grid
	root.add_child(floor)
	_bot = _scene(_a["--glb"])
	root.add_child(_bot)
	_clips = _bot.find_children("*", "AnimationPlayer", true, false)[0] if _bot.find_children("*", "AnimationPlayer", true, false) else null
	if _clips == null:
		_clips = AnimationPlayer.new()
		_bot.add_child(_clips)
	var other := _scene(_a["--moves"])
	var lib: AnimationLibrary = (other.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation_library("")
	if _clips.has_animation_library(""):
		_clips.remove_animation_library("")
	_clips.add_animation_library("", lib)
	for n: Node in _bot.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			var skin := ShaderMaterial.new()
			skin.shader = load("res://raw_assets/characters/hunter_killer_ravager/ravager.gdshader")
			for k: Array in [["base_tex", "albedo_texture"], ["orm_tex", "roughness_texture"], ["normal_tex", "normal_texture"], ["emit_tex", "emission_texture"]]:
				skin.set_shader_parameter(k[0], m.get(k[1]))
			skin.set_shader_parameter(&"glow", m.emission_energy_multiplier if m.emission_enabled else 0.0)
			skin.set_shader_parameter(&"strands", 1.0 if "wire" in m.resource_name else 0.0)
			skin.set_shader_parameter(&"place_mean", Vector3(0.5, 0.54, 0.58))
			mi.set_surface_override_material(i, skin)
	root.add_child(_cam)
	_cam.current = true
	var n := int(_a.get("--frames", "12"))
	var film := "--film" in _a
	for clip: String in String(_a["--clips"]).split(","):
		var anim := lib.get_animation(clip)
		var from := float(_a.get("--from", "0"))
		var to := float(_a.get("--to", "1"))
		var speed: float = {"Gallop": 12.0, "Lope": 6.0, "Stalk": 2.2}.get(clip, 0.0)
		var sheet: Image
		var size := Vector2(root.get_texture().get_image().get_size())
		var cols := mini(n, int(_a.get("--cols", "6")))
		for view: String in String(_a.get("--view", "side")).split(","):
			for i: int in n:
				var s := lerpf(from, to, float(i) / n) if speed > 0.0 else lerpf(from, to, float(i) / maxi(1, n - 1))
				var t := s * anim.length
				_clips.play(clip)
				_clips.seek(minf(t, anim.length - 0.0001), true)
				_clips.pause()
				_bot.position.z = speed * t
				var v: Array = VIEWS["side"] if view == "eyes" else VIEWS[view]
				if view == "eyes":
					var sk := _bot.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
					var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Scanner"))
					var eye := head * Vector3(0, 0.12, 0.10)
					_cam.fov = 74.0
					_cam.look_at_from_position(eye, eye + Vector3(0, -0.12, 1))
				else:
					_cam.fov = v[2]
					_cam.look_at_from_position(_bot.position + v[0], _bot.position + v[1])
				await process_frame
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				if film:
					img.save_png(String(_a["--out"]).path_join("%s_%03d.png" % [clip, i]))
					continue
				if sheet == null:
					sheet = Image.create(int(size.x) * cols, int(size.y) * ceili(float(n) / cols), false, img.get_format())
				sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i % cols * int(size.x), i / cols * int(size.y)))
			if sheet:
				sheet.save_jpg(String(_a["--out"]).path_join("%s_%s.jpg" % [clip, view]), 0.9)
				sheet = null
	quit()
