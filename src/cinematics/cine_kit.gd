class_name CineKit
extends RefCounted
## The operative's hardware, out and working in a scene (docs/design.md
## §5.10): the same models the first-person arms use, put on the third-person
## body, and the few lines, lights and props the augment executions share.
## Everything here goes away with the scene.

## The first-person models lie along +X with the wrist at the origin, the back
## of the arm up. In a hand bone's own axes that is +Y with the back along +Z.
const ALONG_ARM: Basis = Basis(Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0))
## The same for hardware that sits on the chest or the back: +X is ahead.
const AHEAD: Basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0))


## One augment's model on a bone (or loose in the scene), its deploy clip
## scrubbed by the scene's clock.
class Gear:
	extends Node3D
	var model: Node3D
	var anim: AnimationPlayer
	var span: float = 1.0
	var _worn: Array[Node3D] = []
	var _lit: Dictionary[String, StandardMaterial3D] = {}

	func setup(path: String, bare: PackedStringArray) -> void:
		var packed: PackedScene = load(path) as PackedScene
		model = packed.instantiate() as Node3D
		add_child(model)
		for n: Node in model.find_children("*", "AnimationPlayer", true, false):
			anim = n as AnimationPlayer
			anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			var clip: StringName = anim.get_animation_list()[0]
			span = anim.get_animation(clip).length
			anim.play(clip)
			break
		seek(0.0)
		for n: Node in model.find_children("*", "MeshInstance3D", true, false):
			for word: String in bare:
				if String(n.name).begins_with(word):
					(n as MeshInstance3D).visible = false
		RigidMerge.apply(model)

	## 0 folded, 1 open.
	func seek(k: float) -> void:
		if anim:
			anim.seek(clampf(k, 0.0, 1.0) * span, true)

	func part(part_name: String) -> Node3D:
		return model.find_child(part_name, true, false) as Node3D

	func tip(part_name: String) -> Vector3:
		return part(part_name).global_position

	## How bright the surfaces called `mat_name` burn.
	func light(mat_name: String, energy: float) -> void:
		if not _lit.has(mat_name):
			_lit[mat_name] = _find(mat_name)
		if _lit[mat_name]:
			_lit[mat_name].emission_energy_multiplier = energy

	func _find(mat_name: String) -> StandardMaterial3D:
		var shared: StandardMaterial3D = null
		for n: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			for i: int in mi.mesh.get_surface_count():
				var m: StandardMaterial3D = mi.get_active_material(i) as StandardMaterial3D
				if m == null or m.resource_name != mat_name:
					continue
				if shared == null:
					shared = m.duplicate() as StandardMaterial3D
				mi.set_surface_override_material(i, shared)
		return shared

	## The folded piece he wears makes room for this one.
	func instead_of(look: BodyAppearance, id: StringName, only: StringName = &"") -> void:
		for i: int in look.mounted.size():
			if look.mounted_ids[i] != id or not is_instance_valid(look.mounted[i]):
				continue
			var socket: BoneAttachment3D = look.mounted[i].get_parent() as BoneAttachment3D
			if only == &"" or (socket and socket.bone_name == only):
				look.mounted[i].visible = false
				_worn.append(look.mounted[i])

	func _exit_tree() -> void:
		for n: Node3D in _worn:
			if is_instance_valid(n):
				n.visible = true


