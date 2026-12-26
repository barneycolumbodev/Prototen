class_name Puppet
extends RefCounted
## One body under direction in a scene (docs/design.md §5.9): the operative or
## a triad man. Reads a PoseTrack and writes the skeleton: the spine by
## angles, arms and legs by two-bone reach to a hand's or boot's target, the
## gun or blade to where it points. Both rigs share bone names and axes
## (+X left, +Y up, +Z ahead), so one set of keys fits either, at any size.
##
## Pose lengths are in the operative's metres (hips 1.03 m off the floor) in
## the actor's own axes and scale to whoever plays the part. `root` is stage
## metres.

const REF_HIP: float = 1.028
## The middle of the palm in the hand's own axes (+Y to the knuckles, +Z out
## through its back). Hand targets are for this point.
const PALM: Vector3 = Vector3(0.0, 0.078, -0.03)
const BALL: float = 0.13
const DEFAULTS: Dictionary[StringName, Variant] = {
	&"root": Vector3.ZERO,  ## Feet, on the stage (x = stage left, z = ahead).
	&"yaw": 0.0,  ## Degrees, + to his left. 0 faces along the stage's +Z.
	&"ground": 1.0,  ## Follow the floor under him (0 in the air).
	&"altitude": 0.0,  ## Ballistic travel, independent of horizontal drift.
	&"flip": 0.0,  ## Unwrapped pitch about the hips, after posing in the air.
	&"hips": Vector3(0.0, 0.985, 0.0),
	&"hips_r": Vector3.ZERO,  ## Degrees: x bows, y turns left, z leans right.
	&"bend": Vector3.ZERO,  ## Shared over the spine and the chest.
	&"spine_r": Vector3.ZERO,
	&"chest_r": Vector3.ZERO,
	&"neck_r": Vector3.ZERO,
	&"head_r": Vector3.ZERO,
	&"look": null,  ## CineRef the head turns to.
	&"hand_l": Vector3(0.27, 0.86, 0.08),  ## The palm: a point or a CineRef.
	&"hand_r": Vector3(-0.27, 0.86, 0.08),
	&"palm_l": null,  ## [which way the palm faces, which way the knuckles point].
	&"palm_r": null,
	&"elbow_l": null,  ## Which way the elbow goes (null: down and out).
	&"elbow_r": null,
	&"fist_l": 0.35,  ## 0 open, 1 closed.
	&"fist_r": 0.35,
	&"foot_l": Vector3(0.12, 0.0, 0.0),  ## Under the sole: a point or a CineRef.
	&"foot_r": Vector3(-0.12, 0.0, 0.0),
	&"lift_l": 0.0,
	&"lift_r": 0.0,
	&"toe_l": Vector3(0.0, 10.0, 0.0),  ## Degrees: x toes down, y toes left, z.
	&"toe_r": Vector3(0.0, -10.0, 0.0),
	&"knee_l": 6.0,  ## Degrees the knee points left of ahead.
	&"knee_r": -6.0,
	&"tool": null,  ## CineTool: how the right hand holds the gun or blade.
	&"holster": 0.0,  ## 1: attached to the right hip until the draw.
	&"sling": 0.0,  ## 1: across the back. 0: in hand.
	&"grip_slide": Vector3.ZERO,  ## Right hand off the trigger, in weapon axes.
	&"support": 0.0,  ## 1: the left hand is on the gun too.
	&"pin": null,  ## [bone, offset, CineRef]: he's held there; the rest hangs off it.
	&"tremble": 0.0,  ## Degrees.
}
const TORSO: Array[StringName] = [&"hips", &"spine", &"chest", &"neck", &"head"]


## What the weapon hand holds. Everything in the thing's own space.
class Held:
	## Moved by the puppet; null when it hangs on the skeleton already.
	var node: Node3D
	var grip: Transform3D
	var support: Transform3D
	## The muzzle, or the middle of a blade's edge.
	var muzzle: Vector3
	var pose: Transform3D


class Limb:
	var side: float
	var bones: PackedInt32Array
	var upper: float
	var lower: float


var player: Player
var enemy: Enemy
var skeleton: Skeleton3D
var track: PoseTrack = PoseTrack.new()
var held: Held
var _weapon_hand: int = 1
## The ragdoll has him: `solve` leaves him alone and `point` reads the body.
var limp: bool = false
var fall: OperativeFall
## Seconds to come out of the pose he was in when the scene took him.
var blend_time: float = 0.0
## Where the scene found him against where his keys start (stage metres, degrees).
var start_offset: Vector3 = Vector3.ZERO
var start_turn: float = 0.0
var start_time: float = 0.25
## The furthest a hand or boot ended up from a CineRef it was sent to, with the
## channel and the time (the preview prints it).
var worst_miss: Dictionary[StringName, Vector2] = {}

