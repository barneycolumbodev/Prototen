extends Node
@warning_ignore_start("unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "unsafe_method_access", "untyped_declaration")
## The Mk 50 in the game's own renderer, on the Chinatown map. Nothing is
## imported: the GLB is read from disk. From the project root, under Xvfb:
##   godot --path . raw_assets/characters/hunter_killer_ravager/stage.tscn -- --nospawn --glb=<file> --out=<dir> --shots=stance,face,track,charge,attack

const START := Vector3(-20.0, 0.0, -7.0)
const SPEED := 9.0  # motion.py's gallop
## Name: clip, camera and target from the machine's feet, field of view.
const SHOTS := {
	"stance": ["Stance", Vector3(2.6, 0.75, 3.6), Vector3(0.0, 0.98, 0.1), 40.0],
	"face": ["Stance", Vector3(0.55, 1.45, 3.1), Vector3(0.05, 1.42, 0.8), 24.0],
	"lineup": ["Stance", Vector3(0.9, 1.1, 6.4), Vector3(0.95, 1.25, 0.0), 40.0],
	"flank": ["Stance", Vector3(5.6, 1.1, 0.6), Vector3(0.0, 1.05, -0.2), 34.0],
	"roar": ["Roar", Vector3(1.3, 0.55, 4.4), Vector3(0.0, 1.32, 0.0), 40.0],
	"rear": ["Stance", Vector3(-2.6, 2.1, -4.2), Vector3(0.0, 0.95, 0.0), 40.0],
}

@onready var root: Window = get_tree().root
var _args := {}
var _level: Node3D
var _bot: Node3D
var _clips: AnimationPlayer
var _cam := Camera3D.new()
var _skins: HunterPlating


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	get_tree().auto_accept_quit = true
	_go.call_deferred()


func _go() -> void:
	_level = (load("res://src/levels/chinatown/chinatown.tscn") as PackedScene).instantiate()
	root.add_child(_level)
	get_tree().current_scene = _level
	for i: int in 40:
		await get_tree().process_frame
	for n: Node in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	root.get_node("Settings").adaptive.held = true
	var player: Node3D = _level.get("player")
	if player:
		player.visible = false
		player.process_mode = Node.PROCESS_MODE_DISABLED
	_enter()
	if "--beside" in _args:
		var old := (load("res://assets/characters/hk09/hk09.glb") as PackedScene).instantiate() as Node3D
		_level.add_child(old)
		old.global_position = START + Vector3(0.2, 0, -2.0)
		old.rotation.y = PI * 0.5 - 0.35
		_skins.dress(old)
	_level.add_child(_cam)
	_cam.current = true
	for name: String in String(_args.get("--shots", "stance")).split(","):
		if name in ["track", "charge", "attack"]:
			await _film(name)
		else:
			await _still(name)
	get_tree().quit()


func _enter() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(_args["--glb"], state)
	_bot = doc.generate_scene(state) as Node3D
	_level.add_child(_bot)
	_bot.global_position = START
	_clips = _bot.find_children("*", "AnimationPlayer", true, false)[0]
	for n: Node in _bot.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			for k: String in ["albedo_texture", "roughness_texture", "normal_texture", "emission_texture"]:
				var t := m.get(k) as Texture2D
				if t and not t.get_image().has_mipmaps():
					var img := t.get_image()
					img.generate_mipmaps(k == "normal_texture")
					m.set(k, ImageTexture.create_from_image(img))
	_skins = HunterPlating.new()
	_skins.dress(_bot)
	for n: Node in _bot.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			var skin := mi.get_surface_override_material(i) as ShaderMaterial
			skin.shader = load("res://raw_assets/characters/hunter_killer_ravager/ravager.gdshader")
			skin.set_shader_parameter(&"strands", 1.0 if "wire" in mi.mesh.surface_get_material(i).resource_name else 0.0)


func _light() -> void:
	for n: Node in _level.find_children("*", "", true, false):
		if n is PeopleLight:
			var grid: LightGrid = (n as PeopleLight).grid
			if grid and grid.sample(_bot.global_position):
				for m: ShaderMaterial in _skins.skins:
					m.set_shader_parameter(&"place_mean", grid.mean)
					m.set_shader_parameter(&"place_x", grid.slope_x)
					m.set_shader_parameter(&"place_y", grid.slope_y)
					m.set_shader_parameter(&"place_z", grid.slope_z)
			return


func _snap(file: String, settle: int) -> void:
	for i: int in settle:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(String(_args["--out"]).path_join(file))


func _still(name: String) -> void:
	var s: Array = SHOTS[name]
	_bot.rotation.y = PI * 0.5
	_clips.play(s[0])
	_clips.seek(0.0, true)
	_clips.pause()
	_light()
	_cam.fov = s[3]
	_cam.look_at_from_position(_bot.to_global(s[1]), _bot.to_global(s[2]))
	await _snap("stage_%s.png" % name, 14)
	print("shot ", name)


## `track`: runs in at the camera's side, past it, and away. `charge`: straight
## at a camera on the ground. `attack`: gallop, coil, Superman punch, land, roar.
func _film(name: String) -> void:
	_bot.rotation.y = PI * 0.5
	_cam.fov = 38.0 if name == "charge" else 52.0
	var at := -11.5
	var eye := START + Vector3(5.6, 0.42, 0.95)
	var stride: float = _clips.get_animation("Gallop").length
	_clips.get_animation("Gallop").loop_mode = Animation.LOOP_LINEAR
	_clips.play("Gallop")
	for i: int in {"track": 60, "charge": 52, "attack": 100}[name]:
		var t := i / 30.0
		var up := 0.0
		if name != "attack" or i < 24:
			at += SPEED / 30.0
		elif i < 29:
			if i == 24:
				_clips.play("Coil", 0.12)
			at += 0.12
		elif i < 46:
			if i == 29:
				_clips.play("Superman", 0.13)
			up = sin(PI * (i - 29) / 17.0) * 0.75
			at += 13.0 / 30.0
		elif i == 46:
			_clips.play("Stance", 0.16)
		elif i == 58:
			_clips.play("Roar", 0.3)
		_clips.advance(1.0 / 30.0)
		_bot.global_position = START + Vector3(at, up, 0)
		if i % 3 == 0:
			_light()
		var from := _bot.global_position
		if name == "track":
			var side := lerpf(-1.05, 0.85, smoothstep(0.0, 1.0, i / 60.0))
			from += Vector3(sin(side) * 4.6, 0.62 + 0.25 * absf(side) + 0.012 * sin(t / stride * TAU * 2.0), cos(side) * 4.6)
			_cam.look_at_from_position(from, _bot.global_position + Vector3(0.35, 0.92, 0))
		elif name == "charge":
			_cam.look_at_from_position(eye, _bot.global_position + Vector3(0.5, lerpf(0.8, 1.15, i / 52.0), 0))
		else:
			var round := lerpf(0.1, 0.92, smoothstep(26.0, 64.0, i))
			var off := lerpf(4.7, 3.7, smoothstep(44.0, 72.0, i))
			from.y = 0.0
			_cam.look_at_from_position(from + Vector3(sin(round) * off, 0.7, cos(round) * off), from + Vector3(0.45, 1.1 + up * 0.5, 0))
		await _snap("%s_%03d.png" % [name, i], 1)
	print("film ", name)
