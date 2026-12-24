class_name BowView
extends RefCounted
## What the Ironstave looks like in the hands (docs/design.md §4.19). The model
## is a riser with a limb on a drum at each end and a hinged tip on each limb;
## this turns them, runs the string between the tips, puts the arrow on it and
## moves the hand that draws it. Rigs unload and come back (PlayerWeapon keeps
## three), so the parts are looked up again whenever they've gone.

const Z: Vector3 = Vector3(0, 0, 1)

var string_shown: float = 0.0
## A scene draws it (docs/design.md §5.10): how far, or -1 for the trigger's
## own; and whether it has put an arrow on the string.
var posed: float = -1.0
var posed_arrow: bool = false

var _limbs: Array[Node3D] = [null, null]
var _limb_rest: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _tips: Array[Node3D] = [null, null]
var _tip_rest: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _arm: Node3D
var _arm_rest: Transform3D
var _glows: Array[GeometryInstance3D] = []
var _glow_mat: StandardMaterial3D
var _sight: ShaderMaterial
var _lens: MeshInstance3D
var _string: Array[MeshInstance3D] = [null, null]
var _nocked: MeshInstance3D
var _rig: ViewmodelRig
var _hum: float = 0.0
var _hum_amp: float = 0.0
var _clock: float = 0.0
var _light: float = 0.0
var _call: float = 0.0
var _follow: float = 0.0
var _swap: float = 1.0
var _shown_head: ArrowData


func reset() -> void:
	posed = -1.0
	_hum = 0.0
	_light = 0.0
	_call = 0.0
	_swap = 1.0


func loosed(power: float) -> void:
	_hum = 1.0
	_hum_amp = lerpf(0.012, 0.03, power)
	_light = 1.6
	_follow = power


func calling() -> void:
	_call = 1.0


func head_swapped() -> void:
	_swap = 0.0


func _find(rig: ViewmodelRig, b: BowData) -> bool:
	if _rig == rig and is_instance_valid(_limbs[0]) and is_instance_valid(_nocked):
		return true
	_rig = rig
	_limbs[0] = rig.find_child("limb_top", true, false) as Node3D
	_limbs[1] = rig.find_child("limb_bottom", true, false) as Node3D
	_tips[0] = rig.find_child("tip_top", true, false) as Node3D
	_tips[1] = rig.find_child("tip_bottom", true, false) as Node3D
	if _limbs[0] == null or _limbs[1] == null or _tips[0] == null or _tips[1] == null:
		return false
	for i: int in 2:
		_limb_rest[i] = _limbs[i].transform
		_tip_rest[i] = _tips[i].transform
	_arm = rig.find_child("fp_arms_ironstave", true, false) as Node3D
	if _arm and not _arm is MeshInstance3D:
		for n: Node in _arm.find_children("*", "MeshInstance3D", true, false):
			if n.name != &"support_arm":
				_arm = n as Node3D
				break
	if _arm:
		_arm_rest = _arm.transform
	for n: Node in _limbs[0].get_parent().find_children("*", "MeshInstance3D", true, false):
		ArrowFlight.dull((n as MeshInstance3D).mesh, 0.28)
	# Replace the fixed ladder on the imported model with calibrated pins.
	_lens = rig.find_child("lens", true, false) as MeshInstance3D
	if _lens:
		rig.set_reticle_visible(false)
		_sight = ShaderMaterial.new()
		_sight.shader = preload("res://src/weapons/bow/bow_sight.gdshader")
		_lens.material_overlay = _sight
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(0.02, 0.02, 0.02)
	_glow_mat.emission_enabled = true
	_glows.clear()
	for n: String in ["glow", "glow_top", "glow_bottom"]:
		var g: GeometryInstance3D = rig.find_child(n, true, false) as GeometryInstance3D
		if g:
			g.material_override = _glow_mat
			_glows.append(g)
	var cord: StandardMaterial3D = StandardMaterial3D.new()
	cord.albedo_color = Color(0.05, 0.055, 0.06)
	cord.metallic = 0.6
	cord.roughness = 0.35
	cord.emission_enabled = true
	cord.emission = Color(0.5, 0.56, 0.6)
	cord.emission_energy_multiplier = 0.06
	# On the model itself: the body's copy of it (third person) gets them too.
	var model: Node = _limbs[0].get_parent()
	for i: int in 2:
		if is_instance_valid(_string[i]):
			_string[i].queue_free()
		var c: CylinderMesh = CylinderMesh.new()
		c.top_radius = b.string_radius
		c.bottom_radius = b.string_radius
		c.height = 1.0
		c.radial_segments = 6
		c.rings = 0
		c.material = cord
		var m: MeshInstance3D = MeshInstance3D.new()
		m.name = "BowString%d" % i
		m.mesh = c
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(m)
		_string[i] = m
	if is_instance_valid(_nocked):
		_nocked.queue_free()
	_nocked = MeshInstance3D.new()
	_nocked.name = "NockedArrow"
	_nocked.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(_nocked)
	_shown_head = null
	FirstPersonDepth.cover(rig)
	return true


