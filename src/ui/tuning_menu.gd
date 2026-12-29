extends CanvasLayer
## On-device gun tuning (docs/m1-gunplay-plan.md item 5, docs/design.md §5.4).
## Autoloaded as TuningMenu; opened from the pause menu. Every slider edits
## the live WeaponData / AimAssistConfig, so changes are felt immediately.
## Tuned values persist on the phone (user://tuning.cfg, one section per gun)
## and "Copy values" puts them on the clipboard in .tres form, ready to send
## back. It tunes the gun in your hands: switch guns (Y) to tune the other.
## Controller: D-pad/stick up-down to pick, left-right to change, B to close.

const SAVE_PATH: String = "user://tuning.cfg"

## [section, property, min, max, step, label]
const WEAPON_PARAMS: Array = [
	["Recoil", "kick_pitch_deg", 0.0, 14.0, 0.05, "Kick up (°)"],
	["Recoil", "kick_yaw_deg", 0.0, 2.0, 0.02, "Kick sideways (± °)"],
	["Recoil", "kick_yaw_bias_deg", -0.5, 0.5, 0.01, "Drift right (°/shot)"],
	["Recoil", "kick_permanent", 0.0, 1.0, 0.02, "Climb that stays"],
	["Recoil", "camera_spring_hz", 1.0, 20.0, 0.25, "Recovery speed (Hz)"],
	["Recoil", "camera_spring_damping", 0.2, 1.5, 0.05, "Recovery damping"],
	["Recoil", "ads_recoil_scale", 0.2, 1.5, 0.05, "Recoil when aimed"],
	["Gun motion", "vm_kick_back", 0.0, 0.08, 0.002, "Gun kick back (m)"],
	["Gun motion", "vm_kick_rise_deg", 0.0, 20.0, 0.5, "Muzzle flip (°)"],
	["Gun motion", "vm_kick_roll_deg", 0.0, 10.0, 0.25, "Roll (°)"],
	["Gun motion", "vm_spring_hz", 2.0, 25.0, 0.5, "Gun spring (Hz)"],
	["Gun motion", "vm_spring_damping", 0.1, 1.5, 0.05, "Gun spring damping"],
	["Gun motion", "sway_per_turn", 0.0, 0.05, 0.001, "Sway when turning"],
	["Gun motion", "bob_amount", 0.0, 0.03, 0.001, "Walk bob (m)"],
	["Gun motion", "move_inertia", 0.0, 3.0, 0.05, "Gun weight on the move"],
	["Aiming", "ads_time", 0.05, 0.5, 0.01, "Time to aim (s)"],
	["Aiming", "ads_fov_scale", 0.5, 1.0, 0.01, "Aimed zoom (FOV ×)"],
	["Aiming", "ads_sensitivity", 0.3, 1.5, 0.05, "Aimed look speed"],
	["Scope", "optic_ads_time", 0.12, 0.8, 0.01, "Time to aim (s)"],
	["Scope", "optic_magnification", 2.0, 10.0, 0.5, "Magnification (×)"],
	["Scope", "optic_sensitivity", 0.3, 1.5, 0.05, "Scoped look speed"],
	["Accuracy", "mechanical_moa", 0.0, 10.0, 0.25, "Precision aimed (MOA)"],
	["Accuracy", "hip_spread_deg", 0.0, 4.0, 0.05, "Hip spread (°)"],
	["Accuracy", "move_spread_deg", 0.0, 4.0, 0.05, "Moving spread (°)"],
	["Accuracy", "air_spread_deg", 0.0, 6.0, 0.05, "In-the-air spread (°)"],
	["Accuracy", "bloom_per_shot_deg", 0.0, 2.0, 0.05, "Bloom per shot (°)"],
	["Fire", "fire_interval", 0.05, 1.2, 0.005, "Fastest follow-up (s)"],
	["Fire", "fire_buffer", 0.0, 0.3, 0.01, "Trigger buffer (s)"],
	["Carry", "carry_speed_scale", 0.3, 1.4, 0.01, "Move speed with gun"],
	["Carry", "carry_sprint_scale", 0.3, 1.4, 0.01, "Sprint speed with gun"],
	["Carry", "hip_walk_deg_s", 0.0, 10.0, 0.25, "Hip walk (°/s of fire)"],
	["Carry", "hip_walk_max_deg", 0.0, 10.0, 0.25, "Hip walk max (°)"],
	["Ballistics", "muzzle_velocity", 300.0, 3500.0, 10.0, "Muzzle velocity (m/s)"],
	["Ballistics", "penetration_scale", 0.3, 3.0, 0.05, "Penetration power"],
	["Ballistics", "damage_per_joule", 0.02, 0.4, 0.005, "Damage per joule"],
	["Ballistics", "impulse_scale", 0.0, 80.0, 1.0, "Push on hit"],
	["Railgun", "charge_time", 0.2, 2.0, 0.05, "Capacitor full after (s)"],
	["Railgun", "min_charge_power", 0.1, 1.0, 0.05, "Power when fired early"],
	["Railgun", "heat_per_shot", 0.0, 0.5, 0.01, "Heat per shot"],
	["Railgun", "heat_cool_per_s", 0.0, 2.0, 0.05, "Cooling per second"],
	["Railgun", "vent_time", 0.3, 4.0, 0.1, "Vent time (s)"],
	["Railgun", "beam_trail_time", 0.0, 2.0, 0.05, "Trail lingers (s)"],
	["Laser", "aim_follows_gun", 0.0, 1.0, 0.05, "Dot follows gun sway"],
	["Laser", "laser_dot_deg", 0.1, 2.0, 0.05, "Dot size (°)"],
	["Laser", "laser_beam_energy", 0.0, 2.0, 0.05, "Beam brightness"],
	["Launcher", "arming_distance", 0.0, 30.0, 0.5, "Fuze arms after (m)"],
	["Launcher", "airburst_offset", 0.0, 4.0, 0.1, "Airburst past the lased point (m)"],
	["Launcher", "blast_radius", 1.0, 8.0, 0.1, "Blast radius (m)"],
	["Launcher", "blast_damage", 0.0, 600.0, 10.0, "Blast damage at the centre"],
	["Launcher", "fragment_count", 0.0, 2000.0, 20.0, "Fragments"],
	["Launcher", "fireball_radius", 0.2, 2.0, 0.05, "Fireball size (m)"],
	["Lever", "lever_delay", 0.0, 0.4, 0.01, "Lever thrown after the shot (s)"],
	["Lever", "lever_time", 0.15, 1.0, 0.01, "Lever stroke (s)"],
	["Lever", "lever_open_deg", 20.0, 80.0, 1.0, "Lever swing (°)"],
	["Lever", "lever_hand_follow", 0.0, 1.0, 0.05, "Hand follows the lever"],
	["Lever", "ragdoll_push", 0.5, 4.0, 0.1, "Throws the dead (×)"],
	["Lever", "stagger_push", 0.0, 12.0, 0.5, "Shoves the living (m/s)"],
	["Pump", "pump_delay", 0.0, 0.4, 0.01, "Pump starts after the shot (s)"],
	["Pump", "pump_time", 0.25, 1.2, 0.01, "Raise, rack and lower (s)"],
	["Pump", "pump_travel", 0.03, 0.14, 0.005, "Pump stroke (m)"],
	["Underbarrel", "ads_time", 0.06, 0.3, 0.005, "Time to the bead (s)"],
	["Underbarrel", "fire_interval", 0.2, 0.55, 0.01, "Base recovery (s)"],
	["Underbarrel", "reload_empty_time", 1.0, 5.0, 0.1, "Background reload (s)"],
	["Underbarrel", "vm_flip_deg", 5.0, 40.0, 1.0, "Muzzle lift (°)"],
	["Underbarrel", "kick_pitch_deg", 1.0, 12.0, 0.2, "Camera kick (°)"],
	["Underbarrel", "ragdoll_push", 0.5, 4.0, 0.1, "Ragdoll push (×)"],
	["Bolt", "launch_speed", 60.0, 600.0, 10.0, "Leaves the barrel at (m/s)"],
	["Bolt", "boost_accel", 0.0, 12000.0, 100.0, "Motor push (m/s²)"],
	["Bolt", "max_speed", 300.0, 2000.0, 10.0, "Top speed (m/s)"],
	["Bolt", "fuse_delay_m", 0.0, 0.4, 0.01, "Goes off past contact (m)"],
	["Bolt", "body_damage", 50.0, 800.0, 10.0, "Damage inside a man"],
	["Bolt", "torso_burst_chance", 0.0, 1.0, 0.05, "Trunk hit bursts him (chance)"],
	["Bolt", "push", 0.0, 16.0, 0.5, "Throws what's left (m/s)"],
	["Strength", "wield_strength", 0.0, 3.0, 0.05, "Strength it needs"],
	["Strength", "strain_recoil", 0.0, 3.0, 0.1, "Recoil strain (power)"],
	["Strength", "strain_sway", 0.0, 3.0, 0.1, "Sway strain (power)"],
	["Strength", "strain_tremor_deg", 0.0, 2.0, 0.05, "Tremor when weak (°)"],
	["Hand cannon", "vm_flip_deg", 0.0, 70.0, 1.0, "Gun leaps up (°)"],
	["Hand cannon", "vm_flip_fall", 0.08, 0.8, 0.01, "Hauled back down in (s)"],
	["Hand cannon", "vm_flip_roll_deg", -20.0, 20.0, 0.5, "Rolls outward (°)"],
	["Hand cannon", "shot_shake", 0.0, 1.0, 0.02, "View shake"],
	["Hand cannon", "shot_fov_punch_deg", 0.0, 8.0, 0.25, "View punch (° FOV)"],
	["Hand cannon", "blast_smoke", 0.0, 2.5, 0.05, "Muzzle cloud"],
	["Hand cannon", "barrel_smoke", 0.0, 5.0, 0.1, "Barrel smokes for (s)"],
	["Bow", "draw_time", 0.2, 2.0, 0.02, "Full draw after (s)"],
	["Bow", "tap_time", 0.05, 0.4, 0.01, "A tap draws for (s)"],
	["Bow", "stack", 1.0, 3.0, 0.1, "Gets heavier toward the end (curve)"],
	["Bow", "steady_time", 0.5, 10.0, 0.1, "Steady at full draw for (s)"],
	["Bow", "full_speed", 40.0, 300.0, 2.0, "Arrow speed, full draw (m/s)"],
	["Bow", "snap_power", 0.2, 1.0, 0.05, "Speed left in a snap shot (×)"],
	["Bow", "unfold_time", 0.1, 1.5, 0.05, "Unfolds in (s)"],
	["Bow", "nail_time", 0.0, 15.0, 0.5, "Nailed alive for (s)"],
	["Bow", "dread", 0.0, 1.0, 0.02, "Nerve a pinning costs his friends"],
	["Bow", "call_speed", 15.0, 150.0, 1.0, "Arrows fly home at (m/s)"],
	["Plasma", "full_charge_time", 0.5, 5.0, 0.05, "Full charge after (s)"],
	["Plasma", "min_charge", 0.0, 0.5, 0.01, "Fizzles below (charge)"],
	["Plasma", "overload_time", 0.5, 8.0, 0.25, "Overload after full (s)"],
	["Plasma", "speed_full", 10.0, 150.0, 1.0, "Bolt speed, full (m/s)"],
	["Plasma", "radius_full", 0.02, 0.2, 0.005, "Bolt size, full (m)"],
	["Plasma", "graze_full", 0.0, 1.5, 0.05, "Graze reach, full (m)"],
	["Plasma", "damage_full", 50.0, 1500.0, 10.0, "Damage, full"],
	["Plasma", "burn_time", 0.0, 15.0, 0.5, "Burns for (s)"],
	["Plasma", "burn_dps_full", 0.0, 80.0, 1.0, "Burn damage/s, full"],
	["Plasma", "agony_time", 0.0, 15.0, 0.5, "Runs in agony (s)"],
	["Plasma", "burn_through_charge", 0.0, 1.0, 0.05, "Burns through the body from (charge)"],
	["Plasma", "sever_charge", 0.0, 1.0, 0.05, "Takes limbs from (charge)"],
	["Plasma", "splash_full", 0.0, 5.0, 0.1, "Splash sets alight within (m)"],
	["Plasma", "recoil_full", 0.0, 3.0, 0.05, "Recoil at full (×)"],
	["Feedback", "hitstop_headshot", 0.0, 0.15, 0.005, "Hit-stop headshot (s)"],
	["Feedback", "hitstop_kill", 0.0, 0.15, 0.005, "Hit-stop kill (s)"],
]
const ASSIST_PARAMS: Array = [
	["Aim assist", "slowdown", 0.1, 1.0, 0.05, "Slowdown on target"],
	["Aim assist", "slowdown_radius_deg", 0.0, 10.0, 0.25, "Slowdown radius (°)"],
	["Aim assist", "pull_deg_s", 0.0, 20.0, 0.5, "Pull when aimed (°/s)"],
]

