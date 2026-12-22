class_name RumbleConfig
extends Resource
## How overlapping rumble events mix, and the pattern library
## (data/input/rumble.tres, docs/design.md §5.3b).

## Within one rank the stronger event wins on each motor. An event of
## another rank running at the same time adds this share of its strength on top.
@export_range(0.0, 1.0) var stack_share: float = 0.2
## Events kept at once. Over it the lowest rank goes first, then the weakest.
@export_range(1, 32) var max_events: int = 10
## Changes in strength smaller than this aren't sent to the controller.
@export_range(0.0, 0.2) var min_change: float = 0.015
@export var patterns: Dictionary[StringName, RumblePattern] = {}