## A line drawn fresh every frame: a filament, a cable, a tendril.
class Line:
	extends MeshInstance3D
	var _im: ImmediateMesh = ImmediateMesh.new()

	func _init() -> void:
		top_level = true
		mesh = _im
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	## `radii` as for Tube.add: one for all, or one per point.
	func draw(points: PackedVector3Array, radii: PackedFloat32Array, sides: int = 6, v_per_m: float = 6.0) -> void:
		_im.clear_surfaces()
		global_transform = Transform3D.IDENTITY
		if points.size() < 2 or points[0].distance_squared_to(points[points.size() - 1]) < 0.0001:
			return
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		Tube.add(_im, points, radii, sides, v_per_m)
		_im.surface_end()

	## The mesh arm's tendril from `root` to `tip`, its four fingers `grip`
	## closed (0 to 1) round something `size` across.
	func tendril(root: Vector3, tip: Vector3, sag: Vector3, grip: float, size: float = 0.13) -> void:
		_im.clear_surfaces()
		global_transform = Transform3D.IDENTITY
		var span: float = root.distance_to(tip)
		if span < 0.05:
			return
		var path: PackedVector3Array = Tube.bezier(root, root.lerp(tip, 0.5) + sag, tip, clampi(roundi(span * 4.0) + 6, 6, 20))
		var radii: PackedFloat32Array = PackedFloat32Array()
		for i: int in path.size():
			var k: float = float(i) / (path.size() - 1)
			radii.append(0.034 * (1.0 + 0.4 * pow(1.0 - k, 6.0) + 0.35 * pow(k, 8.0)))
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		Tube.add(_im, path, radii, 8, 6.0)
		var fwd: Vector3 = (tip - path[path.size() - 2]).normalized()
		var up: Vector3 = fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT).normalized()
		var side: Vector3 = fwd.cross(up)
		for k: int in 4:
			var a: float = TAU * k / 4.0 + 0.6
			var out: Vector3 = up * cos(a) + side * sin(a)
			var p1: Vector3 = tip + out * size * lerpf(0.9, 0.75, grip) + fwd * size * 0.45
			var p2: Vector3 = tip + out * size * lerpf(1.1, 0.1, grip) + fwd * size * lerpf(1.5, 1.15, grip)
			Tube.add(_im, Tube.bezier(tip, p1, p2, 5), PackedFloat32Array([0.021, 0.019, 0.016, 0.013, 0.009, 0.004]), 5, 6.0)
		_im.surface_end()

	func wipe() -> void:
		_im.clear_surfaces()


## A thruster's exhaust: a cone of light on one of his bones.
class Plume:
	extends Node3D
	var _cone: MeshInstance3D

	func setup(color: Color, width: float) -> void:
		_cone = MeshInstance3D.new()
		var m: CylinderMesh = CylinderMesh.new()
		m.bottom_radius = width
		m.top_radius = width * 0.12
		m.height = 1.0
		m.radial_segments = 10
		m.cap_top = false
		m.cap_bottom = false
		_cone.mesh = m
		_cone.position.y = 0.5
		_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cone.material_override = CineKit.glow(color, 0.42)
		add_child(_cone)
		var core: MeshInstance3D = _cone.duplicate() as MeshInstance3D
		core.material_override = CineKit.glow(color.lerp(Color.WHITE, 0.6), 0.55)
		core.scale = Vector3(0.45, 0.6, 0.45)
		core.position.y = 0.3
		add_child(core)
		throttle(0.0)

	## `length` of the flame in metres; 0 is off.
	func throttle(length: float) -> void:
		visible = length > 0.02
		var w: float = randf_range(0.85, 1.15)
		scale = Vector3(w, maxf(length * randf_range(0.85, 1.15), 0.01), w)


# ------------------------------------------------------------------ hardware

static func model_path(id: StringName) -> String:
	if id == &"xs4_switchback":
		return "res://assets/augments/xs4_switchback/xs4.gltf"
	if id == &"rk8_requisition_key":
		return "res://assets/augments/rk8_requisition_key/rk8.gltf"
	return "res://assets/augments/%s/%s.gltf" % [id, id]


## `id`'s model on the operative's forearm (`side` "L" or "R"), without the
## pieces whose names start with one of `bare` (its own sleeve and hand: he
## has those already). `fit` scales it to the suit: along the arm (the
## first-person sleeves run past his elbow), up and across.
static func on_arm(c: ExecContext, id: StringName, side: String, bare: PackedStringArray, fit: Vector3 = Vector3.ONE) -> Gear:
	var look: BodyAppearance = c.player.operative.appearance
	var hand: Transform3D = look.skeleton.get_bone_global_rest(look.skeleton.find_bone("hand." + side))
	return _mount(c, id, StringName("forearm." + side), hand * Transform3D(ALONG_ARM.scaled_local(fit), Vector3.ZERO), bare)


## `id`'s model on another bone, its origin at `at` in the rest pose.
static func on_body(c: ExecContext, id: StringName, bone: StringName, at: Vector3, bare: PackedStringArray = [], turn: Basis = AHEAD) -> Gear:
	return _mount(c, id, bone, Transform3D(turn, at), bare)


