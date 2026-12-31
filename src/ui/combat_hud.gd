class_name CombatHud
extends CanvasLayer
## Combat layer of the HUD: health, where hits come from, suppression,
## enemy callouts (subtitles), the wave banner and the "down" screen.
## Near the end of a wave the last men are marked: a chevron over each one
## (through walls) and an arrow at the screen edge when he's off screen
## (owner, 2026-11-16; HuntConfig.mark_when_left).

const Instrument := preload("res://src/ui/instrument.gd")
const CALLOUT_TIME: float = 2.6
const MAX_CALLOUTS: int = 3
const INDICATOR_TIME: float = 1.4

var player: Player

var _root: Control
var _vignette: Vignette
var _health: HealthBar
var _telemetry: BodyTelemetryBar
var _callouts: VBoxContainer
var _radio: RadioHud
var _last_picking := false
var _banner: Banner
var _down: Label
var _hits: Array[Indicator] = []
var _last_vp: Vector2 = Vector2(-1.0, -1.0)
var _last_insets: Vector4 = Vector4.ZERO
var _last_boss_vis: bool = false


class Indicator:
	extends RefCounted
	var dir: Vector3
	var age: float = 0.0
	var strength: float = 1.0


## Red edges when hurt, darker and tighter when suppressed; hit arcs show
## where rounds came from.
class Vignette:
	extends Control
	var hurt: float = 0.0
	var suppression: float = 0.0
	var burn: float = 0.0
	var _burn_clock: float = 0.0
	var arcs: Array[Vector2] = []  # x = screen angle (0 = ahead/top), y = alpha

	## The edge fade as textures: what STEPS stacked strips of falling alpha
	## add up to (2026-11-12: the 40 strips blended about five full screens
	## of pixels at the phone's native resolution in every fight; four
	## textured strips cover a tenth of that and look the same).
	const STEPS: int = 10
	const PROFILE_TEXELS: int = 64
	## Left, right, top, bottom: each fades from its screen edge inward.
	var _edges: Array[ImageTexture] = []
	var _profile_alpha: float = -1.0
	var _drawn_hurt: float = -1.0
	var _drawn_supp: float = -1.0
	var _drawn_burn: float = -1.0
	var _drawn_size: Vector2 = Vector2(-1.0, -1.0)
	var _drawn_had_arcs: bool = false

	## Redrawn only when something it shows changed (optimization overhaul U-07).
	func redraw_if_changed() -> void:
		var has_arcs: bool = not arcs.is_empty()
		if has_arcs or _drawn_had_arcs or burn > 0.01 or absf(hurt - _drawn_hurt) > 0.002 \
				or absf(suppression - _drawn_supp) > 0.002 or absf(burn - _drawn_burn) > 0.002 or size != _drawn_size:
			_drawn_hurt = hurt
			_drawn_supp = suppression
			_drawn_burn = burn
			_drawn_size = size
			_drawn_had_arcs = has_arcs
			queue_redraw()

	func _draw() -> void:
		var r: Rect2 = get_rect()
		var c: Vector2 = r.size * 0.5
		var flicker: float = 0.8 + 0.2 * sin(_burn_clock * 28.0) if burn > 0.01 else 1.0
		var a: float = clampf(hurt * 0.55 + suppression * 0.25 + burn * 0.5 * flicker, 0.0, 0.85)
		if a > 0.01:
			var col: Color = Color(0.55, 0.0, 0.0, 1.0) if hurt >= suppression * 0.5 else Color(0.0, 0.0, 0.0, 1.0)
			if burn > 0.05:
				var fire_col: Color = Color(1.0, 0.42, 0.06, 1.0)
				col = col.lerp(fire_col, clampf(burn * 0.9, 0.0, 0.92))
			_update_edges(a)
			var w: float = minf(r.size.x, r.size.y) * 0.16
			draw_texture_rect(_edges[0], Rect2(0, 0, w, r.size.y), false, col)
			draw_texture_rect(_edges[1], Rect2(r.size.x - w, 0, w, r.size.y), false, col)
			draw_texture_rect(_edges[2], Rect2(0, 0, r.size.x, w), false, col)
			draw_texture_rect(_edges[3], Rect2(0, r.size.y - w, r.size.x, w), false, col)
		var rad: float = minf(r.size.x, r.size.y) * 0.24
		for arc: Vector2 in arcs:
			var ang: float = arc.x - PI * 0.5
			# Dark keyline on bright ground, a luminous core at the exact bearing.
			var core := Color(1.0, 0.24, 0.14, arc.y)
			draw_arc(c, rad, ang - 0.32, ang + 0.32, 24, Color(Instrument.INK, arc.y * 0.78), 9.0, true)
			draw_arc(c, rad, ang - 0.32, ang + 0.32, 24, core, 5.0, true)
			draw_arc(c, rad, ang - 0.11, ang + 0.11, 9, core.lerp(Color(Instrument.PAPER, arc.y), 0.5), 7.0, true)

	## Alpha across a strip (x = 0 at the screen edge, 1 at its inner side)
	## for overall alpha `a`: layer i covered the outer (1 - i/STEPS) of it at
	## a × (1 - i/STEPS) × 0.22, blended over the ones before.
	static func profile(a: float, x: float) -> float:
		var keep: float = 1.0
		for i: int in STEPS:
			var t: float = float(i) / STEPS
			if x < 1.0 - t:
				keep *= 1.0 - a * (1.0 - t) * 0.22
		return 1.0 - keep

	func _update_edges(a: float) -> void:
		if not _edges.is_empty() and absf(a - _profile_alpha) < 0.01:
			return
		_profile_alpha = a
		var n: int = PROFILE_TEXELS
		var imgs: Array[Image] = [Image.create(n, 1, false, Image.FORMAT_RGBA8), Image.create(n, 1, false, Image.FORMAT_RGBA8),
				Image.create(1, n, false, Image.FORMAT_RGBA8), Image.create(1, n, false, Image.FORMAT_RGBA8)]
		for j: int in n:
			var v: Color = Color(1, 1, 1, profile(a, (j + 0.5) / n))
			imgs[0].set_pixel(j, 0, v)
			imgs[1].set_pixel(n - 1 - j, 0, v)
			imgs[2].set_pixel(0, j, v)
			imgs[3].set_pixel(0, n - 1 - j, v)
		if _edges.is_empty():
			for img: Image in imgs:
				_edges.append(ImageTexture.create_from_image(img))
		else:
			for k: int in 4:
				_edges[k].update(imgs[k])


