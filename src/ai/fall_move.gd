class_name FallMove
extends Resource
## How a body goes in the first moments of a death (DeathStart). Degrees.
## Forward is where he faces; "hurt" is the side he was hit on.

## Seconds until the fall is all physics.
@export_range(0.1, 0.8) var time: float = 0.3
## Forward bend of the hips, belly, chest and head, against how he stood.
@export var bend: Vector4 = Vector4.ZERO
## The bend goes the way the round went instead of forward.
@export var by_shot: bool = false
## Lean of the whole trunk toward the hurt side.
@export var lean: float = 0.0
## Thigh forward and shin back, from hanging straight: hurt leg, other leg.
@export var hurt_leg: Vector2 = Vector2(20.0, 30.0)
@export var other_leg: Vector2 = Vector2(20.0, 30.0)
## Upper arms forward and out from the side, and the elbows' bend. Zero upper
## and elbow: the arms go limp.
@export var arms: Vector3 = Vector3.ZERO
## Carried this far (m) the way the round went.
@export var travel: float = 0.0
## 1: the feet stay where they are. 0: they slip out from under him.
@export_range(0.0, 1.0) var planted: float = 1.0
