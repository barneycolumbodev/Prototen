class_name RavagerBlow
extends Resource
## One thing the Ravager hits with (docs/design.md §8.8l).

@export var damage: float
## Metres a second it gives a man: away, and up.
@export var push: float
@export var lift: float
## How it turns him over (rad/s about the axis across his path; under 0 his
## head goes first).
@export var spin: float
## From the middle of its chest, and how far to the sides (degrees, the whole arc).
@export var reach: float
@export var arc_deg: float
@export var height: float = 1.5
## One man, or everybody in the arc.
@export var wide: bool
## Seconds and world speed of the stop on contact.
@export var stop: Vector2
## What its pilot feels, 0..1.
@export var shock: float
## How far forward it steps into it (m/s), to where the blow lands.
@export var step: float
## Speed at which walls crater for whoever it sent into them (0: never).
@export var crater: float
## Heads and limbs come off men who don't survive it.
@export_range(0.0, 1.0) var tear: float