class HealthBar:
	extends Control
	var fraction: float = 1.0
	var shown: float = 1.0
	var overshield_fraction: float = 0.0
	## A heal (the HV-3's harvest): the bar glows from where it was and fades (1 → 0).
	var heal_glow: float = 0.0
	var heal_from: float = 1.0
	var heal_color: Color = Color(1.0, 0.3, 0.22)
	const W: float = 208.0
	const H: float = 12.0
	var _drawn_frac: float = -1.0
	var _drawn_shown: float = -1.0
	var _drawn_glow: float = -1.0
	var _drawn_shield: float = -1.0

	## Redrawn only when something it shows changed (optimization overhaul U-07).
	func redraw_if_changed() -> void:
		if absf(fraction - _drawn_frac) > 0.0005 or absf(shown - _drawn_shown) > 0.0005 \
				or absf(heal_glow - _drawn_glow) > 0.01 or absf(overshield_fraction - _drawn_shield) > 0.0005:
			_drawn_frac = fraction
			_drawn_shown = shown
			_drawn_glow = heal_glow
			_drawn_shield = overshield_fraction
			queue_redraw()

	func healed(from: float) -> void:
		heal_from = minf(from, heal_from) if heal_glow > 0.05 else from
		heal_glow = 1.0

	func _draw() -> void:
		Instrument.plate(self, Rect2(-34, -13, 252, 54))
		var col := Instrument.SEA if fraction > 0.35 else Instrument.ALERT
		draw_rect(Rect2(-25, 3, 17, 6), col)
		draw_rect(Rect2(-20, -2, 7, 16), col)
		draw_rect(Rect2(0, 0, W, H), Color(Instrument.STEEL, 0.22))
		draw_rect(Rect2(0, 0, W * shown, H), Color(Instrument.ALERT, 0.8))
		draw_rect(Rect2(0, 0, W * fraction, H), col)
		if heal_glow > 0.0 and fraction > heal_from:
			# What came back, bright, cooling into the bar.
			var g: Color = heal_color.lerp(Color(1, 0.9, 0.85), heal_glow * 0.4)
			g.a = heal_glow
			draw_rect(Rect2(W * heal_from, 0, W * (fraction - heal_from), H), g)
			draw_rect(Rect2(-2, -2, W + 4, H + 4), Color(heal_color, 0.6 * heal_glow), false, 2.0)
		for i: int in range(1, 5):
			draw_rect(Rect2(roundf(W * i * 0.2) - 1, 0, 2, H), Instrument.INK)
		if overshield_fraction > 0.001:
			var sw: float = W * clampf(overshield_fraction, 0.0, 1.0)
			draw_rect(Rect2(0, 0, sw, 4.0), Color(1.0, 0.84, 0.34, 0.95))
			draw_rect(Rect2(-1, -1, W + 2, H + 2), Color(1.0, 0.82, 0.36, 0.65), false, 1.5)
		draw_rect(Rect2(0, 0, W * fraction, 2), Color(Instrument.PAPER, 0.29))


## Power Reserve & Stored Heat micro-bars directly beneath HealthBar (Plan 2026 W1.5).
## Redraw-on-dirty (U-07); dims gently to 0.35 alpha when at rest.
class BodyTelemetryBar:
	extends Control
	const W: float = 240.0
	const BAR_H: float = 4.0
	const GAP: float = 3.0
	const C_POWER: Color = Color(0.298, 0.788, 0.941)  # #4cc9f0
	const C_HEAT_LOW: Color = Color(0.58, 0.62, 0.66)
	const C_HEAT_MID: Color = Color(0.98, 0.66, 0.22)
	const C_HEAT_HIGH: Color = Color(1.0, 0.302, 0.180)  # #ff4d2e
	const C_WARN: Color = Color(1.0, 0.24, 0.2)

	var power_fraction: float = 1.0
	var heat_fraction: float = 0.0
	var brownout: bool = false
	var overheat: bool = false
	var pulse_t: float = 0.0
	var font: Font

	var _drawn_power: float = -1.0
	var _drawn_heat: float = -1.0
	var _drawn_brownout: bool = false
	var _drawn_overheat: bool = false
	var _drawn_pulse_bucket: int = -1

	func is_brownout_flagged() -> bool:
		return brownout or power_fraction < 0.15

	func is_overheat_flagged() -> bool:
		return overheat or heat_fraction > 0.85

	func alpha_power() -> float:
		return 1.0 if (power_fraction < 0.98 or is_brownout_flagged()) else 0.35

	func alpha_heat() -> float:
		return 1.0 if (heat_fraction > 0.05 or is_overheat_flagged()) else 0.35

	func update_from_body(body: BodyModel, delta: float) -> void:
		if body == null:
			return
		power_fraction = clampf(body.power_fraction(), 0.0, 1.0)
		heat_fraction = clampf(body.heat_fraction(), 0.0, 1.0)
		brownout = body.brownout()
		overheat = body.overheated()
		if is_brownout_flagged() or is_overheat_flagged():
			pulse_t += delta

	func redraw_if_changed() -> void:
		var bw: bool = is_brownout_flagged()
		var ow: bool = is_overheat_flagged()
		var bucket: int = int(pulse_t * 24.0) if (bw or ow) else -1
		if absf(power_fraction - _drawn_power) > 0.002 or absf(heat_fraction - _drawn_heat) > 0.002 \
				or bw != _drawn_brownout or ow != _drawn_overheat or bucket != _drawn_pulse_bucket:
			_drawn_power = power_fraction
			_drawn_heat = heat_fraction
			_drawn_brownout = bw
			_drawn_overheat = ow
			_drawn_pulse_bucket = bucket
			queue_redraw()

	func _draw() -> void:
		var pulse := 0.8 + 0.2 * sin(pulse_t * 10.0)
		var bw := is_brownout_flagged()
		var ow := is_overheat_flagged()
		var p_col := C_WARN if bw else C_POWER
		var h_col := C_HEAT_LOW.lerp(C_HEAT_MID, clampf(heat_fraction * 2.0, 0.0, 1.0)) if heat_fraction < 0.5 \
				else C_HEAT_MID.lerp(C_HEAT_HIGH, clampf((heat_fraction - 0.5) * 2.0, 0.0, 1.0))
		for i: int in 2:
			var x := i * 121.0
			var f := power_fraction if i == 0 else heat_fraction
			var alpha := alpha_power() if i == 0 else alpha_heat()
			var color := p_col if i == 0 else h_col
			var flagged := bw if i == 0 else ow
			draw_rect(Rect2(x + 17, 0, 92, BAR_H), Color(Instrument.STEEL, 0.2))
			draw_rect(Rect2(x + 17, 0, 92 * f, BAR_H), Color(color, pulse if flagged else alpha))
			var icon := Color(color, pulse if flagged else maxf(alpha, 0.76))
			if i == 0:
				# A lightning bolt for reserve.
				draw_colored_polygon(PackedVector2Array([Vector2(7, -5), Vector2(1, 4), Vector2(6, 4),
						Vector2(4, 10), Vector2(12, 0), Vector2(7, 0), Vector2(11, -5)]), icon)
			else:
				# A thermometer for heat.
				draw_rect(Rect2(x + 5, -4, 3, 11), icon)
				draw_circle(Vector2(x + 6.5, 6), 3.5, icon, true, -1, true)
		if bw or ow:
			var warning := "BROWNOUT   " if bw else ""
			if ow:
				warning += "OVERHEAT — NO REGEN"
			var span := font.get_string_size(warning, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20.0
			Instrument.plate(self, Rect2(246, -19, span, 28))
			draw_string(font, Vector2(256, 1), warning, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Instrument.ALERT, pulse))


