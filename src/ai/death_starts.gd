class_name DeathStarts
extends Resource
## The starts a death can have and when they're used (docs/design.md §5.5a).
## Values: data/gore/death_starts.tres.

## Farther than this (m), or out of the picture, he falls as physics has it.
@export var reach: float = 24.0
## How hard the bones are pulled along (0..1), and how fast at most (m/s, rad/s).
@export_range(0.0, 1.0) var grip: float = 0.85
@export var max_speed: float = 6.0
@export var max_turn: float = 14.0
## Angles and times differ from death to death by this share.
@export_range(0.0, 0.5) var spread: float = 0.16
## Above this push (WeaponData.ragdoll_push) the round throws him instead.
@export var max_push: float = 1.4
## Moving faster than this (m/s) he goes down running.
@export var running: float = 2.2
## A wall this close (m) behind him stops him, and he slides down it.
@export var wall: float = 1.0

@export_group("Starts")
## Head or spine: everything lets go at once.
@export var head: FallMove
@export var belly: FallMove
@export var leg: FallMove
@export var chest: FallMove
@export var neck: FallMove
## Hit from behind, anywhere in the trunk.
@export var back: FallMove
@export var run: FallMove
@export var against_wall: FallMove
