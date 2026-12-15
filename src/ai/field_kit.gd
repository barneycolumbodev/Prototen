class_name FieldKit
extends RefCounted
## Rigid accessories baked to one vertex-coloured surface per moving part.
## +Z faces the player. Cut corners keep the silhouettes legible at range.

const DARK := Color("#293339")
const STEEL := Color("#52626d")
const IVORY := Color("#e5dfc7")
const RED := Color("#dc3923")
const BLUE := Color("#47ceff")

static var _cache: Dictionary[StringName, ArrayMesh] = {}
var _surface := SurfaceTool.new()


static func fit(parent: Node3D, kind: StringName, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	if not _cache.has(kind):
		var kit := FieldKit.new()
		kit._surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		kit._build(kind)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://src/ai/field_kit.gdshader")
		kit._surface.set_material(mat)
		_cache[kind] = kit._surface.commit()
	var piece := MeshInstance3D.new()
	piece.name = kind
	piece.mesh = _cache[kind]
	piece.position = at
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


func _build(kind: StringName) -> void:
	match kind:
		&"SiegePlate", &"RiotShield":
			var heavy: bool = kind == &"SiegePlate"
			var stripe: Color = RED if heavy else IVORY
			_panel(Vector3.ZERO, Vector3(0.85, 1.48, 0.055), DARK)
			_panel(Vector3(0, 0.44, 0.03), Vector3(0.59, 0.17, 0.018), STEEL)
			_panel(Vector3(0, 0.44, 0.043), Vector3(0.53, 0.105, 0.02), Color("#07171f"))
			_panel(Vector3(0, 0.48, 0.055), Vector3(0.46, 0.012, 0.005), BLUE)
			for s: int in [-1, 1]:
				_panel(Vector3(s * 0.35, -0.12, 0.03), Vector3(0.084, 1.02, 0.055), STEEL)
				_panel(Vector3(s * 0.14, 0.04, 0.05), Vector3(0.32, 0.08, 0.02), stripe, s * 0.43)
			for i: int in 3:
				_panel(Vector3(0, -0.22 - i * 0.13, 0.035), Vector3(0.56, 0.105, 0.06), STEEL if heavy else DARK)
				_panel(Vector3(0, -0.26 - i * 0.13, 0.068), Vector3(0.47, 0.012, 0.01), stripe)
			for side: int in [-1, 1]:
				for row: int in 5:
					_panel(Vector3(side * 0.35, 0.32 - row * 0.22, 0.064), Vector3(0.038, 0.038, 0.022), DARK, PI / 4)
			if heavy:
				for i: int in 9:
					_panel(Vector3(i * 0.054 - 0.216, 0.44, 0.057), Vector3(0.021, 0.104, 0.015), RED, -0.28)
				_panel(Vector3(0, 0.64, 0.035), Vector3(0.47, 0.038, 0.015), STEEL)
		&"Overwatch":
			_panel(Vector3.ZERO, Vector3(0.69, 0.32, 0.49), DARK)
			for side: int in [-1, 1]:
				for i: int in 4:
					# Swept ceramic vanes echo a folding fan.
					var at := Vector3(side * (0.28 + i * 0.14), 0.13 + i * 0.032, 0)
					var tilt: float = -side * (0.35 + i * 0.13)
					_panel(at, Vector3(0.13, 0.46 - i * 0.06, 0.34), IVORY.darkened(i * 0.055), tilt)
					_panel(at + Vector3.BACK * 0.17, Vector3(0.025, 0.44 - i * 0.06, 0.01), STEEL, tilt)
				_panel(Vector3(side * 0.48, 0, 0), Vector3(0.43, 0.11, 0.45), STEEL)
				_panel(Vector3(side * 0.48, -0.06, 0), Vector3(0.31, 0.03, 0.32), RED)
			_panel(Vector3(0, 0, 0.25), Vector3(0.37, 0.18, 0.1), STEEL)
			_panel(Vector3(0, 0, 0.31), Vector3(0.28, 0.08, 0.03), RED)
			_panel(Vector3(0, -0.17, 0.21), Vector3(0.12, 0.12, 0.55), DARK)
		&"Relay", &"Jammer":
			_panel(Vector3.ZERO, Vector3(0.38, 0.52, 0.22), DARK)
			for side: int in [-1, 1]:
				_panel(Vector3(side * 0.16, 0.32, 0), Vector3(0.025, 0.5, 0.025), STEEL)
				_panel(Vector3(side * 0.16, 0.54, 0), Vector3(0.036, 0.09, 0.036), BLUE)
			for side: int in [-1, 1]:
				_panel(Vector3(0, 0.114, side * 0.116), Vector3(0.32, 0.122, 0.02), STEEL)
				_panel(Vector3(0, 0.114, side * 0.13), Vector3(0.295, 0.092, 0.022), DARK)
				for i: int in 7:
					_panel(Vector3(i * 0.04 - 0.12, 0.1, side * 0.145), Vector3(0.02, 0.03 + i * 0.006, 0.01), BLUE)
				for i: int in 3:
					_panel(Vector3(0, -0.035 - 0.06 * i, side * 0.115), Vector3(0.28, 0.035, 0.025), STEEL)
		&"Scope":
			_panel(Vector3.ZERO, Vector3(0.34, 0.065, 0.065), DARK)
			_panel(Vector3(0.12, 0, 0), Vector3(0.14, 0.093, 0.093), STEEL)
			_panel(Vector3(0.196, 0, 0), Vector3(0.012, 0.065, 0.065), RED)
		&"Blade":
			_panel(Vector3(0, 0.12, 0), Vector3(0.035, 0.22, 0.03), DARK)
			_panel(Vector3(0, 0.21, 0), Vector3(0.11, 0.022, 0.025), BLUE)
			_panel(Vector3(0, 0.36, 0), Vector3(0.055, 0.29, 0.012), IVORY, -0.05)
		&"Helmet":
			_panel(Vector3(0, 0.048, 0), Vector3(0.27, 0.23, 0.305), STEEL)
			_panel(Vector3(0, 0.016, 0.13), Vector3(0.25, 0.122, 0.096), DARK)
			_panel(Vector3(0, 0.01, 0.18), Vector3(0.21, 0.024, 0.015), RED)
			_panel(Vector3(0, -0.076, 0.10), Vector3(0.155, 0.10, 0.12), STEEL)
			for i: int in 5:
				_panel(Vector3((i - 2) * 0.023, -0.08, 0.16), Vector3(0.012, 0.062, 0.012), DARK)
		&"Collar":
			_panel(Vector3.ZERO, Vector3(0.52, 0.19, 0.43), DARK)
			for s: int in [-1, 1]:
				_panel(Vector3(s * 0.29, -0.05, 0), Vector3(0.23, 0.27, 0.39), STEEL, -s * 0.36)
				_panel(Vector3(s * 0.29, -0.05, 0.2), Vector3(0.17, 0.04, 0.015), RED, -s * 0.36)


func _panel(at: Vector3, size: Vector3, col: Color, angle: float = 0.0) -> void:
	var x: float = size.x * 0.5
	var y: float = size.y * 0.5
	var z: float = size.z * 0.5
	var c: float = minf(x, y) * 0.32
	var edge := PackedVector2Array([Vector2(-x+c, -y), Vector2(x-c, -y), Vector2(x, -y+c),
			Vector2(x, y-c), Vector2(x-c, y), Vector2(-x+c, y), Vector2(-x, y-c), Vector2(-x, -y+c)])
	var rot := Basis(Vector3.BACK, angle)
	for i: int in edge.size():
		var a: Vector2 = edge[i]
		var b: Vector2 = edge[(i + 1) % edge.size()]
		var u: Vector3 = at + rot * Vector3(a.x, a.y, z)
		var v: Vector3 = at + rot * Vector3(b.x, b.y, z)
		var dz := Vector3.BACK * size.z
		_tri(at + dz * 0.5, v, u, col)
		_tri(at - dz * 0.5, u - dz, v - dz, col)
		_tri(u, v, u - dz, col.darkened(0.25))
		_tri(v, v - dz, u - dz, col.darkened(0.25))


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_surface.set_color(color.srgb_to_linear())
	_surface.set_normal((c - a).cross(b - a).normalized())
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)
