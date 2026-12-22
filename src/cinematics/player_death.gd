class_name PlayerDeath
extends Node
## The operative dies in third person (docs/design.md §5.11): the camera comes
## out of his head, he goes down the way he was hurt, and whoever killed him
## comes and finishes it his own way. The last shot stays until he's back.
##
## Whoever brings him back waits for it: `hold_off` for a countdown, `over`
## for a screen.

## The scene has started; `context`, `fall` and `finisher` say what it is.
signal started
## It has had its say, or was skipped. The last shot may still be up.
signal over

enum Phase { NONE, PENDING, PLAYING, LAST_SHOT }

var player: Player
var cfg: DeathConfig
var phase: Phase = Phase.NONE
var stage: CineStage
var context: DeathContext
var fall: DeathAct
## Null when nobody comes.
var finisher: DeathAct
## The preview and tests: play these.
var only_fall: StringName = &""
var only_finisher: StringName = &""
var _recent: Array[StringName] = []
var _shown: float = 0.0
var _left: float = -1.0
var _speed: Vector3
var _was: Array[bool] = [false, false, false]


func _ready() -> void:
	player = get_parent() as Player
	# After the stage has moved everybody.
	process_priority = 70
	player.died.connect(_on_died)
	player.respawned.connect(stop)


## The scene has the screen, and nobody should bring him back yet.
func is_playing() -> bool:
	return phase == Phase.PENDING or phase == Phase.PLAYING


## `left` seconds of a respawn countdown after another `delta`: it stands
## still while the scene plays, and doesn't dawdle after it.
func hold_off(left: float, delta: float) -> float:
	if is_playing():
		return left
	return -1.0 if phase == Phase.LAST_SHOT else left - delta


func _on_died() -> void:
	if not cfg.enabled or phase != Phase.NONE or player.piloting or player.operative == null or player.scene != null or not player.is_inside_tree():
		return
	phase = Phase.PENDING
	_speed = player.velocity
	_was = [not player.is_on_floor(), player.is_sliding(), player.operative.appearance.helmet_on]
	# Whoever did it is in the middle of his own frame.
	_begin.call_deferred()


func _begin() -> void:
	if phase != Phase.PENDING:
		return
	if not player.dead or not player.is_inside_tree() or player.scene != null:
		phase = Phase.NONE
		over.emit()
		return
	var c: DeathContext = DeathContext.new()
	context = c
	c.player = player
	c.cfg = cfg
	c.hurt = player.last_hurt
	c.velocity = _speed
	c.airborne = _was[0]
	c.sliding = _was[1]
	_find_killer(c)
	var origin: Vector3 = player.global_position
	stage = CineStage.make(player, origin, DeathGround.towards(c, origin))
	stage.return_to_eye = false
	stage.holds = true
	c.stage = stage
	player.enter_scene(stage)
	player.get_parent().add_child(stage)
	c.a = stage.add_actor(Puppet.for_player(player))
	player.operative.puppet = c.a
	c.coat = BloodCoat.new(player.operative.appearance)
	DeathGround.read(c)
	c.loose = c.airborne or c.sliding or c.edge or c.hurt.kind == &"blast"
	finisher = _pick(DeathFinishers.all(), only_finisher, func(f: DeathAct) -> bool: return not c.loose or f.needs == DeathContext.Ends.LIMP)
	c.ends = finisher.needs if finisher else DeathContext.Ends.LIMP
	fall = _pick(DeathFalls.all(), only_fall, func(_f: DeathAct) -> bool: return true)
	if c.enemy and (c.enemy.jet or c.enemy.mg):
		# In the air or behind the machine gun: he stays exactly where he is.
		c.enemy.set_physics_process(false)
		c.frozen = true
	elif c.enemy:
		c.enemy.enter_scene(true)
		c.k = stage.add_actor(Puppet.for_enemy(c.enemy))
		c.k.asleep = true
		c.k.blend_time = 0.22
	if c.mate:
		c.mate.enter_scene(true)
		c.m = stage.add_actor(Puppet.for_enemy(c.mate))
		c.m.asleep = true
		c.m.blend_time = 0.22
	if c.killer and not c.enemy:
		DeathBeasts.hold(c.killer)
	c.a.start_time = 0.22 + 0.4 * absf(_facing()) / 180.0
	stage.cam.keep.append(c.a.ref(&"head", Vector3(0.0, 0.2, 0.0)))
	stage.cam.keep.append(c.a.ref(&"hips"))
	fall.build.call(c)
	if finisher:
		finisher.build.call(c)
	else:
		DeathFinishers.alone(c)
	c.a.meet(stage)
	stage.played_out.connect(_last_shot, CONNECT_ONE_SHOT)
	stage.tree_exiting.connect(_clean_up, CONNECT_ONE_SHOT)
	phase = Phase.PLAYING
	_shown = 0.0
	stage.begin()
	started.emit()


