class_name ViewmodelRig
extends Node3D
## First-person weapon + arms, parented to the player camera. Instances each
## model in `models` (all authored in the same weapon space) and places them
## with the ViewmodelConfig. The weapon controller moves the whole rig each
## frame (PlayerWeapon / ViewmodelMotion). Viewmodel meshes don't cast shadows.
##
## Moving parts are found by node name in the models. All optional; a model
## without them just doesn't move that part:
##   `slide`    travels −X when the gun cycles (pistol)
##   `magazine` drops −Y during a reload (pistol magazine, MG ammo box)
##   `cover`    swings open about a hinge during a reload (MG feed cover)
##   `belt`     shakes as the gun feeds, and leaves with the box (MG belt)
##   `stock`    hidden while aiming (it would sit against the cheek, filling the screen)
##   `vent`     lifts (+Y) while a railgun vents heat
##   `glow`     emissive faces; their colour and brightness are set live (charge, heat)
##   `lens`     optic glass, including reflex marks projected on a single pane
##   `reticle`  a projected optic reticle: self-lit, coloured like every
##              reticle (seaglass, crimson over an enemy; ReticleStyle)
##   `holo`     a holographic sight's plate: the reticle is drawn at infinity
##              in it, one segment of its ring for each round in the magazine;
##              `glow` is then four pips for the magazine (holo_reticle.gdshader)
##   `optic`    shown only while the loaded shells use it (Saiga-12K slugs)
##   `shell_hull`, `mag_tape`  tinted with the loaded shell type's colour
##   `charging_handle`  travels −X while the bolt is held open (MP5 cocking handle)
##   `laser`    the laser's emitter window (self-lit; WeaponLaser draws the beam)
##   `cylinder` a revolver cylinder: turns about its axis a chamber a shot and
##              swings out on the crane to load (M32A1)
##   `crane`    the yoke the cylinder swings out on (swings, doesn't turn)
##   `round_<n>` the case head in chamber n (turns and swings with the cylinder)
##   `speedloader` six rounds in a loader, authored where it seats on the
##              swung-out cylinder; shown and pushed in during a reload (.44 Magnum)
##   `lever`    a lever action's lever: swings about a hinge along the gun's side
##   `bolt`     a lever action's bolt: runs back (−X) with the lever
##   `hammer`   an exposed hammer: falls forward on the shot, cocked by the lever
##   `load_round` the cartridge going in at a loading gate during a reload
##   `mag_shell`  a clear magazine's body: gets an amber, see-through material
##   `mag_rounds` the rounds inside it, one mesh: a shader hides the fired ones
##                (UV.x = slot from the top; mag_rounds.gdshader)
##   `mag_follower` rides up the magazine's curve under the last round
##   `pump`     a pump gun's fore-end: racked back (−X) and forward each shot
##   `support_arm` the support hand and arm (in the arms model): rides the pump

const FEEL: ArmsFeel = preload("res://data/player/arms_feel.tres")

@export var config: ViewmodelConfig
@export var models: Array[PackedScene] = []
## Lazy model paths (used in player.tscn so unequipped guns stay out of VRAM).
@export var model_paths: PackedStringArray = PackedStringArray()

var _loaded: bool = false
## Only the most recent wheel choice needs its uninstantiated scenes.
## Hold them on that rig so leaving the map also releases the preview.
static var _preview: WeakRef
var _prefetched: Dictionary[String, Resource] = {}
var _arm_mask: String = ""
var _model_nodes: Array[Node] = []
var _display := Transform3D.IDENTITY
var _rim: ShaderMaterial
var _rim_meshes: Array[GeometryInstance3D] = []
var _rim_tween: Tween
var _pending_colors: BodyColors
var _slide: Node3D
var _slide_rest: Vector3
var _magazine: Node3D
var _mag_rest: Transform3D
var reload_motion := preload("res://src/player/reload_motion.gd").new()
var _cover: Node3D
var _cover_rest: Transform3D
var _belt: Node3D
var _belt_rest: Vector3
var _stock: Node3D
var _vent: Node3D
var _vent_rest: Vector3
var _glow: GeometryInstance3D
var _needle: Node3D
var _glow_mat: StandardMaterial3D
var _rail_lamps: ShaderMaterial
var _lens: GeometryInstance3D
var _reflex: ShaderMaterial
var _reticle: GeometryInstance3D
var _reticle_mat: StandardMaterial3D
var _holo: GeometryInstance3D
var _holo_mat: ShaderMaterial
var _pips: ShaderMaterial
var _optic: Node3D
var _handle: Node3D
var _handle_rest: Vector3
var _laser: GeometryInstance3D
var _cylinder: Node3D
var _cylinder_rest: Transform3D
var _crane: Node3D
var _crane_rest: Transform3D
var _speedloader: Node3D
var _speedloader_rest: Vector3
var _lever: Node3D
var _lever_rest: Transform3D
## A flamethrower's grip levers: the fuel valve (RT) and the igniter (LT).
var _valve: Node3D
var _valve_rest: Transform3D
var _igniter: Node3D
var _igniter_rest: Transform3D
var _bolt: Node3D
var _bolt_rest: Vector3
var _hammer: Node3D
var _hammer_rest: Transform3D
var _load_round: Node3D
var _load_rest: Vector3
var _pump: Node3D
var _pump_rest: Vector3
var _support: Node3D
var _support_rest: Transform3D
## The free hand hangs from this, so it can come off the gun whatever the reload or the pump does with it.
var _support_pivot: Node3D
var _hand_off: float = 0.0
var _hand_wanted_off: bool = false
## The arms (every model after the gun): their meshes, for the lever hand bend.
var _arm_roots: Array[Node] = []
var _bend_ready: bool = false
var _last_bend: float = 0.0
var _rounds: Array[Node3D] = []
var _round_rest: Array[Transform3D] = []
var _tinted: Array[GeometryInstance3D] = []
var _tint_mat: StandardMaterial3D
var _scoped: bool = false
var _mag_rounds: GeometryInstance3D
var _rounds_mat: ShaderMaterial
var _mag_follower: Node3D
var _follower_rest: Transform3D
var _shown_rounds: int = -1
var offhand: ViewmodelRig
var _draw_fraction: float = 0.0


