class_name TumbleConfig
extends Resource
## How a man comes off his feet, hits things and gets up again (docs/design.md
## §5.7f): the throw, the dropkick, the slide, a door kicked in his face, and
## whoever he takes down with him. One file for everybody: data/enemies/tumble_default.tres.

const PATH: String = "res://data/enemies/tumble_default.tres"

@export_group("Body")
## Living men simulated at once. The next one falls the cheap way (a tilted capsule).
@export_range(1, 12) var max_living: int = 5
## Bodies thrown by an impact are pushed off their line by up to this much spin (rad/s).
@export var spin_jitter: float = 1.1
## How hard his muscles pull toward the pose he's trying to hold (1/s), and
## how much of it they manage in the air, on the floor and just after a slam.
@export var muscle_rate: float = 13.0
@export_range(0.0, 1.0) var tone_air: float = 0.34
@export_range(0.0, 1.0) var tone_floor: float = 0.16
@export_range(0.0, 1.0) var tone_stunned: float = 0.03
## Seconds he's a dead weight after a slam.
@export var stunned_for: float = 0.42

@export_group("Slam")
## Speed into a wall (m/s, along its normal) his body takes for free, and the
## damage per (m/s over it)² against something as hard as brick.
@export var wall_safe: float = 3.4
@export var wall_damage: float = 2.6
## The same for the floor: he lands on more of himself.
@export var floor_safe: float = 6.6
@export var floor_damage: float = 4.2
## Head, trunk, limbs: how much each part of him takes it to heart.
@export var head_share: float = 1.3
@export var trunk_share: float = 1.0
@export var limb_share: float = 0.3
## Hitting a wall with his head or trunk costs at least what his whole weight
## had into it, whichever part got there first.
@export var weight_share: float = 1.65
## Slams closer together than this are one slam (the worst of it counts).
@export var slam_window: float = 0.16
## Below this no sound and no dust.
@export var slam_min: float = 2.6
## This fast (m/s) he goes through a shut door instead of stopping at it, for this much.
@export var door_speed: float = 4.5
@export var door_damage: float = 26.0

@export_group("Into plaster")
## Seconds his head stays in the hole it made before he drops out of it.
@export var stick_time: float = 0.15
@export var stick_depth: float = 0.06

@export_group("Reel")
## Head first into a wall and still nearly upright: he staggers back off it
## holding his face. How upright (1 = straight), how far back, how long.
@export_range(0.0, 1.0) var reel_upright: float = 0.5
@export var reel_distance: float = 1.15
@export var reel_time: float = 1.35
## Hips no higher than this over the floor (m), or he just drops.
@export var reel_height: float = 1.5
## With more of his health left than this he shakes it off; less, and his legs go.
@export_range(0.0, 1.0) var reel_shrug: float = 0.7

@export_group("Down and up")
## Least and most seconds on the floor before he does anything about it.
@export var down_min: float = 0.35
@export var down_max: float = 2.6
@export var rise_speed: float = 1.3
@export var rise_blend: float = 0.32
@export var settle_speed: float = 0.75

@export_group("Broken")
## Slammed hard and left with this share of his health or less, he doesn't
## get up: against the wall or on his hands and knees, for you to finish.
@export_range(0.0, 1.0) var broken_share: float = 0.45
## The least a slam must have cost him for that.
@export var broken_damage: float = 14.0
## A plain throw doesn't kill a man with more than this share of his health
## by itself: it leaves him this much, for you to finish.
@export_range(0.0, 1.0) var spared_over: float = 0.6
@export_range(0.0, 1.0) var spared_left: float = 0.1
## Seconds he lasts if nobody does.
@export var broken_time: float = 11.0
## A wall this close to his hips and he ends up sitting against it.
@export var slump_reach: float = 1.05
@export var slump_gap: float = 0.21

@export_group("Into other men")
## Closing speed (m/s) that takes a standing man off his feet; less only staggers him.
@export var men_topple: float = 3.0
@export var men_stagger: float = 1.5
## How much of the closing speed he's given, and how much the flying man
## keeps, for two men of the same weight.
@export var men_transfer: float = 0.92
@export var men_keep: float = 0.76
@export var men_up: float = 2.6
## Turn (rad/s per m/s) from being hit above or below his middle, and off to one side.
@export var men_tip: float = 0.62
@export var men_twist: float = 0.85
## Damage per (m/s over men_topple)² to the man hit; the flying man takes a share.
@export var men_damage: float = 1.5
@export_range(0.0, 1.0) var men_damage_back: float = 0.4
@export var men_morale: float = 0.25
## Distance from his middle to the flying man's bones that counts as a hit,
## and how far over his head they can pass and still catch it.
@export var men_reach: float = 0.52
@export var men_over: float = 0.28
## This much further out he only catches them with an arm or a boot: they're
## shoved aside, on their feet.
@export var men_brush: float = 0.3
## Kicked with somebody behind him within this many metres (and this many
## degrees), he's driven into them instead of up over their heads.
@export var pack_range: float = 5.5
@export_range(0.0, 45.0) var pack_cone_deg: float = 24.0
@export_range(0.0, 30.0) var pack_steer_deg: float = 14.0


static var _shared: TumbleConfig


static func shared() -> TumbleConfig:
	if _shared == null:
		_shared = load(PATH) as TumbleConfig
	return _shared