## Keep the live count in the same place through the arrival, fight and
## all-clear. The two headings share the same measure in Sandbox and Survival.
class Banner:
	extends Control
	var heading := ""
	var detail := ""
	var tint := Instrument.AMBER
	var _arrival := 0.0

	func display(title: String, value: String, color: Color, announce: bool = false) -> void:
		if title == heading and value == detail and tint == color:
			return
		visible = not title.is_empty()
		heading = title
		detail = value
		tint = color
		if announce:
			_arrival = 1.0
			set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		_arrival = maxf(0.0, _arrival - 4.0 * TimeControl.real_delta(delta))
		set_process(_arrival > 0.0)
		queue_redraw()

	func _draw() -> void:
		if heading.is_empty():
			return
		var font := Instrument.FACE
		var lhs := maxf(90, font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 24)
		var rhs := maxf(106, font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 24)
		var origin := Vector2(-roundf((lhs + rhs) * 0.5), -roundf(9 * _arrival * _arrival))
		Instrument.plate(self, Rect2(origin, Vector2(lhs + rhs, 32)))
		draw_rect(Rect2(origin + Vector2(lhs - 1, 6), Vector2(2, 20)), Color(Instrument.STEEL, 0.42))
		draw_string(font, origin + Vector2(0, 23), heading, HORIZONTAL_ALIGNMENT_CENTER, lhs, 20, Instrument.PAPER)
		draw_string(font, origin + Vector2(lhs, 22), detail, HORIZONTAL_ALIGNMENT_CENTER, rhs, 18,
				tint.lerp(Instrument.PAPER, _arrival))


## A boss's name and health across the top (docs/design.md §8.7a), and
## the execution prompt when he's down on one knee. Reads the "boss" group.
class BossBar:
	extends Control
	const W_SHARE: float = 0.46
	var boss: Enemy
	var shown: float = 1.0
	var font: Font
	var t: float = 0.0

	func step(delta: float) -> void:
		t += delta
		if boss == null or not is_instance_valid(boss) or not boss.is_in_group(&"boss"):
			boss = get_tree().get_first_node_in_group(&"boss") as Enemy
		visible = boss != null and boss.boss != null and boss.boss.phase != BossBrain.Phase.INTRO
		if not visible:
			return
		var f: float = boss.boss.health_fraction()
		shown = move_toward(shown, f, delta * 0.35) if shown > f else f
		queue_redraw()

	func _draw() -> void:
		if boss == null or boss.boss == null:
			return
		var vp: Vector2 = get_viewport_rect().size
		var b: BossBrain = boss.boss
		var w: float = vp.x * W_SHARE
		var x0: float = (vp.x - w) * 0.5
		var y0: float = 22.0 + 18.0 * HudStyle.text + Settings.hud_insets.y
		var gold: Color = RunUi.C_GOLD
		Instrument.plate(self, Rect2(x0 - 9, y0 - 15 - 18 * HudStyle.text, w + 18, 33 + 18 * HudStyle.text))
		draw_string(font, Vector2(x0 + 1.0, y0 - 7), b.cfg.title, HORIZONTAL_ALIGNMENT_LEFT, -1, HudStyle.px(18), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(x0, y0 - 8), b.cfg.title, HORIZONTAL_ALIGNMENT_LEFT, -1, HudStyle.px(18), gold)
		var f: float = b.health_fraction()
		draw_rect(Rect2(x0 - 2.0, y0 - 2.0, w + 4.0, 14.0), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(x0, y0, w * shown, 10.0), Color(0.85, 0.25, 0.2, 0.75))
		var col: Color = Color(1.0, 0.42, 0.18) if b.enraged else gold
		draw_rect(Rect2(x0, y0, w * f, 10.0), col)
		# Notches every tenth, and the rage mark.
		for k: int in range(1, 10):
			draw_line(Vector2(x0 + w * k / 10.0, y0), Vector2(x0 + w * k / 10.0, y0 + 10.0), Color(0, 0, 0, 0.35), 1.0)
		var rx: float = x0 + w * b.cfg.rage_at
		draw_line(Vector2(rx, y0 - 3.0), Vector2(rx, y0 + 13.0), Color(1.0, 0.5, 0.3, 0.9), 2.0)
		draw_rect(Rect2(x0 - 2.0, y0 - 2.0, w + 4.0, 14.0), Color(1, 1, 1, 0.3), false, 1.0)
		var tag: String = ""
		if b.is_down():
			tag = "ON HIS KNEES"
		elif b.phase == BossBrain.Phase.STAGGER:
			tag = "STAGGERED"
		else:
			tag = b.status_text()
		if tag != "":
			var a: float = 0.90 + 0.10 * sin(t * 6.0)
			var span: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_rect(Rect2(x0 + w - span - 12, y0 + 14, span + 14, 21), Color(0, 0, 0, 0.7))
			draw_string(font, Vector2(x0, y0 + 30.0), tag, HORIZONTAL_ALIGNMENT_RIGHT, w - 5, 14, Color(1.0, 0.65, 0.42, a))
		var ex: BossExecution = b.execution
		if ex and ex.prompt and not ex.running:
			# The prompt, under the crosshair.
			var cy: float = vp.y * 0.62
			var label: String = "EXECUTE"
			var tw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			var bw: float = Instrument.key_width("RB", 28.0)
			var total: float = bw + 12.0 + tw
			var cx: float = (vp.x - total) * 0.5
			var pulse: float = 0.75 + 0.25 * sin(t * 8.0)
			Instrument.plate(self, Rect2(cx - 5, cy - 25, total + 17, 38))
			Instrument.key(self, Rect2(cx, cy - 20, bw, 28), "RB", Color(gold, pulse), 18)
			draw_string(font, Vector2(cx + bw + 13.0, cy + 3.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0, 0, 0, 0.7))
			draw_string(font, Vector2(cx + bw + 12.0, cy + 2.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, pulse))