var _ids: Dictionary[StringName, int] = {}
var _rest: Array[Transform3D] = []
var _rest_local: Array[Transform3D] = []
var _parent: PackedInt32Array = PackedInt32Array()
var _g: Array[Transform3D] = []
var _r: Array[Basis] = []
## Skeleton units for one metre of pose, and world metres for one skeleton unit.
var _u: float = 1.0
var _size: float = 1.0
var _xf: Transform3D
var _arms: Array[Limb] = []
var _legs: Array[Limb] = []
var _from_rot: Array[Quaternion] = []
var _from_hip: Vector3
var _springs: Dictionary[StringName, Spring] = {}
var _shove: Spring = Spring.new(3.2, 0.7)
## The gun coming back: x metres along the bore, y degrees the muzzle climbs.
var _recoil: Spring = Spring.new(5.5, 0.5)
var _floor: float = 0.0
var _floor_set: bool = false
var _time: float = 0.0
var _seed: float = 0.0
var _root_now: Vector3
var _grip: Transform3D


static func for_player(p: Player) -> Puppet:
	var a: Puppet = Puppet.new()
	a.player = p
	a._setup(p.operative.appearance.skeleton)
	return a


static func for_enemy(e: Enemy) -> Puppet:
	var a: Puppet = Puppet.new()
	a.enemy = e
	a._setup(e.body.skeleton)
	a._capture()
	if e.body.gun and is_instance_valid(e.body.gun):
		a._hold_enemy_gun()
	return a


func _setup(s: Skeleton3D) -> void:
	skeleton = s
	_seed = float(s.get_instance_id() % 977)
	var n: int = s.get_bone_count()
	_parent.resize(n)
	for i: int in n:
		_ids[s.get_bone_name(i)] = i
		_rest.append(s.get_bone_global_rest(i))
		_rest_local.append(s.get_bone_rest(i))
		_parent[i] = s.get_bone_parent(i)
		_g.append(_rest[i])
		_r.append(Basis())
	_u = _rest[_ids[&"hips"]].origin.y / REF_HIP
	_arms = [_limb(1.0, [&"clavicle.L", &"upper_arm.L", &"forearm.L", &"hand.L", &"fingers.L"]),
			_limb(-1.0, [&"clavicle.R", &"upper_arm.R", &"forearm.R", &"hand.R", &"fingers.R"])]
	_legs = [_limb(1.0, [&"hips", &"thigh.L", &"shin.L", &"foot.L"]), _limb(-1.0, [&"hips", &"thigh.R", &"shin.R", &"foot.R"])]
	for b: StringName in TORSO:
		_springs[b] = Spring.new(6.5 if b == &"head" or b == &"neck" else 4.6, 0.42)


func _limb(side: float, names: Array[StringName]) -> Limb:
	var l: Limb = Limb.new()
	l.side = side
	for b: StringName in names:
		l.bones.append(_ids[b])
	l.upper = _rest_local[l.bones[2]].origin.length()
	l.lower = _rest_local[l.bones[3]].origin.length()
	return l


func _capture() -> void:
	_from_rot.clear()
	for i: int in skeleton.get_bone_count():
		_from_rot.append(skeleton.get_bone_pose_rotation(i))
	_from_hip = skeleton.get_bone_pose_position(_ids[&"hips"])


## Starts from where he is now and eases onto his first key.
func meet(stage: CineStage) -> void:
	var facing: float = (player.yaw - PI if player else enemy.global_rotation.y) - stage.yaw
	start_offset = stage.xf.affine_inverse() * node().global_position - _v(&"root", 0.0)
	start_offset.y = 0.0
	start_turn = rad_to_deg(angle_difference(deg_to_rad(_f(&"yaw", 0.0)), facing))


## An enemy's gun hangs on his `weapon` bone, so his hand carries it.
func _hold_enemy_gun() -> void:
	held = Held.new()
	var w: int = _ids[&"weapon"]
	var gun: Transform3D = enemy.body.gun.transform
	held.grip = (_rest_local[w] * gun).affine_inverse()
	held.muzzle = Vector3(0.12, 0.2, 0.0) if enemy.config.melee else enemy.config.muzzle
	held.support = OperativeWeaponPose._grip(Vector3(0.26, -0.02, 0.0), 1.0, 0.19, false)