static func _mount(c: ExecContext, id: StringName, bone: StringName, model_xform: Transform3D, bare: PackedStringArray) -> Gear:
	var look: BodyAppearance = c.player.operative.appearance
	var g: Gear = Gear.new()
	g.setup(model_path(id), bare)
	var bi: int = look.skeleton.find_bone(bone)
	c.stage.prop(g, look._socket(bone))
	g.transform = look.skeleton.get_bone_global_rest(bi).affine_inverse() * model_xform
	if c.player.colors:
		c.player.colors.apply_to_model(g.model, true)
	return g


## A model of its own in the scene (a drone, a puck, the Breakwater).
static func loose(c: ExecContext, id: StringName, bare: PackedStringArray = []) -> Gear:
	var g: Gear = Gear.new()
	g.setup(model_path(id), bare)
	g.top_level = true
	c.stage.prop(g)
	g.visible = false
	return g


## A plain model in the scene, off until shown.
static func thing(c: ExecContext, path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	var n: Node3D = packed.instantiate() as Node3D
	n.top_level = true
	c.stage.prop(n)
	n.visible = false
	return n


## The combat knife in his right hand, off until shown.
static func knife(c: ExecContext) -> Node3D:
	var packed: PackedScene = load("res://assets/weapons/knife/knife_fp.gltf") as PackedScene
	var arm: Node3D = packed.instantiate() as Node3D
	var blade: Node3D = arm.find_child("knife", true, false) as Node3D
	var at: Transform3D = blade.transform
	blade.owner = null
	blade.get_parent().remove_child(blade)
	arm.free()
	c.stage.prop(blade, c.player.operative.appearance._socket(&"hand.R"))
	blade.transform = Transform3D(ALONG_ARM, Vector3.ZERO) * at
	blade.visible = false
	return blade


## Something of the scene's that rides on one of the man's bones; `at` is in
## that bone's rest axes at his size (as CineRef.on).
static func on_man(c: ExecContext, bone: StringName, thing_node: Node3D) -> Node3D:
	thing_node.top_level = true
	c.stage.prop(thing_node)
	c.stage.during(0.0, c.stage.length, func(_k: float, _d: float) -> void:
		if is_instance_valid(thing_node):
			var way: Vector3 = c.v.axis(bone, Vector3.UP)
			var out: Vector3 = c.v.axis(bone, Vector3.BACK)
			thing_node.global_transform = Transform3D(Basis(way.cross(out).normalized(), way, out), c.v.point(bone)))
	return thing_node


## Needles standing out of one of his bones, in a patch of `size` metres
## round `at`. Their ends glow.
static func quills(c: ExecContext, bone: StringName, at: Vector3, size: Vector3, count: int, color: Color) -> MultiMeshInstance3D:
	var spine: CylinderMesh = CylinderMesh.new()
	spine.top_radius = 0.0012
	spine.bottom_radius = 0.0034
	spine.height = 0.17
	spine.radial_segments = 4
	spine.rings = 0
	spine.material = glow(color, 1.0, false)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = spine
	mm.instance_count = count
	for i: int in count:
		var off: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * size
		var way: Vector3 = (Vector3.BACK + Vector3(randf_range(-0.35, 0.35), randf_range(-0.2, 0.35), 0.0)).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(Quaternion(Vector3.UP, way)), at + off + way * randf_range(0.03, 0.07)))
	mm.visible_instance_count = 0
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on_man(c, bone, node)
	return node


## The Switchback's standing wave round one end of a trade.
static func trade_field(c: ExecContext, reverse: bool) -> MeshInstance3D:
	var shell: CylinderMesh = CylinderMesh.new()
	shell.top_radius = 0.46
	shell.bottom_radius = 0.46
	shell.height = 2.0
	shell.radial_segments = 24
	shell.rings = 1
	shell.cap_top = false
	shell.cap_bottom = false
	var end: MeshInstance3D = MeshInstance3D.new()
	end.mesh = shell
	end.top_level = true
	end.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wave: ShaderMaterial = ShaderMaterial.new()
	wave.shader = load("res://src/augments/active/switchback/field.gdshader") as Shader
	wave.set_shader_parameter(&"reverse", reverse)
	end.material_override = wave
	c.stage.prop(end)
	end.visible = false
	return end


# ------------------------------------------------------------------ light and lines

static func glow(color: Color, energy: float = 1.6, add: bool = true) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, color.a)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