func hide_offhand() -> void:
	if offhand and offhand.visible:
		offhand.visible = false
		_draw_fraction = 0.0
		set_support_hidden(false)


func show_offhand(delta: float, d: WeaponData) -> void:
	if not offhand:
		offhand = ViewmodelRig.new()
		offhand.name = "Offhand"
		offhand.config = config
		offhand.models = models
		offhand.model_paths = model_paths
		offhand._pending_colors = _pending_colors
		add_child(offhand)
		offhand.set_support_hidden(true)
		offhand._place_hand(1.0)
	offhand.visible = true
	set_support_hidden(true)
	_draw_fraction = move_toward(_draw_fraction, 1.0, delta / maxf(d.akimbo_draw_time, 0.001))
	var draw: float = 1.0 - smoothstep(0.0, 1.0, _draw_fraction)
	# Reflect the firing grip and recoil across the camera's vertical plane.
	var left: Transform3D = transform
	left.origin += d.draw_offset * draw
	left.basis = Basis(Vector3.BACK, deg_to_rad(d.draw_rotation_deg.z) * draw) * left.basis
	offhand.transform = transform.affine_inverse() * left.scaled(Vector3(-1, 1, 1))


func _ready() -> void:
	transform = config.weapon_transform()
	add_to_group(&"suit_painted")
	if visible or not models.is_empty():
		ensure_loaded()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		hide_offhand()
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible and not _loaded:
		ensure_loaded()


func is_loaded() -> bool:
	return _loaded


## Start the gun, arm and paint mask together while the previous gun holsters.
## The mask is bound by BodyColors, so the glTF loader won't request it.
func preload_async() -> void:
	var previous: ViewmodelRig = _preview.get_ref() if _preview else null
	if previous != self:
		if previous:
			previous._prefetched.clear()
		_preview = weakref(self)
	if _loaded or not is_inside_tree():
		return
	for p: String in model_paths:
		if p.is_empty():
			continue
		_prefetch_asset(get_tree(), p)
		if _pending_colors and p.get_file().begins_with("fp_arms"):
			_arm_mask = p.get_base_dir().path_join("textures/%s_regions.png" % p.get_file().get_basename())
			# Shared grips use the original arms' atlas and paint mask.
			if not ResourceLoader.exists(_arm_mask.replace("_regions.png", "_basecolor.png")):
				_arm_mask = "res://assets/characters/fp_arms/textures/fp_arms_regions.png"
			if ResourceLoader.exists(_arm_mask):
				_prefetch_asset(get_tree(), _arm_mask)


## Every successful threaded request must be collected, even if the player
## skips past it or changes maps before it finishes. Poll from the tree so
## an outgoing rig cannot strand the job. A fast switch may already have
## collected it synchronously in ensure_loaded().
static func _prefetch_asset(tree: SceneTree, path: String) -> void:
	if ResourceLoader.has_cached(path) or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return
	if ResourceLoader.load_threaded_request(path) != OK:
		return
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
		status = ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return
	var asset: Resource = ResourceLoader.load_threaded_get(path)
	var rig: ViewmodelRig = _preview.get_ref()
	if asset and rig and not rig._loaded and (path in rig.model_paths or path == rig._arm_mask):
		rig._prefetched[path] = asset