## Leave the right arm free for a Gauss barrel, piston or whip.
func hold_left(tilt: float = 0.17) -> void:
	if not held:
		return
	_weapon_hand = 0
	var centre: Vector3 = held.grip * PALM
	held.grip = OperativeWeaponPose._grip(centre, 1.0, tilt)
	held.grip.origin = centre - held.grip.basis * PALM


var _stowed: Node3D


## Empty hands from here on; what he held stays out of sight until the end.
func stow() -> void:
	if held and held.node:
		_stowed = held.node
		_stowed.hide()
	held = null


# ------------------------------------------------------------------ reading

func node() -> Node3D:
	if player:
		return player
	return enemy


## World point `offset` (rest-pose axes, his size) from `bone`.
func point(bone: StringName, offset: Vector3 = Vector3.ZERO) -> Vector3:
	var i: int = _ids[bone]
	if limp:
		var b: Transform3D = _limp_bone(bone)
		return b.origin + b.basis.orthonormalized() * _rest[i].basis.inverse() * offset * _u * _size
	return _xf * (_g[i].origin + _r[i] * offset * _u)


func _limp_bone(bone: StringName) -> Transform3D:
	if enemy:
		return enemy.body.bone_global(bone)
	return fall.bone(bone)


## The way `axis` (rest-pose axes) of `bone` points now, in the world.
func axis(bone: StringName, dir: Vector3) -> Vector3:
	var i: int = _ids[bone]
	if limp:
		return (_limp_bone(bone).basis.orthonormalized() * _rest[i].basis.inverse() * dir).normalized()
	return (_xf.basis * _r[i] * dir).normalized()


func ref(bone: StringName, offset: Vector3 = Vector3.ZERO) -> CineRef:
	return CineRef.on(self, bone, offset)


## The thing in his right hand, in the world.
func held_transform() -> Transform3D:
	if held == null:
		return Transform3D(_xf.basis.orthonormalized(), point(&"hand.R"))
	return _xf * held.pose


func muzzle() -> Vector3:
	return held_transform() * held.muzzle if held else point(&"hand.R")


## The way the bore (or the edge) points.
func muzzle_dir() -> Vector3:
	return held_transform().basis.x.normalized()


# ------------------------------------------------------------------ blows

## Snaps the spine and the head along `dir` (world) and lets them settle.
## `strength` 1 is a rifle butt.
func hit(dir: Vector3, strength: float = 1.0, head_share: float = 1.0) -> void:
	var d: Vector3 = _frame_basis().inverse() * dir
	var lean: Vector3 = Vector3(d.z, 0.0, -d.x) * strength
	_springs[&"spine"].kick(lean * 7.0)
	_springs[&"chest"].kick(lean * 9.0 + Vector3(0.0, -d.x * strength * 8.0, 0.0))
	_springs[&"neck"].kick(lean * 14.0 * head_share)
	_springs[&"head"].kick(lean * 22.0 * head_share + Vector3(0.0, -d.x * strength * 24.0 * head_share, 0.0))
	_shove.kick(d * 0.05 * strength)


## Kicks one part by `peak` degrees (x bows, y turns left, z leans right).
func jolt(part: StringName, peak: Vector3) -> void:
	_springs[part].kick(peak)


## The gun goes off in his hands. 1 is a pistol, 3 a shotgun.
func recoil(strength: float = 1.0) -> void:
	_recoil.kick(Vector3(0.035 * minf(strength, 2.5), 9.0 * strength, 0.0))
	jolt(&"chest", Vector3(-1.6 * strength, -1.2 * strength, 0.0))


func _frame_basis() -> Basis:
	return Basis(Vector3.UP, node().global_rotation.y + (PI if player else 0.0))


# ------------------------------------------------------------------ solving

static func _num(v: Variant) -> float:
	var r: float = v
	return r


static func _vec(v: Variant) -> Vector3:
	var r: Vector3 = v
	return r


static func _ref(v: Variant) -> CineRef:
	var r: CineRef = v
	return r


static func _gun(v: Variant) -> CineTool:
	var r: CineTool = v
	return r


