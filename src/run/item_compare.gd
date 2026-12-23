class_name ItemCompare
extends RefCounted
## A new item next to what it replaces, in plain words (docs/polish-plan.md F6):
## a few short lines, each better or worse. Read-only: it never touches the run.

class Line:
	extends RefCounted
	var good: bool
	var text: String
	## How big the change is, next to what you have.
	var weight: float = 0.0

	func _init(p_good: bool, p_text: String) -> void:
		good = p_good
		text = p_text

## What the lines compare with: "MP5/SD-L", or "" for your body as it is.
var against: String = ""
var lines: Array[Line] = []

const MOST: int = 4

## Stat -> what a player notices when it goes up, and when it goes down.
const WORDS: Dictionary[StringName, Array] = {
	&"max_health": ["More health", "Less health"],
	&"damage_per_kj": ["Rounds hurt you more", "Rounds hurt you less"],
	&"regen_rate": ["Heals faster", "Heals slower"],
	&"regen_delay": ["Healing starts later", "Healing starts sooner"],
	&"kill_heal": ["Heals more on a kill", "Heals less on a kill"],
	&"move_speed": ["Faster on your feet", "Slower on your feet"],
	&"agility": ["Turns and stops quicker", "Turns and stops slower"],
	&"jump": ["Jumps higher", "Jumps lower"],
	&"slide": ["Slides further", "Slides less far"],
	&"wallrun": ["Longer wall-runs", "Shorter wall-runs"],
	&"climb": ["Climbs higher", "Climbs lower"],
	&"strength": ["Stronger", "Weaker"],
	&"structure": ["Skeleton takes more load", "Skeleton takes less load"],
	&"carry_kg": ["Carries heavier guns", "Carries lighter guns"],
	&"impact": ["Hits send men further", "Hits send men less far"],
	&"melee_power": ["Harder melee", "Softer melee"],
	&"melee_speed": ["Faster melee", "Slower melee"],
	&"recoil": ["More recoil", "Less recoil"],
	&"aim_speed": ["Aims faster", "Aims slower"],
	&"reload_speed": ["Reloads faster", "Reloads slower"],
	&"handling": ["Draws faster", "Draws slower"],
	&"stability": ["Steadier on the move", "Shakier on the move"],
	&"slide_reload": ["Slides load more rounds", "Slides load fewer rounds"],
	&"holster_reload": ["Holstered guns reload", "Holstered guns stop reloading"],
	&"handgun": ["Better with pistols", "Worse with pistols"],
	&"shotgun": ["Better with shotguns", "Worse with shotguns"],
	&"rifle": ["Better with rifles", "Worse with rifles"],
	&"heavy": ["Better with heavy guns", "Worse with heavy guns"],
	&"profile": ["Easier to hit", "Harder to hit"],
	&"signature": ["Spotted sooner", "Spotted later"],
	&"noise": ["Louder steps", "Quieter steps"],
	&"stealth_damage": ["Ambushes hit harder", "Ambushes hit softer"],
	&"cloak_shot_damp": ["Shots break the cloak more", "Shots break the cloak less"],
	&"processing": ["Longer, deeper slow time", "Shorter slow time"],
	&"connectivity": ["Stronger neural link", "Weaker neural link"],
	&"drone_perf": ["Better drones", "Worse drones"],
	&"perception": ["Aim follows men better", "Aim follows men less"],
	&"power_supply_w": ["More power", "Less power"],
	&"power_capacity_j": ["Bigger power reserve", "Smaller power reserve"],
	&"kinetic_power": ["More power from running", "Less power from running"],
	&"heat_capacity_j": ["Holds more heat", "Holds less heat"],
	&"heat_dissipation_w": ["Cools faster", "Cools slower"],
	&"capacity": ["More room for parts", "Less room for parts"],
	&"salvage_yield": ["More creds and ammo", "Fewer creds and less ammo"],
}