## Movement feel (data/player/movement_default.tres; 2026-11-11 overhaul).
const MOVE_PARAMS: Array = [
	["Movement", "walk_speed", 3.0, 10.0, 0.1, "Walk speed (m/s)"],
	["Movement", "sprint_speed", 6.0, 16.0, 0.1, "Sprint speed (m/s)"],
	["Movement", "ground_accel", 15.0, 120.0, 1.0, "Push-off accel (m/s²)"],
	["Movement", "ground_decel", 15.0, 120.0, 1.0, "Braking (m/s²)"],
	["Movement", "start_accel_fraction", 0.1, 1.0, 0.05, "First-step softness (1 = none)"],
	["Movement", "ground_response", 4.0, 40.0, 0.5, "Arrive-at-speed snap"],
	["Movement", "stop_response", 4.0, 60.0, 0.5, "Stop plant snap"],
	["Movement", "ground_turn_rate", 4.0, 30.0, 0.5, "Turn rate, walk (rad/s)"],
	["Movement", "sprint_turn_rate", 2.0, 30.0, 0.5, "Turn rate, sprint (rad/s)"],
	["Movement", "turn_speed_cost", 0.0, 1.0, 0.01, "Turn plant (speed cost)"],
	["Movement", "overspeed_friction", 0.0, 30.0, 0.5, "Momentum bleed (m/s²)"],
	["Movement", "air_turn_rate", 0.0, 8.0, 0.1, "Air steering (rad/s)"],
	["Movement", "air_accel", 0.0, 40.0, 0.5, "Air accel (m/s²)"],
	["Movement", "jump_velocity", 5.0, 12.0, 0.1, "Jump speed (m/s)"],
	["Movement", "jump_release_gravity_scale", 1.0, 4.0, 0.05, "Short-hop cut"],
	["Movement", "apex_gravity_scale", 0.3, 1.0, 0.05, "Hang at top"],
	["Movement", "fall_gravity_scale", 0.8, 2.0, 0.05, "Fall weight"],
	["Movement", "slide_friction", 1.0, 12.0, 0.1, "Slide friction"],
	["Movement", "slide_boost", 0.0, 8.0, 0.1, "Slide boost (m/s)"],
	["Movement", "slide_launch_up", 0.0, 10.0, 0.1, "Slide launch: up (m/s)"],
	["Movement", "slide_launch_forward", 0.0, 10.0, 0.1, "Slide launch: along (m/s)"],
	["Movement", "wallrun_time", 0.5, 3.0, 0.05, "Wall-run time (s)"],
	["Movement", "land_dip_per_mps", 0.0, 0.03, 0.001, "Landing dip"],
	["Movement", "sprint_fov_deg", 0.0, 12.0, 0.5, "Sprint FOV (°)"],
	["Movement", "strafe_roll_deg", 0.0, 4.0, 0.1, "Strafe lean (°)"],
	["Gait", "stride_walk", 1.2, 4.0, 0.05, "Stride at a walk (m)"],
	["Gait", "bob_height", 0.0, 0.05, 0.001, "Head bob height (m)"],
	["Gait", "bob_cusp", 0.0, 1.0, 0.05, "Step sharpness (0 = smooth)"],
	["Gait", "bob_sway", 0.0, 0.03, 0.001, "Head sway over the foot (m)"],
	["Gait", "bob_roll_deg", 0.0, 2.0, 0.05, "Head roll per step (°)"],
	["Gait", "step_dip", 0.0, 0.04, 0.001, "Heel-strike dip (m)"],
	["Gait", "step_pitch_deg", 0.0, 1.5, 0.02, "Heel-strike nod (°)"],
	["Gait", "step_spring_damping", 0.15, 1.2, 0.05, "Heel-strike bounce (low = more)"],
	["Gait", "lean_pitch_per_mps", 0.0, 0.6, 0.01, "Weight shift pitch (°/m/s)"],
	["Gait", "lean_roll_per_mps", 0.0, 0.8, 0.01, "Weight shift roll (°/m/s)"],
	["Gait", "lean_spring_hz", 1.0, 8.0, 0.1, "Weight shift speed (Hz)"],
	["Gait", "gun_lag_per_mps", 0.0, 0.015, 0.0005, "Gun lag (m per m/s)"],
	["Gait", "gun_turn_per_mps", 0.0, 2.0, 0.05, "Gun tilt (° per m/s)"],
	["Gait", "gun_step_scale", 0.0, 4.0, 0.1, "Gun heel-strike share"],
	["Gait", "ads_bob_scale", 0.0, 1.0, 0.05, "Bob left aimed"],
	["Gait", "step_volume_db", -40.0, 0.0, 0.5, "Footstep volume (dB)"],
]

