class_name RumblePattern
extends Resource
## A named rumble (docs/design.md §5.3b): steps played one after another,
## each (weak motor, strong motor, seconds). A step of zeros is a pause.

@export var steps: PackedVector3Array = PackedVector3Array()
## How it ranks against other events (Rumble.Rank).
@export_enum("Step", "Gear", "Gun", "Hit", "Hurt") var rank: int = 1
