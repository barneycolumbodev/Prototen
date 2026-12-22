extends MeshInstance3D
## Lacquer frames in the two ground-floor passages and the Dragon Bar.
## The atlas and wall lines are from raw_assets/env/hotel/build.py and
## raw_assets/levels/hotel/build.py. All the trim and art share one surface.

const SCROLL := Rect2(640, 448, 128, 576)
const LANDSCAPE := Rect2(0, 528, 512, 272)
const MIST := Rect2(0, 800, 384, 224)
const CREST := Rect2(768, 448, 256, 256)
const LIFTS := Rect2(512, 176, 512, 96)
const BAR := Rect2(512, 272, 512, 96)
const STAFF := Rect2(256, 368, 384, 80)
const INK := Color(0.024, 0.013, 0.009)
const GOLD := Color(0.46, 0.241, 0.058)
const CORNERS: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]


func _init() -> void:
	name = "GalleryTrim"
	layers = ChinatownMap.MAP_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1, 1]:
		var inside := Vector3(side, 0, 0)
		# New pieces opposite the original paintings at ±37 m. The bar
		# and service doorways interrupt this wall farther along.
		_frame(st, Vector3(35 * side, 1.87, -2.75), inside, Vector2(1.92, 1.06), MIST if side < 0 else LANDSCAPE)
		_frame(st, Vector3(35 * side, 1.88, -7.9), inside, Vector2(0.79, 0.79), CREST)
		_frame(st, Vector3(37 * side, 1.92, -13.5), -inside, Vector2(0.34, 1.34), SCROLL)
		_frame(st, Vector3(35 * side, 1.93, -11.9), inside, Vector2(1.56, 0.32), BAR if side < 0 else STAFF)
		_frame(st, Vector3(36 * side, 2.18, -20), Vector3.BACK, Vector2(1.54, 0.30), LIFTS)
		for z: float in [-0.55, -5.05, -9.8, -12.65, -16.7]:
			for x: float in [35.0, 37.0]:
				var n: Vector3 = inside if x == 35.0 else -inside
				var c := Vector3(x * side, 1.905, z)
				_panel(st, c + n * 0.008, n, Vector2(0.14, 1.74), Rect2(), INK)
				_panel(st, c + n * 0.014, n, Vector2(0.039, 1.74), Rect2(), GOLD)
	_bar(st)
	mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/levels/hotel/gallery.gdshader")
	mat.set_shader_parameter(&"art", preload("res://assets/env/hotel/hotel_albedo.webp"))
	material_override = mat


static func _bar(st: SurfaceTool) -> void:
	# The existing onyx shelf, counter and back wall in wings(). Keep all
	# decoration flush and clear of the side entrance at x = -31.
	_frame(st, Vector3(-26.5, 1.92, -16), Vector3.BACK, Vector2(3.0, 1.59), LANDSCAPE)
	for x: float in [-28.62, -24.38]:
		_frame(st, Vector3(x, 1.92, -16), Vector3.BACK, Vector2(0.37, 1.59), SCROLL)
	for z: float in [-6.5, -9.5, -12.5]:
		_frame(st, Vector3(-29.2, 0.56, z), Vector3.RIGHT, Vector2(0.57, 0.57), CREST)
	for y: float in [0.12, 0.98]:
		_panel(st, Vector3(-29.189, y, -9.5), Vector3.RIGHT, Vector2(8.98, 0.031), Rect2(), GOLD)
	for z: float in [-5.51, -7.5, -9.5, -11.5, -13.49]:
		_panel(st, Vector3(-30.588, 1.91, z), Vector3.RIGHT, Vector2(0.049, 1.64), Rect2(), INK)
		_panel(st, Vector3(-30.581, 1.91, z), Vector3.RIGHT, Vector2(0.015, 1.64), Rect2(), GOLD)
	for y: float in [1.4, 2.0, 2.6]:
		_panel(st, Vector3(-30.592, y, -9.5), Vector3.RIGHT, Vector2(8.0, 0.04), Rect2(), INK)
		_panel(st, Vector3(-30.585, y, -9.5), Vector3.RIGHT, Vector2(8.0, 0.016), Rect2(), GOLD)


static func _frame(st: SurfaceTool, c: Vector3, n: Vector3, size: Vector2, rect: Rect2) -> void:
	_panel(st, c + n * 0.012, n, size + Vector2.ONE * 0.092, Rect2(), INK)
	_panel(st, c + n * 0.019, n, size + Vector2.ONE * 0.032, Rect2(), GOLD)
	_panel(st, c + n * 0.024, n, size, rect, Color.WHITE)


static func _panel(st: SurfaceTool, c: Vector3, n: Vector3, size: Vector2, rect: Rect2, color: Color) -> void:
	var right := Vector3.UP.cross(n)
	for p: Vector2 in CORNERS:
		st.set_color(color)
		st.set_uv((rect.position + Vector2.ONE * 3.0 + p * (rect.size - Vector2.ONE * 6.0)) / 1024.0)
		st.set_uv2(p)
		st.add_vertex(c + right * ((p.x - 0.5) * size.x) + Vector3.UP * ((0.5 - p.y) * size.y))
