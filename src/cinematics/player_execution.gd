class_name PlayerExecution
extends Node
## RB on a man who's given up (docs/design.md §5.10). One continuous
## third-person take, chosen by weapon, installed hardware and surroundings.

signal started(move: ExecMove)
signal finished(move: ExecMove)

var player: Player
var cfg: ExecutionConfig
var stage: CineStage
var context: ExecContext
var move: ExecMove
var _recent: Array[StringName] = []
var _grace: float = -1.0
var _was_invulnerable: bool = false
static var _moves: Array[ExecMove] = []


func _ready() -> void:
	player = get_parent() as Player


static func moves() -> Array[ExecMove]:
	if _moves.is_empty():
		_moves.append_array(ExecGuns.moves())
		_moves.append_array(ExecBlades.moves())
		_moves.append_array(ExecBare.moves())
		_moves.append_array(ExecParts.moves())
		_moves.append_array(ExecGrapples.moves())
		_moves.append_array(ExecArsenal.moves())
		_moves.append_array(ExecPlaces.moves())
	return _moves


static func find(id: StringName) -> ExecMove:
	for m: ExecMove in moves():
		if m.id == id:
			return m
	return null


func is_running() -> bool:
	return stage != null


## Broken: on his knees, curled up, holding his guts in, or crawling away.
static func is_broken(e: Enemy) -> bool:
	if e == null:
		return false
	match e.state:
		Enemy.State.SURRENDER, Enemy.State.COWER, Enemy.State.CRAWL, Enemy.State.GUT:
			return e.alive and not e.boss and not e.in_scene and not e.clinched and not e.held \
					and not e.engulfed and not e.melee_embedded and not e.nailed and not e.launched
	return false


## The broken man in reach and in front, or null.
func target() -> Enemy:
	if is_running() or player.dead or player.piloting or not player.is_on_floor() or not player.operative:
		return null
	var me: Vector3 = player.global_position
	var ahead: Vector3 = -player.global_basis.z
	var best: Enemy = null
	var best_cost: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"triad"):
		var e: Enemy = n as Enemy
		if not is_broken(e):
			continue
		var to: Vector3 = e.global_position - me
		if absf(to.y) > 0.9:
			continue
		to.y = 0.0
		var d: float = to.length()
		if d > cfg.reach:
			continue
		var angle: float = rad_to_deg(ahead.angle_to(to)) if d > 0.4 else 0.0
		if angle > cfg.cone_deg * 0.5:
			continue
		var cost: float = angle + d * 14.0
		if cost < best_cost and _clear_to(e):
			best_cost = cost
			best = e
	return best


func _clear_to(e: Enemy) -> bool:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(player.camera().global_position, e.body.chest_position(), Ballistics.LAYER_WORLD)
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ------------------------------------------------------------------ choosing

func choose(c: ExecContext, category_roll: float = randf()) -> ExecMove:
	var hands: Array[ExecMove] = []
	var equipment: Array[ExecMove] = []
	for m: ExecMove in moves():
		if m.matches(c):
			if m.pillar == ExecMove.Pillar.BARE:
				hands.append(m)
			elif _pillar_weight(m.pillar) > 0.0:
				equipment.append(m)
	# Roll before applying the history. Even an exhausted bare pool keeps
	# its share against a weapon with three different installed combos.
	var bare: bool = equipment.is_empty() or (not hands.is_empty() and category_roll < cfg.unarmed_chance)
	var fit: Array[ExecMove] = hands if bare else equipment
	var fresh: Array[ExecMove] = fit.filter(func(m: ExecMove) -> bool: return m.id not in _recent)
	if not fresh.is_empty():
		fit = fresh
	elif fit.size() > 1 and not _recent.is_empty():
		# Even a small pool should alternate instead of immediately
		# repeating its last move once every option is in the history.
		fit = fit.filter(func(m: ExecMove) -> bool: return m.id != _recent.back())
	# Each kind is as likely as its weight says, however many moves it has.
	var kinds: Dictionary[int, float] = {}
	for m: ExecMove in fit:
		kinds[m.pillar] = kinds.get(m.pillar, 0.0) + m.weight_for(c)
	var total: float = 0.0
	for k: int in kinds:
		total += _pillar_weight(k)
	var roll: float = randf() * total
	for k: int in kinds:
		roll -= _pillar_weight(k)
		if roll <= 0.0:
			var inner: float = randf() * kinds[k]
			for m: ExecMove in fit:
				if m.pillar == k:
					inner -= m.weight_for(c)
					if inner <= 0.0:
						return m
	return fit[0] if not fit.is_empty() else null


func _pillar_weight(k: int) -> float:
	match k:
		ExecMove.Pillar.GUN:
			return cfg.gun_weight
		ExecMove.Pillar.BLADE:
			return cfg.blade_weight
		ExecMove.Pillar.PART:
			return cfg.part_weight
		ExecMove.Pillar.PLACE:
			return cfg.place_weight
	return 1.0


# ------------------------------------------------------------------ playing

## RB. `only` picks the move (the preview and tests). False if nothing fits.
func begin(e: Enemy, only: StringName = &"") -> bool:
	if is_running() or not is_instance_valid(e):
		return false
	context = ExecContext.read(player, e)
	move = find(only) if only != &"" else choose(context)
	if move == null or (only != &"" and not move.matches(context)):
		return false
	_recent.append(move.id)
	while _recent.size() > cfg.remember:
		_recent.pop_front()
	var to: Vector3 = e.global_position - player.global_position
	to.y = 0.0
	if to.length() < 0.05:
		to = -player.global_basis.z
	var origin: Vector3 = e.global_position
	_was_invulnerable = player.invulnerable if _grace < 0.0 else _was_invulnerable
	_grace = -1.0
	player.invulnerable = true
	stage = CineStage.make(player, origin, to)
	player.enter_scene(stage)
	e.enter_scene()
	player.get_parent().add_child(stage)
	context.stage = stage
	context.a = stage.add_actor(Puppet.for_player(player))
	context.v = stage.add_actor(Puppet.for_enemy(e))
	e.body.set_puppet(true)
	player.operative.puppet = context.a
	context.v.blend_time = 0.22
	move.build.call(context)
	context.a.meet(stage)
	context.v.meet(stage)
	stage.finished.connect(_on_finished, CONNECT_ONE_SHOT)
	stage.tree_exiting.connect(_on_gone, CONNECT_ONE_SHOT)
	stage.begin()
	started.emit(move)
	return true


func _on_finished() -> void:
	if not is_instance_valid(player) or player.dead:
		return
	player.heal(player.max_health() * cfg.heal)
	for part: ActivePart in player.augments.all_actives():
		part.advance_cooldown(cfg.recharge)


## However it ended: everybody back on his own feet.
func _on_gone() -> void:
	if stage == null:
		return
	stage = null
	_grace = cfg.grace
	var e: Enemy = context.victim
	if is_instance_valid(e):
		if e.alive:
			e.in_scene = true
		e.leave_scene()
	if is_instance_valid(player):
		if player.operative:
			player.operative.puppet = null
		player.leave_scene()
	finished.emit(move)


func _process(delta: float) -> void:
	if _grace >= 0.0:
		_grace -= delta
		if _grace < 0.0 and stage == null:
			player.invulnerable = _was_invulnerable
