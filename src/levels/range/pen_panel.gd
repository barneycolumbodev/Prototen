class_name PenPanel
extends Node3D
## Penetration test station: a panel of real thickness in front of a
## cardboard witness card. The sign counts how many rounds that hit the
## panel made it to the card behind, and the energy they had left.
## Faces +Z (the shooter stands on +Z).

@export var surface: StringName = &"drywall"
@export var label: String = "Drywall"
## Panel layers: thickness of each sheet in metres, with `gap` of air between.
@export var layers: PackedFloat32Array = PackedFloat32Array([0.0127])
@export var gap: float = 0.0
@export var size: Vector2 = Vector2(1.0, 1.6)
@export var color: Color = Color(0.85, 0.84, 0.8)

## Fixed stations share a single batch. Colliders and counters remain per layer.
var batch: MultiMesh
var hits: int = 0
var through: int = 0
var last_exit_j: float = 0.0

var _shots_hit: Dictionary[int, bool] = {}
var _sign: Label3D


func _ready() -> void:
	add_to_group(&"range_targets")
	_build()
	_update_sign()


func on_layer_hit(hit: BallisticHit) -> void:
	if not _shots_hit.has(hit.shot_id):
		_shots_hit[hit.shot_id] = true
		hits += 1
		_update_sign()


func on_witness_hit(hit: BallisticHit) -> void:
	if _shots_hit.has(hit.shot_id) and _shots_hit[hit.shot_id]:
		_shots_hit[hit.shot_id] = false  # count each round once
		through += 1
		last_exit_j = hit.energy_in
		_update_sign()


func _update_sign() -> void:
	var total: float = 0.0
	for t: float in layers:
		total += t
	var mm: String = "%.1f mm" % (total * 1000.0) if total < 0.05 else "%.0f cm" % (total * 100.0)
	if layers.size() > 1:
		mm = "%d × %.1f mm" % [layers.size(), layers[0] * 1000.0]
	var s: String = "%s\n%s" % [label, mm]
	if hits > 0:
		s += "\n%d / %d through" % [through, hits]
		if through > 0:
			s += "\n%d J left" % roundi(last_exit_j)
	_sign.text = s


static func sheet_material() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://src/levels/range/panel.gdshader")
	mat.set_shader_parameter("finishes", load("res://assets/levels/range/finishes.webp"))
	return mat


static func make_batch(count: int) -> MultiMeshInstance3D:
	var lane: MultiMeshInstance3D = MultiMeshInstance3D.new()
	lane.name = "LaneSurfaces"
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = count
	mm.visible_instance_count = 0
	lane.multimesh = mm
	lane.material_override = sheet_material()
	return lane


func _sheet(origin: Transform3D, pos: Vector3, dims: Vector3, tint: Color, kind: StringName) -> void:
	var tile: float = 0.0
	var metal: float = 0.0
	match kind:
		&"wood":
			tile = 1.0
		&"sheet_metal", &"armor_plate":
			tile = 2.0
			metal = 0.7
		&"concrete":
			tile = 2.0
		&"cardboard":
			tile = 3.0
	var i: int = batch.visible_instance_count
	batch.set_instance_transform(i, origin * Transform3D(Basis.from_scale(dims), pos))
	var compatibility: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	batch.set_instance_color(i, tint if compatibility else tint.srgb_to_linear())
	batch.set_instance_custom_data(i, Color(tile / 3.0, metal, 0.0, 1.0))
	batch.visible_instance_count = i + 1


func _build() -> void:
	var origin: Transform3D = transform
	if not batch:
		# A standalone station keeps its batch in local space.
		var lane: MultiMeshInstance3D = make_batch(layers.size() + 3)
		add_child(lane)
		batch = lane.multimesh
		origin = Transform3D.IDENTITY
	var z: float = 0.0
	for t: float in layers:
		var body: LayerBody = LayerBody.new()
		body.station = self
		body.set_meta(&"surface", surface)
		body.position = Vector3(0, size.y * 0.5 + 0.1, z - t * 0.5)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(size.x, size.y, t)
		cs.shape = box
		body.add_child(cs)
		_sheet(origin, body.position, box.size, color, surface)
		add_child(body)
		z -= t + gap
	# Frame posts either side.
	var frame: StaticBody3D = StaticBody3D.new()
	frame.set_meta(&"surface", &"sheet_metal")
	add_child(frame)
	for side: float in [-1.0, 1.0]:
		var cs2: CollisionShape3D = CollisionShape3D.new()
		var post: BoxShape3D = BoxShape3D.new()
		post.size = Vector3(0.06, size.y + 0.2, 0.06)
		cs2.shape = post
		cs2.position = Vector3(side * (size.x * 0.5 + 0.03), (size.y + 0.2) * 0.5, z * 0.5)
		frame.add_child(cs2)
		_sheet(origin, cs2.position, post.size, Color(0.18, 0.2, 0.21), &"sheet_metal")
	# Witness card just behind, as wide as the panel, so angled rounds still land on it.
	var card: WitnessBody = WitnessBody.new()
	card.station = self
	card.set_meta(&"surface", &"cardboard")
	card.position = Vector3(0, size.y * 0.5 + 0.1, z - 0.3)
	var ccs: CollisionShape3D = CollisionShape3D.new()
	var cbox: BoxShape3D = BoxShape3D.new()
	cbox.size = Vector3(size.x, size.y, 0.003)
	ccs.shape = cbox
	card.add_child(ccs)
	_sheet(origin, card.position, cbox.size, Color.WHITE, &"cardboard")
	add_child(card)
	_sign = Label3D.new()
	_sign.position = Vector3(0, size.y + 0.57, 0.05)
	_sign.font_size = 40
	_sign.pixel_size = 0.003
	_sign.width = 400.0
	_sign.outline_size = 10
	_sign.modulate = Color(1, 0.95, 0.8)
	add_child(_sign)


class LayerBody:
	extends StaticBody3D
	var station: PenPanel

	func on_ballistic_hit(hit: BallisticHit) -> void:
		station.on_layer_hit(hit)


class WitnessBody:
	extends StaticBody3D
	var station: PenPanel

	func on_ballistic_hit(hit: BallisticHit) -> void:
		station.on_witness_hit(hit)
