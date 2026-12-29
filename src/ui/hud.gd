extends CanvasLayer
## In-game HUD: spread reticle (sized from the real spread cone plus the
## pellet pattern, hidden when aimed so the iron sights do the work), hit
## markers (white hit, gold headshot, red kill), ammo, the loaded shell type
## (and the one being swapped to), reload bar, the scope view through the
## PSO-pattern slug optic, a capacitor charge / rail heat gauge for
## railguns, the weapon wheel (hold Y), controller prompt, benchmark status.
## Reticles are seaglass, crimson while the line of sight is on an enemy
## (ReticleStyle); the shotgun's is a circle the size of the pattern, a dot
## with slugs. A gun with a laser (the MP5) hides the hip reticle while the
## dot is on a surface: the dot is the reticle. Guns whose rounds follow the
## gun (`aim_follows_gun`) draw the reticle where the aim line points. Aiming
## down a sight hides the reticle (`crosshair_alpha`).
## Grenade launchers (the M32A1): a ring at the hip plus a diamond where the
## round would land and how far; aimed, the fire control's readout beside the
## sight (range, AIRBURST +1.5 m / IMPACT / SAFE inside the arming distance).

const Instrument := preload("res://src/ui/instrument.gd")

var bench: FrameBench
## Set by the level.
var weapon: PlayerWeapon:
	set(w):
		weapon = w
		if w:
			w.ammo_changed.connect(_on_ammo_changed)
			w.weapon_changed.connect(_on_weapon_changed)
			w.nanite_overdrive.connect(_reload_view.flash)

var _status: Label
var _pad_notice: Label
var _ammo := AmmoPanel.new()
var _weapon_name: Label
var _shell: Label
var _name_time: float = 0.0
var _blink: float = 0.0
var _reload_view := ActiveReloadView.new()
var _reticle: Reticle
var _whip_hud := WhipHUD.new()
var _wheel: WeaponWheelView
var _gauge: RailGauge
var _readouts := Control.new()
var _last_shell_text: String = ""


## Chamber + magazine are one large figure. Reserve sits on its own baseline.
## Only a short after-image moves when a round is spent, never the actual count.
class AmmoPanel:
	extends Control
	const W := 244.0
	const H := 54.0
	var rounds := -1
	var figure := ""
	var capacity := 0
	var reserve_text := ""
	var accent := Instrument.PAPER
	var icon: Texture2D
	var special := ""
	var _spent := 0.0
	var _trail := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(W, H)
		set_anchors_preset(PRESET_BOTTOM_RIGHT)
		position = get_parent_area_size() - size - Vector2(24, 20)
		set_process(false)

	func update_count(w: PlayerWeapon, loaded: int, reserve: int) -> void:
		var m := w.mechanism
		var low := loaded <= w.data.magazine_size / 4
		accent = Instrument.ALERT if low else (Instrument.AMBER if w.is_snatched_active() else Instrument.PAPER)
		if special.is_empty() and icon == w.data.icon and capacity == m.capacity() and loaded < rounds:
			_spent = 1.0
			_trail = maxf(_trail, float(rounds))
			set_process(true)
		else:
			_spent = 0.0
			_trail = 0.0
		rounds = loaded
		capacity = m.capacity()
		reserve_text = "∞" if w.data.infinite_reserve else str(reserve)
		figure = str(loaded)
		if w.data.fuel:
			# A tank is read in hundredths; the reserve in tanks.
			figure = str(ceili(loaded * 100.0 / maxf(m.capacity(), 1.0)))
			if not w.data.infinite_reserve:
				reserve_text = "%.1f" % (float(reserve) / w.data.magazine_size)
		icon = w.data.icon
		special = ""
		queue_redraw()

	func override_text(value: String, tint: Color) -> void:
		if special != value:
			special = value
			accent = tint
			queue_redraw()

	func _process(delta: float) -> void:
		_spent = maxf(0.0, _spent - TimeControl.real_delta(delta) * 5.0)
		if _spent <= 0.0:
			_trail = 0.0
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		if not special.is_empty():
			Instrument.plate(self, Rect2(W - 142, 6, 142, 48))
			draw_string(Instrument.FACE, Vector2(W - 142, 41), special, HORIZONTAL_ALIGNMENT_CENTER, 142, 31, accent)
			return
		if rounds < 0:
			return
		Instrument.plate(self, Rect2(0, 0, W, H))
		if icon:
			var natural := icon.get_size()
			var dim := natural * minf(92.0 / natural.x, 34.0 / natural.y)
			draw_texture_rect(icon, Rect2((Vector2(56, 24) - dim * 0.5).round(), dim), false, Instrument.PAPER)
		draw_line(Vector2(W - 62, 37), Vector2(W - 55, 12), Instrument.STEEL, 2.0, true)
		var track := W - 20
		var unit := track / maxf(float(capacity), 1.0)
		draw_rect(Rect2(10, 45, track, 3), Color(Instrument.STEEL, 0.22))
		if _spent > 0.0:
			draw_rect(Rect2(10, 45, _trail * unit, 3), Color(Instrument.AMBER, _spent))
		draw_rect(Rect2(10, 45, rounds * unit, 3), accent)
		var notches := capacity if capacity <= 32 else 10
		for i: int in range(1, notches):
			draw_rect(Rect2(roundf(10 + track * i / notches), 45, 2, 3), Instrument.INK)
		draw_string(Instrument.FACE, Vector2(102, 38), figure, HORIZONTAL_ALIGNMENT_RIGHT, 72, 40, accent)
		if reserve_text == "∞":
			draw_string(ThemeDB.fallback_font, Vector2(W - 48, 33), reserve_text, HORIZONTAL_ALIGNMENT_CENTER, 40, 28, Instrument.STEEL)
		else:
			draw_string(Instrument.FACE, Vector2(W - 52, 34), reserve_text, HORIZONTAL_ALIGNMENT_CENTER, 45, 24, Instrument.STEEL)