var _boss_bar: BossBar


## Marks the last hostiles of a wave: a chevron and the distance over each
## one on screen, an arrow on the screen edge pointing at each one off it.
class HostileMarker:
	extends Control
	const MARGIN: float = 70.0
	const TEXT: Color = Color(1.0, 0.94, 0.9)
	var cam: Camera3D
	var targets: Array[Node3D] = []
	var font: Font
	var FONT: int = 22
	var t: float = 0.0

	## Where the marker for `e` goes: [screen point, on screen, edge direction].
	func place(e: Node3D, vp: Vector2) -> Array:
		var head := (e as HunterKiller).head_position() if e is HunterKiller else (e as Enemy).body.head_position()
		var at := SmoothMotion.drawn_point(e, head) + Vector3.UP * 0.45
		var local: Vector3 = cam.global_transform.affine_inverse() * at
		var sp: Vector2 = cam.unproject_position(at)
		var pad := Settings.hud_insets
		var origin := Vector2(MARGIN + pad.x, MARGIN + pad.y)
		var inner := Rect2(origin, vp - origin - Vector2(MARGIN + pad.z, MARGIN + pad.w))
		if local.z < -0.1 and inner.has_point(sp):
			return [sp, true, Vector2.ZERO]
		var dir: Vector2 = Vector2(local.x, -local.y)
		if local.z > -0.1:
			# Behind him: the arrow goes to the bottom edge, on his side.
			dir = Vector2(local.x, maxf(-local.y, 0.0) + local.z * 0.8)
		if dir.length_squared() < 0.0001:
			dir = Vector2(0.0, 1.0)
		dir = dir.normalized()
		var half := Vector2(pad.z if dir.x > 0 else pad.x, pad.w if dir.y > 0 else pad.y)
		half = vp * 0.5 - half - Vector2(MARGIN, MARGIN)
		var kx: float = half.x / absf(dir.x) if absf(dir.x) > 0.0001 else INF
		var ky: float = half.y / absf(dir.y) if absf(dir.y) > 0.0001 else INF
		return [vp * 0.5 + dir * minf(kx, ky), false, dir]

	func _draw() -> void:
		if cam == null:
			return
		FONT = HudStyle.px(FONT_PX)
		var vp: Vector2 = get_viewport_rect().size
		var pulse: float = 0.85 + 0.15 * sin(t * 6.0)
		var col: Color = Color(HudStyle.enemy, pulse)
		var shade: Color = Color(0, 0, 0, 0.75)
		for e: Node3D in targets:
			if not is_instance_valid(e) or not e.is_in_group(&"enemies"):
				continue
			var where: Array = place(e, vp)
			var pos: Vector2 = where[0]
			var dist: String = "%d m" % roundi(cam.global_position.distance_to(e.global_position))
			var tw: float = font.get_string_size(dist, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x
			var on_screen: bool = where[1]
			if on_screen:
				# A chevron over his head, bobbing, with the distance above it.
				var s: float = 14.0
				var tip: Vector2 = pos + Vector2(0.0, sin(t * 4.0) * 2.5)
				var pts: PackedVector2Array = PackedVector2Array([tip + Vector2(-s, -s * 1.5), tip + Vector2(0.0, -s * 0.9), tip + Vector2(s, -s * 1.5), tip])
				_shape(pts, col, shade)
				_label(dist, tip + Vector2(-tw * 0.5, -s * 1.5 - 10.0), col, shade)
			else:
				# An arrow on the screen edge pointing at him, the distance inside it.
				var dir: Vector2 = where[2]
				var perp: Vector2 = Vector2(-dir.y, dir.x)
				var tip2: Vector2 = pos + dir * 26.0
				var arrow: PackedVector2Array = PackedVector2Array([tip2, pos - dir * 12.0 + perp * 22.0, pos - dir * 3.0, pos - dir * 12.0 - perp * 22.0])
				_shape(arrow, col, shade)
				var label_at: Vector2 = pos - dir * 44.0 + Vector2(-tw * 0.5, FONT * 0.35)
				_label(dist, label_at, col, shade)

	const FONT_PX: int = 22

	func _shape(pts: PackedVector2Array, col: Color, shade: Color) -> void:
		var ring: PackedVector2Array = pts.duplicate()
		ring.append(pts[0])
		draw_polyline(ring, shade, 6.0, true)
		draw_colored_polygon(pts, col)
		draw_polyline(ring, Color(TEXT, col.a), 1.4, true)

	func _label(text: String, at: Vector2, col: Color, shade: Color) -> void:
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, 6, shade)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, Color(TEXT, col.a))


var _marker: HostileMarker