static func of(state: RunState, offer: RunState.Offer, in_hand: WeaponData = null) -> ItemCompare:
	var c := ItemCompare.new()
	match offer.item.kind():
		RunItem.Kind.WEAPON:
			c._guns(offer.item.item as WeaponData, _rival(state, offer.item.item as WeaponData, in_hand))
		RunItem.Kind.PASSIVE:
			c._part(state, offer)
	if not offer.replaces.is_empty():
		c.against = offer.replaces[0].display_name
	return c


## The gun it would stand in for: the same kind if you carry one, else the one in your hands.
static func _rival(state: RunState, gun: WeaponData, in_hand: WeaponData) -> WeaponData:
	for g: WeaponData in state.guns:
		if g.wheel_category == gun.wheel_category and g.display_name != gun.display_name:
			return g
	if in_hand and in_hand.display_name != gun.display_name and in_hand in state.guns:
		return in_hand
	return state.guns[0] if not state.guns.is_empty() else null


func _guns(new: WeaponData, old: WeaponData) -> void:
	if new == null or old == null:
		return
	against = old.display_name
	if new.grenade:
		lines.append(Line.new(true, "Blasts everyone near"))
	elif new.bolt:
		lines.append(Line.new(true, "Rounds burst inside a man"))
	elif new.plasma:
		lines.append(Line.new(true, "Burns men and sets them alight"))
	elif not (old.grenade or old.bolt or old.plasma):
		_ratio(_hit(new) / _hit(old), "Hits harder", "Hits softer")
	_ratio(_rate(new) / _rate(old), "Fires faster", "Fires slower")
	if new.magazine_size != old.magazine_size:
		lines.append(Line.new(new.magazine_size > old.magazine_size, "%d rounds, not %d" % [new.magazine_size, old.magazine_size]))
	_ratio(_reload(old) / _reload(new), "Reloads faster", "Reloads slower")
	_ratio(new.carry_speed_scale / old.carry_speed_scale, "Lighter to carry", "Heavier to carry", 0.04)
	lines = lines.slice(0, MOST)


## What one shot does to a chest: it leaves only what 22 cm of flesh stops
## (11 J a centimetre, data/surfaces/flesh.tres).
static func _hit(g: WeaponData) -> float:
	return maxf(g.damage_for(minf(g.muzzle_energy(), 242.0 / g.penetration_scale)) * g.pellets, 0.01)


static func _rate(g: WeaponData) -> float:
	return 1.0 / maxf(g.fire_interval, 0.01)


static func _reload(g: WeaponData) -> float:
	if g.loads_singly():
		return g.reload_open_time + g.round_load_time * g.magazine_size + g.reload_close_time
	return g.reload_empty_time


func _ratio(r: float, up: String, down: String, least: float = 0.12) -> void:
	if r > 1.0 + least:
		lines.append(Line.new(true, up))
	elif r < 1.0 / (1.0 + least):
		lines.append(Line.new(false, down))


## Every stat that moves with the part in and what it pushes out gone, the biggest changes first.
func _part(state: RunState, offer: RunState.Offer) -> void:
	var before: BodyModel = state.body()
	var fitted: BodyLoadout = state.loadout.copy()
	var part := offer.item.item as PartData
	fitted.install(part)
	var after := BodyModel.new(state.config.frame, fitted)
	if not after.is_online(part.id):
		return  # The card says what it needs before it does anything.
	var found: Array[Line] = []
	for stat: StringName in WORDS:
		var was: float = before.stat(stat)
		var now: float = after.stat(stat)
		if absf(now - was) <= 0.005:
			continue
		var words: String = WORDS[stat][0 if now > was else 1]
		var line := Line.new((now > was) == (Stats.better(stat) > 0), "%s  %s → %s" % [words, Stats.format(stat, was), Stats.format(stat, now)])
		line.weight = absf(now - was) / maxf(absf(was), 0.2)
		found.append(line)
	found.sort_custom(func(a: Line, b: Line) -> bool: return a.weight > b.weight)
	lines.append_array(found.slice(0, MOST))
