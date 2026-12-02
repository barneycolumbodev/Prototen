class_name MeleeWeaponData
extends Resource
## Defines a true first-person melee weapon wielded via RT (light tap, hold-and-release
## Elder Scrolls power attack, embed + LT wrench/rip finisher) and thrown via LT+RT
## (docs/design.md §5.7d). One .tres per melee weapon in data/weapons/snatched/.

@export var weapon_id: StringName = &"hatchet"
@export var display_name: String = "Fire Axe"
@export var subtitle: String = "PLUMB HATCHET"
## Weapon weight in kg: drives swing momentum, power-attack lethality & embed odds, and throw trajectory.
@export_range(0.2, 6.0) var weight_kg: float = 1.45
## Power style drives signature animation, embed vs sever bias, and blood pattern:
## &"overhead_axe" (vertical overhead collarbone sink -> LT wrench upward)
## &"butcher_cleave" (wide horizontal/diagonal shear -> sever limb/head or ribcage bite -> LT rip sideways)
@export var power_style: StringName = &"overhead_axe"
@export var fp_scene_path: String = "res://assets/weapons/snatched/fire_axe_fp.gltf"
@export var world_scene_path: String = "res://assets/weapons/enemy/hatchet.gltf"
@export var sound_prefix: String = "axe_"

@export_group("Light attack (tap RT)")
@export_range(0.04, 0.5) var light_windup: float = 0.14
@export_range(0.04, 0.3) var light_swing_time: float = 0.12
@export_range(0.1, 0.8) var light_recovery: float = 0.30
@export_range(10.0, 250.0) var light_damage: float = 60.0
@export_range(1.2, 4.0) var light_reach: float = 2.35
@export_range(25.0, 140.0) var light_arc_deg: float = 68.0
## Maximum targets cleaved in a single light swing (1 = focused axe chop, 3 = wide cleaver sweep).
@export_range(1, 5) var light_cleave_max: int = 1
@export_range(0.0, 16.0) var light_push: float = 6.2
@export_range(0.0, 12.0) var light_lunge_speed: float = 4.2
## Bleeding DPS applied by light cuts (cleaver excels at hemorrhage).
@export_range(0.0, 40.0) var light_bleed_dps: float = 4.0
## Number of alternating combo strokes before looping (2 for axe, 3 for cleaver).
@export_range(1, 3) var combo_steps: int = 2

@export_group("Power attack (hold RT -> release)")
## Minimum RT hold duration (s) to trigger a power attack instead of a light tap.
@export_range(0.12, 0.6) var power_hold_time: float = 0.22
## Hold duration (s) for 100% charged power strike.
@export_range(0.25, 1.5) var power_charge_max: float = 0.52
@export_range(0.05, 0.5) var power_swing_time: float = 0.14
@export_range(0.15, 1.0) var power_recovery: float = 0.44
@export_range(40.0, 500.0) var power_damage: float = 145.0
@export_range(1.4, 4.5) var power_reach: float = 2.65
@export_range(25.0, 140.0) var power_arc_deg: float = 58.0
@export_range(1, 5) var power_cleave_max: int = 1
@export_range(0.0, 20.0) var power_push: float = 9.5
@export_range(0.0, 14.0) var power_lunge_speed: float = 6.5
## Multiplier into the strength × weight lethality & embed calculation.
@export_range(0.4, 2.5) var power_lethality_factor: float = 1.25
## Base chance for a clean limb/head sever on a power strike hitting head/neck/arms (cleaver shines here).
@export_range(0.0, 1.0) var power_sever_bonus: float = 0.35
## Base chance for a heavy torso/shoulder/neck power strike to sink/embed for the LT wrench/rip finisher.
@export_range(0.0, 1.0) var power_embed_chance: float = 0.78

