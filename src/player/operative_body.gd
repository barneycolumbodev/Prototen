class_name OperativeBody
extends Node3D
## The live GS-2. One skeleton follows the controller, even when the current
## camera changes to a Shrike or a cinematic. An external camera sees the
## complete suit. At the eye only the torso and legs supplement the existing
## weapon, melee and augment rigs. This never moves the camera or collision.

const EXTERNAL_LAYER: int = 1 << 19
const EYE_BONES: Array[String] = ["root", "hips", "spine", "chest", "thigh", "shin", "foot"]

var appearance: BodyAppearance
var external: bool = false
var _player: Player
var _camera: Camera3D
var _weapon: PlayerWeapon
var _suit: MeshInstance3D
var _full_mesh: Mesh
var _eye_mesh: Mesh
var _pose: OperativePose = OperativePose.new()
var _arms: OperativeWeaponPose = OperativeWeaponPose.new()
var _contacts: MultiMeshInstance3D
var _under_cloak: Dictionary[GeometryInstance3D, Material] = {}
## A scene poses him (docs/design.md §5.9). Dead or alive, he's drawn.
var puppet: Puppet:
	set(v):
		if puppet == v:
			return
		puppet = v
		_pose.reset()
		if v:
			v.held = _arms.hold(_player)
		else:
			_arms.clear()


func _ready() -> void:
	_player = get_parent() as Player
	_camera = _player.camera()
	_weapon = _player.weapon()
	# Read the final recoil, stride, held gun and kick for this frame.
	process_priority = 50
	rotation.y = PI
	visible = false
	appearance = BodyAppearance.new()
	appearance.name = "Appearance"
	appearance.loadout = _player.loadout
	appearance.colors = _player.colors
	add_child(appearance)
	appearance.sync_weapon(_weapon)
	_suit = appearance.part_mesh("operative")
	_full_mesh = _suit.mesh
	_eye_mesh = _suit.get_meta(&"first_person_mesh")
	_suit.mesh = _eye_mesh
	_camera.cull_mask &= ~EXTERNAL_LAYER
	appearance.part_mesh("operative_head").layers = EXTERNAL_LAYER
	appearance.part_mesh("operative_helmet").layers = EXTERNAL_LAYER
	_filter_hardware()
	_pose.setup(appearance)
	_arms.setup(appearance, EXTERNAL_LAYER)
	_make_contacts()
	_player.colors_changed.connect(_repaint)
	_player.cloak_changed.connect(set_cloak)
	_player.augments.status.closed.connect(_sync_helmet)


func _sync_helmet() -> void:
	var preview: BodyAppearance = _player.augments.status.appearance
	if preview:
		appearance.helmet_on = preview.helmet_on


func _repaint() -> void:
	var cloak: Material = _arms.cloak
	if cloak:
		set_cloak(null)
	appearance.colors = _player.colors
	appearance.repaint()
	if cloak:
		set_cloak(cloak)


## The shroud covers everything on the skeleton, including holstered and
## currently hidden pieces. Held weapons may be swapped during a flight.
func set_cloak(material: Material) -> void:
	_arms.cloak = material
	if material:
		for n: Node in appearance.skeleton.find_children("*", "GeometryInstance3D", true, false):
			var g: GeometryInstance3D = n as GeometryInstance3D
			_under_cloak[g] = g.material_override
			g.material_override = material
	else:
		for g: GeometryInstance3D in _under_cloak:
			if is_instance_valid(g):
				g.material_override = _under_cloak[g]
		_under_cloak.clear()


func rebuild() -> void:
	appearance.loadout = _player.loadout
	appearance.rebuild()
	_filter_hardware()


func _filter_hardware() -> void:
	# Mask the entire socket, including any newly installed arm or head kit.
	for piece: Node3D in appearance.mounted:
		var socket: BoneAttachment3D = piece.get_parent() as BoneAttachment3D
		if String(socket.bone_name).get_slice(".", 0) in EYE_BONES:
			continue
		if piece is GeometryInstance3D:
			(piece as GeometryInstance3D).layers = EXTERNAL_LAYER
		for n: Node in piece.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).layers = EXTERNAL_LAYER


func _set_external(on: bool) -> void:
	external = on
	position = Vector3.ZERO
	# Hide the viewmodel hierarchy as a unit. No change to individual
	# visibility states, including weapons swapped during the handover.
	_camera.visible = not on
	_weapon.laser.visible = not on
	_suit.mesh = _full_mesh if on else _eye_mesh
	if not on:
		_arms.clear()


## The view is back in his eyes: the body goes and the gun comes up in this very
## frame, or the first picture is the inside of his back.
func back_in_eye() -> void:
	if puppet or not _camera.current:
		return
	if external:
		_set_external(false)
	visible = false


func _process(delta: float) -> void:
	var outside: bool = not _camera.current
	if external != outside:
		_set_external(outside)
	var draw: bool = puppet != null or (not _player.dead and (external or _can_see_self()))
	if visible != draw:
		visible = draw
	if not draw:
		return
	appearance.sync_weapon(_weapon)
	if puppet:
		_arms.sync()
		_contacts.visible = false
		return
	_pose.update(_player, delta, null if external else self)
	if external:
		_arms.update(_player, delta)
	_update_contacts()


func _can_see_self() -> bool:
	if _player.dropkick_view and _player.dropkick_view.rig.visible:
		return false
	# In a slide the boots project forward. Otherwise skip even the IK
	# until the bottom of the frustum could reach a knee or a swinging toe.
	if _player.is_sliding() or _player.in_dive_stance():
		return true
	var down: float = asin(clampf(_camera.global_basis.z.y, -1.0, 1.0))
	return down + deg_to_rad(_camera.fov * 0.5) > deg_to_rad(50.0)


## Contact under each boot on lightmapped floors. Use the same support
## planes as the IK. The hip contact during a slide shares the draw call.
func _make_contacts() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = Vector2(0.32, 0.58)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://src/levels/blob_shadow.gdshader")
	quad.material = mat
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = 3
	mm.visible_instance_count = 2
	_contacts = MultiMeshInstance3D.new()
	_contacts.name = "FootContact"
	_contacts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contacts.multimesh = mm
	add_child(_contacts)


func _update_contacts() -> void:
	_contacts.visible = _player.is_on_floor() and not _player.is_mantling() and _player.body.cloak < 0.5
	if not _contacts.visible:
		return
	var inv: Transform3D = global_transform.affine_inverse()
	var sliding: bool = _player.is_sliding()
	_contacts.multimesh.visible_instance_count = 3 if sliding else 2
	if sliding:
		var up: Vector3 = inv.basis * _player.get_floor_normal()
		var seat: Basis = Basis(Quaternion(Vector3.UP, up)).scaled_local(Vector3(2.1, 1.0, 1.35))
		_contacts.multimesh.set_instance_transform(2, Transform3D(seat, up * 0.018 + seat.z * 0.08))
	for i: int in _pose.legs.size():
		var leg: OperativePose.Leg = _pose.legs[i]
		if not leg.supported:
			_contacts.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
			continue
		var support: Vector3 = inv * leg.ground
		var plane: Basis = Basis(Quaternion(Vector3.UP, inv.basis * leg.ground_normal)) * Basis(Vector3.UP, leg.angles.y)
		var lift: float = maxf(0.0, leg.ankle.y - support.y - leg.ankle_height)
		var size: float = clampf(1.0 - 4.0 * lift, 0.01, 1.0)
		var center: Vector3 = support + plane.y * 0.012 + plane.z * 0.075
		_contacts.multimesh.set_instance_transform(i, Transform3D(plane.scaled(Vector3.ONE * size), center))