## 0..1 through a piece of the unfolding, with a little overshoot at the end.
static func _beat(open: float, from: float, to: float, over: float) -> float:
	var t: float = clampf((open - from) / (to - from), 0.0, 1.0)
	var u: float = t - 1.0
	return 1.0 + (over + 1.0) * u * u * u + over * u * u


func update(delta: float, c: BowControl, s: PlayerWeapon.Slot) -> void:
	var b: BowData = s.data.bow
	if not _find(s.rig, b):
		return
	_clock += delta
	_hum = maxf(0.0, _hum - delta * 3.4)
	_light = maxf(0.0, _light - delta * 5.0)
	_call = maxf(0.0, _call - delta / maxf(b.call_hand_time + 0.12, 0.05))
	_swap = minf(1.0, _swap + delta / 0.24)
	var open: float = 1.0 - c.fold if posed < 0.0 else 1.0
	var drawn: float = c.amount if posed < 0.0 else posed
	# Limbs swing round first, the tips flick out, then the string runs in.
	var limb: float = _beat(open, 0.06, 0.48, 1.6)
	var tip: float = _beat(open, 0.36, 0.68, 2.2)
	string_shown = clampf((open - 0.74) / 0.16, 0.0, 1.0)
	var buzz: float = _hum * _hum * _hum_amp * sin(_clock * 210.0)
	var nock_x: float = b.brace_x - b.draw_length * drawn + buzz
	var turn: float = b.limb_turn(nock_x) if open > 0.7 else 0.0
	for i: int in 2:
		var sign: float = 1.0 if i == 0 else -1.0
		var a: float = turn + deg_to_rad(b.limb_fold_deg) * (1.0 - limb)
		_limbs[i].transform = _limb_rest[i] * Transform3D(Basis(Z, a * sign), Vector3.ZERO)
		_tips[i].transform = _tip_rest[i] * Transform3D(Basis(Z, deg_to_rad(b.tip_fold_deg) * (1.0 - tip) * sign), Vector3.ZERO)
	# At the eye it's a blur the width of a thread, or it would hide the sight.
	_place_string(b, turn, nock_x, lerpf(1.0, 0.45, c.w.ads_visual()))
	_place_hand(b, c, s, nock_x)
	_light_up(b, c)
	_update_sight(b, c)


func _update_sight(b: BowData, c: BowControl) -> void:
	if not _lens:
		return
	if c.w.ads_visual() < 0.6 or posed >= 0.0:
		if _lens.material_overlay:
			_lens.material_overlay = null
		return
	if not _lens.material_overlay:
		_lens.material_overlay = _sight
	var aim: Vector3 = c.w._player.camera().global_basis.inverse() * c.w.aim_forward()
	_sight.set_shader_parameter(&"aim", Vector2(aim.x, aim.y) / -aim.z)
	var mid: Vector2 = c.pin_offset(b.pin_ranges.x)
	var last: Vector2 = c.pin_offset(b.pin_ranges.y)
	_sight.set_shader_parameter(&"middle", mid if mid.is_finite() else Vector2.ZERO)
	_sight.set_shader_parameter(&"bottom", last if last.is_finite() else Vector2.ZERO)
	_sight.set_shader_parameter(&"bead", ReticleStyle.color(c.w.enemy_amount))
	_sight.set_shader_parameter(&"strain", c.arrow().color)
	_sight.set_shader_parameter(&"draw", c.amount)
	_sight.set_shader_parameter(&"set_amount", 1.0 if c.is_set else 0.0)


## Where the string's end is with the limbs turned by `turn`.
static func tip_at(b: BowData, turn: float, top: bool) -> Vector3:
	var p: Vector3 = b.limb_hinge + Basis(Z, turn) * (b.string_tip - b.limb_hinge)
	return p if top else Vector3(p.x, -p.y, p.z)


func _place_string(b: BowData, turn: float, nock_x: float, thick: float) -> void:
	var nock: Vector3 = Vector3(nock_x, 0.0, 0.0)
	for i: int in 2:
		var from: Vector3 = tip_at(b, turn, i == 0)
		var to: Vector3 = from.lerp(nock, string_shown)
		var y: Vector3 = to - from
		var long: float = y.length()
		_string[i].visible = string_shown > 0.02 and long > 0.01
		if not _string[i].visible:
			continue
		y /= long
		var x: Vector3 = y.cross(Z).normalized()
		_string[i].transform = Transform3D(Basis(x * thick, y * long, x.cross(y) * thick), (from + to) * 0.5)


