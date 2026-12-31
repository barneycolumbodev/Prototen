class_name RunState
extends RefCounted
## One Survival run (docs/design.md §8; Plan 2026 W2): the body (a BodyLoadout
## built up from the Requisition Track's frame), carried guns, active marks,
## Salvage Creds economy, Pin/Wishlist prerequisite chaining, Upgrade Bench,
## Surgical Bay, and Boss Hardware Core choices.
## Pure logic: SurvivalRun puts it on the player; tests drive it directly.

## One thing on a requisition/drop card: an item, and for actives the mark it
## comes at (a new active: 1; an upgrade: the mark after the one owned).
class Offer:
	extends RefCounted
	var item: RunItem
	var mark: int = 0
	var upgrade: bool = false
	## Parts the body would lose to fit it (a full location or shared mount).
	var replaces: Array[PartData] = []
	## Why it wouldn't come online on this body ("" = it would).
	var offline: String = ""
	## Terminal slot tag: &"TRACK", &"PIN", &"PREREQ", &"SYNERGY", &"WILDCARD", &"BOSS".
	var slot_tag: StringName = &""
	## Positive when installing exceeds current capacity_left(); never silently hidden.
	var over_capacity_by: int = 0
	## Creds cost to buy this card as an optional 2nd pick on Tab 1.
	var buy_price: int = 0
	## Boss Core Built-In Frame Adapter: bypasses stat requirements on the installed copy.
	var adapter_bypass: bool = false
	## When slot_tag == &"PREREQ", display name of the part this unlocks.
	var prereq_for: String = ""
	## Concise live stat delta preview for Terminal cards.
	var stat_delta_text: String = ""
	## True once claimed during the current Terminal visit.
	var taken: bool = false

	func title() -> String:
		if item.kind() == RunItem.Kind.ACTIVE:
			return "%s %s" % [item.display_name(), RunItem.MARK_NAMES[mark]]
		return item.display_name()

	func kind_label() -> String:
		if upgrade:
			return "UPGRADE"
		match item.kind():
			RunItem.Kind.WEAPON:
				return "WEAPON"
			RunItem.Kind.ACTIVE:
				return "ACTIVE"
		return "PASSIVE"

	func slot_badge() -> String:
		match slot_tag:
			&"PIN":
				return "PINNED"
			&"PREREQ":
				return "PREREQ"
			&"TRACK":
				return "TRACK"
			&"SYNERGY":
				return "SYNERGY"
			&"WILDCARD":
				return "WILDCARD"
			&"PRIORITY":
				return "PRIORITY"
			&"BOSS":
				return "BOSS CORE"
		return ""


const CAPACITY_STEP: int = 2
const REFLEX: StringName = &"rx9_reflex_overclock"

var config: SurvivalConfig
var doctrine: Doctrine
var loadout: BodyLoadout
var guns: Array[WeaponData] = []
## Mark of each active owned (id -> 1..3).
var marks: Dictionary[StringName, int] = {}
var wave: int = 0
var victory: bool = false
var endless: bool = false
var kills: int = 0
## For the results screen: how long it took, what ended it, the best on this map before it.
var seconds: float = 0.0
var killed_by: KillReport
var best_before: RunProfile.MapRecord
var drops: int = 0
## What was taken, in order (the run-over screen).
var history: Array[String] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Survival 2.0 state (Plan 2026 W2).
var economy: SurvivalEconomy = SurvivalEconomy.new()
var pinned_id: StringName = &""
var capacity_expansions: int = 0
var overclocked_parts: Dictionary[StringName, bool] = {}
var free_mark_tokens: int = 0
var starter_part_ids: Array[StringName] = []
var bosses_killed: int = 0
var rerolls_this_wave: int = 0
## Temporary overshield purchased on Tab 4 for the upcoming wave.
var pending_overshield: float = 0.0


func _init(p_config: SurvivalConfig, seed_value: int = 0) -> void:
	config = p_config
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()


## The integrated RX-9 has its own socket. Make a run-local copy even at
## Mk III, where active_at normally returns the shared Sandbox resource.
func _active_for_run(it: RunItem, mark: int, adapter: bool = false) -> ActivePartData:
	var part: ActivePartData = it.active_at(mark)
	if mark == RunItem.MAX_MARK and (adapter or it.id() == REFLEX):
		part = part.duplicate() as ActivePartData
	if it.id() == REFLEX:
		part.fixed = true
		part.capacity = 0
		part.location = PartData.Location.INTEGRATED
		part.requirements = []
		part.synergy = "Built into every Survival suit. Upgrade at the bench or keep Mk I. Processing increases your speed and charge."
		part.adapter_bypass = true
	elif adapter:
		part.adapter_bypass = true
	return part


## One gun, the built-in RX-9 and a Track active. One D-pad slot left.
func start(p_doctrine: Doctrine, gun: WeaponData, active: ActivePartData) -> void:
	doctrine = p_doctrine
	loadout = LoadoutStore.LIBRARY.loadout_from_ids(PackedStringArray(), p_doctrine.display_name)
	starter_part_ids.clear()
	for p: PartData in p_doctrine.parts:
		loadout.install(p)
		starter_part_ids.append(p.id)
	guns = [gun]
	marks.clear()
	wave = 0
	victory = false
	endless = false
	kills = 0
	drops = 0
	history.clear()
	economy.reset()
	pinned_id = &""
	capacity_expansions = 0
	overclocked_parts.clear()
	free_mark_tokens = 0
	bosses_killed = 0
	rerolls_this_wave = 0
	pending_overshield = 0.0
	loadout.install(_active_for_run(config.item_by_id(REFLEX), 1))
	marks[REFLEX] = 1
	starter_part_ids.append(REFLEX)
	if active and active.id != REFLEX:
		var it: RunItem = config.item_by_id(active.id)
		loadout.install(_active_for_run(it, 1) if it else active)
		marks[active.id] = 1
		starter_part_ids.append(active.id)