## Dropkick feel (data/player/dropkick_default.tres; docs/design.md §5.7b).
const DROPKICK_PARAMS: Array = [
	["Dropkick", "launch_speed", 7.0, 20.0, 0.2, "Launch speed (m/s)"],
	["Dropkick", "launch_up", 0.0, 7.0, 0.1, "Launch up pop (m/s)"],
	["Dropkick", "gravity_scale", 0.35, 1.2, 0.02, "Dive gravity (×)"],
	["Dropkick", "launch_forward_speed", 2.0, 12.0, 0.2, "Enemy knockback: along (m/s)"],
	["Dropkick", "launch_up_speed", 2.0, 10.0, 0.2, "Enemy knockback: up (m/s)"],
	["Dropkick", "rebound_back", 0.0, 8.0, 0.2, "Rebound back (m/s)"],
	["Dropkick", "rebound_up", 0.0, 7.0, 0.2, "Rebound up (m/s)"],
	["Dropkick", "dive_cant_deg", 0.0, 35.0, 1.0, "Gun dive cant (°)"],
	["Dropkick", "dive_roll_deg", 0.0, 18.0, 0.5, "Camera dive roll (°)"],
]

## The Clinch (data/player/clinch_default.tres; docs/design.md §5.7c).
## Saved under its own section (clinch_v4 since the 2026-12-27 throws).
const CLINCH_SECTION: String = "clinch_v4"
const CLINCH_PARAMS: Array = [
	["Clinch", "reach", 1.0, 4.0, 0.1, "Reach (m)"],
	["Clinch", "cone_deg", 10.0, 80.0, 1.0, "Reach cone (°)"],
	["Clinch", "window_time", 0.0, 1.5, 0.05, "Decision window (s)"],
	["Clinch", "window_scale", 0.2, 1.0, 0.05, "Decision window speed (×)"],
	["Clinch", "hold_time", 2.0, 10.0, 0.25, "Hold, solid grip (s)"],
	["Clinch", "hold_bonus", 0.0, 6.0, 0.25, "Hold, extra for a strong grip (s)"],
	["Clinch", "squad_hold_fire", 0.0, 2.0, 0.05, "Squad holds fire (s)"],
	["Clinch", "shield_pass_share", 0.0, 1.0, 0.05, "Rounds through him (× what's left)"],
	["Clinch", "hold_forward", 0.3, 1.0, 0.02, "Shield distance (m)"],
	["Clinch", "hold_left", 0.0, 0.5, 0.01, "Shield to the left (m)"],
	["Clinch", "carry_share", 0.0, 1.0, 0.05, "His weight on your load (×)"],
	["Clinch", "sidearm_draw_speed", 1.0, 4.0, 0.1, "Sidearm draw (× speed)"],
	["Clinch", "throw_speed", 3.0, 16.0, 0.25, "Throw speed (m/s)"],
	["Clinch", "throw_up", 0.0, 6.0, 0.1, "Throw lift, at most (m/s)"],
	["Clinch", "aim_cone_deg", 1.0, 25.0, 1.0, "Throw at the man within (°)"],
	["Clinch", "smash_reach", 1.0, 3.0, 0.05, "Wall smash from (m)"],
	["Clinch", "sling_turn_deg", 40.0, 400.0, 10.0, "Sling: turning faster than (°/s)"],
	["Clinch", "overcharge_scale", 1.0, 2.0, 0.05, "Overcharge (×)"],
	["Clinch", "alley_up", 3.0, 12.0, 0.2, "Toss height (m/s up)"],
	["Clinch", "heave_windup", 0.05, 0.35, 0.01, "Throw wind-up (s)"],
	["Clinch", "heave_follow", 0.15, 0.8, 0.01, "Throw follow-through (s)"],
	["Clinch", "heave_step", 0.0, 6.0, 0.1, "Throw step forward (m/s)"],
	["Clinch", "launch_up", 2.0, 12.0, 0.1, "Launch up (m/s)"],
	["Clinch", "launch_back", 0.0, 10.0, 0.1, "Launch back (m/s)"],
	["Clinch", "launch_gravity_scale", 0.2, 1.0, 0.02, "Launch gravity (×)"],
	["Clinch", "launch_hang_scale", 0.1, 1.0, 0.05, "Launch apex hang gravity (×)"],
	["Clinch", "launch_push_time", 0.08, 0.6, 0.01, "Launch wind-up (s)"],
	["Clinch", "launch_slowmo_time", 0.0, 2.0, 0.05, "Launch slow motion (s)"],
	["Clinch", "launch_slowmo_scale", 0.2, 1.0, 0.05, "Launch slow motion (×)"],
	["Clinch", "grenade_kick_speed", 3.0, 16.0, 0.25, "Grenade kick (m/s)"],
	["Clinch", "grenade_fuse", 0.2, 2.5, 0.05, "Grenade fuse after the kick (s)"],
	["Clinch", "spike_ring", 0.0, 8.0, 0.25, "Spike stagger ring (m)"],
	["Clinch", "check_brace_cut", 0.0, 0.8, 0.05, "Collar Check Brace cut"],
]