## Poses him for `t` seconds into the scene on `stage`.
func solve(stage: CineStage, t: float, delta: float) -> void:
	if limp or not is_instance_valid(skeleton):
		return
	_time += delta
	for s: StringName in _springs:
		_springs[s].step(delta)
	_shove.step(delta)
	_recoil.step(delta)
	_place(stage, t, delta)
	_torso(t)
	_pin(stage, t)
	_read_node()
	_look(stage, t)
	for i: int in 2:
		_leg(stage, t, i)
	var primary: Transform3D = _hand(stage, t, _weapon_hand)
	if held:
		_grip = held.grip
		if track.has(&"grip_slide"):
			_grip.origin += _v(&"grip_slide", t)
		primary = _kicked(_tool(stage, t, primary))
	var got: Transform3D = _reach(_arms[_weapon_hand], primary, _elbow(t, _weapon_hand))
	if held:
		held.pose = got * _grip.affine_inverse()
		if track.has(&"holster"):
			var belt := _bore(Vector3(0, -1, 0.05), Vector3.BACK)
			var palm := _g[_ids[&"hips"]].origin + Vector3(-0.26, -0.02, 0.045) * _u
			var holstered := Transform3D(belt, palm - belt * (_grip * PALM))
			held.pose = held.pose.interpolate_with(holstered, _f(&"holster", t))
		if track.has(&"sling"):
			var back: Transform3D = Transform3D(_r[_ids[&"chest"]], _g[_ids[&"chest"]].origin)
			var slung: Transform3D = Transform3D(_bore(Vector3(0.56, -1, 0), Vector3.FORWARD), Vector3(-0.23, 0.22, -0.18))
			held.pose = held.pose.interpolate_with(back * slung, _f(&"sling", t))
	var other: int = 1 - _weapon_hand
	var secondary: Transform3D = _hand(stage, t, other)
	var on_gun: float = _f(&"support", t)
	if held and on_gun > 0.0:
		secondary = secondary.interpolate_with(held.pose * held.support, on_gun)
	_reach(_arms[other], secondary, _elbow(t, other))
	_note_misses(stage, t)
	if track.has(&"flip"):
		_flip(_f(&"flip", t))
	if held and held.node:
		held.node.transform = held.pose
	_write(t)


## Spin the entire solved tuck about its centre. Hands, knees, toes and
## slung weapon turn together, without rotating the character's capsule or
## asking the leg solver to find the floor while inverted.
func _flip(degrees: float) -> void:
	if is_zero_approx(fmod(degrees, 360.0)):
		return
	var pitch: Basis = Basis(Vector3.RIGHT, deg_to_rad(degrees))
	var pivot: Vector3 = _g[_ids[&"hips"]].origin
	var around: Transform3D = Transform3D(pitch, pivot - pitch * pivot)
	for i: int in _g.size():
		if _parent[i] >= 0:
			_g[i] = around * _g[i]
			_r[i] = pitch * _r[i]
	if held:
		held.pose = around * held.pose


func _f(ch: StringName, t: float) -> float:
	var s: PoseTrack.Sample = track.sample(ch, t)
	return lerpf(_num(s.a), _num(s.b), s.w)


func _v(ch: StringName, t: float) -> Vector3:
	var s: PoseTrack.Sample = track.sample(ch, t)
	return _vec(s.a).lerp(_vec(s.b), s.w)


func _place(stage: CineStage, t: float, delta: float) -> void:
	var early: float = 1.0 - PoseTrack.curve(&"io", t / start_time) if start_time > 0.0 else 0.0
	var root: Vector3 = _v(&"root", t) + start_offset * early
	if track.has(&"altitude"):
		root.y += _f(&"altitude", t)
	var yaw: float = deg_to_rad(_f(&"yaw", t) + start_turn * early)
	var at: Vector3 = stage.xf * root
	var follow: float = _f(&"ground", t)
	if follow > 0.0:
		var y: float = stage.floor_under(at)
		if is_finite(y):
			var off: float = clampf(y - stage.xf.origin.y, -0.7, 0.7)
			_floor = lerpf(_floor, off, 1.0 - exp(-12.0 * delta)) if _floor_set else off
			_floor_set = true
	at.y += _floor * follow
	_root_now = at
	_put(at, stage.yaw + yaw)


func _put(at: Vector3, yaw: float) -> void:
	if player:
		player.global_position = at
		player.set_view(wrapf(yaw + PI, -PI, PI), 0.0)
		player.reset_camera_smoothing()
	else:
		enemy.global_position = at
		enemy.face(yaw)


func _read_node() -> void:
	_xf = skeleton.global_transform
	_size = _xf.basis.get_scale().y