## Railgun gauge: capacitor charge (cyan, full = bright) and rail heat
## (white to orange; "VENTING" while the rails cool).
class RailGauge:
	extends Control
	var charge: float = 1.0
	var heat: float = 0.0
	var venting: bool = false
	## The SL-9's charge instead: orange, the second bar is the field's strain past full.
	var plasma: bool = false
	var _t: float = 0.0
	const W: float = 150.0

	var _d_charge: float = -1.0
	var _d_heat: float = -1.0
	var _d_venting: bool = false
	var _d_plasma: bool = false
	var _d_size: Vector2 = Vector2(-1.0, -1.0)

	func _process(delta: float) -> void:
		if not visible:
			return
		_t += delta
		# Redrawn only when something it shows changed (optimization overhaul U-07).
		if venting or (plasma and heat > 0.0) or absf(charge - _d_charge) > 0.001 \
				or absf(heat - _d_heat) > 0.001 or venting != _d_venting \
				or plasma != _d_plasma or size != _d_size:
			_d_charge = charge
			_d_heat = heat
			_d_venting = venting
			_d_plasma = plasma
			_d_size = size
			queue_redraw()

	func _draw() -> void:
		var x0: float = size.x - W
		var full: bool = charge >= 1.0
		var c: Color = Color(0.4, 0.88, 1.0, 1.0 if full else 0.75)
		Instrument.plate(self, Rect2(x0 - 8, -24, W + 16, 42))
		draw_rect(Rect2(x0, 0, W, 5), Color(Instrument.STEEL, 0.24))
		draw_rect(Rect2(x0, 0, W * charge, 5), c)
		var hot: Color = Color(1, 1, 1, 0.85).lerp(Color(1.0, 0.42, 0.12), heat)
		if venting:
			hot.a = 0.55 + 0.45 * sin(_t * 14.0)
		draw_rect(Rect2(x0, 9, W, 3), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(x0, 9, W * heat, 3), hot)
		var font: Font = Instrument.FACE
		var label: String = "VENTING" if venting else ("CHARGED" if full else "CHARGING")
		var col: Color = Color(1.0, 0.5, 0.2, hot.a) if venting else c
		if plasma:
			c = Color(1.0, 0.55, 0.15, 1.0 if full else 0.8).lerp(Color(1, 0.95, 0.8), 0.5 if full else 0.0)
			draw_rect(Rect2(x0, 0, W * charge, 5), c)
			label = "RECOVERING" if venting else ("FIELD FAILING" if heat > 0.5 else ("FULL" if full else "PLASMA %d%%" % roundi(charge * 100.0)))
			col = Color(1.0, 0.3, 0.1, 0.55 + 0.45 * sin(_t * 18.0)) if heat > 0.5 or venting else c
		draw_string(font, Vector2(x0, -6), label, HORIZONTAL_ALIGNMENT_LEFT, W, 16, col)


var _scope: ScopeView
var _precision := PrecisionScope.new()
var _rifle_scope := RifleScope.new()


## What you see through the 1x PSO-pattern optic: the field of view inside the
## eyepiece, the world outside it dimmed (both eyes open), and the
## illuminated reticle: main chevron, holdover chevrons for 100/200/300 m
## computed from the loaded slug's drop, windage scale, and the stadiametric
## rangefinder curve for a 1.7 m man in the lower left.
class ScopeView:
	extends Control
	var amount: float = 0.0
	var fov_deg: float = 60.0
	var ammo: AmmoData
	## Illuminated reticle colour (seaglass, crimson over an enemy; set by the HUD).
	var lit_color: Color = ReticleStyle.SEAGLASS
	## &"chevron" (a slug optic) or &"ring" (the AUG's 1.5x: a circle
	## `ring_deg` across with the aim point in its centre); how much of the
	## screen height the eyepiece fills (`eyepiece` x 2).
	var style: StringName = &"chevron"
	var ring_deg: float = 1.6
	var eyepiece: float = 0.44
	const MARKS: Array[float] = [100.0, 200.0, 300.0]
	var _drops: Dictionary[float, float] = {}
	var _drops_for: AmmoData
	var _d_amount: float = -1.0
	var _d_fov: float = -1.0
	var _d_ammo: AmmoData
	var _d_lit: Color = Color(-1, -1, -1, -1)
	var _d_style: StringName = &""
	var _d_ring: float = -1.0
	var _d_eye: float = -1.0
	var _d_size: Vector2 = Vector2(-1.0, -1.0)

	func _process(_delta: float) -> void:
		var show: bool = amount > 0.001
		if visible != show:
			visible = show
		if not show:
			return
		if absf(amount - _d_amount) > 0.001 or absf(fov_deg - _d_fov) > 0.01 \
				or ammo != _d_ammo or lit_color != _d_lit or style != _d_style \
				or ring_deg != _d_ring or eyepiece != _d_eye or size != _d_size:
			_d_amount = amount
			_d_fov = fov_deg
			_d_ammo = ammo
			_d_lit = lit_color
			_d_style = style
			_d_ring = ring_deg
			_d_eye = eyepiece
			_d_size = size
			queue_redraw()

	## Pixels below the centre for an angle `rad` below the line of sight.
	func px(rad: float) -> float:
		return tan(rad) / tan(deg_to_rad(fov_deg) * 0.5) * size.y * 0.5

	## Holdover (radians below the line of sight) at `distance` for the loaded slug.
	func holdover(distance: float) -> float:
		if ammo == null:
			return 0.0
		if _drops_for != ammo:
			_drops.clear()
			_drops_for = ammo
		if not _drops.has(distance):
			_drops[distance] = atan(ammo.drop_at(distance) / distance)
		return _drops[distance]

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var a: float = amount
		var r: float = minf(size.x, size.y) * eyepiece
		# Outside the eyepiece: dimmed, not black (1x, both eyes open). Inside: a faint lens tint.
		var far: float = c.length() + 4.0
		draw_arc(c, (r + far) * 0.5, 0.0, TAU, 96, Color(0.0, 0.0, 0.0, 0.62 * a), far - r, true)
		draw_circle(c, r, Color(0.35, 0.22, 0.12, 0.05 * a), true, -1.0, true)
		# Eyepiece rim: rubber, with a thin glint on the upper edge.
		draw_arc(c, r + 7.0, 0.0, TAU, 96, Color(0.02, 0.02, 0.025, 0.95 * a), 14.0, true)
		draw_arc(c, r + 1.0, PI * 1.15, PI * 1.85, 48, Color(0.5, 0.5, 0.55, 0.25 * a), 1.5, true)
		draw_arc(c, r + 12.0, 0, TAU, 128, Color(0.23, 0.26, 0.28, 0.55 * a), 1.4, true)
		draw_arc(c, r - 3.0, PI * 0.2, PI * 0.79, 64, Color(Instrument.SEA, 0.18 * a), 3.0, true)
		var lit: Color = lit_color
		lit.a = a
		var glow: Color = lit_color
		glow.a = 0.22 * a
		if style == &"ring":
			_ring(c, r, lit, glow, a)
			return
		# Main chevron: the tip is the aim point.
		_chevron(c, 9.0, 10.0, lit, glow, 2.0)
		# Holdover marks at their true drop (small at 1x), numbered in hundreds
		# of metres; the labels step out to the right so they never overlap.
		var font: Font = Instrument.FACE
		var etched := Color(Instrument.INK, a * 0.76)
		var last: float = 0.0
		for i: int in MARKS.size():
			var y: float = px(holdover(MARKS[i]))
			var h: float = clampf(y - last - 1.5, 2.0, 6.0)
			var tip: Vector2 = c + Vector2(0, y)
			draw_line(tip + Vector2(-16.0, 0), tip + Vector2(-5.0, 0), lit, 1.2, true)
			draw_line(tip + Vector2(5.0, 0), tip + Vector2(16.0, 0), lit, 1.2, true)
			if y > 11.0:
				_chevron(tip, h * 0.85, h, lit, glow, 1.3)
			# At 1x, near drop marks can sit less than one glyph apart.
			# Step their numbers clear of the horizontal stadia, keeping
			# the ticks themselves on the true trajectory.
			var number := Vector2(c.x + 20 + i * 10, maxf(tip.y + 4.0, c.y + 15.0)).round()
			draw_string_outline(font, number, str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, etched)
			draw_string(font, number, str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, lit)
			last = y
		# Windage scale left and right of the main chevron, ticks every 10 mil.
		var mil: float = px(0.001)
		var gap: float = 20.0
		var reach: float = r * 0.78
		for sx: float in [-1.0, 1.0]:
			var strokes := PackedVector2Array([c + Vector2(sx * gap, 0), c + Vector2(sx * reach, 0)])
			var k: int = 1
			while gap + k * 10.0 * mil < reach and k < 40:
				var x: float = sx * (k * 10.0 * mil)
				if absf(x) > gap:
					var tall: float = 7.0 if k % 5 == 0 else 4.0
					strokes.append(c + Vector2(x, 0))
					strokes.append(c + Vector2(x, -tall))
				k += 1
			draw_multiline(strokes, etched, 3.2, true)
			draw_multiline(strokes, lit, 1.4, true)
		# Rangefinder: base line and the curve 1.7 m tall at each range, 50 to 300 m.
		var base_y: float = c.y + r * 0.5
		var x0: float = c.x - r * 0.78
		var x1: float = c.x - r * 0.14
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in 26:
			var d: float = lerpf(50.0, 300.0, i / 25.0)
			var x: float = lerpf(x0, x1, (d - 50.0) / 250.0)
			pts.append(Vector2(x, base_y - px(atan(1.7 / d))))
		draw_polyline(pts, etched, 3.2, true)
		draw_polyline(pts, lit, 1.3, true)
		draw_line(Vector2(x0, base_y), Vector2(x1, base_y), etched, 3.2, true)
		draw_line(Vector2(x0, base_y), Vector2(x1, base_y), lit, 1.3, true)
		for i: int in 3:
			var x: float = lerpf(x0, x1, (MARKS[i] - 50.0) / 250.0)
			draw_line(Vector2(x, base_y), Vector2(x, base_y + 4.0), lit, 1.2, true)
			var number := Vector2(x - 3.0, base_y + 17.0).round()
			draw_string_outline(font, number, str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, etched)
			draw_string(font, number, str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, lit)

	## The AUG's circle reticle: a thin ring (dark edged, so it reads on a
	## bright sky too) round the aim point, a pin-point in the centre, faint
	## crosshair stubs at the edge of the field for a quick level.
	func _ring(c: Vector2, field: float, lit: Color, glow: Color, a: float) -> void:
		var rr: float = maxf(px(deg_to_rad(ring_deg) * 0.5), 9.0)
		var dark: Color = Color(0.0, 0.0, 0.0, 0.55 * a)
		draw_arc(c, rr, 0.0, TAU, 64, dark, 4.2, true)
		draw_arc(c, rr, 0.0, TAU, 64, glow, 5.0, true)
		draw_arc(c, rr, 0.0, TAU, 64, lit, 1.6, true)
		draw_circle(c, 2.6, dark, true, -1.0, true)
		draw_circle(c, 1.4, lit, true, -1.0, true)
		var stub: Color = lit
		stub.a = 0.45 * a
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * field * 0.86, c + d * field * 0.98, stub, 1.4, true)

	func _chevron(tip: Vector2, w: float, h: float, lit: Color, glow: Color, width: float) -> void:
		var pts: PackedVector2Array = PackedVector2Array([tip + Vector2(-w, h), tip, tip + Vector2(w, h)])
		draw_polyline(pts, Color(Instrument.INK, lit.a * 0.86), width + 2.6, true)
		draw_polyline(pts, glow, width + 3.0, true)
		draw_polyline(pts, lit, width, true)


