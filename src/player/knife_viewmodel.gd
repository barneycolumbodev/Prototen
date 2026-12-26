class_name KnifeViewmodel
extends Node3D
## The first-person knife: the R3 stab (PlayerMelee) and the one into the
## neck of a man in the Clinch (PlayerClinch). The gun drops out of view, the
## operative's right fist comes up from the lower right with the KB-1 in
## reverse grip, drives it in, holds it there, tears it out and leaves, and
## the gun comes back (owner, 2026-12-26). The moves are KnifeStrike resources,
## keyed in camera space and interpolated with time-weighted cubic curves.
## The arm turns toward whoever is stabbed, and the part of the blade that is
## inside him isn't drawn (knife_blade.gdshader).
## A trail ribbon is swept along the edge from the same curve (sampled at
## past times, so it's smooth however fast the swing and the frame rate).

## The blade comes out of him (only after a hit).
signal pulled

const TRAIL_SAMPLES: int = 22
## Compress the whole rig toward the eye, preserving its projected size.
## A point-blank target should never swallow the blade during hitstop.
const VIEW_SCALE: float = 0.4
## Blood on the blade (owner 2026-11-14): every cut adds to it and it stays,
## creeping from the tip back toward the guard, fresh red over darker dried
## blood. Drawn as a second pass over the blade's own materials.
const BLOOD_SHADER: String = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
#include "res://src/player/first_person.gdshaderinc"
uniform float coat : hint_range(0.0, 1.0) = 0.0;
uniform float fresh : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tip = vec3(0.0);
uniform vec3 base = vec3(0.0, 0.0, 0.1);
varying vec3 v_local;
float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	Z_CLIP_SCALE = held_depth;
	v_local = VERTEX;
}
void fragment() {
	vec3 axis = tip - base;
	float along = clamp(dot(v_local - base, axis) / max(dot(axis, axis), 1e-6), 0.0, 1.0);
	float n = noise(v_local * 90.0) * 0.6 + noise(v_local * 260.0) * 0.4;
	// Tip first; streaks run back toward the guard as the coat builds.
	float reach = coat * 1.25 - (1.0 - along) * 0.9;
	float m = smoothstep(0.0, 0.12, reach + (n - 0.5) * 0.35);
	if (m < 0.01) {
		discard;
	}
	vec3 dried = vec3(0.16, 0.012, 0.01);
	vec3 wet = vec3(0.42, 0.015, 0.012);
	float w = clamp(fresh * 1.2 - n * 0.4, 0.0, 1.0);
	ALBEDO = mix(dried, wet, w);
	ROUGHNESS = mix(0.55, 0.12, w);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = m * mix(0.85, 0.97, w);
}
"""
const TRAIL_SHADER: String = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://src/player/first_person.gdshaderinc"
void vertex() {
	Z_CLIP_SCALE = held_depth;
}
void fragment() {
	// A narrow reflection at the tip opens into a soft fan towards the blade.
	float tail = smoothstep(0.0, 0.48, UV.x);
	float fan = smoothstep(mix(0.87, 0.54, UV.x), 0.94, UV.y);
	float rim = smoothstep(0.89, 0.96, UV.y);
	float across = (fan * 0.35 + rim * 0.52) * (1.0 - smoothstep(0.96, 1.0, UV.y));
	ALBEDO = COLOR.rgb;
	ALPHA = tail * across * COLOR.a;
}
"""

const BLADE_SHADER: Shader = preload("res://src/player/knife_blade.gdshader")
## The skin plane when nothing is stabbed: far past the tip.
const NOTHING: Vector4 = Vector4(0.0, 0.0, -1.0, 100.0)

var cfg: MeleeConfig
var rig: ArmRig
## The move being played.
var strike: KnifeStrike
## Its time (s at melee_speed 1); < 0 when none is playing.
var t: float = -1.0
var speed: float = 1.0
## Where in the world to stab: a Callable returning a point, or Vector3.INF for straight ahead.
var mark: Callable = Callable()
var _tip_local: Vector3 = Vector3.ZERO
var _base_local: Vector3 = Vector3.ZERO
var _quats: Dictionary[KnifeStrike, Array] = {}
var _trail: MeshInstance3D
var _im: ImmediateMesh = ImmediateMesh.new()
var _blood: float = 0.0
var _contact_pending: bool = false
## Clip seconds per second before contact, so it lands when the blow does.
var _in_rate: float = 1.0
var _stuck: bool = false
var _pulled: bool = false
## The turn toward him, and where the fist was when a stab cut off the one before it.
var _aim: Vector2 = Vector2.ZERO
var _from: Transform3D
var _from_left: float = 0.0
var _jolt: Spring = Spring.new(11.0, 0.35)
## How much blood the blade carries (0..1); grows with each cut, never resets.
var blood_coat: float = 0.0
## How fresh the newest blood is (1 just after a cut, fades over a minute).
var blood_fresh: float = 0.0
var _blade_mats: Array[ShaderMaterial] = []

