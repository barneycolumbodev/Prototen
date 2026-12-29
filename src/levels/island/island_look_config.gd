class_name IslandLookConfig
extends JungleLookConfig
## Deep Water's look (data/levels/island_look.tres): Red Teak's values plus
## the polish on stone and tile and the sea.

@export_group("Polish")
## How strongly marble, lacquer and glazed tile mirror the sky.
@export var reflect_gain: float = 1.0
## How much the texture relief (plaster, joints, wood grain, stone) bends the baked light.
@export_range(0.0, 1.5) var relief: float = 1.0

@export_group("Sea")
## Tilt of the waves close by, and how much sky they mirror.
@export var sea_chop: float = 0.34
@export var sea_reflect: float = 0.85
