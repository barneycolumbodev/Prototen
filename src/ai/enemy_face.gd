class_name EnemyFace
extends RefCounted
## Blinks, shows pain, and stirs loose clothes (docs/design.md §5.6e). Lids and mouth are drawn
## over the painted face by face.gdshaderinc. Seen, nothing else: DrawnPose
## asks for it with the rest of what is only drawn.

## Measured on each man's texture (rest pose, metres): the eyes that show,
## the line of the lips and half its width, the skin under the eyes.
## Behind shades, a visor or a mask there's nothing to draw.
const FACES: Dictionary[StringName, Array] = {
	&"tp_enf_hoodie": [Vector4(0.0328, 1.6574, 0, 0), Vector3.ZERO, Color(0.737, 0.541, 0.451)],
	&"tp_enf_track": [Vector4(-0.0368, 1.6471, 0, 0), Vector3(-0.0016, 1.5945, 0.024), Color(0.678, 0.431, 0.314)],
	&"tp_gun_bomber": [Vector4(0.0315, 1.656, 0, 0), Vector3(0.0028, 1.591, 0.021), Color(0.725, 0.486, 0.38)],
	&"tp_gun_hoodie": [Vector4(-0.0327, 1.652, 0.036, 1.6516), Vector3.ZERO, Color(0.694, 0.49, 0.384)],
	&"tp_gun_older": [Vector4.ZERO, Vector3(-0.001, 1.5954, 0.025), Color(0.7, 0.5, 0.4)],
	&"tp_gun_older_bandana": [Vector4.ZERO, Vector3(0.0028, 1.5957, 0.025), Color(0.7, 0.5, 0.4)],
	&"tp_hatchet": [Vector4(-0.0315, 1.6512, 0.0318, 1.652), Vector3.ZERO, Color(0.749, 0.533, 0.424)],
	&"tp_incense_master": [Vector4(-0.0339, 1.647, 0, 0), Vector3(0.0, 1.5907, 0.024), Color(0.62, 0.416, 0.357)],
	&"tp_lantern_denim": [Vector4(-0.0297, 1.6598, 0.0318, 1.6612), Vector3.ZERO, Color(0.733, 0.514, 0.424)],
	&"tp_lantern_sport": [Vector4.ZERO, Vector3(0.0016, 1.5933, 0.023), Color(0.7, 0.5, 0.4)],
	&"tp_red_pole": [Vector4.ZERO, Vector3(0.0028, 1.605, 0.021), Color(0.7, 0.5, 0.4)],
	&"tp_sum_singlet": [Vector4(-0.0353, 1.651, 0, 0), Vector3(-0.001, 1.5876, 0.024), Color(0.682, 0.494, 0.369)],
	&"tp_sum_singlet_bandana": [Vector4(-0.0347, 1.651, 0.0304, 1.6524), Vector3.ZERO, Color(0.678, 0.494, 0.384)],
}
## Something on them that hangs loose.
const LOOSE: Array[StringName] = [&"tp_enf_hoodie", &"tp_enf_track", &"tp_gun_bomber", &"tp_gun_hoodie", &"tp_gun_older",
		&"tp_gun_older_bandana", &"tp_hatchet", &"tp_lantern_denim", &"tp_red_pole", &"tp_sum_hawaii"]
## Farther off nobody sees it (m).
const REACH: float = 9.0
const BLINK: float = 0.16

var lids: float = 0.0
var jaw: float = 0.0
var _body: EnemyBody
var _next_blink: float = 0.0
var _pain: float = 0.0
var _check: float = 0.0
var _near: bool = false
var _shown: Vector2 = Vector2.ZERO
var _hem: float = 0.0
var _loose: bool = false
var _masked: bool = false


## Null for a man with a covered face and tight clothes.
static func of(body: EnemyBody) -> EnemyFace:
	var whole: Garment = body.look.whole_body() if body.look else null
	if whole == null or not (FACES.has(whole.mesh) or whole.mesh in LOOSE):
		return null
	var f: EnemyFace = EnemyFace.new()
	f._body = body
	f._next_blink = randf_range(0.5, 5.0)
	f._loose = whole.mesh in LOOSE
	f._masked = not FACES.has(whole.mesh)
	if f._masked:
		return f
	var marks: Array = FACES[whole.mesh]
	body.material.set_shader_parameter(&"eyes", marks[0])
	body.material.set_shader_parameter(&"mouth", marks[1])
	body.material.set_shader_parameter(&"lid_color", marks[2])
	return f


## A hit: the eyes screw up and the mouth opens.
func hurt() -> void:
	_pain = maxf(_pain, 0.55)


func draw(man: Enemy) -> void:
	var tree: SceneTree = _body.get_tree()
	var dt: float = _body.get_process_delta_time()
	_check -= dt
	if _check <= 0.0:
		_check = 0.25
		var cam: Camera3D = tree.root.get_camera_3d()
		_near = cam != null and cam.global_position.distance_squared_to(_body.bone_position(&"head")) < REACH * REACH
	_pain = maxf(_pain - dt, 0.0)
	if not _near:
		return
	if _loose:
		# Falling and dead he has the air and then the ground to hold it.
		var speed: float = man.velocity.length() if man and man.alive else 0.0
		var to: float = snappedf(clampf(0.18 + speed * 0.17, 0.0, 1.0) if man and man.alive else 0.0, 0.02)
		if not is_equal_approx(to, _hem):
			_hem = move_toward(_hem, to, 3.0 * dt)
			_body.material.set_shader_parameter(&"hem", _hem)
	if _masked:
		return
	var want: Vector2 = Vector2.ZERO  # lids, jaw
	var rate: float = 14.0
	if man == null or not man.alive:
		# The muscles let go: half open, both of them.
		want = Vector2(0.5, 0.45)
		rate = 1.6
	elif man.agony > 0.0 or man.is_burning():
		want = Vector2(0.8, 0.9)
	elif man.clinched:
		want = Vector2(0.35, 0.55 + 0.25 * sin(Time.get_ticks_msec() * 0.004))
	elif _pain > 0.0:
		want = Vector2(1.0, 0.75)
	lids = move_toward(lids, want.x, rate * dt)
	jaw = move_toward(jaw, want.y, rate * 0.7 * dt)
	var shut: float = lids
	if man and man.alive:
		_next_blink -= dt
		if _next_blink < BLINK:
			shut = maxf(shut, sin(PI * clampf(_next_blink / BLINK, 0.0, 1.0)) * 1.4)
			if _next_blink <= 0.0:
				# Now and then twice.
				_next_blink = 0.35 if randf() < 0.15 else randf_range(1.8, 6.0)
	var now: Vector2 = Vector2(snappedf(minf(shut, 1.0), 0.02), snappedf(jaw, 0.02))
	if now != _shown:
		_shown = now
		_body.material.set_shader_parameter(&"lids", now.x)
		_body.material.set_shader_parameter(&"jaw", now.y)