const FROM_TIME: float = 0.07


static func make(player: Player, p_cfg: MeleeConfig) -> KnifeViewmodel:
	var k: KnifeViewmodel = KnifeViewmodel.new()
	k.name = "KnifeViewmodel"
	k.cfg = p_cfg
	k.strike = p_cfg.stab
	var cam: Camera3D = player.camera() if player else null
	k.rig = ArmRig.make(player, p_cfg.knife_scene, null, "KnifeRig")
	if cam == null:
		k.add_child(k.rig)
	var tip: Node3D = k.rig.part("blade_tip")
	var base: Node3D = k.rig.part("blade_base")
	if tip and base:
		k._tip_local = _local_to(tip, k.rig).origin
		k._base_local = _local_to(base, k.rig).origin
	k._dress_blade()
	k._trail = MeshInstance3D.new()
	k._trail.name = "KnifeTrail"
	k._trail.mesh = k._im
	k._trail.scale = Vector3.ONE * VIEW_SCALE
	k._trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	sh.code = TRAIL_SHADER
	mat.shader = sh
	k._trail.material_override = mat
	if cam:
		cam.add_child(k._trail)
	else:
		k.add_child(k._trail)
	return k


## `node`'s transform relative to `ancestor` (works before entering the tree).
static func _local_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var x: Transform3D = Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != ancestor:
		if n is Node3D:
			x = (n as Node3D).transform * x
		n = n.get_parent()
	return x


## The blade's surfaces (blade_*) get the shader with the blood and the skin plane.
func _dress_blade() -> void:
	for node: Node in rig.model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		var to_mesh: Transform3D = _local_to(mi, rig).affine_inverse()
		for i: int in mi.mesh.get_surface_count():
			var m: BaseMaterial3D = mi.get_active_material(i) as BaseMaterial3D
			if m == null or not m.resource_name.begins_with("blade_"):
				continue
			var own: ShaderMaterial = ShaderMaterial.new()
			own.resource_name = m.resource_name
			own.shader = BLADE_SHADER
			own.set_shader_parameter(&"base_map", m.albedo_texture)
			own.set_shader_parameter(&"normal_map", m.normal_texture)
			own.set_shader_parameter(&"orm_map", m.roughness_texture)
			own.set_shader_parameter(&"tip", to_mesh * _tip_local)
			own.set_shader_parameter(&"base", to_mesh * _base_local)
			own.set_shader_parameter(&"skin", NOTHING)
			mi.set_surface_override_material(i, own)
			_blade_mats.append(own)
	FirstPersonDepth.cover(rig.model)
	_apply_blood()


func blood_materials() -> Array[ShaderMaterial]:
	return _blade_mats


## What was in him comes out red, and runs off down to what the blade keeps.
func _apply_blood() -> void:
	var shown: float = blood_coat
	if playing() and _blood > 0.0 and t >= strike.contact:
		var off: float = smoothstep(strike.pull + 0.12, length(), t)
		shown = maxf(shown, strike.depth * 0.9 * (1.0 - off))
	for bm: ShaderMaterial in _blade_mats:
		bm.set_shader_parameter(&"coat", shown)
		bm.set_shader_parameter(&"fresh", blood_fresh)


func _set_skin(plane: Vector4) -> void:
	for bm: ShaderMaterial in _blade_mats:
		bm.set_shader_parameter(&"skin", plane)


func _exit_tree() -> void:
	if is_instance_valid(rig):
		rig.queue_free()
	if is_instance_valid(_trail):
		_trail.queue_free()


func _keys(s: KnifeStrike) -> Array:
	if not _quats.has(s):
		var quats: Array = []
		for i: int in s.times.size():
			quats.append(_key_basis(s.forearm[i], s.blade[i]).get_rotation_quaternion())
		_quats[s] = quats
	return _quats[s]


## The fist's basis with the blade pointing exactly along `blade` and the
## forearm (−X on the model) as near to `forearm` as the wrist allows.
func _key_basis(forearm: Vector3, blade: Vector3) -> Basis:
	return _frame(blade, forearm) * _frame(_tip_local - _base_local, Vector3.LEFT).inverse()


static func _frame(along: Vector3, across: Vector3) -> Basis:
	var a: Vector3 = along.normalized()
	var c: Vector3 = (across - a * across.dot(a)).normalized()
	return Basis(a, c, a.cross(c))


func length() -> float:
	return strike.length()


func playing() -> bool:
	return t >= 0.0


