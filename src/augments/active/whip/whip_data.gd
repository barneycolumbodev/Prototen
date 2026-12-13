class_name WhipData
extends ActivePartData
## MW-7 Monofilament Whip (owner, 2026-11-10: "mono filament razor whip";
## design §3.4: "Hold LT to stop looking around; the right stick then moves
## the whip through the air. A melee weapon."). A reel on the right wrist
## pays out a monomolecular filament with a tungsten bead on the end. LB
## (with it selected) draws it, LB again reels it in. Hold LT: the view
## holds still and the right stick steers the whip; RT is a quick lash
## across the crosshair. Whatever the filament crosses fast enough is cut.
## Tuning in data/body/parts/mw7_monofilament_whip.tres.

@export var viewmodel: ViewmodelConfig

@export_group("Filament")
@export var length: float = 6.5
@export_range(6, 32) var segments: int = 16
## How hard the handle drags the filament to where it points (1/s at the
## reel, falling to `tip_follow` at the bead).
@export var root_follow: float = 38.0
@export var tip_follow: float = 5.0
## Fraction of its speed the filament keeps each 1/60 s (air drag).
@export_range(0.8, 1.0) var damping: float = 0.975
@export var gravity: float = 4.0

@export_group("Steering (LT + right stick)")
## Full stick = this far off the view's centre (deg).
@export var max_yaw_deg: float = 62.0
@export var max_pitch_deg: float = 42.0
## How fast the handle can swing (deg/s), times the melee speed stat.
@export var swing_rate_deg: float = 580.0
## Where the handle points at rest (deg right, deg up).
@export var rest_aim_deg: Vector2 = Vector2(16.0, -34.0)

@export_group("Lash (RT)")
## A sweep of this many degrees across the crosshair in this long (÷ melee speed).
@export var lash_sweep_deg: float = 115.0
@export var plane_damping: float = 0.30
@export var lash_prepare_s: float = 0.05
@export var lash_accelerate_s: float = 0.06
@export var lash_cross_s: float = 0.09
@export var follow_through_s: float = 0.12
@export var lash_recovery_s: float = 0.10
@export var ready_hold_s: float = 0.35
@export var relax_s: float = 0.55

@export_group("Input")
@export var input_buffer_s: float = 0.12
@export var deploy_buffer_s: float = 0.15
@export var auto_lash_interval: float = 0.52
@export var steer_enter_s: float = 0.07
@export var look_return_s: float = 0.09
@export var direction_threshold: float = 0.30
@export var takeover_threshold: float = 0.18
@export var takeover_blend_s: float = 0.05
@export var visible_steer_share: float = 0.80
@export var steer_exponents: Vector3 = Vector3(1.0, 1.35, 1.65)

@export_group("Momentum")
@export var reversal_window_s: float = 0.15
@export var reversal_angle_deg: float = 120.0
@export var reversal_min_stick: float = 0.55
@export var reversal_min_extension: float = 0.60
@export var reversal_response_s: float = 0.10
@export var reversal_root_follow_scale: float = 1.25
@export var momentum_grace_s: float = 0.12
@export var crack_speed: float = 75.0
@export var crack_min_extension: float = 0.90

@export_group("Cut")
## The filament has to be moving at least this fast (m/s) to cut.
@export var min_cut_speed: float = 8.0
## Damage of a cut (times √melee power) and the energy it's treated as for
## wounds and severing (J).
@export var damage: float = 95.0
@export var energy_j: float = 1500.0
@export var impulse: float = 2.5
## Seconds before the same part of the same body can be cut again.
@export var recut_time: float = 0.2
@export_range(1, 8) var max_contacts_per_step: int = 3

@export var inner_safe_length: float = 0.45
@export var quick_contact_radius: float = 0.06
@export var directional_contact_radius: float = 0.045
@export var manual_contact_radius: float = 0.02
@export var contact_sample_spacing: float = 0.14

@export_group("Feedback")
@export var feedback_window_s: float = 0.07
@export var hitstop_s: Vector3 = Vector3(0.018, 0.025, 0.035)
@export var rumble_cut: Vector3 = Vector3(0.45, 0.25, 0.065)
@export var rumble_crack: Vector3 = Vector3(0.70, 0.40, 0.09)
@export var rumble_lash: Vector3 = Vector3(0.12, 0.04, 0.05)
@export var rumble_reverse: Vector3 = Vector3(0.22, 0.10, 0.06)
@export var rumble_surface: Vector3 = Vector3(0.20, 0.35, 0.07)
@export var rumble_draw: Vector3 = Vector3(0.20, 0.20, 0.15)
@export var rumble_stow: Vector3 = Vector3(0.15, 0.10, 0.08)

@export_group("Look")
@export var filament_color: Color = Color(0.75, 0.95, 1.0)
@export var core_width_px: Vector2 = Vector2(1.25, 1.8)
@export var glow_width_px: float = 4.0
@export var trail_color: Color = Color(0.55, 0.85, 1.0, 0.35)
@export var trail_duration_s: Vector2 = Vector2(0.10, 0.15)
@export var crack_flash_s: float = 0.06


func cross_start() -> float:
	return lash_prepare_s + lash_accelerate_s


func follow_start() -> float:
	return cross_start() + lash_cross_s


func cycle() -> float:
	return follow_start() + follow_through_s + lash_recovery_s