## The Clinch's readout under the crosshair (docs/design.md §5.7c), Halo-style:
## white CLINCH when RB would grab, amber CATCH on a man (or a dog) in the air
## in reach, red BRACED with a bar of his Brace against your Grip that
## shrinks as you hurt him, WRENCH on the boss's charging arm. While a man is
## held: a ring of the hold left and the throw your aim picks (THROW, TOSS,
## SPIKE, METEOR), filling toward OVERCHARGE while RB is held, and under it
## the other moves: A LAUNCH, X GRENADE (with an M32 and a round), R3 KNIFE;
## NO SIDEARM when there's none to come up over his shoulder.
class ClinchPrompt:
	extends Control
	const WHITE: Color = Color(0.96, 0.97, 1.0)
	const AMBER: Color = Color(1.0, 0.74, 0.28)
	const RED: Color = Color(1.0, 0.3, 0.24)
	const FONT: int = 18
	var player: Player
	var font: Font
	var t: float = 0.0
	var _key: String = ""

	func step(delta: float) -> void:
		t += delta
		var c: PlayerClinch = player.clinch if player else null
		var s: PlayerSnatch = player.snatch if player else null
		var m: PlayerMeleeWeapon = player.melee_weapon if player else null
		var key: String = ""
		var animate: bool = false
		if c and (c.phase == PlayerClinch.Phase.STRUGGLE or player.seized_by):
			key = "saw"
			animate = true
		elif m and m.is_embedded():
			key = "embed%d%s" % [int(m.embed_remaining_fraction() * 40.0), m.data.wrench_prompt if m.data else ""]
			animate = true
		elif m and m.is_charging_power():
			key = "pow%d" % int(m.power_charge * 30.0)
			animate = true
		elif m and m.is_throw_cocking():
			key = "throw%d" % int(m.throw_cock * 20.0)
			animate = true
		elif s and s.has_target():
			var sw: SnatchableWeapon = s.prompt_weapon
			key = "snatch%s%d" % [sw.display_name, int(sw.pinned)]
			animate = true
		elif BreachDoors.at_hand and not (c and c.is_holding()):
			key = "door%d" % BreachDoors.behind_it
			animate = BreachDoors.behind_it > 0
		elif c:
			if c.is_holding():
				key = "hold%d%s%d%d%d%d" % [int(c.hold_fraction() * 40.0), c.throw_label(), int(c.overcharge_fraction() * 10.0),
						int(c.grenade_ready()), int(c.launch_ready()), int(_no_sidearm())]
			elif c.prompt != &"":
				key = "%s%d" % [c.prompt, int(c.prompt_brace * 50.0)]
				animate = c.prompt in [&"braced", &"catch", &"wrench", &"execute"]
		visible = key != ""
		if key != _key or (visible and animate):
			_key = key
			queue_redraw()

	## The Ravager has you by the throat: the RK-8 is the way out. Without it
	## you break its grip, or you're thrown.
	func _in_its_hand(beast: Ravager, centre: Vector2, y: float) -> void:
		var way := beast.brain.escape()
		var start := Vector2(centre.x - 118, y + 20)
		var beat := AMBER.lerp(WHITE, 0.4 + 0.4 * sin(t * 18.0))
		if LastResort.key_ready(player):
			_pill("LB", "RK-8  /  TAKE IT", y - 46.0, AMBER)
		_pill("RT", "TAP FAST  /  BREAK ITS GRIP", y, beat)
		draw_rect(Rect2(start - Vector2(3, 3), Vector2(242, 22)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(start, Vector2(236, 8)), Color(WHITE, 0.24))
		draw_rect(Rect2(start, Vector2(236 * clampf(way.x, 0.0, 1.0), 8)), WHITE)
		draw_rect(Rect2(start + Vector2(0, 12), Vector2(236 * way.y, 4)), RED)

	func _draw() -> void:
		var vp: Vector2 = get_viewport_rect().size
		var centre: Vector2 = vp * 0.5
		var y: float = vp.y * 0.5 + 58.0
		var shade: Color = Color(0, 0, 0, 0.7)
		var struggle := player.clinch if player else null
		if struggle and struggle.phase == PlayerClinch.Phase.STRUGGLE and is_instance_valid(struggle.hunter):
			var tuning := struggle.hunter.config
			var left := clampf(1.0 - struggle.struggle_time / tuning.struggle_seconds, 0.0, 1.0)
			var ty := vp.y * 0.81
			var start := Vector2(centre.x - 118, ty + 20)
			_pill("RT", "TAP FAST  /  PUSH AWAY", ty, AMBER.lerp(WHITE, 0.4 + 0.4 * sin(t * 18.0)))
			draw_rect(Rect2(start - Vector2(3, 3), Vector2(242, 22)), shade)
			var stride := 236.0 / tuning.trigger_presses
			for i: int in tuning.trigger_presses:
				var col := WHITE if i < struggle.struggle_taps else Color(WHITE, 0.24)
				draw_rect(Rect2(start + Vector2(i * stride, 0), Vector2(stride - 2, 8)), col)
			draw_rect(Rect2(start + Vector2(0, 12), Vector2(236 * left, 4)), RED)
			return
		var beast := player.seized_by as Ravager if player else null
		if beast:
			_in_its_hand(beast, centre, vp.y * 0.81)
			return
		var m: PlayerMeleeWeapon = player.melee_weapon if player else null
		if m and m.is_embedded():
			var left_m: float = m.embed_remaining_fraction()
			var r_m: float = 36.0
			var pulse_m: float = 0.75 + 0.25 * sin(t * 14.0)
			var col_m: Color = RED.lerp(AMBER, 0.35 * pulse_m)
			draw_arc(centre, r_m, -PI * 0.5, -PI * 0.5 + TAU * left_m, 48, Color(shade, 0.5), 7.0, true)
			draw_arc(centre, r_m, -PI * 0.5, -PI * 0.5 + TAU * left_m, 48, Color(col_m, 0.95), 3.6, true)
			var prompt_word: String = m.data.wrench_prompt if m.data else "WRENCH"
			_pill("LT", prompt_word, y, Color(col_m, 0.8 + 0.2 * pulse_m))
			return
		if m and m.is_charging_power():
			var ch: float = m.power_charge
			var r_p: float = 28.0
			var col_p: Color = WHITE.lerp(AMBER, ch)
			draw_arc(centre, r_p, -PI * 0.5, -PI * 0.5 + TAU * ch, 36, Color(shade, 0.45), 5.0, true)
			draw_arc(centre, r_p, -PI * 0.5, -PI * 0.5 + TAU * ch, 36, Color(col_p, 0.92), 2.8, true)
			_pill("", "POWER" if ch < 0.95 else "POWER READY", y, col_p)
			return
		if m and m.is_throw_cocking():
			var ck: float = m.throw_cock
			var r_t: float = lerpf(32.0, 14.0, ck)
			draw_arc(centre, r_t, 0.0, TAU, 36, Color(shade, 0.45), 4.0, true)
			draw_arc(centre, r_t, 0.0, TAU, 36, Color(AMBER, 0.9), 2.0, true)
			_pill("RT", "THROW", y, AMBER)
			return
		var s: PlayerSnatch = player.snatch if player else null
		if s and s.has_target():
			var sw: SnatchableWeapon = s.prompt_weapon
			var verb: String = "PULL" if sw.pinned else "SNATCH"
			var pulse_s: float = 0.78 + 0.22 * sin(t * 12.0)
			var col_s: Color = Color(1.0, 0.56, 0.22) if sw.is_melee else AMBER
			_pill("RB", "%s %s" % [verb, sw.display_name], y, Color(col_s, pulse_s))
			return
		var c: PlayerClinch = player.clinch if player else null
		if BreachDoors.at_hand and not (c and c.is_holding()):
			# White: a door. Amber: somebody is standing behind it.
			if BreachDoors.behind_it > 0:
				_pill("R3", "BREACH", y, Color(AMBER, 0.78 + 0.22 * sin(t * 11.0)))
			else:
				_pill("R3", "KICK", y, Color(WHITE, 0.72))
			return
		if c == null:
			return
		if c.is_holding():
			# The hold left: a ring around the crosshair, emptying.
			var left: float = 1.0 - c.hold_fraction()
			var r: float = 34.0
			draw_arc(centre, r, -PI * 0.5, -PI * 0.5 + TAU * left, 48, Color(shade, 0.45), 6.0, true)
			draw_arc(centre, r, -PI * 0.5, -PI * 0.5 + TAU * left, 48, Color(WHITE, 0.85), 3.0, true)
			# Amber: there's something there to throw him into.
			var label: String = c.throw_label()
			var over: float = c.overcharge_fraction()
			var col: Color = AMBER if c.throw_counts() else WHITE.lerp(AMBER, over)
			if over > 0.0:
				label = "OVERCHARGE" if over >= 1.0 else label
				draw_arc(centre, r + 7.0, -PI * 0.5, -PI * 0.5 + TAU * over, 48, Color(AMBER, 0.9), 3.0, true)
			_pill("RB", label, y, col)
			if c.phase == PlayerClinch.Phase.HOLD:
				var row: Array[PackedStringArray] = []
				if c.launch_ready():
					row.append(PackedStringArray(["A", "LAUNCH"]))
				if c.grenade_ready():
					row.append(PackedStringArray(["X", "GRENADE"]))
				if c.grip_mode != PlayerClinch.Grip.DOG:
					row.append(PackedStringArray(["R3", "KNIFE"]))
				_row(row, y + 30.0 * HudStyle.text, Color(WHITE, 0.8))
			if _no_sidearm():
				_pill("", "NO SIDEARM", y - 116.0, Color(RED, 0.85))
			return
		match c.prompt:
			&"execute":
				_pill("RB", "EXECUTE", y, RED.lerp(AMBER, 0.25 + 0.25 * sin(t * 9.0)))
				_row([PackedStringArray(["LT+RB", "SHIELD"])], y + 30.0 * HudStyle.text, Color(WHITE, 0.7))
			&"saw":
				_pill("RB", "CLINCH  /  SAW RISK", y, RED)
			&"clinch":
				_pill("RB", "CLINCH", y, WHITE)
			&"catch":
				_pill("RB", "CATCH", y, Color(AMBER, 0.75 + 0.25 * sin(t * 10.0)))
			&"wrench":
				_pill("RB", "WRENCH", y, Color(AMBER, 0.75 + 0.25 * sin(t * 8.0)))
			&"braced":
				_pill("RB", "BRACED", y, RED)
				# His Brace against your Grip: the bar shrinks as you hurt him; the tick is your Grip.
				var w: float = 120.0
				var x0: float = centre.x - w * 0.5
				var by: float = y + 14.0
				var scale_max: float = 2.0
				var brace: float = minf(c.prompt_brace, scale_max)
				var grip: float = minf(c.grip(), scale_max)
				draw_rect(Rect2(x0 - 1.0, by - 1.0, w + 2.0, 7.0), shade)
				draw_rect(Rect2(x0, by, w * brace / scale_max, 5.0), Color(RED, 0.9))
				var gx: float = x0 + w * grip / scale_max
				draw_line(Vector2(gx, by - 4.0), Vector2(gx, by + 9.0), WHITE, 2.0)

	## Holding a man with no sidearm to come up (the gun went away).
	func _no_sidearm() -> bool:
		var c: PlayerClinch = player.clinch if player else null
		var w: PlayerWeapon = player.weapon() if player else null
		return c != null and w != null and c.is_holding() and c.grip_mode != PlayerClinch.Grip.DOG \
				and w.stowed and w.stowed_by == null and w.sidearm_slot() < 0

	## Smaller chips side by side, centred on `y`.
	func _row(items: Array[PackedStringArray], y: float, col: Color) -> void:
		if items.is_empty():
			return
		var vp: Vector2 = get_viewport_rect().size
		var size: int = HudStyle.px(14)
		var cap: float = 19.0 * HudStyle.text
		var gap: float = 18.0
		var widths: Array[float] = []
		var total: float = 0.0
		for it: PackedStringArray in items:
			var bw: float = Instrument.key_width(it[0], cap)
			var wdt: float = bw + 6.0 + font.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			widths.append(wdt)
			total += wdt
		total += gap * float(items.size() - 1)
		var x: float = (vp.x - total) * 0.5
		for i: int in items.size():
			var it: PackedStringArray = items[i]
			var bw: float = Instrument.key_width(it[0], cap)
			Instrument.key(self, Rect2(x, y - 4.5 - cap * 0.5, bw, cap), it[0], col, size)
			draw_string_outline(font, Vector2(x + bw + 6.0, y + 0.5), it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.75))
			draw_string(font, Vector2(x + bw + 6.0, y + 0.5), it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
			x += widths[i] + gap

	## A button chip and its word, centred on `y`.
	func _pill(button: String, word: String, y: float, col: Color) -> void:
		var vp: Vector2 = get_viewport_rect().size
		var px: int = HudStyle.px(FONT)
		var cap: float = 22.0 * HudStyle.text
		var tw: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var bw: float = Instrument.key_width(button, cap) if button != "" else 0.0
		var pad: float = 8.0 if button != "" else 0.0
		var total: float = bw + pad + tw
		var x: float = (vp.x - total) * 0.5
		Instrument.plate(self, Rect2(x - 5, y - 5 - cap * 0.68, total + 17, cap * 1.36))
		if button != "":
			Instrument.key(self, Rect2(x, y - 5 - cap * 0.5, bw, cap), button, col, HudStyle.px(16))
		draw_string_outline(font, Vector2(x + bw + pad, y - 5 + px * 0.34), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.75))
		draw_string(font, Vector2(x + bw + pad, y - 5 + px * 0.34), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


var _clinch: ClinchPrompt
var _hunt: HuntConfig = preload("res://data/enemies/hunt.tres")
var _left: int = 0
var _scan: float = 0.0


func _ready() -> void:
	add_to_group(&"operative_hud")
	layer = 5
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_vignette = Vignette.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_vignette)
	_radio = RadioHud.new()
	_root.add_child(_radio)
	_health = HealthBar.new()
	_health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health.size = Vector2(HealthBar.W, HealthBar.H)
	_root.add_child(_health)
	_telemetry = BodyTelemetryBar.new()
	_telemetry.font = Instrument.FACE
	_telemetry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_telemetry.size = Vector2(BodyTelemetryBar.W + 220.0, BodyTelemetryBar.BAR_H * 2.0 + BodyTelemetryBar.GAP + 4.0)
	_root.add_child(_telemetry)
	_callouts = VBoxContainer.new()
	_callouts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_callouts.alignment = BoxContainer.ALIGNMENT_END
	_callouts.add_theme_constant_override("separation", 2)
	_root.add_child(_callouts)
	_build_subtitles()
	_banner = Banner.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_banner)
	_down = _label(40)
	_down.text = "DOWN"
	_down.visible = false
	_boss_bar = BossBar.new()
	_boss_bar.font = Instrument.FACE
	_boss_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.visible = false
	_root.add_child(_boss_bar)
	_marker = HostileMarker.new()
	_marker.font = Instrument.FACE
	_marker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_marker)
	_clinch = ClinchPrompt.new()
	_clinch.font = Instrument.FACE
	_clinch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clinch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clinch.visible = false
	_root.add_child(_clinch)
	EventBus.callout.connect(_on_callout)
	EventBus.player_damaged.connect(_on_damaged)
	EventBus.player_died.connect(func() -> void: _down.visible = true)
	EventBus.wave_changed.connect(_on_wave)
	EventBus.score_changed.connect(_on_score)
	Settings.prompts_changed.connect(_clinch.queue_redraw)
	# The options show their effect behind the pause menu, where nothing ticks.
	for c: Control in [_health, _telemetry, _banner] as Array[Control]:
		c.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	Settings.changed.connect(_restyle)
	_restyle()
	Settings.hud_insets_changed.connect(_layout)