## Starts a stab: the blade goes in after `to_contact` seconds, the rest runs
## at `p_speed` (the body's melee_speed).
func play(p_speed: float, p_strike: KnifeStrike = null, to_contact: float = -1.0, p_mark: Callable = Callable()) -> void:
	if playing():
		_from = rig.transform
		_from_left = FROM_TIME
	strike = p_strike if p_strike else cfg.stab
	speed = maxf(p_speed, 0.1)
	_in_rate = strike.contact / to_contact if to_contact > 0.0 else speed
	mark = p_mark
	t = 0.0
	_aim = Vector2.ZERO
	_blood = 0.0
	_stuck = false
	_pulled = false
	_contact_pending = false
	_jolt.reset()
	_set_skin(NOTHING)
	_apply_blood()
	_track()
	_show_pose()
	rig.visible = true


## The blade is in someone: it stays in him until the pull, and comes out red.
func cut(lethal: bool) -> void:
	_blood = 1.0 if lethal else 0.75
	blood_coat = minf(blood_coat + (cfg.blood_per_kill if lethal else cfg.blood_per_cut), 1.0)
	blood_fresh = 1.0
	if playing():
		_track()
		t = strike.contact
		_contact_pending = true
		_stuck = true
		_jolt.kick(strike.hit_jolt)
		_place_skin()
		_show_pose()
	_apply_blood()


## Where he begins: a plane across the blade as it will be at contact, half facing the eye.
func _place_skin() -> void:
	var at: Transform3D = _aimed(pose(strike.contact))
	var in_dir: Vector3 = (at.basis * (_tip_local - _base_local)).normalized()
	var n: Vector3 = (in_dir + Vector3.FORWARD).normalized()
	var entry: Vector3 = at * _tip_local.lerp(_base_local, strike.depth) * VIEW_SCALE
	_set_skin(Vector4(n.x, n.y, n.z, n.dot(entry)))


## Where the blade goes in, in camera space at true size (for the blood in the world).
func entry_direction() -> Vector3:
	return (_aimed(pose(strike.contact)) * _tip_local.lerp(_base_local, strike.depth)).normalized()


## Camera-space pose of the fist (the handle's centre) at strike time `at`.
func pose(at: float) -> Transform3D:
	var times: PackedFloat32Array = strike.times
	var n: int = times.size()
	at = clampf(at, times[0], times[n - 1])
	var i: int = 0
	while i < n - 2 and at > times[i + 1]:
		i += 1
	var span: float = maxf(times[i + 1] - times[i], 0.0001)
	var u: float = clampf((at - times[i]) / span, 0.0, 1.0)
	var p: PackedVector3Array = strike.pos
	var q: Array = _keys(strike)
	var from: Quaternion = q[i]
	var to: Quaternion = q[i + 1]
	# Share velocity through each key, except where it hits him: it arrives at full
	# speed and stops dead.
	var before: int = maxi(0, i - 1)
	var after: int = mini(n - 1, i + 2)
	var pre: Vector3 = p[before]
	var post: Vector3 = p[after]
	var pre_q: Quaternion = q[before]
	var post_q: Quaternion = q[after]
	var pre_t: float = times[before] - times[i] if before < i else -span
	var post_t: float = times[after] - times[i] if after > i + 1 else 2.0 * span
	if times[i + 1] == strike.contact:
		post = p[i + 1] + (p[i + 1] - p[i]) * 1.6
		post_q = to * (from.inverse() * to)
		post_t = 2.0 * span
	elif times[i] == strike.contact:
		pre = p[i]
		pre_q = from
		pre_t = -span
	var pos: Vector3 = p[i].cubic_interpolate_in_time(p[i + 1], pre, post, u, span, pre_t, post_t)
	var rot: Quaternion = from.spherical_cubic_interpolate_in_time(to, pre_q, post_q, u, span, pre_t, post_t)
	return Transform3D(Basis(rot), pos)


## How far the gun is out of the way (0 = in place, 1 = fully down).
func gun_away() -> float:
	if t < 0.0:
		return 0.0
	var down: float = clampf(t / maxf(strike.gun_away_in, 0.001), 0.0, 1.0)
	var up: float = clampf((t - strike.gun_return_at) / maxf(length() - strike.gun_return_at, 0.001), 0.0, 1.0)
	return maxf(smoothstep(0.0, 1.0, down), 1.0 if _from_left > 0.0 else 0.0) * (1.0 - smoothstep(0.0, 1.0, up))


