class_name Drums
extends MultiMeshInstance3D
## Washing turning behind the doors of the machines that are running: one
## MultiMesh, turned in its shader (drum.gdshader), from the layout's "drum"
## markers (p: the middle of the drum, yaw: the way its door faces in Blender's
## degrees, r, speed, load).

const SHADER: Shader = preload("res://src/levels/laundry/drum.gdshader")
const LOADS: Array[String] = ["stack_mixed", "stack_white", "floral_a", "hotel_sheet"]
const SPOKES: int = 11


func setup(map: ChinatownMap) -> void:
	name = "Drums"
	var found: Array[Dictionary] = []
	for m: Dictionary in map.layout["markers"]:
		if ChinatownMap.fstr(m, "kind") == "drum":
			found.append(m)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"albedo_arr", load(map.world_texture_prefix() + "albedo.webp"))
	mat.set_shader_parameter(&"rects", _rects(map.world_texture_prefix()))
	mat.render_priority = ChinatownMap.WORLD_PRIORITY
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _load_mesh()
	batch.instance_count = found.size()
	for i: int in found.size():
		var m: Dictionary = found[i]
		# Blender's yaw 0 faces -y, which is +z here: the mesh's front.
		var basis_: Basis = Basis(Vector3.UP, deg_to_rad(ChinatownMap.fnum(m, "yaw")))
		var r: float = ChinatownMap.fnum(m, "r", 0.4)
		batch.set_instance_transform(i, Transform3D(basis_.scaled(Vector3.ONE * r), ChinatownMap.fpos(m)))
		var turns: float = ChinatownMap.fnum(m, "speed", 1.0) * 0.62
		batch.set_instance_custom_data(i, Color(turns if i % 3 else -turns, i * 1.7, ChinatownMap.fnum(m, "load"), 0.0))
	multimesh = batch
	material_override = mat
	layers = ChinatownMap.MAP_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Where each load's cloth is in the texture array's `cloth` sheet.
static func _rects(prefix: String) -> PackedVector4Array:
	var out: PackedVector4Array = PackedVector4Array()
	var meta: Dictionary = ChinatownMap.read_layout(prefix.get_base_dir() + "/materials.json")
	var layers_: Dictionary = meta["layers"]
	var cloth: Dictionary = layers_["cloth"]
	var rects: Dictionary = cloth["rects"]
	for n: String in LOADS:
		var r: Array = rects[n]
		var u0: float = r[0]
		var v0: float = r[1]
		var u1: float = r[2]
		var v1: float = r[3]
		out.append(Vector4(u0, v0, u1 - u0, v1 - v0))
	return out


## A wad of sheets, one unit across the drum: a lumpy ring round a sunken middle.
static func _load_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = [[0.0, 0.10], [0.46, 0.34], [0.80, 0.12], [0.93, -0.55]]
	for j: int in rings.size() - 1:
		for i: int in SPOKES:
			var q: Array[Vector3] = [_lump(rings, j, i), _lump(rings, j + 1, i), _lump(rings, j + 1, i + 1), _lump(rings, j, i + 1)]
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_uv(Vector2(0.5 + q[k].x * 0.48, 0.5 - q[k].y * 0.48))
				st.add_vertex(q[k])
	st.index()
	st.generate_normals()
	return st.commit()


static func _lump(rings: Array, j: int, i: int) -> Vector3:
	var ring: Array = rings[j]
	var r: float = ring[0]
	var z: float = ring[1]
	var a: float = TAU * (i % SPOKES) / SPOKES
	var k: float = 0.5 + 0.5 * sin(a * 3.0 + j * 2.1)
	return Vector3(cos(a) * r * (0.78 + 0.22 * k), sin(a) * r * (0.78 + 0.22 * k), z * (0.6 + 0.6 * k))