## Instantiates the gun and arm models if they haven't been loaded yet.
func ensure_loaded() -> void:
	if _loaded:
		return
	var scenes: Array[PackedScene] = []
	if not models.is_empty():
		scenes = models
	else:
		for p: String in model_paths:
			if p.is_empty():
				continue
			var ps: PackedScene
			if _prefetched.has(p):
				ps = _prefetched[p] as PackedScene
			elif ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				ps = ResourceLoader.load_threaded_get(p) as PackedScene
			else:
				ps = load(p) as PackedScene
			if ps:
				scenes.append(ps)
	if scenes.is_empty():
		_prefetched.clear()
		return
	_loaded = true
	for idx: int in scenes.size():
		var scene: PackedScene = scenes[idx]
		var model: Node = scene.instantiate()
		add_child(model)
		_model_nodes.append(model)
		if idx == 0:
			preload("res://src/body/equipment_finish.gd").apply_weapon(model)
		if idx > 0:
			_arm_roots.append(model)
			if config and (config.firing_hand_offset != Vector3.ZERO or config.support_hand_offset != Vector3.ZERO):
				for mesh: Node in model.find_children("*", "MeshInstance3D", true, false):
					var hand: Node3D = mesh as Node3D
					hand.position += config.support_hand_offset if hand.name == &"support_arm" else config.firing_hand_offset
		for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
			var geo: GeometryInstance3D = node as GeometryInstance3D
			geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _slide == null:
			_slide = model.find_child("slide", true, false) as Node3D
		if _magazine == null:
			_magazine = model.find_child("magazine", true, false) as Node3D
		if _cover == null:
			_cover = model.find_child("cover", true, false) as Node3D
		if _belt == null:
			_belt = model.find_child("belt", true, false) as Node3D
		if _stock == null:
			_stock = model.find_child("stock", true, false) as Node3D
		if _vent == null:
			_vent = model.find_child("vent", true, false) as Node3D
		if _glow == null:
			_glow = model.find_child("glow", true, false) as GeometryInstance3D
		if _needle == null:
			_needle = model.find_child("needle", true, false) as Node3D
		if _lens == null:
			_lens = model.find_child("lens", true, false) as GeometryInstance3D
		if _reticle == null:
			_reticle = model.find_child("reticle", true, false) as GeometryInstance3D
		if _holo == null:
			_holo = model.find_child("holo", true, false) as GeometryInstance3D
		if _optic == null:
			_optic = model.find_child("optic", true, false) as Node3D
		if _handle == null:
			_handle = model.find_child("charging_handle", true, false) as Node3D
		if _laser == null:
			_laser = model.find_child("laser", true, false) as GeometryInstance3D
		if _cylinder == null:
			_cylinder = model.find_child("cylinder", true, false) as Node3D
			_crane = model.find_child("crane", true, false) as Node3D
			for k: int in 12:
				var r: Node3D = model.find_child("round_%d" % k, true, false) as Node3D
				if r == null:
					break
				_rounds.append(r)
				_round_rest.append(r.transform)
		if _speedloader == null:
			_speedloader = model.find_child("speedloader", true, false) as Node3D
		if _lever == null:
			_lever = model.find_child("lever", true, false) as Node3D
		if _valve == null:
			_valve = model.find_child("valve_lever", true, false) as Node3D
		if _igniter == null:
			_igniter = model.find_child("igniter_lever", true, false) as Node3D
		if _bolt == null:
			_bolt = model.find_child("bolt", true, false) as Node3D
		if _hammer == null:
			_hammer = model.find_child("hammer", true, false) as Node3D
		if _load_round == null:
			_load_round = model.find_child("load_round", true, false) as Node3D
		if _pump == null:
			_pump = model.find_child("pump", true, false) as Node3D
		if _support == null:
			_support = model.find_child("support_arm", true, false) as Node3D
		if _mag_rounds == null:
			_mag_rounds = model.find_child("mag_rounds", true, false) as GeometryInstance3D
			_mag_follower = model.find_child("mag_follower", true, false) as Node3D
			var shell: GeometryInstance3D = model.find_child("mag_shell", true, false) as GeometryInstance3D
			if shell:
				shell.material_override = _clear_polymer()
		for part: String in ["shell_hull", "mag_tape"]:
			var g: GeometryInstance3D = model.find_child(part, true, false) as GeometryInstance3D
			if g:
				_tinted.append(g)
	if _slide:
		_slide_rest = _slide.position
	if _magazine:
		_mag_rest = _magazine.transform
	if _cover:
		_cover_rest = _cover.transform
	if _belt:
		_belt_rest = _belt.position
	if _vent:
		_vent_rest = _vent.position
	if _handle:
		_handle_rest = _handle.position
	if _lever:
		_lever_rest = _lever.transform
	if _valve:
		_valve_rest = _valve.transform
	if _igniter:
		_igniter_rest = _igniter.transform
	if _bolt:
		_bolt_rest = _bolt.position
	if _hammer:
		_hammer_rest = _hammer.transform
	if _pump:
		_pump_rest = _pump.position
	if _support:
		_support_rest = _support.transform
		_support_pivot = Node3D.new()
		_support_pivot.name = "support_pivot"
		_support.get_parent().add_child(_support_pivot)
		_support.reparent(_support_pivot, false)
		_place_hand(_hand_off)
	if _load_round:
		_load_rest = _load_round.position
		_load_round.visible = false
	if _cylinder:
		_cylinder_rest = _cylinder.transform
	if _mag_rounds:
		_rounds_mat = ShaderMaterial.new()
		_rounds_mat.shader = preload("res://src/weapons/mag_rounds.gdshader")
		_mag_rounds.material_override = _rounds_mat
		if config and config.round_colors.size() == 2:
			_rounds_mat.set_shader_parameter(&"brass", config.round_colors[0])
			_rounds_mat.set_shader_parameter(&"copper", config.round_colors[1])
			_rounds_mat.set_shader_parameter(&"blades", config.round_blades)
	if _mag_follower:
		_follower_rest = _mag_follower.transform
	if _crane:
		_crane_rest = _crane.transform
	if _speedloader:
		_speedloader_rest = _speedloader.position
		_speedloader.visible = false
	if _laser:
		# The emitter window glows in the laser's colour whatever the bake did.
		var lit: StandardMaterial3D = StandardMaterial3D.new()
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_color = Color(0.45, 1.0, 0.5)
		_laser.material_override = lit
	if _holo:
		_holo_mat = ShaderMaterial.new()
		_holo_mat.shader = preload("res://src/weapons/holo_reticle.gdshader")
		_holo.material_override = _holo_mat
	if _glow and _holo:
		_pips = ShaderMaterial.new()
		_pips.shader = preload("res://src/weapons/mag_pips.gdshader")
		_glow.material_override = _pips
	elif _glow and _vent:
		_rail_lamps = ShaderMaterial.new()
		_rail_lamps.shader = preload("res://src/weapons/rail_lamps.gdshader")
		if config:
			_rail_lamps.set_shader_parameter(&"stages", float(config.lamp_stages))
			_rail_lamps.set_shader_parameter(&"panes", config.lamp_panes)
		_glow.material_override = _rail_lamps
	elif _glow:
		# Self-lit strips: no texture needed, the game sets colour and energy.
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		_glow_mat.albedo_color = Color(0.02, 0.03, 0.035)
		_glow_mat.roughness = 0.4
		_glow_mat.emission_enabled = true
		_glow_mat.emission = Color(0.35, 0.85, 1.0)
		_glow_mat.emission_energy_multiplier = 2.0
		_glow.material_override = _glow_mat
	if _reticle:
		_reticle_mat = StandardMaterial3D.new()
		_reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_reticle_mat.albedo_color = ReticleStyle.SEAGLASS
		_reticle.material_override = _reticle_mat
	if _lens is MeshInstance3D:
		var box: AABB = (_lens as MeshInstance3D).get_aabb()
		var glass: ShaderMaterial = ShaderMaterial.new()
		glass.shader = preload("res://src/weapons/reflex_glass.gdshader")
		glass.set_shader_parameter(&"aperture", Vector4(box.get_center().z, box.get_center().y,
				2.0 / maxf(box.size.z, 0.001), 2.0 / maxf(box.size.y, 0.001)))
		_lens.material_override = glass
		if config and config.reflex != ViewmodelConfig.Reflex.NONE:
			_reflex = glass
			_reflex.set_shader_parameter(&"projected", true)
			_reflex.set_shader_parameter(&"triangle", config.reflex == ViewmodelConfig.Reflex.GREEN_TRIANGLE)
			_reflex.set_shader_parameter(&"shards", config.reflex == ViewmodelConfig.Reflex.RED_SHARDS)
			set_reticle_target(0.0)
	if _pending_colors:
		# Keep the texture cached until the material takes ownership. A
		# fast draw may beat the process-frame collector above.
		if not _arm_mask.is_empty() and ResourceLoader.load_threaded_get_status(_arm_mask) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_prefetched[_arm_mask] = ResourceLoader.load_threaded_get(_arm_mask)
		_pending_colors.apply_to_model(self, false)
	_prefetched.clear()
	if _scoped:
		for n: Node in _model_nodes:
			var n3: Node3D = n as Node3D
			if n3:
				n3.visible = false