## Advances the clip. Call every frame with the player's delta.
func tick(delta: float) -> void:
	_im.clear_surfaces()
	if blood_fresh > 0.0:
		blood_fresh = maxf(blood_fresh - delta / maxf(cfg.blood_dry_time, 0.1), 0.0)
	if t < 0.0:
		return
	# The world stops as it goes in; the hand works on in it.
	if _stuck:
		delta *= TimeControl.out_of_hitstop()
	_jolt.step(delta)
	_from_left = maxf(_from_left - delta, 0.0)
	# Guarantee a frame at contact even on a miss or a slow render frame.
	if _contact_pending:
		_contact_pending = false
	elif t < strike.contact:
		t = minf(t + delta * _in_rate, strike.contact)
		_track()
	else:
		if not _stuck:
			_set_skin(NOTHING)  # he wasn't there any more
		var rate: float = speed
		if t < strike.pull and not _stuck:
			rate /= maxf(strike.miss_share, 0.05)
		t += delta * rate
		if _stuck and not _pulled and t >= strike.pull:
			_pulled = true
			_jolt.kick(strike.pull_jolt)
			pulled.emit()
	if t >= length():
		t = -1.0
		_from_left = 0.0
		mark = Callable()
		rig.visible = false
		_set_skin(NOTHING)
		_apply_blood()
		return
	_apply_blood()
	_show_pose()
	_draw_trail()


## Turns the arm toward the mark until the blade is in; after that it stays.
func _track() -> void:
	var cam: Node3D = rig.get_parent() as Node3D
	if not mark.is_valid() or cam == null or not cam.is_inside_tree():
		return
	var at: Vector3 = mark.call()
	if not at.is_finite():
		return
	var to: Vector3 = cam.global_transform.affine_inverse() * at
	if to.z > -0.05:
		return
	var own: Vector3 = pose(strike.contact) * _tip_local.lerp(_base_local, strike.depth)
	var most: Vector2 = strike.aim_max_deg * (PI / 180.0)
	_aim = Vector2(clampf(atan2(-to.x, -to.z) - atan2(-own.x, -own.z), -most.x, most.x),
			clampf(atan2(to.y, Vector2(to.x, to.z).length()) - atan2(own.y, Vector2(own.x, own.z).length()), -most.y, most.y))
	# It sinks in as it gets there, not a frame later when the blow is dealt.
	_place_skin()


func _aimed(x: Transform3D) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(_aim.y, _aim.x, 0.0)), Vector3.ZERO) * x


## The pose at `at` with the turn toward the mark: in by the time it hits, gone as it leaves.
func _shown(at: float) -> Transform3D:
	var k: float = smoothstep(0.0, strike.contact, at) * (1.0 - smoothstep(strike.pull + 0.05, length(), at))
	var x: Transform3D = pose(at)
	return Transform3D(Basis.from_euler(Vector3(_aim.y * k, _aim.x * k, 0.0)), Vector3.ZERO) * x


func _show_pose() -> void:
	var x: Transform3D = _shown(t)
	x.origin += _jolt.value
	x = x.scaled(Vector3.ONE * VIEW_SCALE)
	if _from_left > 0.0:
		x = _from.interpolate_with(x, smoothstep(0.0, 1.0, 1.0 - _from_left / FROM_TIME))
	rig.transform = x


func _draw_trail() -> void:
	if _stuck and not _pulled:
		return
	var span: float = cfg.trail_time
	var pts_tip: PackedVector3Array = []
	var pts_base: PackedVector3Array = []
	var alpha: PackedFloat32Array = []
	var prev_tip: Vector3 = Vector3.INF
	var any: bool = false
	for k: int in TRAIL_SAMPLES + 1:
		var at: float = t - span * (1.0 - float(k) / TRAIL_SAMPLES)
		if at < 0.0:
			continue
		var x: Transform3D = _shown(at)
		var tip: Vector3 = x * _tip_local
		var spd: float = 0.0
		if prev_tip != Vector3.INF:
			spd = tip.distance_to(prev_tip) / (span / TRAIL_SAMPLES)
		prev_tip = tip
		var a: float = clampf((spd - cfg.trail_min_speed) / maxf(cfg.trail_min_speed, 0.01), 0.0, 1.0)
		a *= pow(float(k) / TRAIL_SAMPLES, 1.6)
		any = any or a > 0.01
		pts_tip.append(tip)
		pts_base.append(x * _base_local)
		alpha.append(a)
	if not any or pts_tip.size() < 2:
		return
	var col: Color = cfg.trail_color.lerp(cfg.trail_blood_color, _blood)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k: int in pts_tip.size():
		var c: Color = Color(col.r, col.g, col.b, alpha[k] * col.a)
		_im.surface_set_color(c)
		_im.surface_set_uv(Vector2(float(k) / pts_tip.size(), 0.0))
		_im.surface_add_vertex(pts_base[k])
		_im.surface_set_color(c)
		_im.surface_set_uv(Vector2(float(k) / pts_tip.size(), 1.0))
		_im.surface_add_vertex(pts_tip[k])
	_im.surface_end()
