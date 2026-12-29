class_name BreachConfig
extends Resource
## How Deep Water's doors move and what a kicked one does
## (data/levels/breach.tres; docs/design.md §7.4).

@export_group("Quiet")
## You walk up to a shut door: from this far (metres) it starts to give.
@export var ease_reach: float = 1.15
## Seconds to swing it open at a walk, and crouched.
@export var ease_time: float = 0.42
@export var ease_time_crouched: float = 0.75
## Nobody near it for this long: it swings shut.
@export var shut_after: float = 1.6
@export var shut_time: float = 0.55
@export var open_deg: float = 88.0

@export_group("Kick")
## Running at a shut door faster than this (m/s) kicks it. R3 always does.
@export var kick_speed: float = 5.4
## Reach of R3 (metres to the door), and seconds from the press to the boot landing.
@export var kick_reach: float = 1.9
@export var kick_time: float = 0.13
@export var kick_cooldown: float = 0.6
## Seconds the leaf takes to slam round, and how far.
@export var slam_time: float = 0.13
@export var slam_deg: float = 104.0
## Kicks (or their worth in gunfire) the hinges stand. A strong body takes a door off in one.
@export var hinges: float = 1.45
## Loose ends: speed of a leaf that comes off (m/s), seconds before it lies still for good.
@export var fly_speed: float = 7.5
@export var fly_time: float = 4.0

@export_group("Who's behind it")
## Straight behind it, this deep (metres): thrown back.
@export var throw_depth: float = 2.3
@export var throw_speed: float = 7.6
@export var throw_up: float = 3.1
@export var throw_damage: float = 26.0
@export var throw_stun: float = 1.5
@export var throw_tumble: float = 78.0
## Beside it, against the wall: knocked off balance.
@export var side_reach: float = 1.9
@export var side_push: float = 3.4
@export var morale_loss: float = 0.35
## Heard this far as a kicked-in door (metres).
@export var noise: float = 18.0
## One man or more in its way: the world slows this much, for this long (real seconds).
@export var slow_scale: float = 0.3
@export var slow_time: float = 0.34
@export var rumble: Vector3 = Vector3(0.7, 1.0, 0.16)
@export var view_kick: Vector3 = Vector3(-2.6, 0.0, 1.2)

@export_group("Men")
## A man on his way through opens it in this many seconds.
@export var men_reach: float = 1.25
@export var men_time: float = 0.36
## Kicked in on you by them: shoved back (m/s) and hurt a little.
@export var men_shove: float = 5.0
@export var men_damage: float = 6.0

@export_group("Gunfire")
## Damage a leaf takes before the hinges go.
@export var wear_limit: float = 520.0