## One transient overlay on the gun model only. No extra passes between flashes.
func flash_overdrive(seconds: float) -> void:
	if _model_nodes.is_empty():
		return
	_clear_rim()
	if _rim == null:
		_rim = ShaderMaterial.new()
		_rim.shader = preload("res://src/vfx/nanite_rim.gdshader")
	for n: Node in _model_nodes[0].find_children("*", "MeshInstance3D", true, false):
		var mesh: GeometryInstance3D = n as GeometryInstance3D
		if not mesh.material_overlay and mesh.is_visible_in_tree():
			mesh.material_overlay = _rim
			_rim_meshes.append(mesh)
	_rim.set_shader_parameter(&"strength", 1.0)
	_rim_tween = create_tween().set_ignore_time_scale(true)
	_rim_tween.tween_property(_rim, "shader_parameter/strength", 0.0, seconds)
	_rim_tween.finished.connect(_clear_rim)


func _clear_rim() -> void:
	if _rim_tween and _rim_tween.is_valid():
		_rim_tween.kill()
	for mesh: GeometryInstance3D in _rim_meshes:
		if is_instance_valid(mesh) and mesh.material_overlay == _rim:
			mesh.material_overlay = null
	_rim_meshes.clear()


## Hides the gun and leaves the hands (the gun was tossed away).
func show_gun(on: bool) -> void:
	if not _model_nodes.is_empty():
		(_model_nodes[0] as Node3D).visible = on


