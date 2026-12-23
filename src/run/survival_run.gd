class_name SurvivalRun
extends Node
## A Survival 2.0 run on a map (docs/design.md §8; Plan 2026 W2): puts the
## RunState's body and finite-reserve guns on the player, runs waves
## (SurvivalDirector), tracks Creds & style bonuses, drops adaptive AmmoPouches,
## opens the 4-tab Between-Wave Field Terminal (TerminalScreen) with Boss
## Hardware Core choices, and persists records to RunProfile on death or extraction.
## Named "Survival" in the scene (the pause menu hides map/enemy toggles).
##
## The level sets `level`, `player`, `spawn_config`, `spawn_points` and
## `cover_regions`, then calls begin(doctrine, gun, active).

signal run_over(state: RunState)
signal wave_started(wave: int, roles: Array[String], boss: String)
signal wave_finished(breather: StringName, next_wave: int)
signal boss_defeated

const BETWEEN_WAVE_HEAL_FRAC: float = 0.45

var config: SurvivalConfig = preload("res://data/run/survival.tres")
var level: Node3D
var player: Player
var spawn_config: RollingSpawnConfig
var spawn_points: Array[Vector3] = []
var cover_regions: Array = []

var state: RunState
var director: SurvivalDirector
var terminal_screen: TerminalScreen
var over_screen: RunOverScreen
## Injectable profile file path (tests redirect this so user://profile.cfg stays clean).
var profile_path: String = RunProfile.DEFAULT_PATH
var last_profile_outcome: RunProfile.RecordOutcome = null
## Where the last damage came from (KillReport).
var _last_from: Vector3 = Vector3.FORWARD
## Seconds until the next step (terminal, wave); -1 = waiting on something else.
var _wait: float = -1.0
var _next: Callable
var _pending_offers: Array[RunState.Offer] = []
var _pending_boss_offer: RunState.Offer = null
var _pending_boss_title: String = ""
var over: bool = false
## First-time prompts (docs/design.md §8.11); null in cloud captures unless --capture-tips.
var tips: FirstTimeTips
var _start_doctrine: Doctrine
var _start_gun: WeaponData
var _start_active: ActivePartData
var _run_start_sec: float = 0.0
var _wave20_sec: float = -1.0
var _last_blast_kill_ms: int = -10000
var _events_bound: bool = false
var _heat_peak: float = 0.0
var _drone_kills: int = 0


func _ready() -> void:
	terminal_screen = TerminalScreen.new()
	terminal_screen.deployed.connect(_on_terminal_deployed)
	terminal_screen.opened.connect(RadioDirector.set_terminal_open.bind(true))
	terminal_screen.deployed.connect(RadioDirector.set_terminal_open.bind(false))
	wave_started.connect(RadioDirector.wave_started)
	wave_finished.connect(RadioDirector.wave_finished)
	boss_defeated.connect(RadioDirector.boss_defeated)
	terminal_screen.extracted.connect(_finish_run)
	terminal_screen.state_changed.connect(_on_terminal_state_changed)
	terminal_screen.gun_acquired.connect(_on_terminal_gun_acquired)
	terminal_screen.gun_dropped.connect(_on_terminal_gun_dropped)
	terminal_screen.active_acquired.connect(_on_terminal_active_acquired)
	terminal_screen.ammo_resupplied.connect(_on_terminal_ammo_resupplied)
	add_child(terminal_screen)
	over_screen = RunOverScreen.new()
	over_screen.retry.connect(_retry_run)
	over_screen.done.connect(_to_menu)
	add_child(over_screen)


func _exit_tree() -> void:
	if _events_bound:
		RadioDirector.reset()
	_unbind_events()


func _bind_events() -> void:
	if _events_bound:
		return
	_events_bound = true
	EventBus.killed.connect(_on_killed)
	EventBus.drone_detonated.connect(_on_drone_detonated)
	EventBus.clinch_kill.connect(_on_clinch_kill)
	EventBus.player_damaged.connect(_on_player_damaged)


func _unbind_events() -> void:
	if not _events_bound:
		return
	_events_bound = false
	EventBus.drone_detonated.disconnect(_on_drone_detonated)
	if EventBus.killed.is_connected(_on_killed):
		EventBus.killed.disconnect(_on_killed)
	if EventBus.clinch_kill.is_connected(_on_clinch_kill):
		EventBus.clinch_kill.disconnect(_on_clinch_kill)
	if EventBus.player_damaged.is_connected(_on_player_damaged):
		EventBus.player_damaged.disconnect(_on_player_damaged)