func telemetry() -> BodyTelemetryBar:
	return _telemetry


## A heal (not the slow regen): the bar glows over what came back.
func _on_healed(amount: float) -> void:
	_health.healed(player.health_fraction() - amount / maxf(player.max_health(), 1.0))


func _label(size: int) -> Label:
	var l: Label = Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l


func _process(delta: float) -> void:
	_boss_bar.step(delta)
	if player:
		_clinch.player = player
		_clinch.step(delta)
	var vp: Vector2 = _root.get_viewport_rect().size
	var pad: Vector4 = Settings.hud_insets
	var picking := player != null and player.weapon() != null and player.weapon().wheel_open
	if vp != _last_vp or _boss_bar.visible != _last_boss_vis or pad != _last_insets or picking != _last_picking:
		_last_picking = picking
		_last_insets = pad
		_last_vp = vp
		_last_boss_vis = _boss_bar.visible
		_layout()
	if player:
		if not player.healed.is_connected(_on_healed):
			player.healed.connect(_on_healed)
		_health.fraction = player.health_fraction()
		_health.overshield_fraction = clampf(player.overshield / maxf(player.max_health(), 1.0), 0.0, 1.0)
		_health.heal_glow = maxf(_health.heal_glow - delta * 0.9, 0.0)
		# The damage trail falls slowly; a heal fills it at once.
		_health.shown = move_toward(_health.shown, _health.fraction, delta * 0.4) if _health.shown > _health.fraction else _health.fraction
		_telemetry.update_from_body(player.body, delta)
		_vignette.hurt = clampf(1.0 - player.health_fraction() * 1.4, 0.0, 1.0)
		_vignette.suppression = player.suppression
		_vignette.burn = player.burn_intensity()
		if _vignette.burn > 0.01:
			_vignette._burn_clock += delta
		if not player.dead and _down.visible:
			_down.visible = false
	_health.redraw_if_changed()
	_telemetry.redraw_if_changed()
	_update_arcs(delta)
	_update_marker(delta)
	# Keep the selection wheel clear of secondary combat information.
	_banner.visible = not picking and not _banner.heading.is_empty()
	_clinch.visible = _clinch.visible and not picking
	for l: Subtitle in _subtitles:
		if l.visible:
			l.age += delta
			l.modulate.a = clampf((l.hold - l.age) / 0.5, 0.0, 1.0)
			l.visible = l.age <= l.hold


