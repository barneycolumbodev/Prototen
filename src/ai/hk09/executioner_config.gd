class_name ExecutionerConfig
extends HunterConfig
## The HK-09 on the ground: the baseline's numbers, the shard gun on its arm,
## and what a man at the controls gets out of it (docs/design.md §8.8h, §8.8j).

@export_group("Shard gun")
## On its own it fills the coils (the gun's charge_time, with the whine that
## warns you), then lets a burst go and waits.
@export var burst_rounds: int
@export var burst_pause: float
## How fast the burst walks after you once it has started, m/s.
@export var burst_follow: float
@export var burst_spread_deg: float
## Share of a shard's energy its own bursts carry into the operative.
@export_range(0.05, 1.0) var burst_share: float = 1.0

@export_group("Pilot's rack")
@export var rack_rounds: int
## Run dry, seconds until the rack is full. Let go of the trigger sooner and
## it fills on its own, after a moment, this many a second.
@export var rack_seconds: float
@export var refill_delay: float
@export var refill_rate: float
@export var hip_spread_deg: float
@export var sights_spread_deg: float

@export_group("Pilot's sights")
@export var sights_seconds: float
## × the field of view, the stick and the stride with the gun up at the eye.
@export_range(0.3, 1.0) var sights_zoom: float = 1.0
@export_range(0.2, 1.0) var sights_look: float = 1.0
@export_range(0.2, 1.0) var sights_stride: float = 1.0
## Seconds from a sprint to the first shard.
@export var raise_seconds: float

@export_group("Pilot's saw")
@export var pilot_windup: float
@export var pilot_recovery: float

@export_group("Punch")
## Seconds to the knuckles arriving, and until the next one can go.
@export var punch_windup: float
@export var punch_seconds: float
@export var punch_reach: float
@export var punch_arc_deg: float
@export var punch_damage: float
## m/s along the way he looks, and up. Looking up sends them higher.
@export var punch_push: float
@export var punch_lift: float
## How far off it will go and get somebody, and how fast.
@export var punch_lunge: float
@export var punch_lunge_speed: float
@export var punch_wall_damage: float
## Real seconds and time scale of the stop when it lands.
@export var punch_stop: Vector2

@export_group("Quick step")
@export var step_speed: float
@export var step_seconds: float
@export var step_cooldown: float
@export var step_damage: float
@export var step_push: float
@export var step_lift: float
@export var step_fov: float