func _now_sec() -> float:
	return float(TimeControl.now_ms()) * 0.001


func begin(doctrine: Doctrine, gun: WeaponData, active: ActivePartData, seed_value: int = 0) -> void:
	_start_doctrine = doctrine
	_start_gun = gun
	_start_active = active
	_run_start_sec = _now_sec()
	_wave20_sec = -1.0
	last_profile_outcome = null
	state = RunState.new(config, seed_value)
	state.start(doctrine, gun, active)
	_dress_player()
	if active:
		player.augments.select(state.loadout.slot_of(active.id))
	# Survival 2.0: finite reserve ammo on duplicated WeaponData (Sandbox stays infinite).
	player.weapon().set_guns(state.guns, true)
	player.health = player.max_health()
	player.set_overshield(0.0)
	_refill_actives()
	player.augments.status.locked = true
	if not player.died.is_connected(_on_died):
		player.died.connect(_on_died)
	_bind_events()
	RadioDirector.begin_run(_map_id())
	director = SurvivalDirector.new()
	director.name = "SurvivalDirector"
	director.survival = config
	director.config = spawn_config
	director.level = level
	director.player = player
	director.spawn_points = spawn_points
	director.cover_regions = cover_regions
	director.wave_cleared.connect(_on_wave_cleared)
	add_child(director)
	director.start()
	if not CaptureDirector.is_capturing() or "--capture-tips" in OS.get_cmdline_user_args():
		tips = FirstTimeTips.new()
		tips.name = "Tips"
		tips.player = player
		add_child(tips)
		tips.watch(director)
		tips.run_started()
	_after(1.5, _next_wave)
	if CaptureDirector.is_capturing():
		_capture_setup()


## Cloud captures: --capture-drops=N takes N offers first; --capture-terminal
## (or --capture-drop) opens the 4-tab Field Terminal (optional --capture-terminal-tab=N);
## --capture-boss opens the Terminal with the Wave 5 Boss Hardware Core banner;
## --capture-over shows RunOverScreen.
func _capture_setup() -> void:
	var tab_override: int = -1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--capture-drops="):
			for i: int in a.get_slice("=", 1).to_int():
				state.wave = i + 1
				var d: Array[RunState.Offer] = state.roll_terminal_offers()
				if not d.is_empty() and state.can_take_offer(d[0]):
					state.take_offer(d[0])
			state.wave += 1
			_dress_player()
			player.weapon().set_guns(state.guns, true)
		elif a.begins_with("--capture-terminal-tab="):
			tab_override = a.get_slice("=", 1).to_int()
	for a: String in OS.get_cmdline_user_args():
		if a == "--capture-terminal" or a == "--capture-drop":
			_wait = -1.0
			state.wave = maxi(state.wave, 3)
			state.economy.begin_wave(state.wave, player.max_health(), 0.0)
			state.economy.headshot_kills = 4
			state.economy.clinch_snatch_kills = 3
			state.economy.stealth_kills = 2
			state.economy.settle_wave(state.wave, 25.0, player.body.stat(&"salvage_yield"))
			player.health = player.max_health() * 0.72
			var offers: Array[RunState.Offer] = state.roll_terminal_offers()
			terminal_screen.open_terminal(state, player, offers)
			if tab_override >= 0:
				terminal_screen.switch_tab(tab_override)
		elif a == "--capture-boss":
			_wait = -1.0
			state.wave = 5
			state.bosses_killed = 1
			state.economy.begin_wave(5, player.max_health(), 0.0)
			state.economy.boss_killed_this_wave = true
			state.economy.headshot_kills = 6
			state.economy.clinch_snatch_kills = 2
			state.economy.settle_wave(5, 35.0, player.body.stat(&"salvage_yield"))
			player.health = player.max_health() * 0.65
			var bc: BossConfig = _boss_config(5)
			var boss_o: RunState.Offer = state.make_boss_core_offer(bc.drop if bc else null)
			var offers2: Array[RunState.Offer] = state.roll_terminal_offers()
			terminal_screen.open_terminal(state, player, offers2, boss_o, "%s IS DEAD" % (bc.title if bc else "BOSS"))
			if tab_override >= 0:
				terminal_screen.switch_tab(tab_override)
		elif a == "--capture-over":
			_wait = -1.0
			state.wave = maxi(state.wave, 5)
			state.kills = 57
			over = true
			over_screen.show_run(state, true)