func body() -> BodyModel:
	return BodyModel.new(config.frame, loadout)


func owns(it: RunItem) -> bool:
	if it.kind() == RunItem.Kind.WEAPON:
		return it.item in guns
	return loadout.has_part(it.id())


func mark_of(id: StringName) -> int:
	return marks[id] if marks.has(id) else 0


## Everything owned that's in the pool (the frame's passives count).
func owned_items() -> Array[RunItem]:
	var out: Array[RunItem] = []
	for g: WeaponData in guns:
		var it: RunItem = config.item_for(g)
		if it:
			out.append(it)
	for p: PartData in loadout.parts:
		if p.fixed:
			continue
		var it2: RunItem = config.item_by_id(p.id)
		if it2:
			out.append(it2)
	return out


## Affinity (§8.5): the owned items' tags pull more of the same.
func affinity(tags: Array[StringName]) -> float:
	var best: float = 1.0
	var owned: Array[RunItem] = owned_items()
	for t: StringName in tags:
		var n: int = 0
		for it: RunItem in owned:
			if it.has_tag(t):
				n += 1
		best = maxf(best, minf(1.0 + config.affinity_per_item * float(n), config.affinity_max))
	return best


## Odds of `it` in a drop: its weight * doctrine * affinity, less if it
## wouldn't come online.
func weight_of(it: RunItem, with_doctrine: bool = true) -> float:
	var w: float = it.weight * affinity(it.tags)
	if with_doctrine and doctrine:
		w *= doctrine.bias(it.tags)
	if _offline_reason(it, 1) != "":
		w *= 0.3
	return w


## Items of `kind` that could drop now (not owned, not boss-only, unlocked,
## fits the body including capacity). MARK isn't a kind: see upgradable().
func eligible(kind: int) -> Array[RunItem]:
	var out: Array[RunItem] = []
	if kind == RunItem.Kind.WEAPON and guns.size() >= config.max_guns:
		return out
	if kind == RunItem.Kind.ACTIVE and loadout.actives().size() >= BodyLoadout.MAX_ACTIVES:
		return out
	for it: RunItem in config.pool:
		if int(it.kind()) != kind or it.boss_only or it.min_wave > maxi(wave, 1) or owns(it):
			continue
		if kind != RunItem.Kind.WEAPON and not _fits(it):
			continue
		out.append(it)
	return out


## Terminal-eligible items of `kind`: allows over-capacity parts so Terminal can
## display an amber capacity badge instead of silently hiding upgrades (W2.2).
func eligible_terminal(kind: int, allow_over_capacity: bool = true) -> Array[RunItem]:
	var out: Array[RunItem] = []
	if kind == RunItem.Kind.WEAPON and guns.size() >= config.max_guns:
		return out
	if kind == RunItem.Kind.ACTIVE and loadout.actives().size() >= BodyLoadout.MAX_ACTIVES:
		return out
	for it: RunItem in config.pool:
		if int(it.kind()) != kind or it.boss_only or it.min_wave > maxi(wave, 1) or owns(it):
			continue
		if kind != RunItem.Kind.WEAPON:
			if not _fits_without_breaking_actives(it, allow_over_capacity):
				continue
		out.append(it)
	return out


## Owned actives below Mk III.
func upgradable() -> Array[RunItem]:
	var out: Array[RunItem] = []
	for a: ActivePartData in loadout.actives():
		var it: RunItem = config.item_by_id(a.id)
		if it and mark_of(a.id) < RunItem.MAX_MARK:
			out.append(it)
	return out


## A part fits if, after installing it (and whatever it pushes out of a
## full location), no active is lost or knocked offline and the capacity
## budget holds.
func _fits(it: RunItem) -> bool:
	return _fits_without_breaking_actives(it, false)


func _fits_without_breaking_actives(it: RunItem, allow_over_capacity: bool) -> bool:
	var lo: BodyLoadout = loadout.copy()
	var part: PartData = it.active_at(1) if it.kind() == RunItem.Kind.ACTIVE else it.item as PartData
	if part == null:
		return false
	var out: Array[PartData] = lo.install(part)
	for p: PartData in out:
		if p.is_active():
			return false
	var now: BodyModel = body()
	var after: BodyModel = BodyModel.new(config.frame, lo)
	for a: ActivePartData in lo.actives():
		if now.is_online(a.id) and not after.is_online(a.id):
			return false
	return allow_over_capacity or after.capacity_left() >= 0


func _offline_reason(it: RunItem, mark: int) -> String:
	if it.kind() == RunItem.Kind.WEAPON:
		return ""
	var lo: BodyLoadout = loadout.copy()
	var part: PartData = it.active_at(mark) if it.kind() == RunItem.Kind.ACTIVE else it.item as PartData
	if part == null:
		return ""
	if not lo.has_part(part.id):
		lo.install(part)
	var m: BodyModel = BodyModel.new(config.frame, lo)
	return m.unmet(part)