func _torso(t: float) -> void:
	var root: int = _ids[&"root"]
	_g[root] = _rest[root]
	var shake: float = _f(&"tremble", t)
	var n: float = _time * 9.0 + _seed
	var alive: Vector3 = Vector3(sin(_time * 1.9 + _seed) * 0.7, sin(_time * 1.1 + _seed * 2.0) * 0.5, 0.0)
	var jitter: Vector3 = Vector3(sin(n * 2.3), sin(n * 3.1 + 1.0), sin(n * 2.7 + 2.0)) * shake
	var bend: Vector3 = _v(&"bend", t)
	var hips: int = _ids[&"hips"]
	var turn: Basis = _euler(_v(&"hips_r", t) + _springs[&"hips"].value)
	_r[hips] = turn
	_g[hips] = Transform3D(turn * _rest[hips].basis, (_v(&"hips", t) + _shove.value) * _u)
	_chain(&"spine", &"hips", _v(&"spine_r", t) + bend * 0.45 + _springs[&"spine"].value + jitter * 0.3)
	_chain(&"chest", &"spine", _v(&"chest_r", t) + bend * 0.55 + _springs[&"chest"].value + alive + jitter * 0.4)
	_chain(&"neck", &"chest", _v(&"neck_r", t) + _springs[&"neck"].value)
	_chain(&"head", &"neck", _v(&"head_r", t) + _springs[&"head"].value + jitter)


func _chain(bone: StringName, parent: StringName, deg: Vector3) -> void:
	_join(_ids[bone], _ids[parent], _r[_ids[parent]] * _euler(deg))


## Puts bone `i` on the end of `p`, turned by `turn` from its rest pose.
func _join(i: int, p: int, turn: Basis) -> void:
	_r[i] = turn
	_g[i] = Transform3D(turn * _rest[i].basis, _g[p] * _rest_local[i].origin)


static func _euler(deg: Vector3) -> Basis:
	return Basis.from_euler(deg * (PI / 180.0))


## Hung by one bone from a point somewhere else (a throat in a fist).
func _pin(stage: CineStage, t: float) -> void:
	if not track.has(&"pin"):
		return
	_read_node()
	var s: PoseTrack.Sample = track.sample(&"pin", t)
	var move: Vector3 = _pin_move(stage, s.a).lerp(_pin_move(stage, s.b), s.w)
	if move != Vector3.ZERO:
		_put(_root_now + move, enemy.global_rotation.y if enemy else player.yaw - PI)


func _pin_move(stage: CineStage, pin: Variant) -> Vector3:
	if pin == null:
		return Vector3.ZERO
	var p: Array = pin
	var bone: StringName = p[0]
	return _ref(p[2]).world(stage.xf) - point(bone, _vec(p[1]))


func _look(stage: CineStage, t: float) -> void:
	var s: PoseTrack.Sample = track.sample(&"look", t)
	if s.a == null and s.b == null:
		return
	var a: CineRef = _ref(s.a)
	var b: CineRef = _ref(s.b)
	var weight: float = (0.0 if a == null else 1.0) * (1.0 - s.w) + (0.0 if b == null else 1.0) * s.w
	var at: Vector3 = (a if a else b).world(stage.xf).lerp((b if b else a).world(stage.xf), s.w)
	var head: int = _ids[&"head"]
	var neck: int = _ids[&"neck"]
	var dir: Vector3 = (_xf.affine_inverse() * at - _g[head].origin).normalized()
	var chest: Basis = _r[_ids[&"chest"]]
	# Not past what a neck does.
	var ahead: Vector3 = chest.z
	var angle: float = ahead.angle_to(dir)
	if angle > 1.2:
		dir = ahead.slerp(dir, 1.2 / angle).normalized()
	var want: Quaternion = Quaternion(_r[head].z.normalized(), dir)
	var turn: Quaternion = Quaternion.IDENTITY.slerp(want, weight)
	_join(neck, _ids[&"chest"], Basis(Quaternion.IDENTITY.slerp(turn, 0.4)) * _r[neck])
	_join(head, neck, Basis(turn) * _r[head])