## Frees the instantiated weapon and arm models when this rig hasn't been used
## recently (keeps weapon VRAM bounded on 4 GB phones). Only runs while hidden.
func unload_models() -> void:
	if not _loaded or visible or not models.is_empty():
		return
	_clear_rim()
	if offhand:
		offhand.queue_free()
		offhand = null
	for n: Node in _model_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_model_nodes.clear()
	_arm_roots.clear()
	_rounds.clear()
	_round_rest.clear()
	_tinted.clear()
	_slide = null
	_magazine = null
	_cover = null
	_belt = null
	_stock = null
	_vent = null
	_glow = null
	_needle = null
	_glow_mat = null
	_rail_lamps = null
	_lens = null
	_reflex = null
	_reticle = null
	_reticle_mat = null
	_holo = null
	_holo_mat = null
	_pips = null
	_optic = null
	_handle = null
	_laser = null
	_cylinder = null
	_crane = null
	_speedloader = null
	_lever = null
	_valve = null
	_igniter = null
	_bolt = null
	_hammer = null
	_load_round = null
	_pump = null
	_support = null
	_support_pivot = null
	reload_motion.reset()
	_display = Transform3D.IDENTITY
	_tint_mat = null
	_mag_rounds = null
	_rounds_mat = null
	_mag_follower = null
	_bend_ready = false
	_last_bend = 0.0
	_shown_rounds = -1
	_scoped = false
	_loaded = false


## The suit colours changed (BodyColors): repaint the arms. The guns have no
## region maps, so they're left alone.
func repaint(colors: BodyColors) -> void:
	_pending_colors = colors
	if colors and _loaded:
		colors.apply_to_model(self, false)
		FirstPersonDepth.cover(self)


func has_moving_slide() -> bool:
	ensure_loaded()
	return _slide != null


func has_part(part_name: StringName) -> bool:
	ensure_loaded()
	match part_name:
		&"lever":
			return _lever != null
		&"valve_lever":
			return _valve != null
		&"igniter_lever":
			return _igniter != null
		&"bolt":
			return _bolt != null
		&"hammer":
			return _hammer != null
		&"load_round":
			return _load_round != null
		&"pump":
			return _pump != null
		&"support_arm":
			return _support != null
		&"slide":
			return _slide != null
		&"magazine":
			return _magazine != null
		&"cover":
			return _cover != null
		&"belt":
			return _belt != null
		&"stock":
			return _stock != null
		&"vent":
			return _vent != null
		&"glow":
			return _glow != null
		&"lens":
			return _lens != null
		&"reticle":
			return _reticle != null or _reflex != null
		&"holo":
			return _holo != null
		&"optic":
			return _optic != null
		&"charging_handle":
			return _handle != null
		&"laser":
			return _laser != null
		&"cylinder":
			return _cylinder != null
		&"crane":
			return _crane != null
		&"speedloader":
			return _speedloader != null
		&"mag_rounds":
			return _mag_rounds != null
		&"mag_follower":
			return _mag_follower != null
	return false


## A clear magazine's body: smoky amber polymer you can see the rounds through.
static func _clear_polymer() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.62, 0.46, 0.26, 0.34)
	m.roughness = 0.16
	m.metallic_specular = 0.6
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	return m


## Rounds shown in a clear magazine (the fired ones hidden), and the follower
## turned up the magazine's curve (`step_deg` per round gone, about the line
## along Z through `center`, magazine space) or, in a straight one, `step` along it.
func set_mag_rounds(count: int, capacity: int, center: Vector3, step_deg: float, step := Vector3.ZERO) -> void:
	if _rounds_mat == null or count == _shown_rounds:
		return
	_shown_rounds = count
	_rounds_mat.set_shader_parameter(&"rounds", float(count))
	if _mag_follower:
		var gone := float(maxi(capacity - count, 0))
		var a: float = deg_to_rad(step_deg) * gone
		_mag_follower.transform = Transform3D(Basis(), step * gone + center) * Transform3D(Basis(Vector3(0, 0, 1), a), Vector3.ZERO) \
				* Transform3D(Basis(), -center) * _follower_rest


