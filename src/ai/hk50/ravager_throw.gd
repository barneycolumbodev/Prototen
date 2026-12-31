class_name RavagerThrow
extends Resource
## One way the Ravager throws a man (docs/design.md §8.8l).

## What the ring calls it.
@export var label: String
@export var clip: StringName
## Metres a second, let go of early and held to the end.
@export var speed: float
@export var speed_full: float
## Added to the aim, upwards (m/s), and how he turns over (rad/s): end over
## end, and flat round.
@export var lift: float
@export var tumble: float
@export var whirl: float
@export var gravity: float = 9.8
@export var damage: float
@export var stun: float = 2.4
## Hands that hold him down on the floor afterwards let the next throw follow.
@export var sticks: bool
