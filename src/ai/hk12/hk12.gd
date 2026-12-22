class_name HK12
extends HK09
## The heavy destroyer's body. Boots instead of springs, both hands on a
## hammer: every close attack is a whole-body clip (motion.py), not arm IK.

## Seconds into each clip that the hammer lands, as authored in motion.py.
const BLOWS: Dictionary[StringName, float] = {&"Sweep": 0.72, &"Slam": 0.95}
## When the knee hits the floor in Collapse.
const KNEEL := 0.62

var clip := &""
var _tempo := 1.0


func _init() -> void:
	paces = [0.95, 0.0, 5.4, 5.4]
	releases = [10.0 / 60, 0.0, 12.0 / 60, 12.0 / 60]
	landings = [&"hk12_step", &"", &"hk12_step", &"hk12_step"]
	_jet_at = Vector3(0.06, -0.26, -0.20)
	_cell_at = Vector3(0.0535, -0.037, 0.350)
	_shell_name = "HK-12"


func _ready() -> void:
	super()
	Sfx.bank(&"hk12_step")


func busy() -> bool:
	return super() or not clip.is_empty()


## Start a hammer blow so that it lands `windup` seconds from now.
func strike(blow: StringName, windup: float) -> void:
	_play(Mode.WALK)
	clip = blow
	_tempo = BLOWS[blow] / windup
	_player.play(blow, 0.14)
	_player.advance(0.0)


func walk() -> void:
	clip = &""
	super()


func advance_gait(delta: float, travel: bool = false) -> void:
	if clip.is_empty():
		super(delta, travel)
	elif delta > 0.0:
		_elapsed += delta
		_player.advance(delta * _tempo)


## Down on one knee behind the hammer. Shut down or dead, it goes the same way.
func collapse() -> void:
	blackout()
	rotation.x = 0.0
	_folded.clear()
	_play(Mode.WALK)
	clip = &"Collapse"
	_tempo = 1.0
	_player.play(clip, 0.12)
	_player.advance(0.0)
	_vent()
	Sfx.play_at(&"impact_metal", global_position + Vector3.UP, 3.0)


func fold(delta: float) -> void:
	var length := _player.get_animation(&"Collapse").length
	if _elapsed >= length:
		return
	var before := _elapsed
	advance_gait(delta)
	if before < KNEEL and _elapsed >= KNEEL:
		Sfx.play_at(&"hk12_slam", global_position, -1.0)
	if _elapsed >= length:
		for i: int in _skeleton.get_bone_count():
			_folded.append(_skeleton.get_bone_pose(i))
		# Rise to a neutral walk.
		_player.play(&"Walk", 0.0)
		_player.advance(0.0)
		_upright.clear()
		for i: int in _skeleton.get_bone_count():
			_upright.append(_skeleton.get_bone_pose(i))
		_blend_fold(1.0)