## The Snatch mechanic (data/player/snatch_default.tres; docs/design.md §5.7d).
const SNATCH_PARAMS: Array = [
	["Snatch", "collar_check_pop_chance", 0.0, 1.0, 0.05, "Collar Check pop chance"],
	["Snatch", "stagger_pop_chance", 0.0, 1.0, 0.05, "Stagger shot pop chance"],
	["Snatch", "chop_interrupt_pop_chance", 0.0, 1.0, 0.05, "Chop interrupt pop chance"],
	["Snatch", "melee_strike_pop_chance", 0.0, 1.0, 0.05, "R3 strike pop chance"],
	["Snatch", "launch_pop_chance", 0.0, 1.0, 0.05, "Slide/dropkick pop chance"],
	["Snatch", "close_kill_pop_chance", 0.0, 1.0, 0.05, "Close kill pop chance"],
	["Snatch", "pop_up_speed", 2.0, 9.0, 0.2, "Pop upward speed (m/s)"],
	["Snatch", "pop_toward_player", 0.0, 5.0, 0.2, "Pop toward player (m/s)"],
	["Snatch", "pop_gravity_scale", 0.2, 1.0, 0.04, "Airborne gravity (×)"],
	["Snatch", "snatch_reach", 2.0, 7.0, 0.2, "Snatch reach (m)"],
	["Snatch", "snatch_cone_deg", 20.0, 80.0, 2.0, "Snatch cone (°)"],
	["Snatch", "catch_draw_boost", 1.0, 4.5, 0.1, "Catch draw speed (×)"],
	["Snatch", "empty_discard_delay", 0.05, 1.0, 0.05, "Auto-toss delay when dry (s)"],
]

## Dismemberment and blood (data/gore/gore_default.tres; 2026-11-11).
const GORE_PARAMS: Array = [
	["Gore", "toughness", 0.3, 3.0, 0.05, "Body toughness (× cut thresholds)"],
	["Gore", "blood_amount", 0.3, 2.5, 0.05, "Blood amount"],
	["Gore", "splatter", 1.0, 5.0, 0.1, "Splatter at Maximum (× drops and gouts)"],
	["Gore", "spurt_amount", 0.5, 4.0, 0.1, "Spurts at Maximum (× what wounds pump)"],
]

var _root: Control
var _move: MovementConfig
var _dropkick: DropkickConfig
var _clinch: ClinchConfig
var _snatch: SnatchConfig
var _list: VBoxContainer
var _readout: TextEdit
var _first_focus: Control
var _weapon: PlayerWeapon
var _assist: AimAssistConfig


func _ready() -> void:
	layer = 110  # above the debug overlay
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	get_tree().scene_changed.connect(_on_scene_changed)


