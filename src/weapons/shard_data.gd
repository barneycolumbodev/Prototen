class_name ShardData
extends Resource
## What a tungsten splinter does to a man (docs/design.md §4.22). The RC-6's rod
## is a punch: one hole and everything behind it. A splinter is a blade with no
## weight to it. It opens him along its edge, goes out through the other side,
## and he empties. Guns with one (WeaponData.shard) never burst a body or break
## a limb up: what they take off comes off whole.

@export var display_name: String = "1.1 g tungsten splinter"

@export_group("The cut")
## Length of the slit it opens going in (shortest, longest), metres, and how
## much longer the one it leaves by is.
@export var slit_m: Vector2 = Vector2(0.12, 0.21)
@export_range(1.0, 3.0) var exit_scale: float = 1.45
@export_range(0.002, 0.03) var slit_width_m: float = 0.014
## The blood that goes into his clothes round it, metres (it spreads to three times that).
@export_range(0.0, 0.07) var soak_m: float = 0.026
## Drops thrown off the edge, in the plane of the cut, and how fast (m/s).
@export_range(0, 60) var fan_drops: int = 26
@export var fan_speed: Vector2 = Vector2(4.5, 11.0)

@export_group("Bleeding")
## Each cut adds this to what he loses a second, up to the most. Nothing closes it.
@export_range(0.0, 60.0) var bleed_per_cut: float = 9.0
@export_range(0.0, 120.0) var bleed_max: float = 38.0
## Pressure behind a cut's spurts (1 = a stump) and how long it lasts, seconds.
@export_range(0.0, 1.5) var spurt: float = 0.72
@export_range(0.0, 20.0) var spurt_time: float = 5.5

@export_group("Cutting him up (Maximum gore)")
## Cuts close to the same joint before the limb comes away.
@export_range(1, 12) var hand_cuts: int = 1
@export_range(1, 12) var arm_cuts: int = 2
@export_range(1, 12) var leg_cuts: int = 3
@export_range(1, 12) var neck_cuts: int = 2
## How near the joint a cut has to be to count (GoreConfig.falloff: 1 within
## 10 cm, 0 at 40 cm).
@export_range(0.1, 1.0) var joint_share: float = 0.45
## Speed the piece leaves at, m/s.
@export_range(0.0, 12.0) var part_speed: float = 2.4

@export_group("Machines")
## × damage to hunter-killers and plate: the first thing it was meant for.
@export_range(0.1, 5.0) var machine_scale: float = 1.0


func cuts_to_sever(segment: StringName) -> int:
	var s := String(segment)
	if s == "head":
		return neck_cuts
	if s.begins_with("hand"):
		return hand_cuts
	return leg_cuts if s.begins_with("thigh") or s.begins_with("shin") else arm_cuts
