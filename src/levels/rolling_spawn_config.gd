class_name RollingSpawnConfig
extends Resource
## Rolling enemy spawns for open maps (owner, 2026-11-04): start with
## `start_count`; whenever fewer than `low_water` are still fighting, send
## `batch` more. Every one comes in out of the player's sight.

@export var start_count: int = 8
@export var low_water: int = 4
@export var batch: int = 3
## Seconds between two spawns of the same batch.
@export var spawn_gap: float = 0.6
## Never closer than this to the player (metres).
@export var min_distance: float = 14.0
## Preferred distance band: spawns here score best.
@export var preferred_min: float = 18.0
@export var preferred_max: float = 38.0
## Keep this many dead bodies at most (oldest go first).
@export var max_bodies: int = 10
## Hard cap on living enemies (CLAUDE.md §8: 12).
@export var max_alive: int = 12
## Role mix by weight.
@export var gunman_weight: float = 0.62
@export var enforcer_weight: float = 0.26
@export var red_pole_weight: float = 0.12
## Hatchet Men (docs/design.md §8.8), 2026-11-15.
@export var hatchet_man_weight: float = 0.0
## Attack dogs (docs/design.md §8.8b), 2026-11-17.
@export var attack_dog_weight: float = 0.0
## Triad Flamers (docs/design.md §8.8c), 2026-11-23.
@export var flamer_weight: float = 0.0
## Bruisers (the Saiga-12K) and Grenadiers (M32), 2026-12-01 (docs/design.md §8.8d, §8.8e).
@export var bruiser_weight: float = 0.0
@export var grenadier_weight: float = 0.0
## Two-person MG42 heavy-weapons team (Gunner + Ammo Bearer), docs/design.md §8.8f.
@export var mg42_team_weight: float = 0.0
## The jet troopers (docs/design.md §8.8g): the Kite (M14, high) and the rare
## Hornet (two switched Glocks, low and close).
@export var kite_weight: float = 0.0
@export var hornet_weight: float = 0.0
## Regular enemies added by hand to a Sandbox map that doesn't normally send them.
@export_range(0.01, 1.0) var sandbox_extra_weight: float = 0.08
## One HK-09 in the opening group, then at least this many arrivals apart.
## Zero leaves the chassis out of this roster.
@export var hunter_interval: int = 0
## Chance that a Hunter-Killer after the first is the HK-12 heavy destroyer
## instead. Never two in a row (docs/design.md §8.8k).
@export_range(0.0, 1.0) var heavy_chance: float = 0.0
## How aware a new arrival is (0..1) and whether it knows where you are.
@export var arrival_awareness: float = 0.6


## Reserve the opening slot on maps with jet troops. Subsequent arrivals use the full mix.
func opening_role(r: float) -> String:
	if kite_weight + hornet_weight > 0.0:
		return "kite" if r * (kite_weight + hornet_weight) < kite_weight else "hornet"
	return pick_role(r)


const PICKED: Array[String] = ["gunman", "enforcer", "hatchet_man", "attack_dog", "flamer", "bruiser", "grenadier", "mg42_gunner", "kite", "hornet"]


func _weights() -> Array[float]:
	return [gunman_weight, enforcer_weight, hatchet_man_weight, attack_dog_weight, flamer_weight,
			bruiser_weight, grenadier_weight, mg42_team_weight, kite_weight, hornet_weight]


## The roles this mix can send that are men (dogs and robots have no wardrobe).
## The gunman is always one: he stands in for a role that doesn't fit.
func men() -> Array[String]:
	var out: Array[String] = ["gunman"]
	var weights: Array[float] = _weights()
	for i: int in PICKED.size():
		if weights[i] > 0.0 and PICKED[i] not in out and PICKED[i] != "attack_dog":
			out.append(PICKED[i])
	if red_pole_weight > 0.0:
		out.append("red_pole")
	if mg42_team_weight > 0.0:
		out.append("mg42_loader")
	return out


func pick_role(r: float) -> String:
	# Red Pole last: what's left over.
	var names: Array[String] = PICKED
	var weights: Array[float] = _weights()
	var total: float = red_pole_weight
	for w: float in weights:
		total += w
	var x: float = r * total
	for i: int in names.size():
		x -= weights[i]
		if x < 0.0:
			return names[i]
	return "red_pole"


## Keep the map's relative odds among enabled enemies. With only one free
## place a two-person team must wait, even when it is the only choice.
func pick_allowed(roles: Array[String], rng: RandomNumberGenerator, room_for_team: bool) -> String:
	if roles.is_empty() or (not room_for_team and roles.size() == 1 and roles[0] == "mg42_gunner"):
		return ""
	var weights := _weights()
	var choices: PackedFloat32Array = []
	for role: String in roles:
		var i := PICKED.find(role)
		var weight := weights[i] if i >= 0 else 0.0
		if role == "red_pole":
			weight = red_pole_weight
		if weight == 0.0:
			weight = sandbox_extra_weight
		if role == "mg42_gunner" and not room_for_team:
			weight = 0.0
		choices.append(weight)
	return roles[rng.rand_weighted(choices)]
