class_name Breakwater
extends PulsePart
## The wall lives in world space even if we turn away or change actives.
## Only rounds crossing the illuminated front rectangle are intercepted.

const HALF_WIDTH: float = 1.4
const HEIGHT: float = 2.0
const PLANT_DISTANCE: float = 2.25
const SPARK: Color = Color(1.0, 0.72, 0.39)
const Smolder = preload("res://src/augments/active/breakwater/smolder.gd")

class ScreenCatcher:
	extends BulletCatcher

	func entry(a: Vector3, dir: Vector3, length: float) -> float:
		var approach: float = -dir.dot(facing)
		if approach < 0.0001:
			return -1.0
		var t: float = (a - center).dot(facing) / approach
		if t < 0.0 or t > length:
			return -1.0
		var off: Vector3 = a + dir * t - center
		return t if absf(off.y) <= HEIGHT * 0.5 and absf(off.dot(facing.cross(Vector3.UP))) <= HALF_WIDTH else -1.0


var cfg: BreakwaterData
var wall: Node3D
var caught: int = 0
var driving: bool = false
var remaining: float = 0.0
var _screen: ShaderMaterial
var _catcher: ScreenCatcher = ScreenCatcher.new()
var _clip: AnimationPlayer
var _duration: float
var _impact: float = 0.0
var _push_queued: bool = false
var _distance: float = 0.0
var _struck: Array[Node] = []
var _launch: Vector3
var _foot: Vector3


func _ready() -> void:
	super._ready()
	cfg = data as BreakwaterData
	wall = cfg.scene.instantiate() as Node3D
	wall.top_level = true
	wall.hide()
	add_child(wall)
	_clip = wall.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_clip.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_clip.play(_clip.get_animation_list()[0])
	_duration = _clip.current_animation_length
	_clip.seek(0.0, true)
	RigidMerge.apply(wall)
	var field: MeshInstance3D = MeshInstance3D.new()
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(HALF_WIDTH * 2.0, HEIGHT)
	field.mesh = mesh
	field.position.y = HEIGHT * 0.5
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_screen = ShaderMaterial.new()
	_screen.shader = preload("res://src/augments/active/breakwater/screen.gdshader")
	field.material_override = _screen
	wall.add_child(field)
	_catcher.owner = player
	_catcher.on_catch = _intercept
	state_changed.connect(_on_state)


func _exit_tree() -> void:
	Ballistics.remove_catcher(_catcher)
	super._exit_tree()


func shot_limit() -> int:
	return roundi(cfg.max_hits * body.stat(&"structure") / 1.25)


func hud_name() -> String:
	if not is_running():
		return data.short_name
	return "%s   %d/%d   %s" % [data.short_name, caught, shot_limit(), "DRIVING" if driving else "LB  PUSH  %.1fs" % remaining]


func _plant() -> bool:
	var fwd: Vector3 = -player.global_basis.z
	var from: Vector3 = player.global_position + Vector3.UP
	var to: Vector3 = from + fwd * PLANT_DISTANCE
	if not FieldImpact.clear_path(player, from, to):
		return false
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 3.4, FieldImpact.SOLID)
	var floor_hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	if floor_hit.is_empty() or floor_hit.normal.y < 0.75:
		return false
	_foot = floor_hit.position
	_catcher.facing = fwd
	_catcher.center = _foot + Vector3.UP * HEIGHT * 0.5
	var side: Vector3 = player.global_basis.x * HALF_WIDTH
	return FieldImpact.clear_path(player, _catcher.center - side, _catcher.center + side)


func toggle() -> void:
	if state == State.DEPLOYING:
		_push_queued = true
	elif state == State.ACTIVE:
		if not driving:
			driving = true
			_screen.set_shader_parameter(&"advancing", 1.0)
			Sfx.play_at(&"kr5_fire", wall.global_position, 0.0, 0.04)
			player.add_shake(0.28)
			rumble(0.4, 0.65, 0.18)
			for side: float in [-1.0, 1.0]:
				Fx._emit(&"dust", _foot + wall.global_basis.x * side * HALF_WIDTH, -_catcher.facing, Color(0.54, 0.49, 0.4, 0.42), 9, 0.85)
	elif can_start() and _plant():
		super.toggle()
	else:
		_on_denied()


func _on_start() -> void:
	super._on_start()
	caught = 0
	_impact = 0.0
	_push_queued = false
	driving = false
	_distance = 0.0
	_struck.clear()
	remaining = cfg.duration
	var cam: Camera3D = player.camera()
	_launch = cam.global_position + cam.global_basis * Vector3(-0.42, -0.45, -0.65)
	wall.global_transform = Transform3D(player.global_basis, _launch)
	for param: StringName in [&"power", &"advancing", &"impact", &"rise"]:
		_screen.set_shader_parameter(param, 0.0)
	_clip.seek(0.0, true)
	wall.show()
	Sfx.play_ui(&"bw6_deploy", -2.0)


func _on_blend(amount: float) -> void:
	if state == State.DEPLOYING:
		var drop: float = smoothstep(0, 0.41, amount)
		wall.global_position = _launch.lerp(_foot, drop) + Vector3.UP * sin(PI * drop) * 0.23
	_clip.seek(_duration * smoothstep(0.24, 1.0, amount), true)
	_screen.set_shader_parameter(&"rise", 1.08 * smoothstep(0.67, 1.0, amount))


