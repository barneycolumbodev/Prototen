class_name SurvivalDirector
extends RollingSpawner
## Survival waves on an open map (docs/design.md §8.6). Each wave's men
## (SurvivalWaves.compose) come in one after another at spawn points the
## player can't see, like the rolling spawns, never more than `max_alive`
## at once: a big wave is fought as reinforcements arrive. A wave is over
## when its queue is empty and nobody is left fighting; the surrendered and
## crawling are cleared away. Dying doesn't restart anything here:
## SurvivalRun ends the run.

signal wave_cleared(wave: int)
## A boss wave's boss arrived (his entrance starts now).
signal boss_arrived(boss: Enemy)

var survival: SurvivalConfig
var wave: int = 0
## Men still to come in this wave.
var queue: Array[String] = []
var in_wave: bool = false
## This wave's boss (docs/design.md §8.7), or null.
var boss: Enemy
var objective: WaveObjective
var objective_completed: bool = false
## Plays his entrance (off in tests that drive the fight directly).
var boss_intro: bool = true
var _last_left: int = -2
var _tall_retries := 0


## Sets up the squad and cover; no one comes until begin_wave().
func start() -> void:
	if running:
		return
	running = true
	_build_squad()
	kills = 0
	spawned_total = 0
	wave = 0
	for e: WaveEnemy in survival.roster:
		if e.role != AttackDog.ROLE and e.role not in HunterKiller.ROLES:
			enemy_config(e.role)
		if e.first_wave <= 2:
			_fill_looks(e.role, LOOKS_AHEAD + 2)
	enemy_config("mg42_loader")
	AttackDog.prefetch()
	var men: Array[String] = []
	for role: String in _configs:
		men.append(role)
	_warm_up(men)
	for b: String in survival.bosses:
		_fill_looks(b, 1)
	VoiceBank.preload_all()


func begin_wave(n: int) -> void:
	wave = n
	objective_completed = false
	if SurvivalWaves.theme(n) != "":
		objective = WaveObjective.new()
		objective.setup(n, survival, player)
		add_child(objective)
	queue = SurvivalWaves.compose(n, survival, _rng)
	in_wave = true
	_timer = 1.2
	_tall_retries = 0
	_last_left = -2
	# Looks for this wave's roles start baking now.
	var seen: Array[String] = []
	for r: String in queue:
		if r not in seen:
			seen.append(r)
			_fill_looks(r, LOOKS_AHEAD + mini(queue.count(r), 4))
			if r == "mg42_gunner" and "mg42_loader" not in seen:
				seen.append("mg42_loader")
				_fill_looks("mg42_loader", LOOKS_AHEAD + mini(queue.count(r), 4))
	EventBus.wave_changed.emit(wave, -1)
	var role: String = survival.boss_for(n)
	if role != "":
		_bring_boss(role)


## The boss drops in front of the operative (his entrance, BossIntro); his
## escorts come in after it.
func _bring_boss(role: String) -> void:
	var e: Enemy = Enemy.new()
	_dress(e, role)
	squad.add(e)
	level.add_child(e)
	var at: Vector3 = BossIntro.find_landing(player, e.config.boss)
	# Nowhere to drop in from (indoors, away from the atrium): a map may bring
	# him another way (the hotel: down in a lift). Otherwise the fallback spot.
	var arrived: bool = false
	if not at.is_finite() and level.has_method(&"boss_arrival"):
		var via: Vector3 = level.call(&"boss_arrival", player, e)
		if via.is_finite():
			at = via
			arrived = true
	if not at.is_finite():
		at = BossIntro.pick_landing(player, e.config.boss)
	e.global_position = at + Vector3.UP * 0.05
	var to: Vector3 = player.global_position - at
	e.face(atan2(to.x, to.z))
	e.awareness = 1.0
	e.last_known = player.global_position
	blobs.track(e)
	e.died.connect(func(_x: Enemy) -> void:
		kills += 1)
	enemies.append(e)
	spawned_total += 1
	boss = e
	if boss_intro and not arrived:
		var intro: BossIntro = BossIntro.new()
		intro.name = "BossIntro"
		intro.boss = e
		intro.player = player
		intro.landing = at
		level.add_child(intro)
	else:
		e._enter(Enemy.State.COMBAT)
		if arrived:
			e.boss.callout("intro")
	_timer = survival.boss_escort_delay if boss_intro else 1.2
	boss_arrived.emit(e)


