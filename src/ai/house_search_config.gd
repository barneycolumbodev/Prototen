class_name HouseSearchConfig
extends Resource
## How a squad goes about it when the operative disappears into a building
## (HouseSearch; docs/design.md §7.4). data/enemies/house_search.tres.

@export_group("Losing him")
## Nobody has seen or heard him for this long: he's gone to ground.
@export var lose_after: float = 3.0
## Outdoors, while he keeps quiet, the lookouts take this long to find him again.
@export var quiet_refresh: float = 11.0
## More noise than this (Player.noise_level) and he isn't hiding.
@export var quiet_noise: float = 0.95

@export_group("At the doors")
## Men a door is given, and how far off its middle the pair beside it stands
## (metres past the frame), how far out from the wall, how far back the third.
@export var men_per_door: int = 4
@export var beside: float = 0.65
@export var off_wall: float = 0.8
@export var back: float = 3.4
## They wait for each other this long at most, then this long at the door.
@export var gather_time: float = 11.0
@export var hold_min: float = 5.0
@export var hold_max: float = 10.0
## A shot or a slammed door from inside: they stop waiting.
@export var hurry: float = 1.2
## Seconds between things they shout at the house.
@export var shout_every: float = 3.6

@export_group("Going in")
## How long they search the house, and how long after that before anyone
## finds him somewhere else.
@export var search_time: float = 17.0
@export var cold_time: float = 6.0
## Power of the point man's boot (1 = the operative's).
@export var boot: float = 0.8