func mag_rounds_shown() -> int:
	return _shown_rounds


func follower_transform() -> Transform3D:
	return _mag_follower.transform if _mag_follower else Transform3D()


## Slide travel back from rest, metres (weapon space −X).
func set_slide(back: float) -> void:
	if offhand and offhand.visible:
		offhand.set_slide(back)
	if _slide:
		_slide.position = _slide_rest + Vector3(-back, 0.0, 0.0)


## The free hand, box and belt follow the same reload clock. Apply after
## the pump stroke so a shell-loading hand can leave its moving fore-end.
func update_reload(m: GunMechanism, delta: float, one_handed: float) -> void:
	_move_hand(delta)
	if not reload_motion.update(m, config, delta):
		return
	if _support:
		_support.transform = reload_motion.hand * _support_rest.translated(pump_position())
	if _magazine:
		_magazine.transform = reload_motion.magazine * _mag_rest
	if _belt:
		_belt.visible = reload_motion.magazine.origin.length_squared() < 0.02 * 0.02
	# Rotate the models around the firing grip, leaving the parent rig and
	# projectile origins intact. A one-handed reload keeps its authored dip.
	var amount := reload_motion.lift * (1.0 - one_handed)
	_display = Transform3D.IDENTITY
	if amount > 0.0:
		var turn := Basis.from_euler(config.reload_turn_deg * deg_to_rad(amount))
		var pivot := transform * m.data.grip_pivot
		var offset := config.reload_lift * amount + pivot - turn * pivot
		_display = transform.affine_inverse() * Transform3D(turn, offset) * transform
	for model: Node in _model_nodes:
		(model as Node3D).transform = _display


## Cosmetic emitters follow the rendered gun, including a reload in progress.
func model_transform() -> Transform3D:
	return global_transform * _display


## Feed cover open angle (degrees about `hinge`: positive swings the front up,
## negative the rear up).
func set_cover_open(angle_deg: float, hinge: Vector3) -> void:
	if _cover:
		var r: Transform3D = Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(angle_deg)), Vector3.ZERO)
		_cover.transform = Transform3D(Basis(), hinge) * r * Transform3D(Basis(), -hinge) * _cover_rest


## Lever swung `angle_deg` about the line along the gun's side (Z) through `hinge`.
func set_lever(angle_deg: float, hinge: Vector3) -> void:
	if _lever:
		_lever.transform = _hinged(angle_deg, hinge) * _lever_rest


## A flamethrower's grip levers, 0 (out) to 1 (pulled in).
func set_fuel_levers(valve: float, igniter: float, d: WeaponData) -> void:
	if _valve:
		_valve.transform = _hinged(d.lever_squeeze_deg * valve, d.valve_hinge) * _valve_rest
	if _igniter:
		_igniter.transform = _hinged(d.lever_squeeze_deg * igniter, d.igniter_hinge) * _igniter_rest


func lever_transform() -> Transform3D:
	return _lever.transform if _lever else Transform3D()


## Pump (fore-end) travel back from rest, metres (weapon space −X); the
## support arm goes with it.
func set_pump(back: float) -> void:
	if _pump:
		_pump.position = _pump_rest + Vector3(-back, 0.0, 0.0)
	if _support:
		_support.position = _support_rest.origin + Vector3(-back, 0.0, 0.0)


func pump_position() -> Vector3:
	return _pump.position - _pump_rest if _pump else Vector3.ZERO


func support_position() -> Vector3:
	return _support.position - _support_rest.origin if _support else Vector3.ZERO


## Bolt travel back from rest, metres (weapon space −X).
## The Clinch has the left hand (docs/design.md §5.7c): the gun's support
## hand and arm (`support_arm`) are hidden so there's never a second left hand.
func set_support_hidden(hidden: bool) -> void:
	_hand_wanted_off = hidden
	if not is_visible_in_tree():
		_place_hand(1.0 if hidden else 0.0)


## The hand comes off the gun, or back onto it, over a tenth of a second.
func _move_hand(delta: float) -> void:
	var to: float = 1.0 if _hand_wanted_off else 0.0
	if _hand_off != to:
		_place_hand(move_toward(_hand_off, to, delta / (FEEL.hand_off_time if _hand_wanted_off else FEEL.hand_on_time)))


func _place_hand(off: float) -> void:
	_hand_off = off
	if _support_pivot == null:
		return
	_support.visible = off < 1.0
	var k: float = smoothstep(0.0, 1.0, off)
	var turn: Basis = Basis.from_euler(FEEL.hand_away_turn_deg * (PI / 180.0) * k)
	var palm: Vector3 = config.support_grip
	_support_pivot.transform = Transform3D(turn, palm - turn * palm + FEEL.hand_away * k)


func set_bolt(back: float) -> void:
	if _bolt:
		_bolt.position = _bolt_rest + Vector3(-back, 0.0, 0.0)