@export_group("Embed & LT wrench/rip finisher")
## Max seconds the blade stays embedded in a pinned enemy before auto-slipping free.
@export_range(0.8, 5.0) var embed_hold_max: float = 2.6
## Seconds the wrench-out / rip-free animation runs.
@export_range(0.15, 0.8) var wrench_time: float = 0.38
## Fraction of wrench_time when the blade tears free with the kill & blood shower.
@export_range(0.2, 0.9) var wrench_release_at: float = 0.52
@export_range(50.0, 9999.0) var wrench_damage: float = 999.0
## Chance to rip off the hit limb / shoulder / head on maximum gore during wrench-out.
@export_range(0.0, 1.0) var wrench_sever_chance: float = 0.45
## Number of high-pressure directional blood spurt jets on wrench-out.
@export_range(1, 10) var wrench_blood_jets: int = 5
## HUD prompt word shown beside the LT chip while embedded ("WRENCH" or "RIP FREE").
@export var wrench_prompt: String = "WRENCH"

@export_group("Throw (hold LT -> press RT)")
## Seconds to cock the arm back into throwing stance when holding LT.
@export_range(0.06, 0.4) var throw_cock_time: float = 0.16
## Base throw launch speed (m/s, scaled by √usable_strength).
@export_range(10.0, 45.0) var throw_speed: float = 22.0
@export_range(2.0, 20.0) var throw_gravity: float = 9.5
@export_range(40.0, 400.0) var throw_damage: float = 155.0
@export_range(1.0, 5.0) var throw_head_mult: float = 2.8
## Spin rate in flight (rad/s) and local spin axis (pitch end-over-end for axe, yaw/roll hybrid for cleaver).
@export_range(4.0, 35.0) var throw_spin_speed: float = 18.0
@export var throw_spin_axis: Vector3 = Vector3(0.0, 0.0, -1.0)
## Subtle camera zoom while cocking a throw (LT held).
@export_range(0.75, 1.0) var throw_zoom_fov_scale: float = 0.90

@export_group("Feel & trail")
@export_range(0.01, 0.16) var hitstop_light: float = 0.045
@export_range(0.02, 0.18) var hitstop_power: float = 0.075
@export_range(0.02, 0.18) var hitstop_wrench: float = 0.088
@export_range(0.02, 0.25) var hitstop_scale: float = 0.07
@export var trail_color: Color = Color(0.82, 0.88, 1.0, 0.34)
@export var trail_power_color: Color = Color(1.0, 0.68, 0.26, 0.55)
@export var trail_blood_color: Color = Color(0.68, 0.02, 0.02, 0.72)
@export_range(0.05, 0.6) var blood_per_hit: float = 0.22
@export_range(0.1, 1.0) var blood_per_wrench: float = 0.65


## Computes power-attack force score from operative strength, melee_power, weapon weight and charge (0.75..1.0).
## Pure math so unit tests can verify scaling with strength and weapon weight directly.
func power_force(usable_strength: float, melee_power: float, charge_fraction: float) -> float:
	var charge_k: float = lerpf(0.75, 1.0, clampf(charge_fraction, 0.0, 1.0))
	return maxf(usable_strength, 0.2) * maxf(melee_power, 0.2) * pow(maxf(weight_kg, 0.2), 0.55) * power_lethality_factor * charge_k


## Probability (0..1) that a power strike kills outright or sinks deep for the LT wrench/rip finisher,
## scaling directly with operative strength, weapon weight, target health fraction and armor plates.
func lethal_chance(usable_strength: float, melee_power: float, charge_fraction: float,
		target_hp_frac: float, armored: bool, head_or_neck: bool) -> float:
	var force: float = power_force(usable_strength, melee_power, charge_fraction)
	if head_or_neck:
		return clampf(0.65 + force * 0.32, 0.5, 1.0)
	# Wounded enemies are far easier to split/sink through; armor plates resist slightly (axe bypasses more from above).
	var armor_pen: float = 0.14 if power_style == &"overhead_axe" else 0.24
	var resist: float = clampf(target_hp_frac, 0.15, 1.0) * (1.0 + (armor_pen if armored else 0.0))
	return clampf((force / maxf(resist, 0.15)) * 0.48, 0.15, 1.0)
