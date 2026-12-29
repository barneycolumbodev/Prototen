class_name WhipPractice
extends Node
## Optional, repeatable Sandbox drills. The three pads are ordinary HitboxPart
## targets, so every objective uses the actual moving filament.

const DRILLS: Array[String] = [
	"FIRST LASH", "RHYTHM", "REACH", "FREE STEERING", "ANGLE",
	"REVERSAL", "CURVED RETURN", "ON THE MOVE", "TWO SYSTEMS", "FREESTYLE",
]
const GUIDES: Array[String] = [
	"Centre a pad and tap RT. Connect on three separate lashes.",
	"Chain four lashes. Tap RT as the ticks close or hold RT.",
	"Touch all three pads. Each stands at a different distance.",
	"Hold LT. Sweep the right stick through each pad without using RT.",
	"Hold LT. Start at the side, above and on a diagonal. Tap RT each time.",
	"Hold LT. Extend the wire, then flick the stick back across the pad.",
	"Lash through a pad. Steer with LT mid-swing to touch a second pad on the same pass.",
	"Contact a pad while sliding or strafing.",
	"Connect with another augment running. Try a shield or RX-9.",
	"Mix moves freely for 30 seconds. Try a figure eight.",
]
const GOALS: Array[int] = [3, 4, 3, 3, 3, 1, 2, 1, 1, 30]
const BASE := Vector3(0, 0, 12)
const TEMPO: float = 0.70

class Pad:
	extends Node3D
	var material := StandardMaterial3D.new()
	var glow: float

	func _ready() -> void:
		var zone := HitboxPart.new()
		zone.target = self
		zone.collision_layer = Ballistics.LAYER_HITBOX
		zone.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = 0.30
		cs.shape = shape
		zone.add_child(cs)
		add_child(zone)
		var face := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = shape.radius
		sphere.height = shape.radius * 2
		sphere.radial_segments = 16
		sphere.rings = 8
		face.mesh = sphere
		material.albedo_color = Color(0.02, 0.14, 0.19)
		material.metallic = 0.55
		material.emission_enabled = true
		material.emission = RunUi.C_ACCENT
		material.emission_energy_multiplier = 0.40
		face.material_override = material
		add_child(face)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.32
		torus.outer_radius = 0.35
		torus.ring_segments = 20
		torus.rings = 12
		ring.mesh = torus
		ring.rotation.x = PI * 0.5
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = RunUi.C_ACCENT
		ring.material_override = paint
		add_child(ring)

	func on_part_hit(_part: HitboxPart, hit: BallisticHit) -> void:
		glow = 0.20
		EventBus.target_hit.emit(&"hit", hit)

	func _process(delta: float) -> void:
		if glow > 0:
			glow = maxf(0, glow - delta)
			material.emission_energy_multiplier = 0.40 + glow * 10.0


var room: TestRoom
var whip: Whip
var stage: int = -1
var count: int
var card: PromptCard
var pads: Array[Pad] = []
var _hold: float
var _clock: float
var _last_lash: float
var _last_scored: int
var _targets: Dictionary[int, bool] = {}
var _curving: bool
var _reverse_until: float
var _total: int
var _unique: Dictionary[int, bool] = {}
var _cracks: int
var _directions: Dictionary[int, bool] = {}
var _curves: int
var _peak: float
var _flow: float
var _longest: float


func _ensure_card() -> void:
	if card:
		return
	card = PromptCard.new()
	add_child(card)


func _process(delta: float) -> void:
	var p: Player = room.player
	var right: Node = p.hands.get(&"right")
	var w: Whip = right as Whip
	if room.wave_mode.running or room.boot_camp or not w or w.state != ActivePart.State.ACTIVE or p.dead or (stage >= 0 and w != whip):
		if stage >= 0:
			stop()
		_hold = 0.0
		if card:
			card.dismiss()
		return
	if not w.can_input():
		_hold = 0.0
		return
	var real: float = TimeControl.real_delta(delta)
	if stage < 0 and p.global_position.distance_to(BASE) > 2.25:
		if card:
			card.dismiss()
		_hold = 0.0
		return
	_ensure_card()
	if stage < 0 and not card.is_presented():
		card.heading = "SANDBOX   /   MW-7"
		card.title = "Whip practice"
		card.body = "Hold X to start ten optional drills. Face the range from the starting line."
		card.hint = ""
		card.progress = -1.0
		card.present()
	if not Input.is_action_pressed(&"reload"):
		_hold = 0.0
	elif _hold >= 0.0:
		_hold += real
		if _hold >= 0.55:
			_hold = -1.0
			if stage < 0:
				start(w)
			else:
				stop()
			return
	if stage < 0 or stage >= DRILLS.size():
		return
	_clock += real
	_peak = maxf(_peak, whip.tip_speed())
	_flow = _flow + real if whip.controller.manual and whip.controller.damaging() else 0.0
	_longest = maxf(_flow, _longest)
	if stage == 9 and floori(_clock) > count:
		_score(floori(_clock))