class Reticle:
	extends Control
	enum Shape { CROSS, CIRCLE, DOT, LAUNCHER, BOW }
	var shape: Shape = Shape.CROSS
	var color: Color = ReticleStyle.SEAGLASS
	var gap_px: float = 6.0
	var alpha: float = 1.0
	var marker_time: float = 0.0
	var marker_color: Color = Color.WHITE
	var marker_scale: float = 1.0
	var marker_kind: StringName = &""
	var _marker_volley: int = 0
	var _marker_weight: float = 0.0
	const MARKER_PRIORITY: Dictionary[StringName, int] = {&"armor": 1, &"hit": 2, &"headshot": 3, &"kill": 4}
	## Aim point relative to the screen centre, pixels (guns whose rounds follow the gun).
	var aim_offset: Vector2 = Vector2.ZERO
	## Launchers: where the round would land (screen pixels; INF = none), its
	## distance text, and whether it'd still be unarmed when it got there.
	var impact_px: Vector2 = Vector2.INF
	var impact_text: String = ""
	var impact_safe: bool = false
	## Launchers, aimed: the fire control's readout and how visible it is.
	var fcs_text: String = ""
	var fcs_sub: String = ""
	var fcs_color: Color = Color.WHITE
	var fcs_alpha: float = 0.0
	var locks := PackedVector2Array()
	var sweep_radius: float = 0.0
	## The Ironstave: how far the string is back (0..1), whether the drum has
	## clunked, the head's colour, an arrow just caught (1 fading to 0), and
	## where the arrow comes down at this range relative to the top pin (pixels).
	var draw_amount: float = 0.0
	var draw_set: bool = false
	var draw_color: Color = Color.WHITE
	var draw_catch: float = 0.0
	var draw_drop: Vector2 = Vector2.ZERO
	const MARKER_SEC: float = 0.28

	var _d_shape: int = -1
	var _d_color: Color = Color(-1, -1, -1, -1)
	var _d_gap: float = -1.0
	var _d_alpha: float = -1.0
	var _d_mtime: float = -1.0
	var _d_mcolor: Color = Color(-1, -1, -1, -1)
	var _d_mscale: float = -1.0
	var _d_offset: Vector2 = Vector2.INF
	var _d_size: Vector2 = Vector2(-1.0, -1.0)
	var _d_impact: Vector2 = Vector2.ZERO
	var _d_itext: String = ""
	var _d_isafe: bool = false
	var _d_ftext: String = ""
	var _d_fsub: String = ""
	var _d_falpha: float = -1.0
	var _d_draw: Vector3 = Vector3.INF
	var _d_drop: Vector2 = Vector2.INF
	var _d_dcolor: Color = Color(-1, -1, -1, -1)
	var _pop: float = 0.0

	func _process(delta: float) -> void:
		if marker_time > 0.0:
			marker_time = maxf(0.0, marker_time - delta)
		_pop = move_toward(_pop, 1.0, delta / 0.12) if draw_set else 0.0
		var string_now := Vector3(draw_amount, _pop, draw_catch)
		# Redrawn only when something it shows changed (optimization overhaul U-07).
		if int(shape) != _d_shape or color != _d_color or absf(gap_px - _d_gap) > 0.05 \
				or absf(alpha - _d_alpha) > 0.002 or marker_time != _d_mtime \
				or marker_color != _d_mcolor or marker_scale != _d_mscale \
				or aim_offset != _d_offset \
				or size != _d_size or impact_px != _d_impact or impact_text != _d_itext \
				or impact_safe != _d_isafe or fcs_text != _d_ftext or fcs_sub != _d_fsub \
				or absf(fcs_alpha - _d_falpha) > 0.002 \
				or not string_now.is_equal_approx(_d_draw) or draw_color != _d_dcolor or draw_drop != _d_drop:
			_d_draw = string_now
			_d_drop = draw_drop
			_d_dcolor = draw_color
			_d_shape = int(shape)
			_d_color = color
			_d_gap = gap_px
			_d_alpha = alpha
			_d_mtime = marker_time
			_d_mcolor = marker_color
			_d_mscale = marker_scale
			_d_offset = aim_offset
			_d_size = size
			_d_impact = impact_px
			_d_itext = impact_text
			_d_isafe = impact_safe
			_d_ftext = fcs_text
			_d_fsub = fcs_sub
			_d_falpha = fcs_alpha
			queue_redraw()

	func _draw_marks(c: Vector2) -> void:
		var violet: Color = ActiveReloadView.VIOLET
		for i: int in 4:
			var angle: float = i * PI * 0.5
			draw_arc(c, sweep_radius, angle - 0.24, angle + 0.24, 8, Color.BLACK, 4, true)
			draw_arc(c, sweep_radius, angle - 0.24, angle + 0.24, 8, violet, 2, true)
		for i: int in locks.size():
			var at: Vector2 = locks[i]
			var tint: Color = Color.WHITE if i == 0 else violet
			var diamond := PackedVector2Array([at + Vector2.UP * 13, at + Vector2.RIGHT * 11,
					at + Vector2.DOWN * 13, at + Vector2.LEFT * 11, at + Vector2.UP * 13])
			draw_polyline(diamond, Color.BLACK, 4, true)
			draw_polyline(diamond, tint, 2, true)
			var badge: Vector2 = at + Vector2(14, -15)
			draw_circle(badge, 10, RunUi.C_GLASS)
			draw_string(ThemeDB.fallback_font, badge + Vector2(-10, 5), str(i + 1),
					HORIZONTAL_ALIGNMENT_CENTER, 20, 14, tint)

	## Two limbs either side of the aim point: they close in and lengthen as the
	## string comes back, and brighten when the drum clunks. A caught arrow
	## flashes them. Below the centre, past the range the sight is set for: the
	## mark the arrow comes down on.
	func _draw_bow(c: Vector2, col: Color, shadow: Color) -> void:
		if alpha < 0.01:
			return
		var ready: float = 1.0 - pow(1.0 - _pop, 3.0)
		var lit: Color = col.lerp(Color(draw_color.lerp(Color.WHITE, 0.35), alpha), maxf(ready, draw_catch * 2.0))
		var r: float = lerpf(maxf(gap_px + 9.0, 26.0), 15.0, draw_amount) + 5.0 * sin(_pop * PI) + 9.0 * draw_catch
		var half: float = lerpf(0.34, 0.95, draw_amount)
		var width: float = lerpf(1.6, 2.8, ready)
		for side: float in [0.0, PI]:
			draw_arc(c, r, side - half, side + half, 20, shadow, width + 2.2, true)
			draw_arc(c, r, side - half, side + half, 20, lit, width, true)
		draw_circle(c, 2.4, shadow, true, -1.0, true)
		draw_circle(c, 1.5, col, true, -1.0, true)

	func _draw() -> void:
		var c: Vector2 = size * 0.5 + aim_offset
		if sweep_radius > 0.0:
			_draw_marks(c)
		var col: Color = Color(color.r, color.g, color.b, 0.92 * alpha)
		var shadow: Color = Color(0, 0, 0, 0.74 * alpha)
		if shape == Shape.BOW:
			_draw_bow(c, col, shadow)
			if alpha > 0.01 and draw_drop.length_squared() > 25.0:
				# From the hip, a small pointer marks the measured range. Aimed, the pins do.
				var at: Vector2 = c + draw_drop + Vector2.LEFT * 4.0
				var mark := PackedVector2Array([at + Vector2(-5, -3), at, at + Vector2(-5, 3)])
				draw_polyline(mark, Color(0, 0, 0, 0.85 * alpha), 3.6, true)
				draw_polyline(mark, Color(color, color.a * alpha), 1.6, true)
		elif alpha > 0.01:
			var g: float = gap_px
			match shape:
				Shape.CIRCLE:
					# Shotgun: a ring the size of the pellet pattern plus spread, and a centre dot.
					draw_arc(c, g, 0.0, TAU, 72, shadow, 3.6, true)
					draw_arc(c, g, 0.0, TAU, 72, col, 1.7, true)
					draw_circle(c, 2.0, shadow, true, -1.0, true)
					draw_circle(c, 1.2, col, true, -1.0, true)
				Shape.DOT:
					# Slugs: a single dot.
					draw_circle(c, 3.6, shadow, true, -1.0, true)
					draw_circle(c, 2.6, col, true, -1.0, true)
				Shape.LAUNCHER:
					# A broken ring the size of the spread, a centre dot, and the
					# landing diamond: where it comes down, how far.
					for k: int in 4:
						var a0: float = PI * 0.5 * k + 0.32
						draw_arc(c, g + 4.0, a0, a0 + PI * 0.5 - 0.64, 12, shadow, 3.4, true)
						draw_arc(c, g + 4.0, a0, a0 + PI * 0.5 - 0.64, 12, col, 1.5, true)
					draw_circle(c, 2.0, shadow, true, -1.0, true)
					draw_circle(c, 1.2, col, true, -1.0, true)
					if impact_px.is_finite():
						var d: Vector2 = size * 0.5 + impact_px
						var mc: Color = Color(0.7, 0.72, 0.74, 0.8 * alpha) if impact_safe else col
						var pts: PackedVector2Array = PackedVector2Array([d + Vector2(0, -6), d + Vector2(6, 0), d + Vector2(0, 6),
								d + Vector2(-6, 0), d + Vector2(0, -6)])
						draw_polyline(pts, shadow, 3.4, true)
						draw_polyline(pts, mc, 1.6, true)
						if (d - c).length() > 14.0:
							draw_dashed_line(c + (d - c).normalized() * (g + 6.0), d - (d - c).normalized() * 8.0,
									Color(mc.r, mc.g, mc.b, mc.a * 0.45), 1.0, 4.0)
						var font: Font = ThemeDB.fallback_font
						draw_string_outline(font, d + Vector2(10, 5), impact_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3,
								Color(0, 0, 0, 0.6 * alpha))
						draw_string(font, d + Vector2(10, 5), impact_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, mc)
				_:
					# Four thin ticks whose gap shows the real spread cone, plus a small centre dot.
					var l: float = 6.0
					for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
						draw_line(c + d * (g - 0.5), c + d * (g + l + 0.5), shadow, 3.5, true)
						draw_line(c + d * g, c + d * (g + l), col, 1.6, true)
					draw_circle(c, 2.0, shadow, true, -1.0, true)
					draw_circle(c, 1.2, col, true, -1.0, true)
		if fcs_alpha > 0.01 and not fcs_text.is_empty():
			var font: Font = ThemeDB.fallback_font
			var at: Vector2 = size * 0.5 + Vector2(46, -4)
			var fc: Color = Color(fcs_color.r, fcs_color.g, fcs_color.b, 0.95 * fcs_alpha)
			for row: Array in [[fcs_text, 0.0, 15], [fcs_sub, 17.0, 12]]:
				var txt: String = row[0]
				var dy: float = row[1]
				var px: int = row[2]
				draw_string_outline(font, at + Vector2(0, dy), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(0, 0, 0, 0.6 * fcs_alpha))
				draw_string(font, at + Vector2(0, dy), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, fc)
			draw_line(at + Vector2(-8, -12), at + Vector2(-8, 20), Color(fc.r, fc.g, fc.b, fc.a * 0.6), 1.2)
		if marker_time > 0.0:
			var k: float = marker_time / MARKER_SEC
			var m: Color = marker_color
			m.a = clampf(k * 1.5, 0.0, 1.0)
			# Kick out on contact and settle quickly, leaving the aim point
			# open. The energy changes only the first 80 ms of the stroke.
			var age: float = MARKER_SEC - marker_time
			var punch: float = (1.0 - smoothstep(0.0, 0.08, age)) * _marker_weight
			var r0: float = (8.0 + (1.0 - k) * 4.0 + 3.0 * punch) * marker_scale
			var r1: float = r0 + (9.0 + 3.0 * punch) * marker_scale
			var width: float = 2.5 + 1.1 * punch
			var edge: Color = Color(0, 0, 0, m.a * 0.67)
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var n: Vector2 = d.normalized()
				var a: Vector2 = c + n * r0
				var b: Vector2 = c + n * r1
				if marker_kind == &"armor":
					# A squared corner for a blocked round also reads without colour.
					var corner := PackedVector2Array([Vector2(a.x, b.y), b, Vector2(b.x, a.y)])
					draw_polyline(corner, edge, width + 2.0, true)
					draw_polyline(corner, m, width, true)
				else:
					draw_line(a, b, edge, width + 2.0, true)
					draw_line(a, b, m, width, true)
					# A kill earns a second, detached stroke on every arm.
					if marker_kind == &"kill":
						draw_line(b + n * 4, b + n * 9, edge, width + 2, true)
						draw_line(b + n * 4, b + n * 9, m, width, true)
			if marker_kind == &"headshot":
				# Crown above the X, distinct even in monochrome.
				var top := c - Vector2(0, r1 + 1.0)
				var crown := PackedVector2Array([top + Vector2(-7, -5), top, top + Vector2(7, -5)])
				draw_polyline(crown, edge, width + 2.0, true)
				draw_polyline(crown, m, width, true)

	func show_marker(kind: StringName, hit: BallisticHit = null) -> void:
		# Pellets and pass-throughs can produce several results. A later
		# grazing hit from the same shot mustn't erase a kill or headshot.
		var volley: int = hit.volley_id if hit else 0
		var weight: float = clampf(sqrt(hit.deposited() / 600.0), 0.4, 1.25) if hit else 0.0
		if volley > 0 and volley == _marker_volley and marker_time > 0.0:
			if MARKER_PRIORITY.get(kind, 0) < MARKER_PRIORITY.get(marker_kind, 0):
				return
			weight = maxf(weight, _marker_weight)
		_marker_volley = volley
		_marker_weight = weight
		marker_kind = kind
		marker_time = MARKER_SEC
		marker_color = HudStyle.mark(kind)
		match kind:
			&"headshot":
				marker_scale = 1.35
			&"kill":
				marker_scale = 1.5
			&"armor":
				marker_scale = 0.9
			_:
				marker_scale = 1.0