func _spawn_bias(at: Vector3) -> float:
	if queue.is_empty():
		return 0.0
	var role: String = queue[0]
	if role == "marksman":
		# Favour a high start and a long approach without relaxing hidden spawns.
		return clampf((at.y - player.global_position.y) * 0.7, -1.5, 4.0) + minf(at.distance_to(player.global_position) / 20.0, 2.0)
	if survival.lift_bias > 0 and role in ["bruiser", "shield_man", "enforcer"] and level.has_method(&"lift_at"):
		return survival.lift_bias if level.call(&"lift_at", at) != null else 0.0
	return 0.0


## This wave's, in the order they come.
func _stock_roles() -> Array:
	var out: Array[String] = []
	for role: String in queue:
		if role not in out:
			out.append(role)
		if role == "mg42_gunner" and "mg42_loader" not in out:
			out.append("mg42_loader")
	return out


func left() -> int:
	var q: int = 0
	for r: String in queue:
		q += 2 if r == "mg42_gunner" else 1
	return fighting() + q


func _process(delta: float) -> void:
	if not running or not in_wave:
		return
	if not queue.is_empty():
		_timer -= delta
		var need: int = 2 if queue[0] == "mg42_gunner" else 1
		if _timer <= 0.0 and alive() + need <= config.max_alive:
			var tall := queue[0] in HunterKiller.ROLES
			# One machine at a time. The one that's in, yours included, keeps the slot.
			var i := -1 if tall and _hunter_alive() else pick_spawn(true, tall)
			# A concealed doorway can fit a man but never a turbine frame.
			# Keep sending the rest of the squad while waiting for a tall slot.
			if tall and i < 0:
				_tall_retries += 1
				if queue.size() > 1:
					queue.append(queue.pop_front())
				elif _tall_retries >= 12:
					queue[0] = "enforcer"
					_stock_pending = true
			if i >= 0:
				var role: String = queue.pop_front()
				if role == HunterKiller.ROLE and wave % 2 == 1:
					role = HunterKiller.AIR_ROLE
				_spawn_role(role, spawn_points[i])
				_timer = config.spawn_gap
			else:
				_timer = 0.3
		_stock_up()
	var n: int = left()
	if n == 0:
		# The last kill can land before the camera hands back. Give the
		# execution its full time before the terminal pauses the world.
		if get_tree().has_group(&"boss_cinematic"):
			return
		var beast := hunter as Ravager if _hunter_alive() else null
		if beast and beast.kills.busy():
			return
		in_wave = false
		clear_out()
		EventBus.wave_changed.emit(wave, 0)
		wave_cleared.emit(wave)
		return
	if n != _last_left and _timer < 1.0:
		_last_left = n
		EventBus.wave_changed.emit(wave, n)


## End of a wave: the surrendered and crawling go, bodies beyond the cap go.
func clear_out() -> void:
	if _hunter_alive() and hunter.hacked:
		if hunter is Ravager:
			(hunter as Ravager).spend()
		else:
			hunter.end_hack()
			hunter.queue_free()
		hunter = null
	_clear_objective()
	for e: Enemy in enemies.duplicate():
		if is_instance_valid(e) and e.alive and e.out_of_fight():
			enemies.erase(e)
			e.queue_free()
	if is_inside_tree():
		for n: Node in get_tree().get_nodes_in_group(&"mg_emplacements"):
			if is_instance_valid(n):
				n.queue_free()
	_cleanup()


## Stops sending men (the run is over); those in the street stay.
func halt() -> void:
	_clear_objective()
	queue.clear()
	in_wave = false


func _clear_objective() -> void:
	if objective:
		objective_completed = objective.completed
		objective.cleanup()
		objective.queue_free()
		objective = null
	if is_instance_valid(player) and player.body:
		player.body.emp_left = 0.0
	if is_inside_tree():
		get_tree().call_group(&"emp_charges", &"queue_free")


func _on_player_died() -> void:
	halt()