## How far off the killer he was facing (degrees).
func _facing() -> float:
	return rad_to_deg(angle_difference(stage.yaw, player.yaw - PI))


# ------------------------------------------------------------------ who

func _find_killer(c: DeathContext) -> void:
	var who: Node3D = c.hurt.from()
	if not _able(who) or who.global_position.distance_to(player.global_position) > cfg.finisher_range:
		who = _nearest(cfg.stand_in_range, null)
	c.killer = who
	c.enemy = who as Enemy
	if c.enemy and randf() < cfg.mate_chance:
		var other: Enemy = _nearest(cfg.mate_range, who) as Enemy
		if other and other.config.weapon and not other.config.melee and not other.boss and other.config.mg_role == EnemyConfig.MgRole.NONE \
				and not other.jet and not other.config.grenadier:
			c.mate = other


static func _able(n: Node3D) -> bool:
	if n is Enemy:
		var e: Enemy = n as Enemy
		# A man who's out of the fight has left the group.
		return e.alive and e.is_in_group(&"enemies") and not e.in_scene and not e.clinched and not e.held and not e.engulfed and not e.launched and not e.melee_embedded \
				and not e.out_of_fight() and e.config.mg_role != EnemyConfig.MgRole.LOADER and not (e.boss and e.boss.is_down()) \
				and e.state not in [Enemy.State.COWER, Enemy.State.GUT] \
				and (e.mg == null or e.mg.is_deployed()) \
				and (e.has_gun or e.mg != null or e.config.melee or e.config.flamer or e.boss != null)
	if n is AttackDog:
		return (n as AttackDog).alive
	if n is HunterKiller:
		return (n as HunterKiller).operational() and not (n as HunterKiller).hacked
	return false


func _nearest(reach: float, but: Node3D) -> Node3D:
	var best: Node3D = null
	var best_d: float = reach
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var b: Node3D = n as Node3D
		if b == null or b == but or not _able(b) or absf(b.global_position.y - player.global_position.y) > 2.5:
			continue
		var d: float = b.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = b
	return best


func _pick(from: Array[DeathAct], only: StringName, also: Callable) -> DeathAct:
	var fit: Array[DeathAct] = []
	for f: DeathAct in from:
		if only != &"" and f.id == only:
			return f
		var ok: bool = f.fits.call(context) and also.call(f)
		if ok:
			fit.append(f)
	if only != &"" and only != &"none":
		push_warning("death: no such act %s" % only)
	if only == &"none" or fit.is_empty():
		return null
	var fresh: Array[DeathAct] = fit.filter(func(f: DeathAct) -> bool: return f.id not in _recent)
	if not fresh.is_empty():
		fit = fresh
	var total: float = 0.0
	for f: DeathAct in fit:
		total += f.weight
	var roll: float = randf() * total
	var got: DeathAct = fit[fit.size() - 1]
	for f: DeathAct in fit:
		roll -= f.weight
		if roll <= 0.0:
			got = f
			break
	_recent.append(got.id)
	while _recent.size() > cfg.remember:
		_recent.pop_front()
	return got


# ------------------------------------------------------------------ the end of it

func _process(delta: float) -> void:
	if phase == Phase.PLAYING:
		_shown += TimeControl.real_delta(delta)
		var skip: bool = _shown > cfg.skip_after and (Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"clinch"))
		if skip or _shown > cfg.longest:
			_done()
	elif phase == Phase.LAST_SHOT and _left > 0.0:
		_left -= TimeControl.real_delta(delta)


func _last_shot() -> void:
	if phase == Phase.PLAYING:
		get_tree().create_timer(cfg.linger, true, false, true).timeout.connect(func() -> void:
			if phase == Phase.PLAYING:
				_done())


func _done() -> void:
	phase = Phase.LAST_SHOT
	over.emit()


## The picture stays, the bars and the hidden HUD go: a screen is coming up over it.
func uncover() -> void:
	if is_instance_valid(stage):
		stage.uncover()


## Everything back the way the game had it (he's respawning, or the map is going).
func stop() -> void:
	if is_instance_valid(stage) and not stage.done:
		stage.end()
		_clean_up()
	elif phase == Phase.PENDING:
		phase = Phase.NONE


func _clean_up() -> void:
	if context == null:
		return
	var c: DeathContext = context
	context = null
	stage = null
	phase = Phase.NONE
	c.restore()
	for e: Enemy in [c.enemy, c.mate]:
		if is_instance_valid(e):
			e.leave_scene()
	if c.frozen and is_instance_valid(c.enemy):
		c.enemy.set_physics_process(true)
	if c.killer and is_instance_valid(c.killer) and not c.enemy:
		DeathBeasts.let_go(c.killer)
	if not is_instance_valid(player):
		return
	if player.operative:
		player.operative.puppet = null
	player.leave_scene()
	if player.is_inside_tree():
		player.camera().make_current()
		if player.operative:
			player.operative.back_in_eye()