func _leg(stage: CineStage, t: float, i: int) -> void:
	var leg: Limb = _legs[i]
	var suffix: StringName = &"_l" if i == 0 else &"_r"
	var foot: StringName = &"foot" + suffix
	var s: PoseTrack.Sample = track.sample(foot, t)
	var sole: Vector3 = _spot(stage, s.a).lerp(_spot(stage, s.b), s.w)
	sole.y += _f(&"lift" + suffix, t) * _u
	if s.b is Vector3 and sole.y < 0.4 * _u and _f(&"ground", t) > 0.5:
		var y: float = stage.floor_under(_xf * sole)
		if is_finite(y):
			sole.y += clampf((y - _root_now.y) / _size, -0.35, 0.35)
	var toe: Vector3 = _v(&"toe" + suffix, t)
	var boot: Basis = _euler(toe)
	var ankle_h: float = _rest[leg.bones[3]].origin.y
	var ankle: Vector3 = sole + Basis(Vector3.UP, deg_to_rad(toe.y)) * Vector3(0.0, 0.0, BALL * _u) + boot * Vector3(0.0, ankle_h, -BALL * _u)
	var hip: Vector3 = _g[leg.bones[0]] * _rest_local[leg.bones[1]].origin
	var pelvis: Basis = _r[leg.bones[0]]
	var out: Vector3 = (pelvis * Vector3.LEFT).rotated(pelvis.y.normalized(), deg_to_rad(_f(&"knee" + suffix, t)))
	var reach: Vector3 = ankle - hip
	var line: Vector3 = reach.normalized() if reach.length_squared() > 0.00001 else -pelvis.y
	var pole: Vector3 = out.cross(line)
	if pole.length_squared() < 0.0001:
		pole = pelvis.z
	var d: float = clampf(reach.length(), absf(leg.upper - leg.lower) + 0.01, leg.upper + leg.lower - 0.001)
	var knee: Vector3 = _joint(line, pole.slide(line).normalized(), d, leg.upper, leg.lower)
	var hinge: Vector3 = line.cross(pole).normalized()
	_bone(leg.bones[1], hip, hinge, knee.normalized())
	_bone(leg.bones[2], hip + knee, hinge, (line * d - knee).normalized())
	_g[leg.bones[3]] = Transform3D(boot * _rest[leg.bones[3]].basis, hip + line * d)
	_r[leg.bones[3]] = boot


## The middle joint of a two-bone limb, from its root.
static func _joint(line: Vector3, pole: Vector3, d: float, upper: float, lower: float) -> Vector3:
	var along: float = (upper * upper + d * d - lower * lower) / (2.0 * d)
	return line * along + pole * sqrt(maxf(0.0, upper * upper - along * along))


## +Y down the limb, X across it.
func _bone(i: int, at: Vector3, hinge: Vector3, dir: Vector3) -> void:
	var x: Vector3 = hinge.slide(dir).normalized()
	var b: Basis = Basis(x, dir, x.cross(dir))
	_g[i] = Transform3D(b, at)
	_r[i] = b * _rest[i].basis.inverse()


## A target channel's value as a point in the skeleton.
func _spot(stage: CineStage, value: Variant) -> Vector3:
	if value is CineRef:
		return _xf.affine_inverse() * _ref(value).world(stage.xf)
	return _vec(value) * _u


func _elbow(t: float, i: int) -> Vector3:
	var s: PoseTrack.Sample = track.sample(&"elbow_l" if i == 0 else &"elbow_r", t)
	var chest: Basis = _r[_ids[&"chest"]]
	var rest: Vector3 = chest * Vector3(_arms[i].side * 0.54, -1.0, -0.22)
	var a: Vector3 = rest if s.a == null else _vec(s.a)
	var b: Vector3 = rest if s.b == null else _vec(s.b)
	return a.lerp(b, s.w)


## Shoulder joint with the collarbone following the hand.
func _shoulder(arm: Limb, palm: Vector3) -> Vector3:
	var chest: int = _ids[&"chest"]
	var clav: int = arm.bones[0]
	_join(clav, chest, _r[chest])
	var at: Vector3 = _g[clav] * _rest_local[arm.bones[1]].origin
	var to: Vector3 = palm - at
	var full: float = arm.upper + arm.lower
	var need: float = clampf((to.length() - full * 0.6) / (full * 0.5), 0.0, 1.0)
	var local: Vector3 = _r[chest].inverse() * to.normalized()
	var ahead: float = need * clampf(local.z, -0.4, 1.0) * 0.42
	var raise: float = need * clampf(local.y, -0.2, 1.0) * 0.4
	_join(clav, chest, _r[chest] * Basis(Vector3.UP, -arm.side * ahead) * Basis(Vector3.BACK, arm.side * raise))
	return _g[clav] * _rest_local[arm.bones[1]].origin