static func line(c: ExecContext, material: Material) -> Line:
	var l: Line = Line.new()
	l.material_override = material
	c.stage.prop(l)
	return l


## An exhaust on `bone` at `at` blowing along `way` (both in the rest pose).
static func plume(c: ExecContext, bone: StringName, at: Vector3, way: Vector3, color: Color, width: float = 0.05) -> Plume:
	var look: BodyAppearance = c.player.operative.appearance
	var p: Plume = Plume.new()
	p.setup(color, width)
	# A holder: `throttle` owns the flame's own scale.
	var holder: Node3D = Node3D.new()
	holder.add_child(p)
	c.stage.prop(holder, look._socket(bone))
	var rest: Transform3D = look.skeleton.get_bone_global_rest(look.skeleton.find_bone(bone))
	holder.transform = rest.affine_inverse() * Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), at)
	return p


## Both hands free: what he held is out of sight until the scene ends.
static func empty_hands(c: ExecContext) -> void:
	var gun: Node3D = c.a.held.node if c.a.held else null
	c.a.held = null
	if gun == null:
		return
	gun.hide()
	var keeper: Node3D = c.stage.prop(Node3D.new())
	keeper.tree_exiting.connect(func() -> void:
		if is_instance_valid(gun):
			gun.show())


## The operative walked up to his back.
static func from_behind(c: ExecContext) -> bool:
	var way: Vector3 = c.player.global_position - c.victim.global_position
	way.y = 0.0
	return way.length() > 0.05 and c.victim.global_basis.z.dot(way.normalized()) < -0.25


## His own hand out of the way of the machine that takes its place.
static func no_hand(c: ExecContext, side: String) -> void:
	var sk: Skeleton3D = c.player.operative.appearance.skeleton
	var i: int = sk.find_bone("hand." + side)
	sk.set_bone_pose_scale(i, Vector3.ONE * 0.01)
	var keeper: Node3D = c.stage.prop(Node3D.new())
	keeper.tree_exiting.connect(func() -> void:
		if is_instance_valid(sk):
			sk.set_bone_pose_scale(i, Vector3.ONE))


## A light of the scene's own, dark until something turns it up.
static func lamp(c: ExecContext, color: Color, reach: float = 4.0) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.top_level = true
	l.light_color = color
	l.light_energy = 0.0
	l.omni_range = reach
	l.shadow_enabled = false
	c.stage.prop(l)
	return l


static func arc(c: ExecContext, points: PackedVector3Array, color: Color, life: float = 0.2, width: float = 0.05) -> void:
	# The bolt is drawn for a fight at ten metres: at two it needs more kinks
	# and a thinner line.
	var fine: PackedVector3Array = PackedVector3Array([points[0]])
	for i: int in points.size() - 1:
		var n: int = clampi(roundi(points[i].distance_to(points[i + 1]) / 0.16), 1, 7)
		for k: int in range(1, n + 1):
			var p: Vector3 = points[i].lerp(points[i + 1], float(k) / n)
			if k < n:
				p += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.045
			fine.append(p)
	ArcBolt.spawn(c.stage, fine, color, life, width * 0.5)


static func smoke(at: Vector3, count: int = 6, dark: float = 0.5) -> void:
	Fx._emit(&"smoke", at, Vector3.UP, Color(dark, dark * 0.98, dark * 0.95, 0.5), count, 0.6)


static func sparks(at: Vector3, dir: Vector3, color: Color, count: int = 12, strength: float = 2.0) -> void:
	Fx._emit(&"sparks", at, dir, color, count, strength)


static func dust(at: Vector3, count: int = 14, strength: float = 1.0) -> void:
	Fx._emit(&"dust", at, Vector3.UP, Color(0.5, 0.47, 0.42, 0.35), ceili(count * 0.4), strength)


## A body going into the water.
static func splash(at: Vector3) -> void:
	Sfx.play_at(&"impact_water", at, 9.0, 0.05)
	for k: int in 3:
		Fx._emit(&"dust", at + Vector3(0.2 * (k - 1), 0.05, 0.0), Vector3.UP, Color(0.72, 0.78, 0.82, 0.5), 20, 1.4 + 0.7 * k)
	Fx._emit(&"glass", at, Vector3.UP, Color(0.8, 0.88, 0.95, 0.8), 30, 1.1)
