extends MeshInstance3D
## Knitted hood for the menu operative. Each cross-section gives height,
## half-width, back and front in millimetres on the model at rest.
const PROFILE: Array[Vector4] = [
	Vector4(1525, 64, -89, 29),
	Vector4(1550, 72, -92, 45),
	Vector4(1566, 77, -99, 52),
	Vector4(1578, 82, -105, 57),
	Vector4(1586, 86, -107, 63),
	Vector4(1595, 78, -101, 55),
	Vector4(1610, 84, -107, 72),
	Vector4(1618, 80, -105, 69),
	Vector4(1638, 85, -103, 106),
	Vector4(1672, 86, -106, 113),
	Vector4(1705, 91, -121, 122),
	Vector4(1725, 96, -137, 133),
	Vector4(1729, 97, -140, 136),
	Vector4(1733, 97, -143, 133),
	Vector4(1776, 108, -158, 114),
	Vector4(1780, 110, -159, 117),
	Vector4(1784, 110, -159, 115),
	Vector4(1812, 115, -158, 117),
	Vector4(1840, 113, -151, 119),
	Vector4(1868, 104, -138, 113),
	Vector4(1892, 88, -120, 98),
	Vector4(1914, 63, -91, 74),
	Vector4(1930, 34, -56, 42),
	Vector4(1936, 0, -8, -8),
]
const SIDES := 64


func _init() -> void:
	name = "Balaclava"
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.roughness = 0.96
	var knit := NoiseTexture2D.new()
	knit.width = 128
	knit.height = 128
	knit.seamless = true
	var fibers := FastNoiseLite.new()
	fibers.frequency = 0.42
	knit.noise = fibers
	cloth.albedo_texture = knit
	cloth.metallic_specular = 0.08
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(cloth)
	for row: int in PROFILE.size():
		var section := PROFILE[row]
		for side: int in SIDES:
			var angle := TAU * side / SIDES
			var front := cos(angle)
			var point := Vector3(section.y * sin(angle), section.x, lerpf(section.z, section.w, 0.5 + 0.5 * front))
			# Gather the fabric below the jaw and shape the binding around the eyes.
			if row < 8:
				point.y += sin(angle * 2.0 + row * 0.6) * 5.0
			elif row in [11, 12, 13]:
				point.y -= 11.0 * sin(angle * 3.0) ** 2 * maxf(front, 0.0)
			elif row in [14, 15, 16]:
				point.y -= 10.0 * sin(angle) ** 2
			var binding := row in [12, 15] or (row in [13, 14] and mini(side, SIDES - side) == 7)
			surface.set_color(Color("424449") if binding else Color("1d2024"))
			surface.set_uv(Vector2(4.0 * side / SIDES, point.y * 0.009))
			surface.add_vertex(point * 0.001)
			if row == 0 or (row == 14 and (side < 7 or side >= SIDES - 7)):
				continue
			var a := (row - 1) * SIDES + side
			var b := (row - 1) * SIDES + (side + 1) % SIDES
			for index: int in [a, a + SIDES, b, b, a + SIDES, b + SIDES]:
				surface.add_index(index)
	surface.generate_normals()
	mesh = surface.commit()
