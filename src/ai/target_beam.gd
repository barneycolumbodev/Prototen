class_name TargetBeam
extends Node3D
## Thin, depth-tested sight line with a bright lens, shared by the marksman
## and Overwatch. Aim changes update transforms, never the meshes.

var beam := MeshInstance3D.new()
var lens := MeshInstance3D.new()


func _ready() -> void:
	top_level = true
	var tube := CylinderMesh.new()
	tube.top_radius = 0.0006
	tube.bottom_radius = 0.007
	tube.height = 1.0
	tube.radial_segments = 6
	tube.rings = 1
	beam.mesh = tube
	var glow := SphereMesh.new()
	glow.radius = 0.075
	glow.height = 0.15
	glow.radial_segments = 8
	glow.rings = 4
	lens.mesh = glow
	for piece: MeshInstance3D in [beam, lens]:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(5, 1.2, 0.5) if piece == lens else Color(1.8, 0.02, 0.01)
		piece.material_override = mat
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
	hide()


func aim(origin: Vector3, target: Vector3, progress: float) -> void:
	var dir: Vector3 = origin.direction_to(target)
	var length: float = origin.distance_to(target)
	visible = length > 0.05
	if not visible:
		return
	var across: Vector3 = dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	beam.global_transform = Transform3D(Basis(across, dir * length, across.cross(dir)), (origin + target) * 0.5)
	lens.global_position = origin
	lens.scale = Vector3.ONE * (0.65 + 0.7 * progress)