## The firing hand goes with a lever: turned `angle_rad` about the line
## along Z through `pivot` (weapon space), bending at the wrist
## (suit_paint.gdshader). 0 puts it back on the grip.
func set_hand_bend(angle_rad: float, pivot: Vector3) -> void:
	if _arm_roots.is_empty() or is_equal_approx(angle_rad, _last_bend):
		return
	_last_bend = angle_rad
	if not _bend_ready:
		if angle_rad == 0.0:
			return
		_bend_ready = true
		# Unpainted arms still wear the baked StandardMaterial: give them the
		# suit shader (no colours: the baked look) so they can bend.
		for root: Node in _arm_roots:
			for n: Node in root.find_children("*", "MeshInstance3D", true, false):
				var mi: MeshInstance3D = n as MeshInstance3D
				if mi.get_surface_override_material(0) == null:
					BodyColors.new().apply_to_model(root, false)
					FirstPersonDepth.cover(root)
					break
	for root: Node in _arm_roots:
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			var to_w: Transform3D = global_transform.affine_inverse() * mi.global_transform
			for i: int in mi.get_surface_override_material_count():
				var m: ShaderMaterial = mi.get_surface_override_material(i) as ShaderMaterial
				if m == null:
					continue
				m.set_shader_parameter(&"bend_angle", angle_rad)
				m.set_shader_parameter(&"bend_pivot", pivot)
				m.set_shader_parameter(&"bend_to_weapon", Projection(to_w))
				m.set_shader_parameter(&"bend_from_weapon", Projection(to_w.affine_inverse()))


## Hammer turned `angle_deg` from cocked about the line along Z through `hinge`.
func set_hammer(angle_deg: float, hinge: Vector3) -> void:
	if _hammer:
		_hammer.transform = _hinged(angle_deg, hinge) * _hammer_rest


## The round at the loading gate: hidden at `t` < 0, else on its way in
## from `from` (weapon-space offset) at t = 0 to home at t = 1.
func set_load_round(t: float, from: Vector3) -> void:
	if _load_round == null:
		return
	_load_round.visible = t >= 0.0 and t < 0.98
	if t >= 0.0:
		var k: float = smoothstep(0.0, 1.0, t)
		_load_round.position = _load_rest + from * (1.0 - k)


func has_lever() -> bool:
	ensure_loaded()
	return _lever != null


static func _hinged(angle_deg: float, hinge: Vector3) -> Transform3D:
	return Transform3D(Basis(), hinge) * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(angle_deg)), Vector3.ZERO) \
			* Transform3D(Basis(), -hinge)


## Shows the stock at the hip, hides it once the sights are mostly up.
func set_aimed(ads: float) -> void:
	if _stock:
		_stock.visible = ads < 0.6
	if _reflex:
		_reflex.set_shader_parameter(&"aim", ads)


## Vent shroud lift above its rest position, metres.
func set_vent(lift: float) -> void:
	if _vent:
		_vent.position = _vent_rest + Vector3(0.0, lift, 0.0)


## Glow strips: emission colour and energy.
func set_glow(color: Color, energy: float, charge: float = 1.0) -> void:
	if _rail_lamps:
		_rail_lamps.set_shader_parameter(&"tint", color)
		_rail_lamps.set_shader_parameter(&"energy", energy)
		_rail_lamps.set_shader_parameter(&"charge", charge)
	elif _glow_mat:
		_glow_mat.emission = color
		_glow_mat.emission_energy_multiplier = energy


## A charge meter's needle: 0..1 is 92 degrees of scale, and it lags like a real movement.
func set_meter(charge: float, delta: float) -> void:
	if _needle:
		_needle.rotation.x = lerpf(_needle.rotation.x, deg_to_rad(92.0) * clampf(charge, 0.0, 1.0), 1.0 - exp(-14.0 * delta))


## The holographic sight: `rounds` of `capacity` light the ring, a round in the
## chamber the dot. `amount` 0..1 raised to the eye, `enemy` 0..1 on a man,
## `kick` 1 as a shot goes off.
func set_holo(rounds: int, capacity: int, chambered: bool, amount: float, enemy: float, kick: float) -> void:
	if _holo_mat:
		_holo_mat.set_shader_parameter(&"rounds", rounds)
		_holo_mat.set_shader_parameter(&"capacity", capacity)
		_holo_mat.set_shader_parameter(&"chambered", 1.0 if chambered else 0.0)
		_holo_mat.set_shader_parameter(&"amount", amount)
		_holo_mat.set_shader_parameter(&"enemy", enemy)
		_holo_mat.set_shader_parameter(&"kick", kick)


## The sight's four magazine pips.
func set_pips(lit: int, color: Color) -> void:
	if _pips:
		_pips.set_shader_parameter(&"lit", lit)
		_pips.set_shader_parameter(&"tint", color)