func _ready() -> void:
	add_to_group(&"operative_hud")
	_scope = ScopeView.new()
	_scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope.visible = false
	add_child(_scope)
	_precision.visible = false
	add_child(_precision)
	add_child(_rifle_scope)
	_reticle = Reticle.new()
	_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_whip_hud)
	add_child(_reticle)
	_readouts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_readouts.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_readouts)
	Settings.hud_insets_changed.connect(_layout_readouts)
	_readouts.add_child(_reload_view)
	_wheel = WeaponWheelView.new()
	_wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wheel)
	_status = _make_label(Control.PRESET_CENTER_TOP, 18)
	_pad_notice = _make_label(Control.PRESET_CENTER_BOTTOM, 16)
	_pad_notice.text = "No controller detected. Connect one to play."
	_readouts.add_child(_ammo)
	_weapon_name = _make_label(Control.PRESET_BOTTOM_RIGHT, 18)
	_weapon_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_name.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_weapon_name.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_weapon_name.add_theme_font_override("font", Instrument.FACE)
	_shell = _make_label(Control.PRESET_BOTTOM_RIGHT, 18)
	_shell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_shell.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_shell.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_shell.add_theme_font_override("font", Instrument.FACE)
	_gauge = RailGauge.new()
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.size = Vector2(RailGauge.W, 14)
	_gauge.visible = false
	_readouts.add_child(_gauge)
	_gauge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	Input.joy_connection_changed.connect(func(_device: int, _connected: bool) -> void: _update_pad_notice())
	for c: Control in [_ammo, _reload_view, _gauge] as Array[Control]:
		c.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	Settings.changed.connect(_layout_readouts)
	_layout_readouts()
	EventBus.target_hit.connect(_on_target_hit)
	EventBus.clinch_kill.connect(func(_n: Node, _move: StringName) -> void: _reticle.show_marker(&"kill"))
	EventBus.dropkick_impact.connect(_on_dropkick_impact)
	_update_pad_notice()