func _over_capacity_for_part(part: PartData) -> int:
	if part == null:
		return 0
	var lo: BodyLoadout = loadout.copy()
	if not lo.has_part(part.id):
		lo.install(part)
	var m: BodyModel = BodyModel.new(config.frame, lo)
	return maxi(0, -m.capacity_left())


func make_offer(it: RunItem, upgrade: bool = false, slot_tag: StringName = &"") -> Offer:
	var o: Offer = Offer.new()
	o.item = it
	o.slot_tag = slot_tag
	o.buy_price = economy.second_card_cost(it)
	if slot_tag == &"PREREQ":
		o.buy_price = SurvivalEconomy.COST_PREREQ
	elif it.kind() == RunItem.Kind.ACTIVE and doctrine and doctrine.bias(it.tags) > 1.0:
		o.buy_price = SurvivalEconomy.COST_TRACK_ACTIVE
	if it.kind() == RunItem.Kind.ACTIVE:
		o.upgrade = upgrade or owns(it)
		o.mark = mini(mark_of(it.id()) + 1, RunItem.MAX_MARK) if o.upgrade else 1
	refresh_offer(o)
	return o


## Re-evaluates replaces, over_capacity_by, offline reason, and stat delta
## preview for an existing Offer against the current loadout (e.g. after buying
## Capacity Expansion or uninstalling a part during the same Terminal visit).
func refresh_offer(o: Offer) -> void:
	if o == null or o.item == null:
		return
	var it: RunItem = o.item
	if it.kind() == RunItem.Kind.WEAPON:
		o.replaces.clear()
		o.over_capacity_by = 0
		o.offline = ""
		o.stat_delta_text = _weapon_preview(it.item as WeaponData)
		return
	var part: PartData = it.active_at(maxi(o.mark, 1)) if it.kind() == RunItem.Kind.ACTIVE else it.item as PartData
	if part == null:
		return
	if o.upgrade:
		o.replaces.clear()
		o.over_capacity_by = 0
		var existing: PartData = loadout.find(it.id())
		if existing and existing.adapter_bypass:
			o.offline = ""
		else:
			o.offline = _offline_reason(it, o.mark)
		o.stat_delta_text = ""
		return
	var before: BodyModel = body()
	var lo: BodyLoadout = loadout.copy()
	var test_part: PartData = part
	if o.adapter_bypass:
		test_part = part.duplicate() as PartData
		test_part.adapter_bypass = true
	o.replaces = lo.install(test_part)
	var after: BodyModel = BodyModel.new(config.frame, lo)
	o.over_capacity_by = maxi(0, -after.capacity_left())
	o.offline = "" if o.adapter_bypass else after.unmet(test_part)
	o.stat_delta_text = _stat_delta_between(before, after, test_part)


func refresh_offers(offers: Array[Offer]) -> void:
	for o: Offer in offers:
		refresh_offer(o)


func _weapon_preview(w: WeaponData) -> String:
	if w == null:
		return ""
	var res: int = PlayerWeapon.survival_reserve_for(w)
	var kind: String = WeaponData.WHEEL_NAMES[w.wheel_category] if w.wheel_category >= 0 and w.wheel_category < WeaponData.WHEEL_NAMES.size() else "WEAPON"
	return "%s  ·  MAG %d  ·  RESERVE %d" % [kind.to_upper(), w.magazine_size, res]


## Concise stat delta string for a part installed onto the current body.
func stat_delta_preview(part: PartData) -> String:
	if part == null:
		return ""
	var before: BodyModel = body()
	var lo: BodyLoadout = loadout.copy()
	if not lo.has_part(part.id):
		lo.install(part)
	var after: BodyModel = BodyModel.new(config.frame, lo)
	return _stat_delta_between(before, after, part)


func _stat_delta_between(before: BodyModel, after: BodyModel, part: PartData) -> String:
	var pieces: PackedStringArray = PackedStringArray()
	if after.is_online(part.id):
		for m: StatModifier in part.modifiers:
			if m == null:
				continue
			var b: float = before.stat(m.stat)
			var a: float = after.stat(m.stat)
			if absf(a - b) <= 0.005:
				continue
			pieces.append("%s %s → %s" % [Stats.label(m.stat).to_upper(), Stats.format(m.stat, b), Stats.format(m.stat, a)])
			if pieces.size() >= 3:
				break
	if pieces.is_empty():
		for m: StatModifier in part.modifiers:
			if m == null:
				continue
			pieces.append(Stats.describe_modifier(m))
			if pieces.size() >= 3:
				break
	return "  ·  ".join(pieces)


# ------------------------------------------------------------------ W2.2 prerequisites & pinning

class PrereqCandidate:
	extends RefCounted
	var item: RunItem
	var score: float = 0.0

	func _init(p_item: RunItem, p_score: float) -> void:
		item = p_item
		score = p_score