## Where the hand wants to be, from the pose: the palm on its target, turned as
## asked, or the way a wrist falls.
func _hand(stage: CineStage, t: float, i: int) -> Transform3D:
	var arm: Limb = _arms[i]
	var s: PoseTrack.Sample = track.sample(&"hand_l" if i == 0 else &"hand_r", t)
	var a: Vector3 = _spot(stage, s.a)
	var palm: Vector3 = a.lerp(_spot(stage, s.b), s.w)
	var tremble: float = _f(&"tremble", t)
	if tremble > 0.0:
		var n: float = _time * 21.0 + _seed + i * 3.0
		palm += Vector3(sin(n), sin(n * 1.3 + 1.0), sin(n * 0.9 + 2.0)) * 0.0035 * tremble * _u
	var from: Vector3 = _shoulder(arm, palm)
	var chest: Basis = _r[_ids[&"chest"]]
	var pole: Vector3 = _elbow(t, i)
	var fore: Vector3 = (palm - from).normalized()
	var turn: Basis = _loose_hand(arm, fore, chest)
	for k: int in 2:
		var wrist: Vector3 = palm - turn * PALM * _u
		var to: Vector3 = wrist - from
		var line: Vector3 = to.normalized()
		var d: float = clampf(to.length(), absf(arm.upper - arm.lower) + 0.01, arm.upper + arm.lower - 0.001)
		var elbow: Vector3 = _joint(line, _side_of(pole, line, arm), d, arm.upper, arm.lower)
		fore = (line * d - elbow).normalized()
		turn = _loose_hand(arm, fore, chest)
	var p: PoseTrack.Sample = track.sample(&"palm_l" if i == 0 else &"palm_r", t)
	if p.a != null or p.b != null:
		var qa: Quaternion = _palm_turn(p.a, turn)
		turn = Basis(qa.slerp(_palm_turn(p.b, turn), p.w))
	return Transform3D(turn, palm - turn * PALM * _u)


static func _side_of(pole: Vector3, line: Vector3, arm: Limb) -> Vector3:
	var flat: Vector3 = pole.slide(line)
	if flat.length_squared() < 0.0001:
		flat = (Vector3.RIGHT * arm.side).slide(line)
	return flat.normalized()


## The knuckles carry the forearm's line on; the back of the hand faces out.
static func _loose_hand(arm: Limb, fore: Vector3, chest: Basis) -> Basis:
	var back: Vector3 = (chest * Vector3(arm.side * 0.85, 0.5, 0.15)).slide(fore)
	if back.length_squared() < 0.001:
		back = (chest * Vector3.BACK).slide(fore)
	back = back.normalized()
	return Basis(fore.cross(back), fore, back)


static func _palm_turn(value: Variant, loose: Basis) -> Quaternion:
	if value == null:
		return loose.get_rotation_quaternion()
	var v: Array = value
	var knuckles: Vector3 = _vec(v[1]).normalized()
	var back: Vector3 = (-_vec(v[0])).slide(knuckles).normalized()
	return Basis(knuckles.cross(back), knuckles, back).get_rotation_quaternion()


## The hand on the grip of a gun or blade that points where the pose says.
func _tool(stage: CineStage, t: float, hand: Transform3D) -> Transform3D:
	var s: PoseTrack.Sample = track.sample(&"tool", t)
	if s.a == null and s.b == null:
		return hand
	var a: Transform3D = _item(stage, _gun(s.a), hand)
	if s.w <= 0.0:
		return a * _grip
	return a.interpolate_with(_item(stage, _gun(s.b), hand), s.w) * _grip


## `hand` thrown back and up by the shot.
func _kicked(hand: Transform3D) -> Transform3D:
	var k: Vector3 = _recoil.value
	if k.length_squared() < 0.0000001:
		return hand
	var item: Transform3D = hand * _grip.affine_inverse()
	var fist: Vector3 = item * _grip * PALM
	var up: Basis = Basis(item.basis.z.normalized(), deg_to_rad(k.y))
	item = Transform3D(up * item.basis, fist + up * (item.origin - fist) - item.basis.x * k.x)
	return item * _grip


func _item(stage: CineStage, tool: CineTool, hand: Transform3D) -> Transform3D:
	if tool == null:
		return hand * _grip.affine_inverse()
	var palm: Vector3 = hand * (PALM * _u)
	var fist: Vector3 = _grip * PALM
	if tool.mode == CineTool.Mode.PRESS:
		var turn: Basis = _bore(tool.forward, tool.up)
		var tip: Vector3 = _spot(stage, tool.target) - turn.x * tool.gap * _u
		return Transform3D(turn, tip - turn * held.muzzle)
	if tool.mode == CineTool.Mode.POINT:
		var b: Basis = _bore(tool.forward, tool.up)
		return Transform3D(b, palm - b * fist)
	var at: Vector3 = _spot(stage, tool.target)
	var aim: Basis = _bore(at - palm, tool.up)
	for k: int in 2:
		aim = _bore(at - (palm - aim * fist + aim * Vector3(0.0, held.muzzle.y, held.muzzle.z)), tool.up)
	return Transform3D(aim, palm - aim * fist)


