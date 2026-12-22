class_name SwitchbackFeedback
extends CanvasLayer
## Both ends of the transfer run on the same real-time clock as the dial.
## All meshes and shaders are reused, including while RX-9 is running.

var part: Switchback
var arm: ArmRig
var _flash := ColorRect.new()
var _ends: Array[MeshInstance3D] = []
var _age := INF
## 0 = the cuff is out of view, 1 = up beside the gun.
var _rise := 0.0
var fov := 0.0


func _ready() -> void:
	layer = 3
	arm = ArmRig.make(part.player, part.cfg.scene, part.cfg.viewmodel, "SwitchbackRig")
	arm.model.rotation.x = deg_to_rad(part.cfg.wrist_roll_deg)
	Sfx.bank(&"xs4_swap")
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/augments/active/switchback/transit.gdshader")
	_flash.material = mat
	add_child(_flash)
	var shell := CylinderMesh.new()
	shell.radial_segments = 32
	shell.rings = 1
	shell.cap_top = false
	shell.cap_bottom = false
	for i: int in 2:
		var end := MeshInstance3D.new()
		end.top_level = true
		end.mesh = shell
		end.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var field := ShaderMaterial.new()
		field.shader = preload("res://src/augments/active/switchback/field.gdshader")
		field.set_shader_parameter(&"reverse", i == 1)
		end.material_override = field
		part.add_child(end)
		_ends.append(end)
	clear()
	part.state_changed.connect(func(_s: ActivePart.State) -> void: set_process(true))


## The arm lives under the camera, not under the part.
func _exit_tree() -> void:
	if is_instance_valid(arm):
		arm.queue_free()


func clear() -> void:
	_age = INF
	_rise = 0.0
	fov = 0.0
	arm.hide()
	_flash.hide()
	for end: MeshInstance3D in _ends:
		end.hide()
	set_process(false)


func fire(from: Vector3, to: Vector3) -> void:
	_age = 0.0
	set_process(true)
	Sfx.play_ui(&"xs4_swap", -1.0, 0.02)
	if Fx.enabled:
		_flash.show()
		for i: int in 2:
			var at := from if i == 0 else to
			_ends[i].global_position = at + Vector3.UP
			_ends[i].show()
			Fx._emit(&"sparks", at + Vector3.UP * 0.16, Vector3.UP, Color(0.18, 0.87, 1), 12, 1.6)


## This is purely a support-hand animation. Never interrupt firing, take
## a hand away from another augment or draw over a scope or a second gun.
func show_arm() -> bool:
	if _rise <= 0.0:
		return false
	var p := part.player
	var gun := p.weapon()
	return not p.hands.has(&"left") and not p.clinch.hand_out() and not gun.akimbo_active() \
			and not gun.is_melee_stowed() and p.melee.gun_away() <= 0.0 and gun.scope_amount() <= 0.0


## Up while LB is held, through the dial's half turn, then down.
func _process(delta: float) -> void:
	var dt := TimeControl.real_delta(delta)
	_age += dt
	var t := _age / part.cfg.recover_time
	var up := part.is_running() or t < 0.58
	_rise = move_toward(_rise, 1.0 if up else 0.0, dt / (part.cfg.raise_s if up else part.cfg.recover_time * 0.42))
	if _rise <= 0.0 and t >= 1.0 and not part.is_running():
		clear()
		return
	arm.visible = show_arm()
	if arm.visible:
		var rise := smoothstep(0.0, 1.0, _rise)
		var turn := minf(t, 1.0)
		var tilt := Basis(Vector3.FORWARD, (1.0 - rise) * 0.35 - 0.06 * sin(turn * TAU))
		arm.extra = Transform3D(tilt, Vector3(-0.06 * (1.0 - rise), -0.33 * (1.0 - rise), 0))
		arm.seek(turn if t < 1.0 else 0.0)
		arm.tick(dt, 1.0, part.player)
	var k := minf(_age / part.cfg.pulse_s, 1.0)
	fov = part.cfg.fov_deg * (1.0 - k) * (1.0 - k) * part.player.fov_scale
	if _flash.visible:
		(_flash.material as ShaderMaterial).set_shader_parameter(&"phase", k)
		_flash.visible = k < 1.0
		for end: MeshInstance3D in _ends:
			end.scale = Vector3(1.0 + k * 0.86, 1.04, 1.0 + k * 0.86)
			(end.material_override as ShaderMaterial).set_shader_parameter(&"phase", k)
			end.visible = k < 1.0