func _process(delta: float) -> void:
	if _name_time > 0.0:
		_name_time = maxf(0.0, _name_time - delta)
		_weapon_name.modulate.a = smoothstep(0.0, 0.42, _name_time)
	if bench and bench.is_running():
		_status.text = "BENCHMARK %d%%  (don't touch the controller)" % roundi(bench.progress() * 100.0)
	elif not _status.text.is_empty() and not _status.text.begins_with("Benchmark done"):
		_status.text = ""
	if weapon:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam:
			_reticle.gap_px = spread_to_pixels(weapon.reticle_spread, cam.fov, _reticle.size.y) + 3.0
			_scope.fov_deg = cam.fov
		_reticle.alpha = crosshair_alpha(weapon)
		_reticle.aim_offset = aim_offset_px(weapon, cam, _reticle.size)
		_reload_view.refresh(weapon, delta)
		if weapon.roll_call.active or _reticle.sweep_radius > 0.0:
			_update_marks(cam)
		_reticle.shape = reticle_shape(weapon)
		_reticle.color = ReticleStyle.color(weapon.enemy_amount)
		_update_launcher(cam)
		_update_bow(cam)
		_scope.lit_color = _reticle.color
		_wheel.weapon = weapon
		var show_gauge: bool = weapon.data.is_rail() or (weapon.data.plasma != null and (weapon.plasma_charging or weapon.plasma_locked()))
		if _gauge.visible != show_gauge:
			_gauge.visible = show_gauge
		_gauge.plasma = weapon.data.plasma != null
		if show_gauge:
			if _gauge.plasma:
				_gauge.charge = weapon.plasma_charge()
				_gauge.heat = weapon.plasma_strain()
				_gauge.venting = weapon.plasma_locked()
			else:
				_gauge.charge = weapon.mechanism.charge()
				_gauge.heat = weapon.mechanism.heat
				_gauge.venting = weapon.mechanism.venting
		var through: float = weapon.scope_amount()
		_scope.amount = 0.0 if weapon.data.scope_reticle == &"mil" or weapon.data.rifle_scope else through
		_scope.ammo = weapon.magazine_ammo()
		_scope.style = weapon.data.scope_reticle
		_scope.ring_deg = weapon.data.scope_ring_deg
		_scope.eyepiece = weapon.data.scope_eyepiece
		_update_shell(delta)
		_update_stowed()
		var whip: Whip = weapon.stowed_by as Whip if weapon.stowed else null
		_whip_hud.refresh(whip, delta)
		var operative := weapon.get_parent() as Player
		var struggle := operative and operative.clinch and operative.clinch.phase == PlayerClinch.Phase.STRUGGLE
		_ammo.visible = whip == null and not struggle
		_weapon_name.visible = whip == null and not struggle
		if whip or struggle:
			_reticle.alpha = 0.0
			_reticle.aim_offset = Vector2.ZERO
			_reticle.sweep_radius = 0.0
			_reticle.impact_px = Vector2.INF
			_reticle.fcs_alpha = 0.0
			_scope.amount = 0.0
			through = 0.0
			_shell.hide()
			_gauge.hide()
		_precision.refresh(weapon, through, _scope.fov_deg, _reticle.color)
		_rifle_scope.refresh(weapon, through, operative.camera() if operative else cam)


