class_name ViewmodelConfig
extends Resource
## Where the first-person weapon and arms sit relative to the eye. Positions are
## in the weapon's model space (glTF axes: +X muzzle, +Y up, +Z the gun's right
## side; origin on the bore axis above the grip), so they match the camera
## used for the Blender previews (raw_assets/characters/fp_arms/build.py).

## Eye position in weapon space.
@export var eye_position: Vector3 = Vector3(-0.31, 0.05, -0.058)
## Point in weapon space the eye looks at (screen centre).
@export var look_target: Vector3 = Vector3(0.35, -0.07, -0.004)

## Single-pane reflex sights. A moving slide can carry the glass while
## the illuminated mark stays on the camera's line of fire.
enum Reflex { NONE, GREEN_TRIANGLE, RED_DOT }
@export var reflex: Reflex = Reflex.NONE
## A ring round the dot for work across a room: its radius, pixels at 720p (0: none).
@export_range(0.0, 60.0) var reflex_ring: float = 0.0
## A railgun's telltales (rail_lamps.gdshader): how many stages it has, then the
## first pane under the sight and the step to the next (weapon-space Z, metres).
@export_range(1, 8) var lamp_stages: int = 6
@export var lamp_panes: Vector2 = Vector2(-0.0125, 0.005)
## The rounds you can see in the magazine (mag_rounds.gdshader): case and bullet.
@export var round_colors: Array[Color] = []
## They're blades, dull with ground edges (the K-40's), not brass and copper.
@export var round_blades: bool = false


## Per-hand offsets let another grip share the same prosthetic arm meshes.
@export var firing_hand_offset: Vector3 = Vector3.ZERO
@export var support_hand_offset: Vector3 = Vector3.ZERO

## Measured palm centres in metres in the gun's frame. The reload hand
## reaches the second point at the instant a magazine, round or loader seats.
## Leave both zero for equipment with no separate support hand.
@export var support_grip: Vector3 = Vector3.ZERO
@export var reload_grip: Vector3 = Vector3.ZERO
@export var reload_wrist_deg: Vector3 = Vector3.ZERO
## Palm position on a left-side charging handle at lock-back.
@export var release_grip: Vector3 = Vector3.ZERO
@export var release_wrist_deg: Vector3 = Vector3(-13.0, 5.0, 8.0)
## Bring the working parts into the frame during a reload. Camera axes,
## independent of the weapon's aim and spring tuning.
@export var reload_lift: Vector3 = Vector3.ZERO
@export var reload_turn_deg: Vector3 = Vector3.ZERO


## Transform of the weapon relative to the camera.
func weapon_transform() -> Transform3D:
	var eye_in_weapon: Transform3D = Transform3D(Basis.looking_at(look_target - eye_position, Vector3.UP), eye_position)
	return eye_in_weapon.affine_inverse()