## Inspects every unmet StatRequirement on `part` and returns unowned passives
## in the pool that move the body toward meeting it WITHOUT colliding with
## `part`'s location/mount or knocking existing actives offline.
func prerequisites_for(part: PartData) -> Array[RunItem]:
	var out: Array[RunItem] = []
	if part == null:
		return out
	var cur: BodyModel = body()
	var unmet_reqs: Array[StatRequirement] = []
	for r: StatRequirement in part.requirements:
		if r != null and not r.met(cur.stat(r.stat)):
			unmet_reqs.append(r)
	if unmet_reqs.is_empty():
		return out
	var scored: Array[PrereqCandidate] = []
	for it: RunItem in config.pool:
		if it.kind() != RunItem.Kind.PASSIVE or it.boss_only or owns(it):
			continue
		var cand: PartData = it.item as PartData
		if cand == null or cand.id == part.id:
			continue
		if not _helps_requirements(cand, unmet_reqs, cur):
			continue
		if _collides_with_target(cand, part):
			continue
		if not _fits_without_breaking_actives(it, true):
			continue
		var lo: BodyLoadout = loadout.copy()
		lo.install(cand)
		var after: BodyModel = BodyModel.new(config.frame, lo)
		var online_bonus: float = 100.0 if after.is_online(cand.id) else 0.0
		var cap_bonus: float = 40.0 if after.capacity_left() >= 0 else 0.0
		var gain_score: float = _requirement_progress(cur, after, unmet_reqs) * 30.0
		var tag_bonus: float = (doctrine.bias(it.tags) * 5.0) if doctrine else 0.0
		scored.append(PrereqCandidate.new(it, online_bonus + cap_bonus + gain_score + tag_bonus))
	scored.sort_custom(func(a: PrereqCandidate, b: PrereqCandidate) -> bool: return a.score > b.score)
	for entry: PrereqCandidate in scored:
		out.append(entry.item)
	return out


func _helps_requirements(cand: PartData, reqs: Array[StatRequirement], cur: BodyModel) -> bool:
	for r: StatRequirement in reqs:
		var v: float = cur.stat(r.stat)
		var need_up: bool = r.at_least > -INF and v < r.at_least - 0.0001
		var need_down: bool = r.at_most < INF and v > r.at_most + 0.0001
		for m: StatModifier in cand.modifiers:
			if m == null or m.stat != r.stat:
				continue
			if need_up and (m.add > 0.0 or m.mul > 1.0):
				return true
			if need_down and (m.add < 0.0 or (m.mul > 0.0 and m.mul < 1.0)):
				return true
	return false


func _requirement_progress(before: BodyModel, after: BodyModel, reqs: Array[StatRequirement]) -> float:
	var progress: float = 0.0
	for r: StatRequirement in reqs:
		var b: float = before.stat(r.stat)
		var a: float = after.stat(r.stat)
		if r.at_least > -INF and b < r.at_least:
			var need: float = maxf(r.at_least - b, 0.001)
			progress += clampf((a - b) / need, 0.0, 1.5)
		elif r.at_most < INF and b > r.at_most:
			var need2: float = maxf(b - r.at_most, 0.001)
			progress += clampf((b - a) / need2, 0.0, 1.5)
	return progress


## True if installing `cand` then `target` would evict `cand` (same mount or
## competing for the same physical location slot, e.g. HS-5 and TC-4 on SKIN).
func _collides_with_target(cand: PartData, target: PartData) -> bool:
	if cand.mount != &"" and cand.mount == target.mount:
		return true
	if cand.location == target.location and PartData.slots_for(target.location) <= 1:
		return true
	var lo: BodyLoadout = loadout.copy()
	lo.install(cand)
	var removed_by_target: Array[PartData] = lo.install(target)
	for p: PartData in removed_by_target:
		if p.id == cand.id:
			return true
	return false


func pin(id: StringName) -> bool:
	var it: RunItem = config.item_by_id(id)
	if it == null or it.boss_only:
		return false
	if owns(it):
		return false
	pinned_id = id
	return true


func unpin() -> void:
	pinned_id = &""


# ------------------------------------------------------------------ W2.2 3-slot Terminal rolls

## Survival 2.0 between-wave Terminal roll (Plan 2026 W2.2): always builds up to
## 3 distinct offers:
## - Slot 1 (Track Core / Pin / Prereq)
## - Slot 2 (Synergy / Arsenal)
## - Slot 3 (Wildcard / Pivot)
func roll_terminal_offers() -> Array[Offer]:
	var out: Array[Offer] = []
	var used: Array[RunItem] = []

	var s1: Offer = _roll_slot1_track_or_pin()
	if s1:
		out.append(s1)
		used.append(s1.item)

	var s2: Offer = _roll_terminal_weighted(true, 1.0, used, &"SYNERGY", true)
	if s2:
		out.append(s2)
		used.append(s2.item)

	var s3: Offer = _roll_terminal_weighted(true, 0.5, used, &"WILDCARD", false)
	if s3:
		out.append(s3)
		used.append(s3.item)

	return out


func _can_offer_terminal_item(it: RunItem, ignore_wave: bool = false) -> bool:
	if it == null or it.boss_only or owns(it):
		return false
	if not ignore_wave and it.min_wave > maxi(wave, 1):
		return false
	if it.kind() == RunItem.Kind.WEAPON:
		return guns.size() < config.max_guns
	if it.kind() == RunItem.Kind.ACTIVE and loadout.actives().size() >= BodyLoadout.MAX_ACTIVES:
		return false
	return _fits_without_breaking_actives(it, true)


## Before the HK-50 Ravager's first wave (docs/design.md §8.8l) the drop brings
## what takes it, or the part that has to go in first.
func _key_offer() -> Offer:
	var it: RunItem = config.item_by_id(&"rk8_requisition_key")
	var first: int = (load(LastResort.CONFIG) as LastResortConfig).first_wave
	if it == null or owns(it) or wave < first - 2 or wave >= first:
		return null
	if _offline_reason(it, 1) != "":
		var before: Array[RunItem] = prerequisites_for(it.item as PartData)
		if not before.is_empty():
			var pre: Offer = make_offer(before[0], false, &"PREREQ")
			pre.prereq_for = it.display_name()
			return pre
	return make_offer(it, false, &"PRIORITY") if _can_offer_terminal_item(it, true) else null