## While an active part or snatched melee weapon has the hands, update ammo & reticle cleanly.
var _showing_part: bool = false
var _showing_melee: bool = false


func _update_stowed() -> void:
	var p: Player = weapon.get_parent() as Player if weapon else null
	var mw: PlayerMeleeWeapon = p.melee_weapon if p else null
	if mw and mw.is_active() and mw.data:
		_showing_melee = true
		_showing_part = false
		_reticle.shape = Reticle.Shape.DOT
		_reticle.alpha = 0.85
		_reticle.aim_offset = Vector2.ZERO
		_reticle.color = Color(1.0, 0.72, 0.28) if mw.is_throw_cocking() else ReticleStyle.SEAGLASS
		_ammo.override_text("MELEE", Instrument.AMBER)
		var name_txt: String = "%s   %s" % [mw.data.display_name, mw.data.subtitle]
		if _weapon_name.text != name_txt:
			_weapon_name.text = name_txt
			_name_time = 2.8
		var hint_txt: String = Glyphs.say("RT SWING · HOLD POWER · LT+RT THROW")
		_shell.visible = true
		if _last_shell_text != hint_txt:
			_last_shell_text = hint_txt
			_shell.text = hint_txt
			_shell.modulate = Color(1.0, 0.82, 0.45, 0.92)
		return
	if _showing_melee:
		_showing_melee = false
		_last_shell_text = ""
		_on_ammo_changed(weapon.mechanism.loaded(), weapon.mechanism.reserve)
		_on_weapon_changed(weapon.data)
	var arm: GaussArm = weapon.stowed_by as GaussArm if weapon.stowed else null
	if arm:
		_showing_part = true
		var n: int = arm.rounds()
		var txt: String = "GX-4  %d" % n
		_ammo.override_text(txt, Instrument.ALERT if n <= 2 else Color(0.6, 0.82, 1.0))
		_reticle.shape = Reticle.Shape.CROSS
		_reticle.gap_px = 6.0
	elif _showing_part:
		_showing_part = false
		_on_ammo_changed(weapon.mechanism.loaded(), weapon.mechanism.reserve)


