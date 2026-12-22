class_name SmoothMotion
extends RefCounted
## Draws what the simulation moves in steps at every frame in between
## (docs/design.md §5.8). The simulation runs 60 steps a second and the camera
## is drawn between them; a man who only moved on the steps stood still every
## second frame of a 120 Hz picture and jumped unevenly at 40.
##
## It's the engine's own 3D physics interpolation, switched on for the things
## that opt in and off for everything else: most of the game (the camera, the
## arms, the effects) already moves every frame, and would lag a step if it
## were drawn between steps as well. Only the drawing changes. `global_position`,
## hit zones and muzzles stay where the simulation has them.
##
## Turned on at run time and not in the project settings: those would also
## switch off the engine's own timing correction (`physics_jitter_fix`).

const ON: Node.PhysicsInterpolationMode = Node.PHYSICS_INTERPOLATION_MODE_ON
const OFF: Node.PhysicsInterpolationMode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Called once at start (TimeControl). `--no-smooth` draws the steps as they
## are, for before and after measurements.
static func enable(tree: SceneTree) -> void:
	tree.root.physics_interpolation_mode = OFF
	tree.physics_interpolation = "--no-smooth" not in OS.get_cmdline_user_args()


## `n` and what hangs on it move on physics steps: draw them in between.
static func on(n: Node3D) -> void:
	n.physics_interpolation_mode = ON


## `n` is moved every drawn frame (a cutscene has hold of it): draw it where it is.
static func off(n: Node3D) -> void:
	n.physics_interpolation_mode = OFF


## Where `n` is drawn this frame. For marks, shadows and hands that have to sit
## on it. Anything the simulation reads wants `global_transform`.
static func drawn(n: Node3D) -> Transform3D:
	return n.get_global_transform_interpolated()


## A world point on `n` (a head, a hand on his neck), moved to where `n` is drawn.
static func drawn_point(n: Node3D, at: Vector3) -> Vector3:
	return drawn(n) * n.global_transform.affine_inverse() * at


## How far this frame is between the last two steps, 0 to 1. (1 when nothing is
## drawn in between, so `was.lerp(now, fraction())` is simply `now`.)
static func fraction(tree: SceneTree) -> float:
	if not tree.physics_interpolation or Engine.is_in_physics_frame():
		return 1.0
	return clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
