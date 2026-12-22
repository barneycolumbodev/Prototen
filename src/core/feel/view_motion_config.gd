class_name ViewMotionConfig
extends Resource
## How everything that moves the view adds up (data/player/view_motion.tres,
## docs/design.md §5.3b).

## Degrees the view may be turned off the aim by everything together: blasts,
## hits taken, landings, blows and the Clinch on top of the gun's recoil. A
## single event stronger than this still shows whole; only stacks are cut.
@export_range(2.0, 40.0) var ceiling_deg: float = 15.0
## Metres the view may sink in all (landings, heel strikes, the body's lunge).
@export_range(0.05, 0.5) var dip_max: float = 0.19

@export_group("Blast shake")
## Degrees (pitch, yaw, roll) at strength 1.
@export var shake_deg: Vector3 = Vector3(2.4, 1.8, 1.6)
## A new blast adds this share of its strength on top of the one running...
@export_range(0.0, 1.0) var shake_stack_share: float = 0.25
## ...up to this. One blast alone may be stronger, up to `shake_max`.
@export_range(0.5, 2.0) var shake_stack_max: float = 1.45
@export_range(0.5, 3.0) var shake_max: float = 2.0
## It fades by x + strength × y every real second.
@export var shake_fade: Vector2 = Vector2(0.6, 1.6)