## Loaded shell type; while a swap is pending, the one coming in (blinking).
func _update_shell(delta: float) -> void:
	var p: Player = weapon.get_parent() as Player if weapon else null
	if p and p.melee_weapon and p.melee_weapon.is_active():
		return
	if weapon and weapon.is_snatched_active():
		_shell.visible = true
		var st_txt: String = "STOLEN · SINGLE MAG"
		if _last_shell_text != st_txt:
			_last_shell_text = st_txt
			_shell.text = st_txt
			_shell.modulate = Color(1.0, 0.76, 0.30, 0.95)
		return
	if weapon.data.overdrive_kickback_speed > 0.0 and weapon.mechanism.overdrive_rounds > 0 and not weapon.is_reloading():
		var cue: String = "KICKBACK  ·  AIR HIP FIRE"
		if p and not p.is_on_floor():
			cue = "KICKBACK  ·  LAND TO RESET" if p.kickback_used else "KICKBACK  ·  LEFT / RIGHT / BACK"
		if _last_shell_text != cue:
			_shell.text = cue
			_last_shell_text = cue
			_shell.modulate = ActiveReloadView.VIOLET
		_shell.visible = true
		return
	if weapon.data.overdrive_marks > 0 and weapon.mechanism.overdrive_rounds > 0 and not weapon.is_reloading():
		var hint: String = "AIM TO MARK"
		if weapon.roll_call.firing:
			hint = "RELEASE AIM TO CANCEL"
		elif not weapon.roll_call.marks.is_empty():
			hint = "FIRE  ×%d" % weapon.roll_call.marks.size()
		_shell.visible = true
		_shell.text = "ROLL CALL  ·  " + hint
		_last_shell_text = _shell.text
		_shell.modulate = ActiveReloadView.VIOLET
		return
	if weapon.data.underbarrel:
		var m: GunMechanism = weapon.mechanism
		var label: String = "↑  10 GA  READY"
		var tint: Color = weapon.data.glow_color
		if m.under_selected:
			label = "10 GA  •  1"
			tint = weapon.data.glow_hot_color
		elif m.recovery_left > 0.0:
			label = "RECOVERING"
			tint = weapon.data.glow_hot_color
		elif m.under_reload > 0.0:
			label = "10 GA  %.1fs" % (ceilf(m.under_reload * 10.0) / 10.0)
			tint = Color(0.75, 0.8, 0.84)
		if weapon.data.variant and not m.under_selected:
			label += "   ·   HOLD  HATI"
		_shell.visible = true
		if label != _last_shell_text:
			_last_shell_text = label
			_shell.text = label
			_shell.modulate = tint
		return
	if weapon.active_slot().alt:
		var back_txt: String = "HOLD ↑  FENRIR"
		_shell.visible = true
		if back_txt != _last_shell_text:
			_last_shell_text = back_txt
			_shell.text = back_txt
			_shell.modulate = Color(0.80, 0.82, 0.84)
		return
	if weapon.data.rifle_scope:
		var power_txt: String = "↑  %s×" % String.num(weapon.scope_stop_power(), 1).trim_suffix(".0")
		_shell.visible = true
		if power_txt != _last_shell_text:
			_last_shell_text = power_txt
			_shell.text = power_txt
			_shell.modulate = Color(0.80, 0.82, 0.84)
		return
	if weapon.data.bow:
		# The head on the string, and what the Call would bring back.
		var b: BowControl = weapon.bow
		var out: int = b.waiting()
		var bow_txt: String = "↑  %s" % b.arrow().short_name
		if b.arrow().cost > 1:
			bow_txt += "  ×%d" % b.arrow().cost
		if b.flight().charges() > 0:
			bow_txt += "  ·  X SETS OFF %d" % b.flight().charges()
		elif out > 0:
			bow_txt += "  ·  X CALLS %d" % out
		elif weapon.mechanism.loaded() < b.arrow().cost and not weapon.data.infinite_reserve \
				and weapon.mechanism.reserve == 0 and not weapon.is_reloading() and b.flight().homing_count() == 0:
			bow_txt += "  ·  SWITCH HEAD" if weapon.mechanism.loaded() > 0 else "  ·  EMPTY"
		_shell.visible = true
		if bow_txt != _last_shell_text:
			_last_shell_text = bow_txt
			_shell.text = bow_txt
		_shell.modulate = b.arrow().color.lerp(Color.WHITE, 0.35 + b.catch_flash)
		return
	if weapon.data.fuel:
		# The igniter: open, everything that leaves is burning; shut, LT lights it.
		var burning: bool = weapon.fuel_lit()
		var fuel_txt: String = "↑  IGNITER  LIT" if not weapon.igniter_shut else ("IGNITER  HELD" if burning else "↑  FUEL ONLY  ·  LT LIGHTS")
		_shell.visible = true
		if fuel_txt != _last_shell_text:
			_last_shell_text = fuel_txt
			_shell.text = fuel_txt
		_shell.modulate = Color(1.0, 0.62, 0.28) if burning else Color(0.86, 0.78, 0.55)
		return
	var loaded: AmmoData = weapon.chamber_ammo()
	var show_shell: bool = loaded != null
	if _shell.visible != show_shell:
		_shell.visible = show_shell
	if loaded == null:
		return
	var selected: AmmoData = weapon.selected_ammo()
	if weapon.swap_pending() and selected != loaded:
		_blink += delta
		var s_txt: String = "%s  >  %s" % [loaded.short_name, selected.short_name]
		if s_txt != _last_shell_text:
			_last_shell_text = s_txt
			_shell.text = s_txt
		_shell.modulate = selected.color.lerp(Color.WHITE, 0.35).lerp(Color(1, 1, 1, 0.8), smoothstep(-0.45, 0.5, -cos(_blink * TAU * 2.0)))
	else:
		_blink = 0.0
		if loaded.short_name != _last_shell_text:
			_last_shell_text = loaded.short_name
			_shell.text = loaded.short_name
			_shell.modulate = loaded.color.lerp(Color.WHITE, 0.35)


func _update_marks(cam: Camera3D) -> void:
	_reticle.locks.clear()
	_reticle.sweep_radius = 0.0
	_reticle.queue_redraw()
	if not cam or not weapon.roll_call.active:
		return
	_reticle.sweep_radius = spread_to_pixels(weapon.data.overdrive_mark_deg * 2.0, cam.fov, _reticle.size.y)
	var vp: Vector2 = cam.get_viewport().get_visible_rect().size
	for mark: RollCall.Mark in weapon.roll_call.marks:
		if not cam.is_position_behind(mark.point):
			_reticle.locks.append(cam.unproject_position(mark.point) * _reticle.size / vp)


## Launchers: the landing marker at the hip, the fire control's readout aimed.
func _update_launcher(cam: Camera3D) -> void:
	var g: GrenadeData = weapon.data.grenade
	if g == null or cam == null:
		_reticle.impact_px = Vector2.INF
		_reticle.fcs_alpha = 0.0
		return
	_reticle.impact_px = Vector2.INF
	if weapon.impact_point.is_finite() and not cam.is_position_behind(weapon.impact_point):
		var vp: Vector2 = get_viewport().get_visible_rect().size
		var p: Vector2 = cam.unproject_position(weapon.impact_point) - vp * 0.5
		_reticle.impact_px = p * (_reticle.size.y / maxf(vp.y, 1.0))
		_reticle.impact_safe = weapon.impact_path < g.arming_distance
		var dist: float = cam.global_position.distance_to(weapon.impact_point)
		_reticle.impact_text = "SAFE" if _reticle.impact_safe else "%d m" % roundi(dist)
	_reticle.fcs_alpha = clampf((weapon.ads_visual() - 0.6) / 0.3, 0.0, 1.0)
	if weapon.fcs_range < 0.0:
		_reticle.fcs_text = "RNG  ---"
		_reticle.fcs_sub = "NO RETURN"
		_reticle.fcs_color = Color(0.7, 0.72, 0.74)
	else:
		_reticle.fcs_text = "RNG  %.1f m" % weapon.fcs_range
		if weapon.fcs_too_close:
			_reticle.fcs_sub = "SAFE  < %d m" % roundi(g.arming_distance)
			_reticle.fcs_color = Color(1.0, 0.62, 0.3)
		elif not weapon.fcs_locked:
			_reticle.fcs_sub = "LASING"
			_reticle.fcs_color = ReticleStyle.SEAGLASS
		elif weapon.fcs_on_body:
			_reticle.fcs_sub = "IMPACT"
			_reticle.fcs_color = _reticle.color
		else:
			_reticle.fcs_sub = "AIRBURST  +%.1f m" % g.airburst_offset
			_reticle.fcs_color = _reticle.color