func _roll_slot1_track_or_pin() -> Offer:
	# 1. Pinned wishlist target takes absolute priority in Slot 1.
	if pinned_id != &"":
		var pin_it: RunItem = config.item_by_id(pinned_id)
		if pin_it == null or owns(pin_it):
			pinned_id = &""
		else:
			if pin_it.kind() != RunItem.Kind.WEAPON:
				var why: String = _offline_reason(pin_it, 1)
				if why != "":
					var prereqs: Array[RunItem] = prerequisites_for(pin_it.item as PartData)
					if not prereqs.is_empty():
						var pre: Offer = make_offer(prereqs[0], false, &"PREREQ")
						pre.prereq_for = pin_it.display_name()
						return pre
			if _can_offer_terminal_item(pin_it, true):
				return make_offer(pin_it, false, &"PIN")

	var key: Offer = _key_offer()
	if key:
		return key

	# 2. Ordered Track core_chain (automatically chains prerequisites if offline!).
	if doctrine:
		for id: StringName in doctrine.core_chain:
			var it: RunItem = config.item_by_id(id)
			if not _can_offer_terminal_item(it, false):
				continue
			if it.kind() != RunItem.Kind.WEAPON and _offline_reason(it, 1) != "":
				var prereqs: Array[RunItem] = prerequisites_for(it.item as PartData)
				if not prereqs.is_empty():
					var pre: Offer = make_offer(prereqs[0], false, &"PREREQ")
					pre.prereq_for = it.display_name()
					return pre
			return make_offer(it, false, &"TRACK")

	# 3. Fallback: highest-weighted eligible Track-matching item.
	var best_it: RunItem = null
	var best_w: float = -1.0
	for k: int in [int(RunItem.Kind.PASSIVE), int(RunItem.Kind.ACTIVE), int(RunItem.Kind.WEAPON)]:
		for it: RunItem in eligible_terminal(k, true):
			var matches_track: bool = doctrine != null and (it.has_tag(doctrine.primary_tag) or it.has_tag(doctrine.secondary_tag))
			if not matches_track:
				continue
			var w: float = _terminal_weight(it, 1.0, true)
			if w > best_w:
				best_w = w
				best_it = it
	if best_it:
		return make_offer(best_it, false, &"TRACK")
	return _roll_terminal_weighted(true, 1.0, [], &"TRACK", true)


func _terminal_weight(it: RunItem, doctrine_scale: float, boost_recommended: bool) -> float:
	var w: float = it.weight * affinity(it.tags)
	if doctrine:
		var b: float = doctrine.bias(it.tags)
		if doctrine_scale >= 0.99:
			w *= b
		else:
			# Wildcard (0.5x doctrine bias): soften primary/secondary dominance so off-Track items surface.
			w *= 1.0 + (b - 1.0) * doctrine_scale
		if boost_recommended and it.kind() == RunItem.Kind.WEAPON and it.id() in doctrine.recommended_weapons:
			w *= 1.5
	if it.kind() != RunItem.Kind.WEAPON:
		if _offline_reason(it, 1) != "":
			w *= 0.25
		if _over_capacity_for_part(it.item as PartData) > 0:
			w *= 0.35
	return maxf(w, 0.05)


func _roll_terminal_weighted(prefer_other_kind: bool, doctrine_scale: float, used: Array[RunItem],
		slot_tag: StringName, boost_recommended: bool) -> Offer:
	var lists: Dictionary[int, Array] = {}
	var odds: Dictionary[int, float] = {
		int(RunItem.Kind.WEAPON): config.weapon_odds,
		int(RunItem.Kind.ACTIVE): config.active_odds,
		int(RunItem.Kind.PASSIVE): config.passive_odds,
	}
	for k: int in odds.keys():
		var l: Array[RunItem] = eligible_terminal(k, true)
		for u: RunItem in used:
			l.erase(u)
		if not l.is_empty():
			lists[k] = l
	if lists.is_empty():
		return null
	if prefer_other_kind and not used.is_empty() and lists.size() > 1:
		var last_kind: int = int(used[used.size() - 1].kind())
		if lists.has(last_kind):
			lists.erase(last_kind)
	var total: float = 0.0
	for k: int in lists:
		total += odds[k]
	var x: float = rng.randf() * total
	var kind: int = -1
	for k: int in lists:
		if kind < 0:
			kind = k
	for k: int in lists:
		x -= odds[k]
		if x <= 0.0:
			kind = k
			break
	var items: Array[RunItem] = []
	items.assign(lists[kind])
	# Synergy is for gear that works now. Wildcard can still suggest a
	# different build to pin, including parts that require more capacity.
	if slot_tag == &"SYNERGY" and kind != RunItem.Kind.WEAPON:
		var ready: Array[RunItem] = []
		for candidate: RunItem in items:
			if _offline_reason(candidate, 1) == "" and _over_capacity_for_part(candidate.item as PartData) == 0:
				ready.append(candidate)
		if not ready.is_empty():
			items = ready
	var pick: RunItem = _weighted_terminal(items, doctrine_scale, boost_recommended)
	return make_offer(pick, false, slot_tag) if pick else null