static func _bore(forward: Vector3, up: Vector3) -> Basis:
	var x: Vector3 = forward.normalized()
	var y: Vector3 = up.slide(x)
	if y.length_squared() < 0.0001:
		y = Vector3.BACK.slide(x)
	y = y.normalized()
	return Basis(x, y, x.cross(y))


## Two-bone reach to `hand`. Returns where the hand got to.
func _reach(arm: Limb, hand: Transform3D, pole: Vector3) -> Transform3D:
	var from: Vector3 = _shoulder(arm, hand * (PALM * _u))
	var to: Vector3 = hand.origin - from
	var line: Vector3 = to.normalized() if to.length_squared() > 0.00001 else Vector3.BACK
	var d: float = clampf(to.length(), absf(arm.upper - arm.lower) + 0.005, arm.upper + arm.lower - 0.001)
	var side: Vector3 = _side_of(pole, line, arm)
	var elbow: Vector3 = _joint(line, side, d, arm.upper, arm.lower)
	var hinge: Vector3 = side.cross(line).normalized()
	var fore: Vector3 = (line * d - elbow).normalized()
	_bone(arm.bones[1], from, hinge, elbow.normalized())
	# The forearm takes some of the wrist's roll.
	var wrist: Vector3 = hand.basis.x.slide(fore)
	var roll: float = hinge.slide(fore).signed_angle_to(wrist, fore) if wrist.length_squared() > 0.001 else 0.0
	_bone(arm.bones[2], from + elbow, hinge.slide(fore).normalized().rotated(fore, clampf(roll, -2.2, 2.2) * 0.45), fore)
	var got: Transform3D = Transform3D(hand.basis, from + line * d)
	_g[arm.bones[3]] = got
	_r[arm.bones[3]] = hand.basis * _rest[arm.bones[3]].basis.inverse()
	return got


func _note_misses(stage: CineStage, t: float) -> void:
	for i: int in 2:
		var ch: StringName = &"hand_l" if i == 0 else &"hand_r"
		var s: PoseTrack.Sample = track.sample(ch, t)
		if s.w < 1.0 or not s.b is CineRef:
			continue
		var tool: PoseTrack.Sample = track.sample(&"tool", t)
		if i == _weapon_hand and held and tool.b != null and _gun(tool.b).mode == CineTool.Mode.PRESS:
			continue
		if i != _weapon_hand and _f(&"support", t) > 0.0:
			continue
		var gap: float = (_g[_arms[i].bones[3]] * (PALM * _u)).distance_to(_spot(stage, s.b)) * _size
		if not worst_miss.has(ch) or gap > worst_miss[ch].x:
			worst_miss[ch] = Vector2(gap, t)


func _write(t: float) -> void:
	var w: float = PoseTrack.curve(&"io", t / blend_time) if blend_time > 0.0 and not _from_rot.is_empty() else 1.0
	for i: int in _parent.size():
		var q: Quaternion
		if _parent[i] < 0:
			skeleton.set_bone_pose_position(i, _rest_local[i].origin)
			q = _rest_local[i].basis.get_rotation_quaternion()
		elif i == _arms[0].bones[4] or i == _arms[1].bones[4]:
			var side: int = 0 if i == _arms[0].bones[4] else 1
			var fist: StringName = &"fist_l" if side == 0 else &"fist_r"
			var closed: float = 1.0 if held and side == _weapon_hand and not track.has(fist) else _f(fist, t)
			q = Quaternion(Vector3.RIGHT, -1.39 * closed)
		elif i == _ids.get(&"weapon", -1):
			q = _rest_local[i].basis.get_rotation_quaternion()
		else:
			q = (_g[_parent[i]].basis.inverse() * _g[i].basis).get_rotation_quaternion()
		if w < 1.0:
			q = _from_rot[i].slerp(q, w)
		skeleton.set_bone_pose_rotation(i, q)
	var hips: int = _ids[&"hips"]
	var at: Vector3 = _g[_parent[hips]].affine_inverse() * _g[hips].origin
	skeleton.set_bone_pose_position(hips, at if w >= 1.0 else _from_hip.lerp(at, w))


## Back to the pose the game expects to start from.
func release() -> void:
	# A live grip or look target can point back to this puppet through the
	# other actor's keys. Break those RefCounted cycles when the scene ends.
	track.channels.clear()
	if is_instance_valid(_stowed):
		_stowed.show()
	if limp or not is_instance_valid(skeleton):
		return
	skeleton.set_bone_pose_position(_ids[&"hips"], _rest_local[_ids[&"hips"]].origin)
