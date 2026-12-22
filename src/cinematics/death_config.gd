class_name DeathConfig
extends Resource
## The operative's death in third person (docs/design.md §5.11). Tuning lives
## in data/player/death_default.tres.

@export var enabled: bool = true

@export_group("Length")
## The scene is over after this long whatever happens (s, real time).
@export_range(1.0, 10.0) var longest: float = 6.0
## A or RB skips it from here on (s, real time).
@export_range(0.0, 5.0) var skip_after: float = 1.0
## The last shot stays this long before he comes back (s).
@export_range(0.0, 5.0) var linger: float = 0.8

@export_group("The killer")
## Whoever killed him comes to finish it, from as far as this (m)...
@export var finisher_range: float = 40.0
## ...or, when nobody can say who did it, the nearest man within this.
@export var stand_in_range: float = 14.0
## From closer than this he comes from where he stands. From further he walks
## in from just outside the picture.
@export var near_range: float = 7.0
@export var walk_speed: float = 2.0
@export var run_speed: float = 4.6
## A second man this close may shoot along, this often.
@export var mate_range: float = 11.0
@export_range(0.0, 1.0) var mate_chance: float = 0.55

@export_group("Picture")
@export_range(0.1, 1.0) var slow_speed: float = 0.35
## Real seconds of slow motion on the killing blow.
@export var slow_seconds: float = 0.45
## His gun goes off as he goes down, this often.
@export_range(0.0, 1.0) var wild_shots: float = 0.6
## How soaked he ends up, 0 to 1.
@export_range(0.0, 1.0) var soak: float = 0.85
@export var pool_radius: float = 0.75
## The last few deaths don't come up again while something else fits.
@export_range(0, 6) var remember: int = 3