func _weighted_terminal(items: Array[RunItem], doctrine_scale: float, boost_recommended: bool) -> RunItem:
	if items.is_empty():
		return null
	var total: float = 0.0
	var ws: Array[float] = []
	for it: RunItem in items:
		var w: float = _terminal_weight(it, doctrine_scale, boost_recommended)
		ws.append(w)
		total += w
	var x: float = rng.randf() * total
	for i: int in items.size():
		x -= ws[i]
		if x <= 0.0:
			return items[i]
	return items[items.size() - 1]


func can_take_offer(o: Offer) -> bool:
	if o == null or o.item == null or o.taken:
		return false
	refresh_offer(o)
	if o.over_capacity_by > 0:
		return false
	# The first purchase, a Boss Core or the bench may have changed this
	# second card since it was rolled. Never pay to lose an active silently.
	if o.upgrade:
		return owns(o.item) and o.mark == mark_of(o.item.id()) + 1 and o.mark <= RunItem.MAX_MARK
	if owns(o.item):
		return false
	if o.item.kind() == RunItem.Kind.WEAPON:
		return guns.size() < config.max_guns
	if o.slot_tag == &"BOSS":
		return true
	return _fits(o.item)


## Claims a Terminal offer (free first pick or paid 2nd pick). Returns parts
## displaced by the install. Returns empty array and leaves `o.taken == false`
## if cannot afford or over capacity.
func take_offer(o: Offer, pay_creds: bool = false) -> Array[PartData]:
	if not can_take_offer(o):
		return []
	if pay_creds and not economy.can_afford(o.buy_price):
		return []
	if pay_creds:
		economy.spend(o.buy_price)
	var removed: Array[PartData] = _apply_offer(o)
	o.taken = true
	if o.item.id() == pinned_id:
		pinned_id = &""
	return removed


func reroll_cost() -> int:
	return economy.reroll_cost(rerolls_this_wave)


func can_reroll() -> bool:
	return economy.can_afford(reroll_cost())


func reroll_terminal_offers() -> Array[Offer]:
	if not economy.spend(reroll_cost()):
		return []
	rerolls_this_wave += 1
	return roll_terminal_offers()


func scrap_offers() -> int:
	var gain: int = economy.scrap_offers_value(wave)
	economy.grant(gain)
	history.append("W%d  SCRAPPED DROP (+%dc)" % [wave, gain])
	return gain


# ------------------------------------------------------------------ W2.4 Upgrade Bench & Surgical Bay

func mark_upgrade_lock_reason(id: StringName) -> String:
	if not loadout.has_part(id):
		return "NOT OWNED"
	var m: int = mark_of(id)
	if m >= RunItem.MAX_MARK:
		return "MAX MARK"
	if free_mark_tokens > 0:
		return ""
	if m == 1 and wave < 3:
		return "UNLOCKS WAVE 3"
	if m == 2 and wave < 6 and bosses_killed <= 0:
		return "UNLOCKS WAVE 6 OR BOSS"
	return ""


func mark_upgrade_price(id: StringName) -> int:
	if free_mark_tokens > 0:
		return 0
	return economy.mark_upgrade_cost(mark_of(id))


func can_upgrade_mark(id: StringName) -> bool:
	if mark_upgrade_lock_reason(id) != "":
		return false
	if free_mark_tokens > 0:
		return true
	var cost: int = economy.mark_upgrade_cost(mark_of(id))
	return cost >= 0 and economy.can_afford(cost)


func upgrade_active_mark(id: StringName, use_free_token: bool = true) -> bool:
	if not loadout.has_part(id):
		return false
	var cur_mark: int = mark_of(id)
	if cur_mark <= 0 or cur_mark >= RunItem.MAX_MARK:
		return false
	var it: RunItem = config.item_by_id(id)
	if it == null or it.kind() != RunItem.Kind.ACTIVE:
		return false
	var used_token: bool = false
	if use_free_token and free_mark_tokens > 0:
		free_mark_tokens -= 1
		used_token = true
	else:
		if mark_upgrade_lock_reason(id) != "":
			return false
		var cost: int = economy.mark_upgrade_cost(cur_mark)
		if cost < 0 or not economy.spend(cost):
			return false
	var next_mark: int = cur_mark + 1
	var existing: PartData = loadout.find(id)
	var keep_adapter: bool = existing != null and existing.adapter_bypass
	var part: ActivePartData = _active_for_run(it, next_mark, keep_adapter)
	var idx: int = loadout.parts.find(existing)
	if idx >= 0:
		loadout.parts[idx] = part
	marks[id] = next_mark
	history.append("W%d  %s %s%s" % [wave, it.display_name(), RunItem.MARK_NAMES[next_mark], " (TOKEN)" if used_token else ""])
	return true


func can_overclock(id: StringName) -> bool:
	var p: PartData = loadout.find(id)
	if p == null or p.fixed or p.is_active():
		return false
	if overclocked_parts.has(id):
		return false
	return economy.can_afford(SurvivalEconomy.COST_OVERCLOCK)