## After a change in the options.
func _restyle() -> void:
	var plate: StyleBox = HudStyle.subtitle_box()
	for l: Subtitle in _subtitles:
		l.restyle(plate)
	_layout()
	for l: Subtitle in _subtitles:
		if l.visible:
			l.say(l.text, _callouts.size.x)


func _layout() -> void:
	var vp: Vector2 = _root.get_viewport_rect().size
	var pad: Vector4 = Settings.hud_insets
	var s: float = HudStyle.text
	for c: Control in [_health, _telemetry, _banner] as Array[Control]:
		c.scale = Vector2(s, s)
	_health.position = Vector2(24.0 + 34.0 * s + pad.x, vp.y - 20.0 - 41.0 * s - pad.w)
	_telemetry.position = Vector2(24.0 + 12.0 * s + pad.x, vp.y - 20.0 - 16.0 * s - pad.w)
	# Keep dialogue readable beside an open wheel without covering the
	# highlighted gun or the release prompt in its centre.
	_radio.fit_width(WeaponWheelView.side_width(vp, pad.x) if _last_picking else vp.x - pad.x - pad.z - 490.0)
	var wide: float = 640.0 if HudStyle.subtitle_px <= 18 else 760.0
	_callouts.position = Vector2((vp.x - wide) * 0.5, pad.y if _last_picking else vp.y - 170.0 - pad.w)
	_callouts.size = Vector2(wide, 40.0 if _last_picking else 120.0)
	_callouts.alignment = BoxContainer.ALIGNMENT_BEGIN if _last_picking else BoxContainer.ALIGNMENT_END
	_make_room(_rows())
	# Under the boss's bar while he's up.
	_banner.position = Vector2(vp.x * 0.5, pad.y + (47 + 18 * s if _boss_bar.visible else 20.0))
	_down.position = Vector2(0, vp.y * 0.42)
	_down.size = Vector2(vp.x, 50)
	_marker.queue_redraw()


