class_name ExecutionConfig
extends Resource
## Executions on men who've given up (docs/design.md §5.10). Tuning lives in
## data/player/execution_default.tres.

@export_group("Reach")
## Flat distance to him (m), and the full cone he has to be in (degrees).
@export var reach: float = 2.6
@export_range(10.0, 160.0) var cone_deg: float = 80.0

@export_group("Reward")
## Health back, as a share of the maximum.
@export_range(0.0, 1.0) var heal: float = 0.22
## Seconds off every active's recharge.
@export var recharge: float = 4.0
## The operative can't be hurt for this long after it (s).
@export var grace: float = 0.8

@export_group("Choice")
## Reserve this share before splitting the remainder between equipment.
@export_range(0.0, 1.0) var unarmed_chance: float = 0.35
@export var gun_weight: float = 1.0
@export var blade_weight: float = 6.0
@export var part_weight: float = 1.3
@export var place_weight: float = 2.2
## The last few played don't come up again while something else fits.
@export_range(0, 12) var remember: int = 5

@export_group("Physical profiles")
## Mass in kg includes installed hardware. Strength is capped by structure.
@export var light_max_kg: float = 120.0
@export var light_max_strength: float = 1.05
@export var heavy_min_kg: float = 140.0
@export var heavy_min_strength: float = 1.15

@export_group("Camera")
## Limit corrections for a closing door or a passing prop, in metres per second.
@export_range(0.5, 8.0) var camera_avoid: float = 3.4
## Ease back onto the path after passing a loose object, in metres per second.
@export_range(0.1, 4.0) var camera_recover: float = 1.4
## How quickly automatic framing can follow the actors or widen the lens.
@export_range(0.1, 3.0) var camera_follow: float = 0.85
@export_range(0.1, 3.0) var camera_zoom: float = 0.8