func _process(delta: float) -> void:
	if _wait >= 0.0:
		_wait -= delta
		if _wait < 0.0:
			_wait = -1.0
			var f: Callable = _next
			_next = Callable()
			if f.is_valid():
				f.call()
	if director and not over:
		state.kills = director.kills
		if director.in_wave:
			_heat_peak = maxf(_heat_peak, player.body.heat_fraction())


func _after(seconds: float, f: Callable) -> void:
	_wait = seconds
	_next = f


func _next_wave() -> void:
	state.wave += 1
	state.rerolls_this_wave = 0
	player.regen_paused = false
	player.set_overshield(state.pending_overshield)
	state.pending_overshield = 0.0
	state.economy.begin_wave(state.wave, player.max_health(), _now_sec())
	_heat_peak = 0.0
	_drone_kills = 0
	director.begin_wave(state.wave)
	wave_started.emit(state.wave, director.queue, config.boss_for(state.wave))


func _on_drone_detonated(kills: int) -> void:
	if not over and director.in_wave:
		_drone_kills += kills


func _on_killed(victim: Node, info: DamageInfo) -> void:
	if over or state == null or victim == player:
		return
	var w: PlayerWeapon = player.weapon() if player else null
	var via_snatch: bool = (w != null and w.is_snatched_active()) or (player != null and player.melee_weapon != null and player.melee_weapon.is_active())
	var via_drone_multi: bool = false
	if info and info.type == DamageInfo.Type.EXPLOSIVE:
		var now_ms: int = TimeControl.now_ms()
		if now_ms - _last_blast_kill_ms <= 350:
			via_drone_multi = true
		_last_blast_kill_ms = now_ms
	state.economy.record_kill(victim, info, via_snatch, via_drone_multi)
	var e: Enemy = victim as Enemy
	if e and e.config and e.config.boss != null:
		state.bosses_killed += 1
		if config.boss_for(state.wave) == "incense_master":
			boss_defeated.emit()
	# Adaptive in-wave Ammo Pouch drop (W2.3): 35% base, rises up to 75% when ammo < 30%.
	if level and w and victim is Node3D:
		var chance: float = state.economy.ammo_drop_chance(w.total_ammo_fraction(), player.body.stat(&"salvage_yield"))
		if state.rng.randf() < chance:
			var pouch: AmmoPouch = AmmoPouch.new()
			pouch.player = player
			level.add_child(pouch)
			pouch.global_position = (victim as Node3D).global_position + Vector3(0.0, 0.25, 0.0)


func _on_clinch_kill(_victim: Node, _kind: StringName) -> void:
	if not over and state:
		state.economy.record_clinch_kill()


func _on_player_damaged(amount: float, from_dir: Vector3) -> void:
	_last_from = from_dir
	if not over and state:
		state.economy.record_player_damage(amount)


## Read the last wave before the heal and restock. Urgent supplies come
## first, then style and clean clears. An ordinary wave gets a terminal quip.
func _breather() -> StringName:
	var stats: SurvivalEconomy = state.economy
	if stats.boss_killed_this_wave:
		return &""
	if player.weapon().total_ammo_fraction() < 0.3:
		return &"breather_low_ammo"
	if stats.damage_taken >= stats.wave_max_hp * 0.5:
		return &"breather_rough"
	if _heat_peak >= 0.85:
		return &"breather_hot"
	if stats.clinch_snatch_kills >= 2:
		return &"breather_brutal"
	if stats.stealth_kills + _drone_kills >= 2:
		return &"breather_ghost"
	if stats.damage_taken < stats.wave_max_hp * 0.25:
		return &"breather_clean"
	return &""


func _on_wave_cleared(wave: int) -> void:
	if over:
		return
	player.regen_paused = true
	# Auto-clean leftover in-wave ammo pouches on wave clear.
	if is_inside_tree():
		get_tree().call_group(&"survival_pickups", &"queue_free")
	if wave == 20 and _wave20_sec < 0.0:
		_wave20_sec = _now_sec() - _run_start_sec
	state.economy.settle_wave(wave, _now_sec(), player.body.stat(&"salvage_yield"),
			config.objective_bonus if director.objective_completed else 0)
	wave_finished.emit(&"" if wave == 20 else _breather(), wave + 1)
	_between_wave_refill()
	_pending_boss_offer = null
	_pending_boss_title = ""
	if config.is_boss_wave(wave):
		var boss_cfg: BossConfig = _boss_config(wave)
		if boss_cfg:
			state.bosses_killed = maxi(state.bosses_killed, 1)
			_pending_boss_offer = state.make_boss_core_offer(boss_cfg.drop)
			_pending_boss_title = "%s IS DEAD" % boss_cfg.title
		else:
			_pending_boss_offer = state.make_boss_core_offer(null)
			_pending_boss_title = "LIEUTENANTS DOWN"
	_pending_offers = state.roll_terminal_offers()
	_after(config.drop_delay, _open_terminal)