func _update_arcs(delta: float) -> void:
	if _hits.is_empty():
		if not _vignette.arcs.is_empty():
			_vignette.arcs.clear()
		_vignette.redraw_if_changed()
		return
	var cam: Camera3D = player.camera() if player else null
	var arcs: Array[Vector2] = []
	var still: Array[Indicator] = []
	for ind: Indicator in _hits:
		ind.age += delta
		if ind.age > INDICATOR_TIME:
			continue
		still.append(ind)
		if cam:
			var local: Vector3 = cam.global_basis.inverse() * ind.dir
			var ang: float = atan2(local.x, -local.z)
			arcs.append(Vector2(ang, (1.0 - ind.age / INDICATOR_TIME) * clampf(ind.strength, 0.4, 1.0)))
	_hits = still
	_vignette.arcs = arcs
	_vignette.redraw_if_changed()


## The last few of a wave: who to mark.
func _update_marker(delta: float) -> void:
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.25
		_marker.targets = marked_hostiles()
	_marker.cam = player.camera() if player else null
	_marker.visible = not _marker.targets.is_empty() and _marker.cam != null and not (player and player.dead)
	if _marker.visible:
		_marker.t += delta
		_marker.queue_redraw()


## The men still fighting, once a wave is down to `mark_when_left` or fewer.
func marked_hostiles() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if _left <= 0 or _left > _hunt.mark_when_left:
		return out
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n is HunterKiller:
			out.append(n as HunterKiller)
			continue
		var e: Enemy = n as Enemy
		if e and e.alive and not e.passive and not e.out_of_fight():
			if e.boss is StrawSandal and (e.boss as StrawSandal).cloaked:
				continue
			out.append(e)
	return out


func marker() -> HostileMarker:
	return _marker


func _on_damaged(amount: float, from_dir: Vector3) -> void:
	var ind: Indicator = Indicator.new()
	ind.dir = from_dir.normalized()
	ind.strength = amount / 20.0
	_hits.append(ind)
	if _hits.size() > 6:
		_hits.pop_front()


## A subtitle stays as long as the line is being said. Translated ones are in italics.
func _on_callout(speaker: String, text: String, _at: Vector3, seconds: float, cantonese: bool) -> void:
	_make_room(_rows() - 1)
	var l: Subtitle
	for other: Subtitle in _subtitles:
		if not other.visible and other.slanted == cantonese:
			l = other
			break
	l.say("%s:  %s" % [speaker, text], _callouts.size.x)
	l.age = 0.0
	l.hold = maxf(CALLOUT_TIME, seconds + 0.5)
	l.modulate.a = 1.0
	l.visible = true
	_callouts.move_child(l, -1)


## How many fit. Over an open wheel, large ones would cover its top.
func _rows() -> int:
	return 1 if _last_picking and HudStyle.subtitle_px > HudStyle.SUBTITLE_PX[0] else MAX_CALLOUTS


## Hides the oldest until `most` are left.
func _make_room(most: int) -> void:
	var over: int = callout_count() - most
	for old: Node in _callouts.get_children():
		if over <= 0:
			return
		if (old as Subtitle).visible:
			(old as Subtitle).visible = false
			over -= 1


## A row of the subtitles. Three upright and three slanted are made once and
## used over: building one in the frame of a hit cost as much as the hit's
## blood, and a new slanted font each time drew its letters afresh.
class Subtitle:
	extends Label
	var age: float = 0.0
	var hold: float = 0.0
	var slanted: bool = false

	func _init(font: Font) -> void:
		slanted = font != null
		if font:
			add_theme_font_override("font", font)
		horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_color_override("font_color", RunUi.C_GOLD)
		add_theme_color_override("font_outline_color", Color.BLACK)
		visible = false

	## One line on a plate as wide as itself, or several across `width`.
	func say(line: String, width: float) -> void:
		autowrap_mode = TextServer.AUTOWRAP_OFF
		custom_minimum_size.x = 0.0
		text = line
		if get_minimum_size().x > width:
			custom_minimum_size.x = width
			autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	## The size and the plate picked in the options.
	func restyle(plate: StyleBox) -> void:
		add_theme_font_size_override("font_size", HudStyle.subtitle_px)
		add_theme_stylebox_override("normal", plate)
		add_theme_constant_override("outline_size", 4 if HudStyle.subtitle_back == 0 else 0)


var _subtitles: Array[Subtitle] = []


func _build_subtitles() -> void:
	var italic: Font = RunUi.italic(ThemeDB.fallback_font)
	for i: int in MAX_CALLOUTS * 2:
		var l: Subtitle = Subtitle.new(italic if i >= MAX_CALLOUTS else null)
		_subtitles.append(l)
		_callouts.add_child(l)


func callout_count() -> int:
	var n: int = 0
	for l: Subtitle in _subtitles:
		n += int(l.visible)
	return n


## Rolling spawns: a quiet counter instead of the wave banner.
func _on_score(kills: int, hostiles: int) -> void:
	_left = 0
	_banner.display("KILLS   %d" % kills, "HOSTILES   %d" % hostiles, Instrument.AMBER)


func _on_wave(wave: int, left: int) -> void:
	_left = left if wave > 0 else 0
	var title := "WAVE   %02d" % wave
	if wave <= 0:
		_banner.display("", "", Instrument.AMBER)
	elif left < 0:
		_banner.display(title, "INCOMING", Instrument.AMBER, true)
	elif left == 0:
		_banner.display(title, "CLEARED", Instrument.SEA, true)
	elif left <= _hunt.mark_when_left:
		_banner.display(title, "LAST HOSTILE" if left == 1 else "LAST %d" % left, Instrument.ALERT)
	else:
		_banner.display(title, "%d LEFT" % left, Instrument.AMBER)