func overclock_part(id: StringName) -> bool:
	if not can_overclock(id):
		return false
	var p: PartData = loadout.find(id)
	if not economy.spend(SurvivalEconomy.COST_OVERCLOCK):
		return false
	var oc: PartData = p.duplicate() as PartData
	var mods: Array[StatModifier] = []
	for m: StatModifier in p.modifiers:
		if m == null:
			continue
		var mc: StatModifier = m.duplicate() as StatModifier
		if Stats.modifier_sign(mc) > 0:
			mc.add *= 1.20
			mc.mul = 1.0 + (mc.mul - 1.0) * 1.20
		mods.append(mc)
	oc.modifiers = mods
	oc.mass_kg = snappedf(p.mass_kg * 0.75, 0.1)
	if p.heat_w > 0.0:
		oc.heat_w = roundf(p.heat_w * 0.75)
	oc.display_name = "%s [OC]" % p.display_name
	var idx: int = loadout.parts.find(p)
	if idx >= 0:
		loadout.parts[idx] = oc
	overclocked_parts[id] = true
	history.append("W%d  OVERCLOCK %s" % [wave, p.display_name])
	return true


func next_capacity_cost() -> int:
	return economy.capacity_expansion_cost(capacity_expansions)


func can_expand_capacity() -> bool:
	var cost: int = next_capacity_cost()
	return cost > 0 and economy.can_afford(cost)


func expand_capacity() -> bool:
	var cost: int = next_capacity_cost()
	if cost <= 0 or not economy.spend(cost):
		return false
	capacity_expansions += 1
	loadout.extra_capacity += CAPACITY_STEP
	history.append("W%d  FRAME CAPACITY +%d" % [wave, CAPACITY_STEP])
	return true


func can_pivot_track() -> bool:
	return wave >= 4 and economy.can_afford(SurvivalEconomy.COST_TRACK_PIVOT)


func pivot_track(new_doc: Doctrine) -> bool:
	if new_doc == null or new_doc == doctrine or not can_pivot_track():
		return false
	if not economy.spend(SurvivalEconomy.COST_TRACK_PIVOT):
		return false
	doctrine = new_doc
	history.append("W%d  PIVOT TRACK → %s" % [wave, new_doc.display_name])
	return true


## Returns display names of currently online actives that would be knocked
## offline if part `id` were uninstalled in the Surgical Bay.
func uninstall_breaks_actives(id: StringName) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var p: PartData = loadout.find(id)
	if p == null or p.fixed:
		return out
	var now: BodyModel = body()
	var lo: BodyLoadout = loadout.copy()
	lo.remove(id)
	var after: BodyModel = BodyModel.new(config.frame, lo)
	for a: ActivePartData in lo.actives():
		if now.is_online(a.id) and not after.is_online(a.id):
			out.append(a.display_name)
	return out


func uninstall_refund_for(id: StringName) -> int:
	var p: PartData = loadout.find(id)
	if p == null or p.fixed:
		return 0
	return economy.uninstall_refund(p, id in starter_part_ids)


func uninstall_part(id: StringName) -> int:
	var p: PartData = loadout.find(id)
	if p == null or p.fixed:
		return -1
	var refund: int = economy.uninstall_refund(p, id in starter_part_ids)
	if not loadout.remove(id):
		return -1
	marks.erase(id)
	overclocked_parts.erase(id)
	economy.grant(refund)
	history.append("W%d  UNINSTALL %s (+%dc)" % [wave, p.display_name, refund])
	return refund


func reorder_active_slot(id: StringName) -> int:
	return loadout.cycle_slot(id)


func drop_weapon(gun: WeaponData) -> int:
	if guns.size() <= 1 or gun == null or not (gun in guns):
		return -1
	guns.erase(gun)
	economy.grant(SurvivalEconomy.REFUND_DROP_WEAPON)
	history.append("W%d  DROP %s (+%dc)" % [wave, gun.display_name, SurvivalEconomy.REFUND_DROP_WEAPON])
	return SurvivalEconomy.REFUND_DROP_WEAPON


# ------------------------------------------------------------------ W2.5 Boss Hardware Core

## Builds the Boss Core choice offer (Plan 2026 W2.5): if the player lacks the
## carried active's stat requirements, attaches a Built-In Frame Adapter
## (`adapter_bypass = true`) so the trophy installs online for every Track.
func make_boss_core_offer(carried: ActivePartData) -> Offer:
	var it: RunItem = config.item_for(carried) if carried else null
	if it == null and carried:
		it = config.item_by_id(carried.id)
	if it:
		if owns(it):
			if mark_of(it.id()) < RunItem.MAX_MARK:
				return make_offer(it, true, &"BOSS")
		else:
			var o: Offer = make_offer(it, false, &"BOSS")
			if o.offline != "":
				o.adapter_bypass = true
				refresh_offer(o)
			return o
	var alt: Offer = roll_boss_drop()
	if alt:
		alt.slot_tag = &"BOSS"
		if alt.offline != "" and not alt.upgrade:
			alt.adapter_bypass = true
			refresh_offer(alt)
	return alt


## Universal Boss Core fallback (Plan 2026 W2.5): +1 Free Mark Upgrade token
## (redeemable on any owned active on Tab 2) + 200 Creds.
func salvage_boss_core() -> int:
	free_mark_tokens += 1
	economy.grant(SurvivalEconomy.BOSS_SALVAGE_CREDS)
	history.append("W%d  SALVAGE BOSS CORE (+1 TOKEN, +%dc)" % [wave, SurvivalEconomy.BOSS_SALVAGE_CREDS])
	return SurvivalEconomy.BOSS_SALVAGE_CREDS


# ------------------------------------------------------------------ legacy drops (kept compatible)

