class_name FuelHose
extends Node
## The flamethrower in the hands (docs/design.md §4.18): its two grip levers,
## the match flame at the nozzle, the ignition cylinder that heats up, and the
## sound of it: a roar while lit fuel pours, a hiss while it pours unlit.
## Owned by PlayerWeapon, which says each frame whether it's pouring.

const FLAME: Shader = preload("res://src/vfx/nozzle_flame.gdshader")
const POOL: Texture2D = preload("res://assets/vfx/fire/fire_pool.png")
## Fade of the two voices, dB a second in and out.
const FADE_IN: float = 260.0
const FADE_OUT: float = 150.0
const SILENT: float = -60.0

## 0..1: how hot the ignition cylinder is.
var heat: float = 0.0
var pouring: bool = false
var valve: float = 0.0
var igniter: float = 0.0
var _now: float = 0.0
var _lick: float = 0.0
var _flame: MeshInstance3D
var _mat: ShaderMaterial
var _rig: ViewmodelRig
var _roar: AudioStreamPlayer
var _hiss: AudioStreamPlayer
var _was_lit: bool = false


func _ready() -> void:
	_roar = _voice()
	_hiss = _voice()


func _voice() -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.bus = &"SFX"
	p.volume_db = SILENT
	add_child(p)
	return p


## `pour`: the valve is open and fuel is leaving; `lit`: the igniter burns;
## `charged`: there is fuel in the tank; `hard`: Overpressure.
func update(delta: float, rig: ViewmodelRig, d: WeaponData, pour: bool, lit: bool, charged: bool, hard: bool) -> void:
	_now += delta
	if pour != pouring:
		if pour:
			Sfx.play_weapon(d, &"ignite" if lit else &"open", -2.0 if lit else -6.0)
		elif charged:
			Sfx.play_weapon(d, &"stop", -5.0)
	elif pour and lit and not _was_lit:
		Sfx.play_weapon(d, &"ignite", 0.0)
	if lit and not _was_lit and not pour and charged:
		# The igniter alone: a hand's length of flame that lights fuel right in front of you.
		Sfx.play_weapon(d, &"igniter", -5.0)
		EventBus.heat.emit(rig.global_transform * d.muzzle_point + rig.global_basis.x.normalized() * 0.9, 0.9)
	pouring = pour
	_was_lit = lit
	valve = move_toward(valve, 1.0 if pour else 0.0, delta * 14.0)
	igniter = move_toward(igniter, 1.0 if lit and charged else 0.0, delta * 14.0)
	rig.set_fuel_levers(valve, igniter, d)
	heat = clampf(heat + delta * (0.16 if pour and lit else -0.09), 0.0, 1.0)
	rig.set_glow(d.glow_color, lerpf(d.glow_energy.x, d.glow_energy.y, heat * heat))
	_show_flame(delta, rig, d, lit and charged)
	_mix(delta, _roar, d, &"roar", pour and lit, 1.5 if hard else 0.0, 1.07 if hard else 1.0)
	_mix(delta, _hiss, d, &"spray", pour and not lit, -5.0, 1.0)


## Another gun is in the hands.
func shut() -> void:
	if pouring or _roar.playing or _hiss.playing or (_flame and _flame.visible):
		pouring = false
		_was_lit = false
		_roar.stop()
		_hiss.stop()
		if is_instance_valid(_flame):
			_flame.visible = false


func _show_flame(delta: float, rig: ViewmodelRig, d: WeaponData, on: bool) -> void:
	if not is_instance_valid(_flame) or _rig != rig:
		if is_instance_valid(_flame):
			_flame.queue_free()
		_rig = rig
		_flame = MeshInstance3D.new()
		_flame.name = "NozzleFlame"
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		_mat = ShaderMaterial.new()
		_mat.shader = FLAME
		_mat.set_shader_parameter(&"pool", POOL)
		quad.material = _mat
		_flame.mesh = quad
		_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(_flame)
		_flame.position = d.muzzle_point + Vector3(0.004, -0.008, 0.0)
	_flame.visible = on and Fx.enabled
	_lick = move_toward(_lick, 1.0 if pouring and on else 0.0, delta * 12.0)
	if _flame.visible:
		_mat.set_shader_parameter(&"now", _now)
		_mat.set_shader_parameter(&"strength", _lick)


func _mix(delta: float, p: AudioStreamPlayer, d: WeaponData, name_: StringName, on: bool, db: float, pitch: float) -> void:
	var goal: float = db + d.shot_volume_db if on else SILENT
	if on and not p.playing:
		var takes: Array = Sfx.bank(Sfx.weapon_bank(d, name_))
		if takes.is_empty():
			return
		var take: AudioStream = takes[0]
		p.stream = looped(take)
		p.volume_db = -24.0
		p.play(randf() * 2.0)
	p.volume_db = move_toward(p.volume_db, goal, delta * (FADE_IN if on else FADE_OUT))
	p.pitch_scale = clampf(pitch * lerpf(1.0, Engine.time_scale, 0.6), 0.3, 1.5)
	if not on and p.playing and p.volume_db <= SILENT + 1.0:
		p.stop()


## The take, looping from end to end.
static func looped(stream: AudioStream) -> AudioStream:
	var wav: AudioStreamWAV = stream as AudioStreamWAV
	if wav and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		wav.loop_begin = 0
		wav.loop_end = floori(wav.get_length() * wav.mix_rate)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream
