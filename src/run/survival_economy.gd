class_name SurvivalEconomy
extends RefCounted
## Survival 2.0 Salvage ("Creds") economy & wave combat style bonuses (Plan 2026 W2.3).
## Pure RefCounted logic driven by SurvivalRun & RunState, fully unit-testable.

const CRED_HEADSHOT: int = 5
const CRED_CLINCH_SNATCH: int = 12
const CRED_STEALTH: int = 15
const CRED_TACTICAL: int = 20
const CRED_CLEAN_WAVE: int = 40
const CRED_SPEED_CLEAR: int = 30

# A matched second active fits the base wave-two payout. Prerequisites
# are affordable after wave one even without a style bonus.
const COST_TRACK_ACTIVE: int = 130
const COST_PREREQ: int = 90
const COST_REROLL_BASE: int = 50
const COST_REROLL_STEP: int = 35
const COST_MARK_2: int = 160
const COST_MARK_3: int = 280
const COST_OVERCLOCK: int = 140
const COST_TRACK_PIVOT: int = 100
const COST_AMMO_RESUPPLY: int = 45
const COST_MED_PATCH: int = 55
const COST_ARMOR_PLATES: int = 75
const REFUND_DROP_WEAPON: int = 40
const REFUND_STARTER_PART: int = 45
const BOSS_SALVAGE_CREDS: int = 200
const CAPACITY_COSTS: Array[int] = [110, 170, 240, 320]

var creds: int = 0
var total_earned: int = 0
var total_spent: int = 0

## Per-wave combat telemetry (reset each begin_wave).
var headshot_kills: int = 0
var clinch_snatch_kills: int = 0
var stealth_kills: int = 0
var tactical_kills: int = 0
var damage_taken: float = 0.0
var wave_max_hp: float = 200.0
var wave_start_sec: float = 0.0
var par_time_sec: float = 60.0
var boss_killed_this_wave: bool = false
## Run-wide totals (for profile meta-progression milestones).
var run_clinch_snatch_kills: int = 0
var run_headshot_kills: int = 0
var run_bosses_executed: int = 0

class WaveBreakdown:
	extends RefCounted
	var base: int = 0
	var boss: int = 0
	var headshots: int = 0
	var clinch: int = 0
	var stealth: int = 0
	var tactical: int = 0
	var clean: int = 0
	var speed: int = 0
	var objective: int = 0
	var yield_mult: float = 1.0
	var total: int = 0
	var summary: String = ""


## Itemized breakdown from the most recently settled wave.
var last_breakdown: WaveBreakdown = WaveBreakdown.new()


func reset() -> void:
	creds = 0
	total_earned = 0
	total_spent = 0
	run_clinch_snatch_kills = 0
	run_bosses_executed = 0
	last_breakdown = WaveBreakdown.new()
	begin_wave(1, 200.0, 0.0)


func begin_wave(wave_num: int, max_hp: float, now_sec: float = 0.0) -> void:
	headshot_kills = 0
	clinch_snatch_kills = 0
	stealth_kills = 0
	tactical_kills = 0
	damage_taken = 0.0
	wave_max_hp = maxf(max_hp, 1.0)
	wave_start_sec = now_sec
	par_time_sec = 45.0 + 9.0 * float(maxi(wave_num, 1))
	boss_killed_this_wave = false


func record_player_damage(amount: float) -> void:
	if amount > 0.0:
		damage_taken += amount


func record_clinch_kill() -> void:
	clinch_snatch_kills += 1
	run_clinch_snatch_kills += 1


func record_snatch_kill() -> void:
	clinch_snatch_kills += 1
	run_clinch_snatch_kills += 1


func record_stealth_kill() -> void:
	stealth_kills += 1


func record_tactical_kill() -> void:
	tactical_kills += 1


func record_boss_kill() -> void:
	boss_killed_this_wave = true
	run_bosses_executed += 1


## Evaluates a kill event from EventBus.killed and awards style counters.
func record_kill(victim: Node, info: DamageInfo, via_snatch: bool = false, via_drone_multi: bool = false) -> void:
	if info:
		if info.has_flag(DamageInfo.Flags.HEADSHOT):
			headshot_kills += 1
			run_headshot_kills += 1
		if info.has_flag(DamageInfo.Flags.AMBUSH):
			stealth_kills += 1
	if via_snatch:
		record_snatch_kill()
	var tactical: bool = via_drone_multi
	var e: Enemy = victim as Enemy
	if e:
		if e.config and e.config.boss != null:
			record_boss_kill()
		elif e.config and e.config.flamer and info and info.type == DamageInfo.Type.FIRE:
			tactical = true
		elif e.config and e.config.mg_role != EnemyConfig.MgRole.NONE:
			tactical = true
	if tactical:
		tactical_kills += 1


## Settles end-of-wave income, adds to Creds, and returns the itemized breakdown.
func settle_wave(wave_num: int, now_sec: float = -1.0, salvage_yield: float = 1.0, objective_reward: int = 0) -> WaveBreakdown:
	var w: int = maxi(wave_num, 1)
	var bd: WaveBreakdown = WaveBreakdown.new()
	bd.base = 80 + 25 * w
	bd.boss = (180 + 30 * w) if boss_killed_this_wave else 0
	bd.headshots = headshot_kills * CRED_HEADSHOT
	bd.clinch = clinch_snatch_kills * CRED_CLINCH_SNATCH
	bd.stealth = stealth_kills * CRED_STEALTH
	bd.tactical = tactical_kills * CRED_TACTICAL
	bd.clean = CRED_CLEAN_WAVE if damage_taken < wave_max_hp * 0.25 else 0
	if now_sec >= wave_start_sec and (now_sec - wave_start_sec) <= par_time_sec:
		bd.speed = CRED_SPEED_CLEAR
	var raw: int = bd.base + bd.boss + bd.headshots + bd.clinch + bd.stealth + bd.tactical + bd.clean + bd.speed
	bd.yield_mult = maxf(salvage_yield, 0.5)
	bd.objective = objective_reward
	bd.total = roundi(float(raw) * bd.yield_mult) + bd.objective
	grant(bd.total)
	var parts: PackedStringArray = PackedStringArray()
	parts.append("+%d WAVE" % bd.base)
	if bd.boss > 0:
		parts.append("+%d BOSS" % bd.boss)
	if bd.headshots > 0:
		parts.append("+%d HEADSHOTS" % bd.headshots)
	if bd.clinch > 0:
		parts.append("+%d CLINCH/SNATCH" % bd.clinch)
	if bd.stealth > 0:
		parts.append("+%d STEALTH" % bd.stealth)
	if bd.tactical > 0:
		parts.append("+%d TACTICAL" % bd.tactical)
	if bd.clean > 0:
		parts.append("+%d CLEAN WAVE" % bd.clean)
	if bd.speed > 0:
		parts.append("+%d SPEED" % bd.speed)
	if bd.yield_mult > 1.01:
		parts.append("×%.2f SALVAGE" % bd.yield_mult)
	if bd.objective > 0:
		parts.append("+%d OBJECTIVE" % bd.objective)
	bd.summary = "   ".join(parts)
	last_breakdown = bd
	return bd


func can_afford(cost: int) -> bool:
	return cost <= 0 or creds >= cost


func spend(cost: int) -> bool:
	if cost <= 0:
		return true
	if creds < cost:
		return false
	creds -= cost
	total_spent += cost
	return true


func grant(amount: int) -> void:
	if amount <= 0:
		return
	creds += amount
	total_earned += amount


func scrap_offers_value(wave_num: int) -> int:
	return 60 + 10 * maxi(wave_num, 1)


func reroll_cost(rerolls_this_wave: int) -> int:
	return COST_REROLL_BASE + COST_REROLL_STEP * maxi(rerolls_this_wave, 0)


func second_card_cost(item: RunItem) -> int:
	if item == null:
		return 140
	match item.kind():
		RunItem.Kind.ACTIVE:
			return 180
		RunItem.Kind.WEAPON:
			return 160 if item.min_wave >= 4 else 140
		_:
			var p: PartData = item.item as PartData
			var cap: int = p.capacity if p else 1
			return 120 + mini(maxi(cap - 1, 0), 2) * 20


func mark_upgrade_cost(from_mark: int) -> int:
	if from_mark == 1:
		return COST_MARK_2
	if from_mark == 2:
		return COST_MARK_3
	return -1


func capacity_expansion_cost(expansions_bought: int) -> int:
	if expansions_bought < 0 or expansions_bought >= CAPACITY_COSTS.size():
		return -1
	return CAPACITY_COSTS[expansions_bought]


func part_cred_value(part: PartData) -> int:
	if part == null:
		return 100
	if part.is_active():
		return 180
	return 110 + maxi(part.capacity, 0) * 20


func uninstall_refund(part: PartData, is_starter: bool = false) -> int:
	if is_starter:
		return REFUND_STARTER_PART
	return roundi(float(part_cred_value(part)) * 0.40)


## Ammo pouch drop probability on enemy death (35% base, rises to 75% when ammo < 30%).
func ammo_drop_chance(ammo_fraction: float, salvage_yield: float = 1.0) -> float:
	var base: float = 0.35
	if ammo_fraction < 0.30:
		var low_t: float = clampf((0.30 - ammo_fraction) / 0.30, 0.0, 1.0)
		base = lerpf(0.55, 0.75, low_t)
	return clampf(base * maxf(salvage_yield, 0.5), 0.1, 0.95)