## Legacy drop after a wave (§8.4): one offer (picked for you) or two to choose
## from. Kept for backwards compatibility with legacy tests; Survival 2.0 uses
## roll_terminal_offers().
func roll_drop() -> Array[Offer]:
	var out: Array[Offer] = []
	var choice: bool = drops == 0 or rng.randf() < config.choice_chance
	var first: Offer = _roll(true, -1, null)
	if first == null:
		return out
	out.append(first)
	if choice:
		var second: Offer = _roll(false, _kind_key(first), first.item)
		if second == null:
			second = _roll(false, -1, first.item)
		if second:
			out.append(second)
	return out


## A boss's drop (§8.7): a mark for an owned active if one can go up, else an
## active you don't have (boss-only ones included).
func roll_boss_drop() -> Offer:
	var ups: Array[RunItem] = upgradable()
	# The integrated part upgrades by choice on the bench. A random boss
	# fallback should reward the player's specialization first.
	ups.erase(config.item_by_id(REFLEX))
	if not ups.is_empty():
		return make_offer(ups[rng.randi() % ups.size()], true)
	if loadout.actives().size() < BodyLoadout.MAX_ACTIVES:
		var news: Array[RunItem] = []
		for it: RunItem in config.pool:
			if it.kind() == RunItem.Kind.ACTIVE and not owns(it):
				news.append(it)
		var pick: RunItem = _weighted(news, true)
		if pick:
			return make_offer(pick)
	return null


## Legacy boss drop helper (§8.7, BossConfig.drop).
func roll_boss_drops(carried: ActivePartData) -> Array[Offer]:
	var out: Array[Offer] = []
	var it: RunItem = config.item_for(carried) if carried else null
	if it == null:
		it = config.item_by_id(carried.id) if carried else null
	if it:
		if owns(it):
			if mark_of(it.id()) < RunItem.MAX_MARK:
				out.append(make_offer(it, true))
		else:
			var o: Offer = make_offer(it)
			var lo: BodyLoadout = loadout.copy()
			o.replaces = lo.install(it.active_at(1))
			out.append(o)
	if out.is_empty() or not out[0].replaces.is_empty():
		var alt: Offer = roll_boss_drop()
		if alt and (out.is_empty() or alt.item != out[0].item):
			out.append(alt)
	return out


## Kind keys: RunItem.Kind for new items, 3 for a mark.
const MARK_KEY: int = 3


func _kind_key(o: Offer) -> int:
	return MARK_KEY if o.upgrade else int(o.item.kind())


func _roll(with_doctrine: bool, avoid_kind: int, avoid: RunItem) -> Offer:
	var lists: Dictionary[int, Array] = {}
	var odds: Dictionary[int, float] = {
		int(RunItem.Kind.WEAPON): config.weapon_odds,
		int(RunItem.Kind.ACTIVE): config.active_odds,
		int(RunItem.Kind.PASSIVE): config.passive_odds,
	}
	for k: int in odds.keys():
		var l: Array[RunItem] = eligible(k)
		l.erase(avoid)
		if not l.is_empty():
			lists[k] = l
	if wave >= config.mark_from_wave:
		var ups: Array[RunItem] = upgradable()
		ups.erase(avoid)
		if not ups.is_empty():
			lists[MARK_KEY] = ups
			odds[MARK_KEY] = config.mark_odds
	if lists.size() > 1 and lists.has(avoid_kind):
		lists.erase(avoid_kind)
	if lists.is_empty():
		return null
	var total: float = 0.0
	for k: int in lists:
		total += odds[k]
	var x: float = rng.randf() * total
	var kind: int = -1
	for k: int in lists:
		if kind < 0:
			kind = k
	for k: int in lists:
		x -= odds[k]
		if x <= 0.0:
			kind = k
			break
	var items: Array[RunItem] = []
	items.assign(lists[kind])
	var it: RunItem = _weighted(items, with_doctrine)
	return make_offer(it, kind == MARK_KEY) if it else null


func _weighted(items: Array[RunItem], with_doctrine: bool) -> RunItem:
	if items.is_empty():
		return null
	var total: float = 0.0
	var ws: Array[float] = []
	for it: RunItem in items:
		var w: float = weight_of(it, with_doctrine)
		ws.append(w)
		total += w
	var x: float = rng.randf() * total
	for i: int in items.size():
		x -= ws[i]
		if x <= 0.0:
			return items[i]
	return items[items.size() - 1]


func _apply_offer(o: Offer) -> Array[PartData]:
	var removed: Array[PartData] = []
	drops += 1
	match o.item.kind():
		RunItem.Kind.WEAPON:
			guns.append(o.item.item as WeaponData)
		RunItem.Kind.PASSIVE:
			removed = loadout.install(o.item.item as PartData)
		RunItem.Kind.ACTIVE:
			var id: StringName = o.item.id()
			var existing: PartData = loadout.find(id)
			var keep_adapter: bool = o.adapter_bypass or (existing != null and existing.adapter_bypass)
			var part: ActivePartData = _active_for_run(o.item, o.mark, keep_adapter)
			if existing != null:
				# Same D-pad slot: replace in place.
				var i: int = loadout.parts.find(existing)
				loadout.parts[i] = part
			else:
				removed = loadout.install(part)
			marks[id] = o.mark
	for p: PartData in removed:
		marks.erase(p.id)
		overclocked_parts.erase(p.id)
	history.append("W%d  %s" % [wave, o.title()])
	return removed


## Takes an offer into the run. Returns the parts the body lost to fit it.
func take(o: Offer) -> Array[PartData]:
	var removed: Array[PartData] = _apply_offer(o)
	o.taken = true
	if o.item.id() == pinned_id:
		pinned_id = &""
	return removed
