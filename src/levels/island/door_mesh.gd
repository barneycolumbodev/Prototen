class_name DoorMesh
extends RefCounted
## The door leaves of Deep Water, put together from boxes and mouldings: the
## frame, the panels set back in it, the hardware. One mesh per style and size
## (doors of a kind share it), one material for all of them.

const ALBEDO: String = "res://assets/env/island/island_albedo.webp"
const MATERIALS: String = "res://assets/env/island/materials.json"
const T: float = 0.05

static var _cache: Dictionary[String, ArrayMesh] = {}
static var _mat: ShaderMaterial
static var _glass: StandardMaterial3D
static var _layers: Dictionary = {}


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://src/levels/island/door.gdshader")
		_mat.render_priority = ChinatownMap.WORLD_PRIORITY
		_mat.set_shader_parameter(&"albedo_arr", load(ALBEDO))
		_mat.set_shader_parameter(&"layer_gloss", IslandMap.layer_gloss(_table()))
	return _mat


## Sunlit glass seen from outside: you can tell there's a room, and no more.
static func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(0.62, 0.74, 0.78, 0.2)
		_glass.metallic = 0.4
		_glass.roughness = 0.05
		_glass.render_priority = 3
	return _glass


static func _table() -> Dictionary:
	if _layers.is_empty():
		_layers = ChinatownMap.read_layout(MATERIALS)["layers"]
	return _layers


static func leaf(style: String, w: float, h: float, hinge: float) -> ArrayMesh:
	var key: String = "%s %.3f %.3f %d" % [style, w, h, int(hinge)]
	if not _cache.has(key):
		var b: Builder = Builder.new()
		b.w = w - 0.008
		b.h = h - 0.012
		b.knob = -hinge
		b.begin()
		match style:
			"grand", "lacquer":
				b.grand(style == "lacquer")
			"french":
				b.french()
			"steel":
				b.steel()
			"bolted":
				b.bolted()
			"panel":
				b.flush()
			_:
				b.planked()
		_cache[key] = b.commit()
	return _cache[key]