func _on_state(next: State) -> void:
	if next == State.ACTIVE:
		Ballistics.add_catcher(_catcher)
		Sfx.play_at(&"ba2_clamp", _foot, 2.0)
		Fx._emit(&"sparks", _foot, Vector3.UP, SPARK, 16, 3.0)
		rumble(0.24, 0.45, 0.1)
		if _push_queued:
			toggle()
	elif next == State.COOLDOWN:
		wall.hide()


func _intercept(_weapon: WeaponData, point: Vector3, _v: Vector3, _shooter: Node) -> bool:
	caught += 1
	_impact = 1.0
	var local: Vector3 = wall.to_local(point)
	_screen.set_shader_parameter(&"contact", Vector2(local.x, 1.0 - local.y))
	_screen.set_shader_parameter(&"power", float(caught) / shot_limit())
	Fx._emit(&"sparks", point, _catcher.facing, SPARK, 5, 2.0)
	Sfx.play_at(&"bw6_hit", point, -4.0, 0.08)
	if caught >= shot_limit():
		Sfx.play_at(&"bw6_break", point, 0.0)
		stop()
	return true


# Stay deployed between presses. The physics tick handles expiry and contacts.
func _on_active(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if state != State.ACTIVE:
		return
	_impact = move_toward(_impact, 0.0, delta * 4.0)
	_screen.set_shader_parameter(&"impact", _impact)
	if not driving:
		remaining -= delta
		if remaining <= 0.0:
			stop()
		return
	var step: float = minf(cfg.drive_speed * delta, cfg.drive_range - _distance)
	var fwd: Vector3 = _catcher.facing
	for x: float in [-HALF_WIDTH, 0.0, HALF_WIDTH]:
		var check: Vector3 = _catcher.center + wall.global_basis.x * x
		if not FieldImpact.clear_path(player, check, check + fwd * step):
			stop()
			return
	# The first sweep reaches back to the original toss point. Otherwise
	# a melee attacker already between the player and the screen is safe.
	var sweep: float = step + (PLANT_DISTANCE if _distance == 0.0 else 0.0)
	var motion: Vector3 = fwd * step
	var ahead: Vector3 = _catcher.center + motion
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.4, FieldImpact.SOLID)
	var ground: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	if not ground.is_empty() and ground.normal.y > 0.75:
		var floor_at: Vector3 = ground.position
		motion.y = clampf(floor_at.y - wall.global_position.y, -step, step)
	_distance += step
	wall.global_position += motion
	_catcher.center += motion
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n in _struck:
			continue
		var at: Vector3 = FieldImpact.center(n)
		if not at.is_finite():
			continue
		var off: Vector3 = at - _catcher.center
		var depth: float = off.dot(fwd)
		if depth < -sweep or depth > 0.4 or absf(off.y) > HEIGHT * 0.5 + 0.25:
			continue
		if absf(off.dot(wall.global_basis.x)) > HALF_WIDTH + 0.28:
			continue
		if not FieldImpact.clear_path(player, _catcher.center, at):
			continue
		_struck.append(n)
		_slam(n, at, fwd)
	if _distance >= cfg.drive_range:
		stop()


func _slam(n: Node, at: Vector3, fwd: Vector3) -> void:
	var bank: float = float(caught) / shot_limit()
	var push: Vector3 = (fwd * cfg.launch_speed + Vector3.UP * cfg.launch_lift) * (1.0 + 0.35 * bank)
	var damage: float = cfg.base_damage + cfg.bonus_damage * bank
	var killed: bool = false
	if n is Enemy and not (n as Enemy).boss:
		var e: Enemy = n as Enemy
		e.launch(push, player, 0.4, cfg.launch_gravity, 72.0, 0.85, damage, push.length())
		killed = not e.alive
		if killed:
			e.body.fling_spin(push * 0.68, Vector3.UP.cross(fwd) * 3.6)
	else:
		# Bosses retain their existing stagger rules. Dogs have their own physics.
		FieldImpact.hit(n, player, damage, push, 1.0)
		killed = n is AttackDog and not (n as AttackDog).alive
	if killed:
		var smoke := Smolder.new()
		smoke.name = "WallSmoke"
		n.add_child(smoke)
		smoke.ignite(cfg.smoke_duration)
	var local: Vector3 = wall.to_local(at)
	_screen.set_shader_parameter(&"contact", Vector2(local.x, 1.0 - local.y))
	_impact = 1.0
	Fx._emit(&"sparks", at, -fwd, SPARK, 14, 0.85)
	Fx._emit(&"dust", at, fwd, Color(0.52, 0.48, 0.41, 0.5), 10, 0.9)
	Sfx.play_at(&"kr5_hit", at, 0.0, 0.06)
	player.add_shake(0.32)
	rumble(0.52, 0.8, 0.13)


func _on_stop() -> void:
	Ballistics.remove_catcher(_catcher)
	driving = false
	Sfx.play_at(&"bw6_stow", wall.global_position, -3.0)