## The drawing hand: on the string while there's an arrow to draw, away over
## the shoulder for the next, up and open for the Call.
func _place_hand(b: BowData, c: BowControl, s: PlayerWeapon.Slot, nock_x: float) -> void:
	var m: GunMechanism = s.mechanism
	var wait: float = maxf(s.data.fire_interval / m.cycle_rate(), 0.05)
	var p: float = clampf(c.since_loose / wait, 0.0, 1.0)
	var off: Vector3 = Vector3(nock_x - b.brace_x, 0.0, 0.0)
	var rot: Vector3 = Vector3.ZERO
	var has_arrow: bool = m.loaded() > 0
	if p < 1.0 and not c.drawing:
		# Flung back by the string, down to the quiver, and up with another.
		var back: float = -b.draw_length * _follow
		if p < 0.16:
			off = Vector3(back - 0.07 * (p / 0.16), 0.012, 0.03 * p / 0.16)
			has_arrow = false
		elif p < 0.5:
			var t: float = smoothstep(0.16, 0.5, p)
			off = Vector3(back - 0.07, 0.012, 0.03).lerp(Vector3(-0.3, -0.34, 0.16), t)
			rot = Vector3(0, 0, -30) * t
			has_arrow = false
		else:
			var t2: float = smoothstep(0.5, 0.94, p)
			off = Vector3(-0.3, -0.34, 0.16).lerp(Vector3.ZERO, t2)
			rot = Vector3(0, 0, -30) * (1.0 - t2)
	if m.state == GunMechanism.State.RELOADING:
		var r: float = m.reload_progress()
		var away: float = smoothstep(0.0, 0.14, r) * (1.0 - smoothstep(0.84, 1.0, r))
		off = off.lerp(Vector3(-0.32, -0.4, 0.2), away)
		rot = rot.lerp(Vector3(0, 0, -34), away)
		has_arrow = has_arrow and r < 0.05 or r > 0.7
	if _swap < 1.0:
		var k: float = sin(_swap * PI)
		off += Vector3(-0.2, -0.26, 0.12) * k
		rot += Vector3(0, 0, -24) * k
	if _call > 0.0:
		# The palm goes up beside the bow.
		var e: float = smoothstep(0.0, 0.25, 1.0 - _call) * smoothstep(0.0, 0.35, _call)
		off = off.lerp(Vector3(-0.02, 0.1, 0.24), e)
		rot = rot.lerp(Vector3(46, -24, 34), e)
		has_arrow = has_arrow and e < 0.05
	if posed >= 0.0:
		off = Vector3(nock_x - b.brace_x, 0.0, 0.0)
		rot = Vector3.ZERO
		has_arrow = posed_arrow
	var folded: float = 1.0 - string_shown
	if folded > 0.0:
		off = off.lerp(Vector3(-0.3, -0.42, 0.16), folded)
		rot = rot.lerp(Vector3(0, 0, -28), folded)
	var nock: Vector3 = Vector3(b.brace_x, 0.0, 0.0)
	var move: Transform3D = Transform3D(Basis(), nock + off) * Transform3D(Basis.from_euler(rot * (PI / 180.0)), Vector3.ZERO) \
			* Transform3D(Basis(), -nock)
	if _arm:
		_arm.transform = move * _arm_rest
	var a: ArrowData = c.arrow()
	if a != _shown_head and (_swap > 0.5 or _shown_head == null):
		_shown_head = a
		_nocked.mesh = c.flight().mesh_of(a)
		FirstPersonDepth.cover(_nocked)
	_nocked.visible = has_arrow and folded < 0.6 and m.loaded() >= a.cost
	_nocked.transform = move * Transform3D(Basis(), nock)


## Strain lights in the drums and along the riser, in the colour of the head.
func _light_up(b: BowData, c: BowControl) -> void:
	if _glow_mat == null:
		return
	var col: Color = c.arrow().color
	var full: float = 1.0 if c.is_set else 0.0
	var e: float = 0.35 + 3.4 * c.amount * c.amount + 2.4 * full + 5.0 * _light + 4.0 * _call
	if c.fold > 0.02:
		e = lerpf(e, 1.8, sin(clampf(c.fold, 0.0, 1.0) * PI))
	_glow_mat.emission = col.lerp(Color(1, 1, 1), 0.25 * full)
	_glow_mat.emission_energy_multiplier = e