## The BossConfig of wave `wave`'s boss, or null (a lieutenant wave).
func _boss_config(wave: int) -> BossConfig:
	var role: String = config.boss_for(wave)
	if role == "":
		return null
	var ec: EnemyConfig = director.enemy_config(role)
	return ec.boss if ec else null


func _open_terminal() -> void:
	if over:
		return
	if tips:
		tips.trigger(&"drop")
	EventBus.music_cue.emit(&"supply_drop")
	terminal_screen.open_terminal(state, player, _pending_offers, _pending_boss_offer, _pending_boss_title)


func _on_terminal_state_changed() -> void:
	_dress_player()
	_refill_actives()


func _on_terminal_gun_acquired(g: WeaponData) -> void:
	player.weapon().give_gun(g, true)
	if tips:
		tips.trigger(&"new_gun")


func _on_terminal_gun_dropped(g: WeaponData) -> void:
	player.weapon().drop_gun_by_data(g)


func _on_terminal_active_acquired(o: RunState.Offer) -> void:
	if o == null:
		return
	if not o.upgrade and tips:
		tips.trigger(&"new_active")
	if o.mark >= RunItem.MAX_MARK:
		EventBus.music_cue.emit(&"mk3")


func _on_terminal_ammo_resupplied() -> void:
	player.weapon().refill_all_ammo()


func _on_terminal_deployed() -> void:
	if over:
		return
	_after(config.next_wave_delay, _next_wave)


func _dress_player() -> void:
	player.apply_loadout(state.loadout.copy())


## Survival 2.0 between-wave partial recovery (Plan 2026 W2.3):
## - Active charges refill to 100%
## - Health restores by +45% of max_health (clamped to max_health)
## - Leftover wave overshield clears before next wave shopping
func _between_wave_refill() -> void:
	var max_hp: float = player.max_health()
	player.health = minf(player.health + max_hp * BETWEEN_WAVE_HEAL_FRAC, max_hp)
	player.set_overshield(0.0)
	_refill_actives()


func _refill_actives() -> void:
	if player and player.augments:
		for p: ActivePart in player.augments.all_actives():
			p.charge = p.charge_capacity()


func _map_id() -> String:
	if level and not level.scene_file_path.is_empty():
		return RunProfile.normalize_map_id(level.scene_file_path.get_file().get_basename())
	return "chinatown"


func _on_died() -> void:
	if state and not over:
		state.killed_by = KillReport.read(player, _last_from)
	_finish_run()


func _finish_run() -> void:
	if over:
		return
	over = true
	state.kills = director.kills
	state.seconds = _now_sec() - _run_start_sec
	director.halt()
	_wait = -1.0
	var prof: RunProfile = RunProfile.new(profile_path)
	last_profile_outcome = prof.record_run(
		_map_id(),
		state.doctrine.display_name,
		state.wave,
		state.kills,
		state.bosses_killed,
		state.economy.run_clinch_snatch_kills,
		_wave20_sec,
		state.economy.run_headshot_kills,
		state.seconds
	)
	state.best_before = last_profile_outcome.before
	run_over.emit(state)
	var is_new_record: bool = last_profile_outcome.new_record if last_profile_outcome else false
	if state.victory:
		RadioDirector.reset()
		over_screen.show_run(state, is_new_record)
	else:
		get_tree().create_timer(2.0).timeout.connect(func() -> void: over_screen.show_run(state, is_new_record))


func _retry_run() -> void:
	get_tree().paused = false
	var target: String = level.scene_file_path if (level and not level.scene_file_path.is_empty()) else "res://src/levels/chinatown/chinatown.tscn"
	ChinatownMap.pending_survival = [_start_doctrine, _start_gun, _start_active]
	ChinatownMap.menu_on_load = false
	get_tree().change_scene_to_file.call_deferred(target)


func _to_menu() -> void:
	get_tree().paused = false
	ChinatownMap.menu_on_load = true
	get_tree().change_scene_to_file.call_deferred("res://src/levels/chinatown/chinatown.tscn")