func start(w: Whip) -> void:
	if stage >= 0:
		return
	_ensure_card()
	whip = w
	_total = 0
	_cracks = 0
	_curves = 0
	_peak = 0.0
	_longest = 0.0
	_flow = 0.0
	_unique.clear()
	_directions.clear()
	whip.contacted.connect(_contact)
	whip.lash_started.connect(_lash)
	whip.reversal.connect(_reverse)
	whip.takeover.connect(_curve)
	for offset: Vector3 in [Vector3(-1.3, 1.37, -2.1), Vector3(0, 1.55, -3.0), Vector3(1.65, 1.66, -3.65)]:
		var pad := Pad.new()
		add_child(pad)
		pad.global_position = BASE + offset
		pads.append(pad)
	stage = -1
	_next()


func stop() -> void:
	if stage < 0:
		return
	if is_instance_valid(whip):
		whip.contacted.disconnect(_contact)
		whip.lash_started.disconnect(_lash)
		whip.reversal.disconnect(_reverse)
		whip.takeover.disconnect(_curve)
	for pad: Pad in pads:
		pad.queue_free()
	pads.clear()
	whip = null
	stage = -1
	card.dismiss()


func _next() -> void:
	stage += 1
	count = 0
	_clock = 0.0
	_last_lash = -10
	_last_scored = -1
	_curving = false
	_reverse_until = -1.0
	_targets.clear()
	card.flash()
	card.hint = "Hold X to leave"
	if stage == DRILLS.size():
		card.heading = "MW-7   /   PRACTICE COMPLETE"
		card.title = "%d contacts   ·   %d pads" % [_total, _unique.size()]
		card.body = "Peak %.0f m/s   ·   %d cracks\n%d directions   ·   %d redirects\nLongest manual pass %.1f s" % [
				_peak, _cracks, _directions.size(), _curves, _longest]
		card.progress = 1.0
		card.present()
		return
	card.title = DRILLS[stage]
	card.body = GUIDES[stage]
	if stage == 8 and not _has_partner():
		card.body = "No second system installed. Connect once to continue."
	_score(0)


func _score(value: int) -> void:
	count = value
	if count >= GOALS[stage]:
		_next()
		return
	card.heading = "MW-7   /   %02d OF 10       %d / %d" % [stage + 1, count, GOALS[stage]]
	card.progress = float(count) / GOALS[stage]
	card.present()


func _lash(direction: Vector2, directional: bool) -> void:
	if stage >= DRILLS.size():
		return
	_directions[roundi(direction.angle() / (PI / 4.0)) & 7] = true
	if stage == 1:
		_score(count + 1 if _clock - _last_lash < TEMPO else 1)
	elif stage == 4 and directional:
		var x: float = absf(direction.x)
		_targets[0 if x > 0.92 else (1 if x < 0.38 else 2)] = true
		_score(_targets.size())
	elif stage == 6:
		_targets.clear()
		_curving = false
		_score(0)
	_last_lash = _clock


func _curve() -> void:
	_curves += 1
	_curving = true


func _reverse() -> void:
	_reverse_until = _clock + 0.35


func _contact(target: Node, _at: Vector3, manual: bool, precision: bool) -> void:
	if not target is Pad or stage >= DRILLS.size():
		return
	var key: int = target.get_instance_id()
	_unique[key] = true
	_total += 1
	if precision:
		_cracks += 1
	match stage:
		0:
			if not manual and _last_scored != whip.controller.attack_count:
				_last_scored = whip.controller.attack_count
				_score(count + 1)
		2, 3:
			if stage == 2 or manual:
				_targets[key] = true
				_score(_targets.size())
		5:
			if manual and _clock <= _reverse_until:
				_next()
		6:
			if _clock - _last_lash <= 0.65:
				_targets[key] = true
				_score(_targets.size() if _curving and manual else 1)
		7:
			var p: Player = room.player
			if p.is_sliding() or absf(p.global_basis.x.dot(p.velocity)) >= 1.0:
				_next()
		8:
			if not _has_partner():
				_next()
				return
			for other: ActivePart in room.player.augments.parts.values():
				if other != whip and other.is_running():
					_next()
					return


func _has_partner() -> bool:
	for part: ActivePart in room.player.augments.parts.values():
		if part != whip and not part.is_offline() and part.hand() != &"right":
			return true
	return false