func _on_scene_changed() -> void:
	if _root.visible:
		_root.visible = false
		DebugOverlay.visible = true
	_weapon = null
	_assist = null
	_move = null
	_dropkick = null
	_clinch = null
	_snatch = null


func is_open() -> bool:
	return _root.visible


func open() -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.weapon() == null:
		return
	_weapon = player.weapon()
	_assist = player.aim_assist.config if player.aim_assist else null
	_move = player.movement
	_dropkick = player.dropkick_config
	_clinch = player.clinch_config
	_snatch = player.snatch_config
	_build()
	_root.visible = true
	RunUi.reveal(_root)
	DebugOverlay.visible = false
	get_tree().paused = true
	if _first_focus:
		_first_focus.grab_focus()


func close() -> void:
	Sfx.play_menu(&"menu_back")
	_root.visible = false
	DebugOverlay.visible = true
	get_tree().paused = false
	save()


## B: back to the pause menu. Menu/Start: straight back to the game.
func back() -> void:
	close()
	PauseMenu.open()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return
	if event.is_action_pressed(&"pause"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		back()
		get_viewport().set_input_as_handled()


## Writes every tunable value to user://tuning.cfg.
func save() -> void:
	if _weapon == null:
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SAVE_PATH)  # keep the other guns' sections
	if cfg.has_section("weapon"):
		cfg.erase_section("weapon")  # pre-MG42 single-gun section, migrated below
	for slot: PlayerWeapon.Slot in _weapon.all_builds():
		save_weapon(cfg, slot.data)
	if _assist:
		cfg.set_value("aim_assist", "enabled", _assist.enabled)
		for p: Array in ASSIST_PARAMS:
			var prop: String = p[1]
			cfg.set_value("aim_assist", prop, _assist.get(prop))
	if _move:
		for p: Array in MOVE_PARAMS:
			var prop: String = p[1]
			cfg.set_value("movement", prop, _move.get(prop))
		cfg.set_value("movement", MOVEMENT_VERSION_KEY, MOVEMENT_VERSION)
	if _dropkick:
		if cfg.has_section("dropkick"):
			cfg.erase_section("dropkick")
		var def_dk: DropkickConfig = ResourceLoader.load(_dropkick.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as DropkickConfig
		for p: Array in DROPKICK_PARAMS:
			var prop: String = p[1]
			var val: Variant = _dropkick.get(prop)
			if def_dk and _same(val, def_dk.get(prop)):
				continue
			cfg.set_value("dropkick", prop, val)
	if _clinch:
		# The Clinch was reworked on 2026-11-29 (the shield, the hurl, the Launch)
		# and its throw and Launch retuned on 2026-11-30: tuning saved for the
		# older ones (sections "clinch", "clinch_v2") no longer applies.
		for old_section: String in ["clinch", "clinch_v2", "clinch_v3", CLINCH_SECTION]:
			if cfg.has_section(old_section):
				cfg.erase_section(old_section)
		var def_cl: ClinchConfig = ResourceLoader.load(_clinch.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as ClinchConfig
		for p: Array in CLINCH_PARAMS:
			var prop: String = p[1]
			var val: Variant = _clinch.get(prop)
			if def_cl and _same(val, def_cl.get(prop)):
				continue
			cfg.set_value(CLINCH_SECTION, prop, val)
	if _snatch:
		if cfg.has_section("snatch"):
			cfg.erase_section("snatch")
		var def_sn: SnatchConfig = ResourceLoader.load(_snatch.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as SnatchConfig
		for p: Array in SNATCH_PARAMS:
			var prop: String = p[1]
			var val: Variant = _snatch.get(prop)
			if def_sn and _same(val, def_sn.get(prop)):
				continue
			cfg.set_value("snatch", prop, val)
	for p: Array in GORE_PARAMS:
		var prop: String = p[1]
		cfg.set_value("gore", prop, Gore.config.get(prop))
	cfg.save(SAVE_PATH)


## Writes one gun's section: only the values the sliders moved away from the
## gun's own file, so a changed default in data/weapons still reaches a phone
## that has saved before (owner, 2026-11-21: the SPAS-12 fix has to arrive).
static func save_weapon(cfg: ConfigFile, data: WeaponData) -> void:
	var section: String = section_for(data)
	if cfg.has_section(section):
		cfg.erase_section(section)
	var defaults: WeaponData = ResourceLoader.load(data.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as WeaponData
	for p: Array in WEAPON_PARAMS:
		var prop: String = p[1]
		var holder: Resource = param_target(p, data)
		if holder == null:
			continue
		var base: Resource = param_target(p, defaults) if defaults else null
		var value: Variant = holder.get(prop)
		if base and _same(value, base.get(prop)):
			continue
		cfg.set_value(section, key_prefix(p) + prop, value)
	cfg.set_value(section, WEAPON_VERSION_KEY, WEAPON_VERSION)


static func _same(a: Variant, b: Variant) -> bool:
	if a is float and b is float:
		var fa: float = a
		var fb: float = b
		return is_equal_approx(fa, fb)
	return typeof(a) == typeof(b) and a == b


## Sections saved before WEAPON_VERSION 2 hold every value of every gun, not
## just the tuned ones, so they froze each gun as it was the day the Tuning
## screen was first closed. From version 2 only moved values are saved; for
## older sections the values listed here are dropped so the new defaults apply.
const WEAPON_VERSION_KEY: String = "_version"
const WEAPON_VERSION: int = 2
## version -> section -> the values saved before it that no longer apply.
const WEAPON_RESETS: Dictionary[int, Dictionary] = {
	# Owner, 2026-11-21: the SPAS-12 "has to be noticeably more lethal per
	# shot than the Saiga".
	2: {"weapon_spas12": ["damage_per_joule", "impulse_scale", "ragdoll_push", "stagger_push"]},
}


## Weapon values saved under `saved_version` in `section` that newer defaults replace.
static func stale_weapon_keys(section: String, saved_version: int) -> Array[String]:
	var out: Array[String] = []
	for v: int in WEAPON_RESETS:
		if saved_version < v and WEAPON_RESETS[v].has(section):
			for k: String in WEAPON_RESETS[v][section]:
				out.append(k)
	return out


## Launcher values live in the gun's GrenadeData, plasma values in its
## PlasmaData; saved under these prefixes in the gun's section.
const GRENADE_KEY: String = "grenade/"
const PLASMA_KEY: String = "plasma/"
const BOLT_KEY: String = "bolt/"
const UNDER_KEY: String = "underbarrel/"
const BOW_KEY: String = "bow/"


static func key_prefix(param: Array) -> String:
	if param[0] == "Launcher":
		return GRENADE_KEY
	if param[0] == "Plasma":
		return PLASMA_KEY
	if param[0] == "Bolt":
		return BOLT_KEY
	if param[0] == "Underbarrel":
		return UNDER_KEY
	if param[0] == "Bow":
		return BOW_KEY
	return ""


## Railgun sliders only appear for railguns, launcher ones for launchers
## (which have no use for the bullet's ballistics).
static func shows(param: Array, data: WeaponData) -> bool:
	if param[0] == "Scope":
		# A rifle scope's powers are its ring's stops (RifleScopeConfig).
		return data.optic_magnification > 0.0 and (data.rifle_scope == null or param[1] != "optic_magnification")
	if param[0] == "Aiming":
		return data.optic_magnification == 0.0
	if param[0] == "Railgun":
		return data.is_rail()
	if param[0] == "Laser":
		return data.laser_range > 0.0
	if param[0] == "Launcher":
		return data.grenade != null
	if param[0] == "Plasma":
		return data.plasma != null
	if param[0] == "Bolt":
		return data.bolt != null
	if param[0] == "Underbarrel":
		return data.underbarrel != null
	if param[0] == "Bow":
		return data.bow != null
	if param[0] == "Strength":
		return data.wield_strength > 0.0
	if param[0] == "Lever":
		return data.lever_action
	if param[0] == "Pump":
		return data.pump_action
	if param[0] == "Hand cannon":
		return data.vm_flip_deg > 0.0 or data.barrel_smoke > 0.0
	if param[0] == "Ballistics":
		return data.grenade == null and data.plasma == null and data.bolt == null and data.bow == null
	return true


## The resource a weapon parameter lives in (the gun, or its grenade; null if it has none).
static func param_target(param: Array, data: WeaponData) -> Resource:
	if param[0] == "Launcher":
		return data.grenade
	if param[0] == "Plasma":
		return data.plasma
	if param[0] == "Bolt":
		return data.bolt
	if param[0] == "Underbarrel":
		return data.underbarrel
	if param[0] == "Bow":
		return data.bow
	return data


## Save-file section for a gun ("weapon_pistol_57", "weapon_mg42").
static func section_for(data: WeaponData) -> String:
	return "weapon_" + data.resource_path.get_file().get_basename()


## Applies saved tuning to every gun in the loadout and the aim assist (call at spawn).
static func load_saved_all(weapon: PlayerWeapon, assist: AimAssistConfig) -> void:
	for slot: PlayerWeapon.Slot in weapon.all_builds():
		load_saved(slot.data, null)
	load_saved(null, assist)
	var player: Player = weapon.get_parent() as Player
	if player:
		load_saved_movement(player.movement)
		load_saved_dropkick(player.dropkick_config)
		load_saved_clinch(player.clinch_config)
		load_saved_snatch(player.snatch_config)
	load_saved_gore()


## Applies saved dropkick tuning (the player's DropkickConfig).
static func load_saved_dropkick(dk: DropkickConfig) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if dk == null or cfg.load(SAVE_PATH) != OK or not cfg.has_section("dropkick"):
		return
	for prop: String in cfg.get_section_keys("dropkick"):
		if prop in dk:
			dk.set(prop, cfg.get_value("dropkick", prop))


## Applies saved Clinch tuning (the player's ClinchConfig).
static func load_saved_clinch(cl: ClinchConfig) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cl == null or cfg.load(SAVE_PATH) != OK or not cfg.has_section(CLINCH_SECTION):
		return
	for prop: String in cfg.get_section_keys(CLINCH_SECTION):
		if prop in cl:
			cl.set(prop, cfg.get_value(CLINCH_SECTION, prop))


## Applies saved Snatch tuning (the player's SnatchConfig).
static func load_saved_snatch(sn: SnatchConfig) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if sn == null or cfg.load(SAVE_PATH) != OK or not cfg.has_section("snatch"):
		return
	for prop: String in cfg.get_section_keys("snatch"):
		if prop in sn:
			sn.set(prop, cfg.get_value("snatch", prop))


## Applies saved gore tuning (Gore.config).
static func load_saved_gore() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK or not cfg.has_section("gore"):
		return
	for prop: String in cfg.get_section_keys("gore"):
		if prop in Gore.config:
			Gore.config.set(prop, cfg.get_value("gore", prop))


## Saving tuning writes every movement value, so a default changed in
## data/player/movement_default.tres would never reach a phone that has
## saved once. Each bump of the version drops the saved values it lists.
const MOVEMENT_VERSION_KEY: String = "_version"
const MOVEMENT_VERSION: int = 3
## version -> the values saved before it that no longer apply.
const MOVEMENT_RESETS: Dictionary[int, Array] = {
	# Owner, 2026-11-14: a shorter slide (about 7 m instead of 18).
	2: ["slide_friction", "slide_boost"],
	# Owner, 2026-11-17: planted starts, stops and turns (not gliding).
	3: ["ground_accel", "ground_decel", "ground_response", "stop_response", "ground_turn_rate"],
}


## Applies saved movement tuning (the player's MovementConfig).
static func load_saved_movement(move: MovementConfig) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if move == null or cfg.load(SAVE_PATH) != OK or not cfg.has_section("movement"):
		return
	var saved_version: int = cfg.get_value("movement", MOVEMENT_VERSION_KEY, 1)
	var dropped: Array[String] = stale_movement_keys(saved_version)
	for prop: String in cfg.get_section_keys("movement"):
		if prop in move and not prop in dropped:
			move.set(prop, cfg.get_value("movement", prop))


## Movement values saved under `saved_version` that newer defaults replace.
static func stale_movement_keys(saved_version: int) -> Array[String]:
	var out: Array[String] = []
	for v: int in MOVEMENT_RESETS:
		if saved_version < v:
			for k: String in MOVEMENT_RESETS[v]:
				out.append(k)
	return out


## Applies saved tuning to one gun and/or the aim assist. The section saved
## before the MG42 existed ("weapon") belonged to the pistol.
static func load_saved(data: WeaponData, assist: AimAssistConfig) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	if data:
		var section: String = section_for(data)
		if not cfg.has_section(section) and cfg.has_section("weapon") and section == "weapon_pistol_57":
			section = "weapon"
		var saved_version: int = cfg.get_value(section, WEAPON_VERSION_KEY, 1) if cfg.has_section(section) else WEAPON_VERSION
		var dropped: Array[String] = stale_weapon_keys(section, saved_version)
		for prop: String in cfg.get_section_keys(section) if cfg.has_section(section) else PackedStringArray():
			if prop == WEAPON_VERSION_KEY or prop in dropped:
				continue
			if prop.begins_with(GRENADE_KEY):
				var gp: String = prop.trim_prefix(GRENADE_KEY)
				if data.grenade and gp in data.grenade:
					data.grenade.set(gp, cfg.get_value(section, prop))
			elif prop.begins_with(PLASMA_KEY):
				var pp: String = prop.trim_prefix(PLASMA_KEY)
				if data.plasma and pp in data.plasma:
					data.plasma.set(pp, cfg.get_value(section, prop))
			elif prop.begins_with(UNDER_KEY):
				var up: String = prop.trim_prefix(UNDER_KEY)
				if data.underbarrel and up in data.underbarrel:
					data.underbarrel.set(up, cfg.get_value(section, prop))
			elif prop.begins_with(BOW_KEY):
				var wp: String = prop.trim_prefix(BOW_KEY)
				if data.bow and wp in data.bow:
					data.bow.set(wp, cfg.get_value(section, prop))
			elif prop.begins_with(BOLT_KEY):
				var bp: String = prop.trim_prefix(BOLT_KEY)
				if data.bolt and bp in data.bolt:
					data.bolt.set(bp, cfg.get_value(section, prop))
			elif prop in data:
				data.set(prop, cfg.get_value(section, prop))
	if assist and cfg.has_section("aim_assist"):
		for prop: String in cfg.get_section_keys("aim_assist"):
			if prop in assist:
				assist.set(prop, cfg.get_value("aim_assist", prop))


## Tuned values as .tres lines (what "Copy values" puts on the clipboard).
func values_text() -> String:
	var lines: PackedStringArray = PackedStringArray(["# %s (data/weapons)" % _weapon.data.display_name])
	for p: Array in WEAPON_PARAMS:
		if not shows(p, _weapon.data):
			continue
		var prop: String = p[1]
		var holder: Resource = param_target(p, _weapon.data)
		lines.append("%s%s = %s" % [key_prefix(p).replace("/", ": "), prop, var_to_str(holder.get(prop))])
	if _assist:
		lines.append("# aim assist (data/input/aim_assist.tres)")
		lines.append("enabled = %s" % var_to_str(_assist.enabled))
		for p: Array in ASSIST_PARAMS:
			var prop: String = p[1]
			lines.append("%s = %s" % [prop, var_to_str(_assist.get(prop))])
	if _move:
		lines.append("# movement (data/player/movement_default.tres)")
		for p: Array in MOVE_PARAMS:
			var prop: String = p[1]
			lines.append("%s = %s" % [prop, var_to_str(_move.get(prop))])
	if _dropkick:
		lines.append("# dropkick (data/player/dropkick_default.tres)")
		for p: Array in DROPKICK_PARAMS:
			var prop: String = p[1]
			lines.append("%s = %s" % [prop, var_to_str(_dropkick.get(prop))])
	if _clinch:
		lines.append("# clinch (data/player/clinch_default.tres)")
		for p: Array in CLINCH_PARAMS:
			var prop: String = p[1]
			lines.append("%s = %s" % [prop, var_to_str(_clinch.get(prop))])
	if _snatch:
		lines.append("# snatch (data/player/snatch_default.tres)")
		for p: Array in SNATCH_PARAMS:
			var prop: String = p[1]
			lines.append("%s = %s" % [prop, var_to_str(_snatch.get(prop))])
	lines.append("# gore (data/gore/gore_default.tres)")
	for p: Array in GORE_PARAMS:
		var prop: String = p[1]
		lines.append("%s = %s" % [prop, var_to_str(Gore.config.get(prop))])
	return "\n".join(lines)


func _build() -> void:
	for c: Node in _root.get_children():
		c.queue_free()
	_root.add_child(RunUi.wash(0.9))
	var margin := RunUi.SafeArea.new(40, 24, 24)
	_root.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	margin.add_child(stack)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 24)
	var title := RunUi.heading("TUNING   /   " + _weapon.data.display_name.to_upper(), 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	RunUi.command(heading, "D-PAD", "Navigate")
	RunUi.command(heading, "‹  ›", "Adjust")
	RunUi.command(heading, "B", "Back")
	stack.add_child(heading)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	stack.add_child(columns)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.6
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_first_focus = null

	_button("Back (B)", back)
	_button("Copy values", _on_copy)
	_toggle("Show bullet paths", Ballistics.show_trajectories, func(on: bool) -> void: Ballistics.show_trajectories = on)
	if _assist:
		_toggle("Aim assist", _assist.enabled, func(on: bool) -> void: _assist.enabled = on)
	_toggle("Infinite reserve", _weapon.data.infinite_reserve, func(on: bool) -> void: _weapon.data.infinite_reserve = on)
	_button("Reset range stats", func() -> void:
		var stats: RangeStats = get_tree().get_first_node_in_group(&"range_stats") as RangeStats
		if stats:
			stats.reset())
	_button("Restore defaults", _on_defaults)
	var section: String = ""
	for p: Array in WEAPON_PARAMS + (ASSIST_PARAMS if _assist else []) + (MOVE_PARAMS if _move else []) + (DROPKICK_PARAMS if _dropkick else []) + (CLINCH_PARAMS if _clinch else []) + (SNATCH_PARAMS if _snatch else []) + GORE_PARAMS:
		if not shows(p, _weapon.data):
			continue
		var sec: String = p[0]
		if sec != section:
			section = sec
			var head := RunUi.heading(sec.to_upper(), 19, RunUi.C_FOCUS)
			head.custom_minimum_size.y = 34
			_list.add_child(head)
		var target: Resource = param_target(p, _weapon.data)
		match sec:
			"Aim assist":
				target = _assist
			"Movement", "Gait":
				target = _move
			"Dropkick":
				target = _dropkick
			"Clinch":
				target = _clinch
			"Snatch":
				target = _snatch
			"Gore":
				target = Gore.config
		var prop: String = p[1]
		var lo: float = p[2]
		var hi: float = p[3]
		var step: float = p[4]
		var text: String = p[5]
		_slider(target, prop, lo, hi, step, text)

	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	right.add_theme_constant_override("separation", 9)
	right.add_child(RunUi.heading("LIVE VALUES", 20, RunUi.C_ACCENT))
	right.add_child(RunUi.label("Changes apply immediately and save on this device. Use Copy values to share your settings.", 15, RunUi.C_DIM, true))
	_readout = TextEdit.new()
	_readout.editable = false
	_readout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_readout.add_theme_font_size_override("font_size", 14)
	_readout.add_theme_color_override("font_readonly_color", RunUi.C_TEXT)
	_readout.add_theme_stylebox_override("read_only", RunUi.box(false))
	_readout.focus_mode = Control.FOCUS_NONE
	right.add_child(_readout)
	_readout.text = values_text()


func _slider(target: Resource, prop: String, lo: float, hi: float, step: float, text: String) -> void:
	var panel := PanelContainer.new()
	_list.add_child(panel)
	var row := HBoxContainer.new()
	panel.add_child(row)
	var name_label := RunUi.label(text, 15)
	name_label.custom_minimum_size.x = 242
	row.add_child(name_label)
	var slider: HSlider = HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(160, 30)
	slider.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var rail := StyleBoxFlat.new()
	rail.bg_color = RunUi.C_LINE
	rail.set_content_margin_all(3)
	slider.add_theme_stylebox_override("slider", rail)
	var fill := StyleBoxFlat.new()
	fill.bg_color = RunUi.C_ACCENT
	slider.add_theme_stylebox_override("grabber_area", fill)
	var active := StyleBoxFlat.new()
	active.bg_color = RunUi.C_FOCUS
	slider.add_theme_stylebox_override("grabber_area_highlight", active)
	var current: float = target.get(prop)
	slider.value = current
	row.add_child(slider)
	var value_label := RunUi.heading("", 18, RunUi.C_ACCENT)
	value_label.custom_minimum_size.x = 72
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.text = _fmt(slider.value, step)
	row.add_child(value_label)
	_focus_slider(panel, value_label, false)
	slider.focus_entered.connect(_focus_slider.bind(panel, value_label, true))
	slider.focus_exited.connect(_focus_slider.bind(panel, value_label, false))
	slider.value_changed.connect(func(v: float) -> void:
		target.set(prop, v)
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			Sfx.play_menu(&"wheel_tick", -14)
		value_label.text = _fmt(v, step)
		_weapon.apply_tuning()
		if _readout:
			_readout.text = values_text())
	if _first_focus == null:
		_first_focus = slider


static func _focus_slider(panel: PanelContainer, value: Label, focused: bool) -> void:
	var style := RunUi.box(focused)
	style.set_content_margin_all(4)
	style.content_margin_left = 14
	style.content_margin_right = 14
	if not focused:
		style.set_border_width_all(0)
	panel.add_theme_stylebox_override("panel", style)
	value.add_theme_color_override("font_color", RunUi.C_FOCUS if focused else RunUi.C_ACCENT)


func _button(text: String, action: Callable) -> void:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_size_override("font_size", 18)
	RunUi.action(b)
	b.pressed.connect(action)
	_list.add_child(b)
	if _first_focus == null:
		_first_focus = b


func _toggle(text: String, on: bool, action: Callable) -> void:
	var c: CheckButton = CheckButton.new()
	c.text = text
	c.button_pressed = on
	c.custom_minimum_size.y = 38
	c.add_theme_font_size_override("font_size", 16)
	c.add_theme_color_override("font_focus_color", RunUi.C_FOCUS)
	c.add_theme_color_override("button_checked_color", RunUi.C_ACCENT)
	var focus := RunUi.box(true)
	focus.set_content_margin_all(5)
	c.add_theme_stylebox_override("focus", focus)
	c.toggled.connect(action)
	_list.add_child(c)


func _on_copy() -> void:
	DisplayServer.clipboard_set(values_text())
	_readout.text = "Copied to the clipboard.\n\n" + values_text()


func _on_defaults() -> void:
	var fresh: WeaponData = ResourceLoader.load(_weapon.data.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as WeaponData
	if fresh:
		for p: Array in WEAPON_PARAMS:
			var prop: String = p[1]
			var to: Resource = param_target(p, _weapon.data)
			var from: Resource = param_target(p, fresh)
			if to and from:
				to.set(prop, from.get(prop))
	if _assist:
		var fresh_assist: AimAssistConfig = ResourceLoader.load(_assist.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as AimAssistConfig
		if fresh_assist:
			_assist.enabled = fresh_assist.enabled
			for p: Array in ASSIST_PARAMS:
				var prop: String = p[1]
				_assist.set(prop, fresh_assist.get(prop))
	if _move:
		var fresh_move: MovementConfig = ResourceLoader.load(_move.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as MovementConfig
		if fresh_move:
			for p: Array in MOVE_PARAMS:
				var prop: String = p[1]
				_move.set(prop, fresh_move.get(prop))
	if _dropkick:
		var fresh_dk: DropkickConfig = ResourceLoader.load(_dropkick.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as DropkickConfig
		if fresh_dk:
			for p: Array in DROPKICK_PARAMS:
				var prop: String = p[1]
				_dropkick.set(prop, fresh_dk.get(prop))
	if _clinch:
		var fresh_cl: ClinchConfig = ResourceLoader.load(_clinch.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as ClinchConfig
		if fresh_cl:
			for p: Array in CLINCH_PARAMS:
				var prop: String = p[1]
				_clinch.set(prop, fresh_cl.get(prop))
	if _snatch:
		var fresh_sn: SnatchConfig = ResourceLoader.load(_snatch.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as SnatchConfig
		if fresh_sn:
			for p: Array in SNATCH_PARAMS:
				var prop: String = p[1]
				_snatch.set(prop, fresh_sn.get(prop))
	var fresh_gore: GoreConfig = ResourceLoader.load(Gore.config.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as GoreConfig
	if fresh_gore:
		for p: Array in GORE_PARAMS:
			var prop: String = p[1]
			Gore.config.set(prop, fresh_gore.get(prop))
	_weapon.apply_tuning()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_build()
	if _first_focus:
		_first_focus.grab_focus()


static func _fmt(v: float, step: float) -> String:
	if step >= 1.0:
		return "%d" % roundi(v)
	var decimals: int = clampi(ceili(-log(step) / log(10.0)), 1, 4)
	return String.num(v, decimals)