## The Ironstave's half of the reticle: the draw, the set, the catch, the drop.
func _update_bow(cam: Camera3D) -> void:
	var on: bool = weapon.data.bow != null and not weapon.stowed
	var b: BowControl = weapon.bow
	_reticle.draw_amount = b.amount if on and b.drawing else 0.0
	_reticle.draw_set = on and b.is_set
	_reticle.draw_catch = b.catch_flash if on else 0.0
	_reticle.draw_drop = Vector2.ZERO
	if not on:
		return
	_reticle.draw_color = b.arrow().color
	var far: float = weapon.sight_range
	if cam and far > b.bow().zero_range:
		var offset: Vector2 = b.pin_offset(far)
		if offset.is_finite():
			_reticle.draw_drop = Vector2(offset.x, -offset.y) * (0.5 * _reticle.size.y / tan(deg_to_rad(cam.fov) * 0.5))


## Launcher readout now (tests): the landing text and the fire control's lines.
func launcher_state() -> Dictionary:
	return {"impact": _reticle.impact_px, "impact_text": _reticle.impact_text, "fcs": _reticle.fcs_text,
			"fcs_sub": _reticle.fcs_sub, "fcs_alpha": _reticle.fcs_alpha}


## Shell-type text shown (tests).
func shell_text() -> String:
	return _shell.text if _shell.visible else ""


## How visible the drawn crosshair is. Aiming hides it on every gun with a sight
## of its own (owner, 2026-12-27): the sight does the aiming. Guns with nothing
## to look down keep it: `reticle_when_aimed`, and a pistol in each hand.
static func crosshair_alpha(w: PlayerWeapon) -> float:
	if w.laser_on():
		return 0.0
	if w.data.reticle_when_aimed or w.akimbo_active():
		return 1.0
	return clampf(1.0 - w.ads_visual() * 2.0, 0.0, 1.0)


## Hip reticle for the gun in hand: a circle for shotgun pellets, a dot for
## slugs (a shell-type gun firing single projectiles), ticks for the rest.
static func reticle_shape(w: PlayerWeapon) -> Reticle.Shape:
	if w.data.grenade:
		return Reticle.Shape.LAUNCHER
	if w.data.bow:
		return Reticle.Shape.BOW
	var r: WeaponData = w.round_data()
	if r.pellets > 1 or w.akimbo_active():
		return Reticle.Shape.CIRCLE
	if w.has_shell_types():
		return Reticle.Shape.DOT
	return Reticle.Shape.CROSS


## Where the aim line points on screen, relative to the centre (pixels in
## `area`); zero for guns whose rounds always leave along the centre.
static func aim_offset_px(w: PlayerWeapon, cam: Camera3D, area: Vector2) -> Vector2:
	if cam == null or w.data.aim_follows_gun <= 0.0:
		return Vector2.ZERO
	var at: Vector3 = cam.global_position + w.aim_forward() * 50.0
	if cam.is_position_behind(at):
		return Vector2.ZERO
	var vp: Vector2 = cam.get_viewport().get_visible_rect().size
	var p: Vector2 = cam.unproject_position(at) - vp * 0.5
	return p * (area.y / maxf(vp.y, 1.0))


## Reticle drawn now (tests).
func reticle_state() -> Dictionary:
	return {"shape": _reticle.shape, "color": _reticle.color, "alpha": _reticle.alpha}


## Half the spread cone in screen pixels (vertical FOV, viewport height).
static func spread_to_pixels(spread_deg: float, fov_deg: float, height_px: float) -> float:
	return tan(deg_to_rad(spread_deg) * 0.5) / tan(deg_to_rad(fov_deg) * 0.5) * height_px * 0.5


func show_bench_done(result: Dictionary) -> void:
	_status.text = "Benchmark done: avg %.1f ms, p95 %.1f ms (%s). Saved; see debug overlay." % [
		result.get("avg_ms", 0.0), result.get("p95_ms", 0.0), result.get("renderer", "")]
	get_tree().create_timer(8.0).timeout.connect(func() -> void: _status.text = "")


func _on_ammo_changed(loaded: int, reserve: int) -> void:
	if weapon:
		_ammo.update_count(weapon, loaded, reserve)


func _on_weapon_changed(data: WeaponData) -> void:
	var tag: String = "  [SNATCHED]" if weapon and weapon.is_snatched_active() else ""
	_weapon_name.text = "%s   %s%s" % [data.display_name, data.caliber, tag]
	_name_time = 2.5


func _on_target_hit(kind: StringName, hit: BallisticHit) -> void:
	if hit and is_instance_valid(hit.shooter) and hit.shooter.is_in_group(&"player"):
		_reticle.show_marker(kind, hit)


func _on_dropkick_impact(victim: Node, _push: float) -> void:
	var alive_now: bool = true
	var e: Enemy = victim as Enemy
	var d: AttackDog = victim as AttackDog
	if e != null:
		alive_now = e.alive
	elif d != null:
		alive_now = d.alive
	_reticle.show_marker(&"hit" if alive_now else &"kill")


func _update_pad_notice() -> void:
	_pad_notice.visible = Input.get_connected_joypads().is_empty() and OS.has_feature("mobile")


func _layout_readouts() -> void:
	var pad: Vector4 = Settings.hud_insets
	_readouts.offset_left = pad.x
	_readouts.offset_top = pad.y
	_readouts.offset_right = -pad.z
	_readouts.offset_bottom = -pad.w
	# Everything in a corner grows out of that corner.
	var s: float = HudStyle.text
	_ammo.pivot_offset = _ammo.size
	_reload_view.pivot_offset = Vector2(_reload_view.size.x, 0)
	_gauge.pivot_offset = _gauge.size
	for c: Control in [_ammo, _reload_view, _gauge] as Array[Control]:
		c.scale = Vector2(s, s)
	for l: Label in [_weapon_name, _shell] as Array[Label]:
		l.add_theme_font_size_override("font_size", HudStyle.px(18))
	_weapon_name.offset_bottom = -20.0 - 80.0 * s
	_weapon_name.offset_top = _weapon_name.offset_bottom
	_shell.offset_bottom = -20.0 - 57.0 * s
	_shell.offset_top = _shell.offset_bottom
	_gauge.offset_right = -32.0
	_gauge.offset_left = -32.0 - RailGauge.W
	_gauge.offset_bottom = -20.0 - 109.0 * s
	_gauge.offset_top = _gauge.offset_bottom - 14.0


func _make_label(preset: Control.LayoutPreset, size: int) -> Label:
	var label: Label = Label.new()
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_KEEP_SIZE, 24)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	_readouts.add_child(label)
	return label