class Builder:
	extends RefCounted
	var st: SurfaceTool = SurfaceTool.new()
	var w: float
	var h: float
	## Local x sign of the side the handle is on.
	var knob: float = 1.0
	var _layer: float = 0.0
	var _tile: float = 1.0

	func begin() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func commit() -> ArrayMesh:
		st.index()
		return st.commit()

	func use(layer: String) -> void:
		var l: Dictionary = DoorMesh._table()[layer]
		_layer = ChinatownMap.fnum(l, "index")
		_tile = maxf(ChinatownMap.fnum(l, "tile_m", 1.0), 0.05)

	## One face, corners counter-clockwise seen from outside. `up_grain`: the
	## wood's grain runs up the door.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Vector3, up_grain: bool = true) -> void:
		var n: Vector3 = (b - a).cross(c - a).normalized()
		var col: Color = Color(clampf(tint.x, 0.0, 1.0), clampf(tint.y, 0.0, 1.0), clampf(tint.z, 0.0, 1.0), _layer / 255.0)
		# Godot winds front faces clockwise.
		for v: Vector3 in [a, c, b, a, d, c]:
			var u: float = v.x if absf(n.z) > 0.5 else v.z + v.x
			var t: float = v.y if absf(n.y) < 0.5 else v.z
			st.set_color(col)
			st.set_normal(n)
			st.set_uv((Vector2(u, -t) if up_grain else Vector2(t, u)) / _tile)
			st.add_vertex(v)

	## A box from `lo` to `hi`. Faces: which ("xXyYzZ", lower case the low side).
	func box(lo: Vector3, hi: Vector3, tint: Vector3, faces: String = "xXyYzZ", up_grain: bool = true) -> void:
		var p: Callable = func(i: int) -> Vector3:
			return Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z)
		var sides: Dictionary[String, Array] = {"z": [1, 0, 2, 3], "Z": [4, 5, 7, 6], "x": [0, 4, 6, 2], "X": [5, 1, 3, 7], "y": [0, 1, 5, 4], "Y": [6, 7, 3, 2]}
		for f: String in faces:
			var q: Array = sides[f]
			var a: Vector3 = p.call(q[0])
			var b: Vector3 = p.call(q[1])
			var c: Vector3 = p.call(q[2])
			var d: Vector3 = p.call(q[3])
			# Edges and undersides catch less light than the faces.
			var k: float = 1.0 if f in ["z", "Z"] else (0.62 if f == "y" else 0.82)
			quad(a, b, c, d, tint * k, up_grain)

	## A panel set `deep` into the frame on both faces, its bevel darker at the top.
	func inset(x0: float, x1: float, y0: float, y1: float, deep: float, bevel: float, tint: Vector3, raise: float = 0.0) -> void:
		for s: float in [-1.0, 1.0]:
			var zo: float = T * 0.5 * s
			var zi: float = (T * 0.5 - deep) * s
			var o: Array[Vector3] = [Vector3(x0, y0, zo), Vector3(x1, y0, zo), Vector3(x1, y1, zo), Vector3(x0, y1, zo)]
			var i: Array[Vector3] = [Vector3(x0 + bevel, y0 + bevel, zi), Vector3(x1 - bevel, y0 + bevel, zi), Vector3(x1 - bevel, y1 - bevel, zi), Vector3(x0 + bevel, y1 - bevel, zi)]
			var shade: Array[float] = [1.3, 0.86, 0.5, 0.8]
			for e: int in 4:
				var g: int = (e + 1) % 4
				_faced(o[e], o[g], i[g], i[e], tint * shade[e], s)
			if raise > 0.0:
				# A raised field in the middle, as on an old panelled door.
				var zr: float = (T * 0.5 - deep + raise) * s
				var m: float = bevel + 0.035
				var c: float = 0.03
				var f0: Array[Vector3] = [Vector3(x0 + m, y0 + m, zi), Vector3(x1 - m, y0 + m, zi), Vector3(x1 - m, y1 - m, zi), Vector3(x0 + m, y1 - m, zi)]
				var f1: Array[Vector3] = [Vector3(x0 + m + c, y0 + m + c, zr), Vector3(x1 - m - c, y0 + m + c, zr), Vector3(x1 - m - c, y1 - m - c, zr), Vector3(x0 + m + c, y1 - m - c, zr)]
				var lift: Array[float] = [0.62, 0.9, 1.28, 0.96]
				for e: int in 4:
					var g: int = (e + 1) % 4
					_faced(i[e], i[g], f0[g], f0[e], tint * 0.86, s)
					_faced(f0[e], f0[g], f1[g], f1[e], tint * lift[e], s)
				_faced(f1[0], f1[1], f1[2], f1[3], tint, s)
			else:
				_faced(i[0], i[1], i[2], i[3], tint * 0.94, s)

	func _faced(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Vector3, s: float) -> void:
		if s > 0.0:
			quad(a, b, c, d, tint)
		else:
			quad(b, a, d, c, tint)

	## Stiles and rails round holes: `xs` and `ys` are the edges of the frame members.
	func frame(ys: Array[float], stile: float, tint: Vector3) -> void:
		var x0: float = -w * 0.5
		var x1: float = w * 0.5
		box(Vector3(x0, -h * 0.5, -T * 0.5), Vector3(x0 + stile, h * 0.5, T * 0.5), tint, "xzZyY")
		box(Vector3(x1 - stile, -h * 0.5, -T * 0.5), Vector3(x1, h * 0.5, T * 0.5), tint, "XzZyY")
		for k: int in range(0, ys.size(), 2):
			box(Vector3(x0 + stile, ys[k], -T * 0.5), Vector3(x1 - stile, ys[k + 1], T * 0.5), tint * 0.97, "zZyY", false)

	## A lever or a pull on both faces.
	func handle(y: float, long: float = 0.0) -> void:
		use("brass")
		var x: float = knob * (w * 0.5 - 0.075)
		var t: Vector3 = Vector3(0.46, 0.46, 0.46)
		for s: float in [-1.0, 1.0]:
			var z0: float = T * 0.5 * s
			if long > 0.0:
				var g: Vector3 = Vector3(x, y, z0 + 0.055 * s)
				_slab(g, Vector3(0.026, long, 0.026), t)
				_slab(Vector3(x, y - long * 0.4, z0 + 0.024 * s), Vector3(0.022, 0.022, 0.05), t * 0.8)
				_slab(Vector3(x, y + long * 0.4, z0 + 0.024 * s), Vector3(0.022, 0.022, 0.05), t * 0.8)
			else:
				_slab(Vector3(x, y, z0 + 0.004 * s), Vector3(0.05, 0.2, 0.012), t * 0.9)
				_slab(Vector3(x - knob * 0.045, y + 0.03, z0 + 0.045 * s), Vector3(0.13, 0.02, 0.02), t)
				_slab(Vector3(x, y + 0.03, z0 + 0.024 * s), Vector3(0.02, 0.02, 0.045), t * 0.8)

	func _slab(at: Vector3, size: Vector3, tint: Vector3) -> void:
		box(at - size * 0.5, at + size * 0.5, tint)

	func grand(red: bool) -> void:
		use("lacquer" if red else "darkwood")
		var t: Vector3 = Vector3(0.5, 0.5, 0.5) if red else Vector3(0.47, 0.44, 0.42)
		var b: float = -h * 0.5
		var s: float = 0.115
		var mid: float = b + h * 0.36
		frame([b, b + 0.2, mid, mid + 0.13, h * 0.5 - 0.13, h * 0.5], s, t)
		inset(-w * 0.5 + s, w * 0.5 - s, b + 0.2, mid, 0.017, 0.014, t, 0.013)
		inset(-w * 0.5 + s, w * 0.5 - s, mid + 0.13, h * 0.5 - 0.13, 0.017, 0.014, t, 0.013)
		if red:
			# Rows of brass studs, as on a gate.
			use("brass")
			for side_z: float in [-1.0, 1.0]:
				for row: float in [mid + 0.065, b + 0.1, h * 0.5 - 0.065]:
					for k: int in 4:
						_slab(Vector3(lerpf(-w * 0.5 + 0.07, w * 0.5 - 0.07, k / 3.0), row, T * 0.5 * side_z), Vector3(0.036, 0.036, 0.024), Vector3(0.45, 0.45, 0.45))
		handle(-0.1, 0.52)

	func french() -> void:
		use("darkwood")
		var t: Vector3 = Vector3(0.47, 0.44, 0.42)
		var b: float = -h * 0.5
		var s: float = 0.095
		frame([b, b + 0.17, b + 0.65, b + 0.74, h * 0.5 - 0.1, h * 0.5], s, t)
		inset(-w * 0.5 + s, w * 0.5 - s, b + 0.17, b + 0.65, 0.017, 0.013, t, 0.012)
		# Glazing bars over the pane (BreachDoor hangs the glass itself).
		var g0: float = b + 0.74
		var g1: float = h * 0.5 - 0.1
		for k: int in [1, 2]:
			var y: float = lerpf(g0, g1, k / 3.0)
			box(Vector3(-w * 0.5 + s, y - 0.014, -0.017), Vector3(w * 0.5 - s, y + 0.014, 0.017), t, "zZyY", false)
		box(Vector3(-0.014, g0, -0.016), Vector3(0.014, g1, 0.016), t, "zZxX")
		handle(-0.12)

	func planked() -> void:
		use("teak")
		var t: Vector3 = Vector3(0.5, 0.5, 0.5)
		var n: int = maxi(3, roundi(w / 0.19))
		for k: int in n:
			var x0: float = lerpf(-w * 0.5, w * 0.5, float(k) / n)
			var x1: float = lerpf(-w * 0.5, w * 0.5, float(k + 1) / n)
			var tone: Vector3 = t * (0.9 + 0.2 * fposmod(k * 0.618, 1.0))
			# Boards with a groove between them.
			box(Vector3(x0 + 0.004, -h * 0.5, -T * 0.34), Vector3(x1 - 0.004, h * 0.5, T * 0.34), tone, "zZyYxX")
		use("darkwood")
		var d: Vector3 = Vector3(0.45, 0.42, 0.4)
		for y: float in [-h * 0.5 + 0.2, 0.02, h * 0.5 - 0.2]:
			box(Vector3(-w * 0.5, y - 0.07, -T * 0.5), Vector3(w * 0.5, y + 0.07, T * 0.5), d, "zZyYxX", false)
		handle(-0.16)

	func flush() -> void:
		# The service passage: a door that means to be a wall.
		use("darkwood")
		var t: Vector3 = Vector3(0.45, 0.43, 0.41)
		box(Vector3(-w * 0.5, -h * 0.5, -T * 0.5), Vector3(w * 0.5, h * 0.5, T * 0.5), t)
		use("brass")
		for s: float in [-1.0, 1.0]:
			_slab(Vector3(knob * (w * 0.5 - 0.06), -0.12, T * 0.5 * s), Vector3(0.03, 0.12, 0.01), Vector3(0.4, 0.4, 0.4))

	func steel() -> void:
		use("paint_metal")
		var t: Vector3 = Vector3(0.36, 0.42, 0.44)
		box(Vector3(-w * 0.5, -h * 0.5, -T * 0.4), Vector3(w * 0.5, h * 0.5, T * 0.4), t)
		for y: float in [-h * 0.5 + 0.14, h * 0.5 - 0.14]:
			box(Vector3(-w * 0.5 + 0.05, y - 0.05, -T * 0.5), Vector3(w * 0.5 - 0.05, y + 0.05, T * 0.5), t * 0.85, "zZyYxX", false)
		use("galv")
		_slab(Vector3(0.0, -h * 0.5 + 0.34, 0.0), Vector3(w - 0.14, 0.24, T * 0.9), Vector3(0.4, 0.4, 0.4))
		handle(-0.14)

	func bolted() -> void:
		use("rust")
		var t: Vector3 = Vector3(0.62, 0.62, 0.62)
		box(Vector3(-w * 0.5, -h * 0.5, -T * 0.4), Vector3(w * 0.5, h * 0.5, T * 0.4), t)
		use("paint_metal")
		var d: Vector3 = Vector3(0.2, 0.21, 0.22)
		for y: float in [-h * 0.5 + 0.3, 0.05, h * 0.5 - 0.35]:
			box(Vector3(-w * 0.5, y - 0.06, -T * 0.5), Vector3(w * 0.5, y + 0.06, T * 0.5), d, "zZyYxX", false)
			for k: int in 5:
				var x: float = lerpf(-w * 0.5 + 0.08, w * 0.5 - 0.08, k / 4.0)
				for s: float in [-1.0, 1.0]:
					_slab(Vector3(x, y, T * 0.5 * s), Vector3(0.028, 0.028, 0.02), d * 1.5)
		handle(-0.14, 0.34)
