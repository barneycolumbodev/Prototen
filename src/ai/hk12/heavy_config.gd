class_name HeavyConfig
extends HunterConfig
## The HK-12: the baseline's numbers plus a turret and a belt.

@export_group("Autocannon")
## Rounds per burst under its own control.
@export var burst_rounds: int
@export var burst_pause: float
## How fast the turret can follow, on its own and under a pilot. Slower than
## a man sprinting across it, faster than one walking.
@export var slew_deg: float
@export var pilot_slew_deg: float
## Traverse towards the head and away from it, then down and up.
@export var traverse_in_deg: float
@export var traverse_out_deg: float
@export var depress_deg: float
@export var elevate_deg: float
@export var spread_deg: float
## A pilot's belt, and the time to feed the next one.
@export var belt_rounds: int
@export var belt_seconds: float
@export_group("Hammer")
## Seconds before the blow that the head's thrusters light.
@export var ignition: float
## Share of the wind-up during which it can still turn to follow you.
@export_range(0.0, 1.0) var commit: float
## Inside its own reach, how often it brings the hammer down instead of round.
@export_range(0.0, 1.0) var slam_chance: float
@export var tread_shake: float
@export var tread_range: float
@export_group("Piloted hammer: reach")
## Only with a man at the controls (Mk II and III, docs/design.md §8.8j). Its
## own computer, and a Mk I link, swing it standing still.
## Metres from the chassis it will go for a man: a sweep, a slam.
@export var lunge_reach: Vector2
## The furthest the chassis steps into a blow, and with nobody there and the
## stick held forward.
@export var lunge_step: float
@export var lunge_free: float
## What it leaves between itself and him.
@export var lunge_gap: float
@export var lunge_speed: float
## The step, as shares of the wind-up: when it starts, when it's over.
@export var lunge_window: Vector2
## Share of the wind-up after which nothing changes its mind.
@export_range(0.0, 1.0) var lunge_commit: float
## When the boot comes down, as a share of the wind-up.
@export_range(0.0, 1.0) var lunge_plant: float
## It stops at a floor further down than this.
@export var lunge_drop: float
@export_group("Piloted hammer: tracking")
## Degrees either side of the sight it looks for a man; the one under the sight first.
@export var track_cone_deg: float
## How fast it turns on to him by itself, and how far off where the pilot faces.
@export var track_rate_deg: float
@export var track_limit_deg: float
## The pilot looked this far away from him: let him go.
@export var track_lose_deg: float
## He's this much further off than a full step would reach: let him go.
@export var track_slack: float
@export_group("Piloted hammer: contact")
## Seconds into the clip that the head is dangerous.
@export var sweep_live: Vector2
## Metres a second a clean hit gives a man, and up. At the ends of the arc he
## only gets `shove`.
@export var sweep_throw: float
@export var sweep_lift: float
@export var sweep_clean_deg: float
## How much of the throw goes the way the head is travelling, for each part outward.
@export var sweep_drag: float
## Turning over as he goes, rad/s: head first along his path, and round.
@export var sweep_spin: Vector2
## A man whose chest is this close to where it lands goes under it.
@export var slam_core: float
## How fast he's driven down, and out from under it.
@export var slam_drive: float
@export var slam_spill: float
@export var slam_crater: float
@export_group("Piloted hammer: feel")
## Seconds and world speed of the stop on contact, once a blow.
@export var sweep_stop: Vector2
@export var slam_stop: Vector2
## The pad: (weak, strong, seconds) as the boot lands, and after the blow.
@export var plant_rumble: Vector3
@export var after_rumble: Vector3
