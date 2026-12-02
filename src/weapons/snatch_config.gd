class_name SnatchConfig
extends Resource
## Tuning for the Snatch mechanic (docs/design.md §5.7d): knocking an enemy's
## weapon airborne (Collar Check / failed clinch, arm hits, heavy flinch /
## stagger, chop interrupt, melee strike, launch, close kills) and catching it
## out of midair with RB for rapid weapon chaining.
## Lives in data/player/snatch_default.tres; Pause -> Tuning -> Snatch edits it live.

@export_group("Disarm pop chances")
## Failed clinch (Collar Check stiff-arm) knocking a braced enemy's weapon into the air.
@export_range(0.0, 1.0) var collar_check_pop_chance: float = 0.72
## Heavy flinch / stagger shot (shotgun, .44, >35 damage chest stagger) popping a weapon loose.
@export_range(0.0, 1.0) var stagger_pop_chance: float = 0.38
## Interrupting a Hatchet Man's chop wind-up pops his axe/cleaver airborne.
@export_range(0.0, 1.0) var chop_interrupt_pop_chance: float = 0.70
## R3 knife/melee strike knocking a surviving enemy's weapon airborne.
@export_range(0.0, 1.0) var melee_strike_pop_chance: float = 0.60
## Slide or dropkick launch knocking an enemy's weapon airborne.
@export_range(0.0, 1.0) var launch_pop_chance: float = 0.55
## Close-range lethal kill popping the enemy's weapon up into a catchable arc.
@export_range(0.0, 1.0) var close_kill_pop_chance: float = 0.45
## Extra pop bonus when killing a close-range melee enemy (Hatchet Man).
@export_range(0.0, 1.0) var melee_kill_pop_chance: float = 0.75
## Metres from the player within which lethal kills can pop a weapon into a snatch arc.
@export_range(1.0, 20.0) var close_kill_range: float = 7.5

@export_group("Airborne physics")
## Upward launch speed when popped into the air (m/s).
@export_range(1.5, 10.0) var pop_up_speed: float = 5.2
## Bias toward the operative so disarmed weapons arc invitingly into catch reach (m/s).
@export_range(0.0, 6.0) var pop_toward_player: float = 2.1
## Lighter gravity while popped in the air so the catch window feels cinematic and generous.
@export_range(0.15, 1.0) var pop_gravity_scale: float = 0.46
## Tumbling spin speed while airborne (rad/s).
@export_range(2.0, 24.0) var pop_spin_rad: float = 11.5
## Seconds after first bounce on the ground the weapon remains snatchable (forgiving catch).
@export_range(0.0, 1.5) var ground_grace_time: float = 0.40
## Maximum seconds a popped weapon remains highlighted & snatchable before settling.
@export_range(0.5, 6.0) var max_air_window: float = 3.0
## Cap on total dropped weapons in the scene (mobile perf budget).
@export_range(4, 32) var max_dropped_weapons: int = 12

@export_group("Snatch targeting")
## Maximum reach for RB Snatch (m).
@export_range(1.5, 8.0) var snatch_reach: float = 4.0
## Extra reach when looking directly at the spinning weapon (m).
@export_range(1.5, 9.0) var snatch_aim_reach: float = 5.0
## Cone half-angle around the crosshair (degrees) for catching a weapon.
@export_range(15.0, 90.0) var snatch_cone_deg: float = 44.0
## Inside this radius (m) any airborne weapon in front of you can be caught regardless of tight aim.
@export_range(0.5, 3.5) var snatch_close_range: float = 1.8

@export_group("Catch & chaining feel")
## Seconds the caught weapon visually whips from midair into the operative's hand.
@export_range(0.03, 0.25) var catch_fly_time: float = 0.095
## Draw speed multiplier for snatched weapons (rapid badass chaining).
@export_range(1.0, 5.0) var catch_draw_boost: float = 2.6
## Crisp hitstop on catch: (seconds, world time scale).
@export var catch_hitstop: Vector2 = Vector2(0.032, 0.14)
## Camera recoil kick on catch (degrees: pitch, yaw, roll).
@export var catch_kick_deg: Vector3 = Vector3(1.4, -1.6, 3.2)
## Controller rumble on catch (weak, strong, seconds).
@export var catch_rumble: Vector3 = Vector3(0.45, 0.75, 0.11)
## Seconds after firing the final round of a stolen gun before auto-tossing it back to your own gun.
@export_range(0.05, 1.2) var empty_discard_delay: float = 0.24
## Speed at which a discarded/chained stolen weapon is tossed away (m/s).
@export_range(1.0, 12.0) var discard_throw_speed: float = 5.5
## Return-draw speed multiplier when snapping back to your own weapon after throwing or emptying a stolen one.
@export_range(1.0, 4.0) var return_draw_boost: float = 2.2