## Preserve a reflex sight's native hue. The Lance deepens to crimson
## over a target, the pistol's green triangle grows a little brighter.
## `kick` is 1 at a shot and falls to 0: the K-40's blades jump open with it.
func set_reticle_target(enemy: float, kick: float = 0.0) -> void:
	if _reflex:
		_reflex.set_shader_parameter(&"enemy", enemy)
		_reflex.set_shader_parameter(&"kick", kick)
		var color: Color = Color(1.0, 0.055, 0.025).lerp(ReticleStyle.CRIMSON, enemy)
		if config.reflex == ViewmodelConfig.Reflex.GREEN_TRIANGLE:
			color = Color(0.08, 0.94, 0.28).lerp(Color(0.38, 1.0, 0.45), enemy)
		set_reticle_color(color)
	elif _reticle_mat:
		set_reticle_color(ReticleStyle.color(enemy))


func set_reticle_color(color: Color) -> void:
	if _reticle_mat:
		_reticle_mat.albedo_color = color
	if _reflex:
		_reflex.set_shader_parameter(&"ink", color)


func set_reticle_visible(on: bool) -> void:
	if _reticle:
		_reticle.visible = on
	if _reflex:
		_reflex.set_shader_parameter(&"projected", on)


func reticle_color() -> Color:
	if _reflex:
		return _reflex.get_shader_parameter(&"ink")
	return _reticle_mat.albedo_color if _reticle_mat else Color.WHITE


func glow_energy() -> float:
	if _rail_lamps:
		return _rail_lamps.get_shader_parameter(&"energy")
	return _glow_mat.emission_energy_multiplier if _glow_mat else 0.0
## Mounts or removes the optic.
func set_optic(mounted: bool) -> void:
	if _optic:
		_optic.visible = mounted


func optic_mounted() -> bool:
	return _optic != null and _optic.visible


## Colours the loaded-shell markers (top shell hull, magazine tape).
func set_shell_color(color: Color) -> void:
	if _tinted.is_empty():
		return
	if _tint_mat == null:
		_tint_mat = StandardMaterial3D.new()
		_tint_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		_tint_mat.roughness = 0.55
		FirstPersonDepth.cover_material(_tint_mat)
		for g: GeometryInstance3D in _tinted:
			g.material_override = _tint_mat
	_tint_mat.albedo_color = color


func shell_color() -> Color:
	return _tint_mat.albedo_color if _tint_mat else Color.WHITE


## Looking through the optic: the whole viewmodel steps aside for the HUD's scope view.
func set_scoped(scoped: bool) -> void:
	if scoped == _scoped:
		return
	_scoped = scoped
	for child: Node in get_children():
		var n: Node3D = child as Node3D
		if n:
			n.visible = not scoped


func is_scoped() -> bool:
	return _scoped


## Cocking handle travel back from rest, metres (weapon space −X).
func set_charging_handle(back: float) -> void:
	if _handle:
		_handle.position = _handle_rest + Vector3(-back, 0.0, 0.0)


func charging_handle_back() -> float:
	return _handle_rest.x - _handle.position.x if _handle else 0.0


## Belt offset from rest (weapon space), for the feed shake.
func set_belt_offset(offset: Vector3) -> void:
	if _belt:
		_belt.position = _belt_rest + offset


## Revolver cylinder: turned `index_deg` about the line along X through
## `axis` (weapon space), and swung out `swing_deg` with the crane about the
## line along X through `hinge`. The case heads go with it.
func set_cylinder(index_deg: float, swing_deg: float, axis: Vector3, hinge: Vector3) -> void:
	if _cylinder == null:
		return
	var spin: Transform3D = Transform3D(Basis(), axis) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(index_deg)), Vector3.ZERO) \
			* Transform3D(Basis(), -axis)
	var swing: Transform3D = Transform3D(Basis(), hinge) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(swing_deg)), Vector3.ZERO) \
			* Transform3D(Basis(), -hinge)
	_cylinder.transform = swing * spin * _cylinder_rest
	if _crane:
		_crane.transform = swing * _crane_rest
	for k: int in _rounds.size():
		_rounds[k].transform = swing * spin * _round_rest[k]


## The speedloader: shown or not, `offset` (weapon space) from where it seats.
func set_speedloader(shown: bool, offset: Vector3) -> void:
	if _speedloader:
		_speedloader.visible = shown
		_speedloader.position = _speedloader_rest + offset


func speedloader_shown() -> bool:
	return _speedloader != null and _speedloader.visible


## Shows or hides the case head in chamber `k`.
func set_round_visible(k: int, shown: bool) -> void:
	if k >= 0 and k < _rounds.size():
		_rounds[k].visible = shown


func round_visible(k: int) -> bool:
	return k >= 0 and k < _rounds.size() and _rounds[k].visible


## The cylinder's transform in weapon space (tests).
func cylinder_transform() -> Transform3D:
	return _cylinder.transform if _cylinder else Transform3D()
