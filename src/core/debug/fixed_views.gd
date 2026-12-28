class_name FixedViews
extends RefCounted
## The fixed set of views every visual change is judged on: 5 maps × 8
## (docs/polish-plan.md A5). tools/views/views.json holds them; tools/views.sh
## takes them all and tools/views/measure.py measures them.
##
## A view is a free camera ("eye", "target", "fov") or, with "player", the
## operative's own view from "eye" (his feet) along "yaw" and "pitch", gun up.
## "line_up" puts the three men of --line-up in front of him for that shot,
## "weapon" (display name) and "ads" what he holds and that he aims it, "power"
## the stop of a rifle scope, "fire" that he's shooting, "settle" how many
## frames he has had when the drawing starts (default SETTLE). "hud" keeps the HUD
## (scopes are drawn there): list those views before the ones without.
## Everything random is seeded and the clock runs in fixed steps, so two
## captures of one build match almost pixel for pixel.

## Frames without drawing after moving the camera (lights fading in, distance
## buckets, animation), then frames drawn before the shot.
const SETTLE: int = 14
const DRAWN: int = 4
const PATH: String = "res://tools/views/views.json"


static func of_scene(path: String, scene_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var list: Array = all.get(scene_name, [])
	for v: Dictionary in list:
		out.append(v)
	return out


static func vec(v: Dictionary, key: String) -> Vector3:
	var a: Array = v[key]
	var x: float = a[0]
	var y: float = a[1]
	var z: float = a[2]
	return Vector3(x, y, z)


static func num(v: Dictionary, key: String, fallback: float) -> float:
	var n: float = v.get(key, fallback)
	return n


## The same rain, smoke and flicker every time.
static func steady(scene: Node) -> void:
	seed(1997)
	var i: int = 0
	for n: Node in scene.find_children("*", "GPUParticles3D", true, false):
		var p: GPUParticles3D = n as GPUParticles3D
		p.use_fixed_seed = true
		p.seed = 100 + i
		p.restart(true)
		i += 1


## The HUD isn't part of the picture being judged.
static func hide_hud(tree: SceneTree) -> void:
	for n: Node in tree.root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false


## The global seed doesn't affect independent generators. A different
## spread can hit a different body part, change hit-stop and even leave a
## different round count in the HUD. Only scripted firing views use this.
static func _steady_fire(w: PlayerWeapon, men: Array[Node]) -> void:
	seed(1997)
	var sources: Array[RandomNumberGenerator] = [w._rng, w.smoke._rng, Ballistics._rng,
			Fx._rng, Gore._rng, Gore.drops._rng, Gore.bursts_fx._rng, Sfx._rng]
	if w.data.fuel:
		var fire := FuelFire.get_for(w)
		sources.append(fire._rng)
		sources.append(fire.fx._rng)
	for man: Enemy in men:
		sources.append(man._rng)
	for i: int in sources.size():
		sources[i].seed = 1997 + i
	var emitters := w.get_tree().root.find_children("*", "CPUParticles3D", true, false)
	for i: int in emitters.size():
		var particle := emitters[i] as CPUParticles3D
		particle.use_fixed_seed = true
		particle.seed = 100 + i


## Moves the view into place. Returns the men it added, for the caller to free.
static func place(tree: SceneTree, v: Dictionary, cam: Camera3D) -> Array[Node]:
	var men: Array[Node] = []
	var player: Player = tree.get_first_node_in_group(&"player") as Player
	if player:
		player.visible = v.has("player")
	if not v.has("player"):
		cam.far = player.camera().far if player else 900.0
		cam.fov = num(v, "fov", 60.0)
		cam.look_at_from_position(vec(v, "eye"), vec(v, "target"))
		cam.make_current()
		return men
	# Let go before the physics steps that set up the next line-up.
	if player.weapon() and player.weapon()._script_hold:
		player.weapon().script_hold(false)
	player.velocity = Vector3.ZERO
	player.global_position = vec(v, "eye")
	player.set_view(deg_to_rad(num(v, "yaw", 0.0)), deg_to_rad(num(v, "pitch", 0.0)))
	player.camera().make_current()
	if v.has("line_up"):
		await tree.physics_frame
		await tree.current_scene.call("_line_up")
		for n: Node in tree.current_scene.get_children():
			if n is Enemy:
				men.append(n)
	if v.has("weapon"):
		var w: PlayerWeapon = player.weapon()
		var gun: String = v["weapon"]
		if w.data.display_name != gun:
			w.select_now(w.index_of(gun))
		w.active_slot().scope_stop = int(num(v, "power", 0.0))
		w.script_input(false, v.has("ads"))
		if v.has("fire"):
			_steady_fire(w, men)
		w.script_hold(v.has("fire"))
	return men


## What the frame just drawn asks of the phone: draw calls, thousands of
## triangles, and megabytes of textures and of all video memory. The cloud
## loads the desktop texture formats, the same size as the phone's or up to
## twice it.
static func cost() -> Dictionary:
	return {
		"draws": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"ktris": snappedf(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, 0.1),
		"texture_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
	}
