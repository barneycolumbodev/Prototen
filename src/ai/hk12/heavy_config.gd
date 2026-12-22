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
