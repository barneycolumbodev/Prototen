class_name BowData
extends Resource
## The bow itself: the draw, the loose, the fold, the pins and the Call
## (docs/design.md §4.19). A gun with a BowData (WeaponData.bow) is drawn by
## holding the trigger and loosed by letting go; ArrowFlight flies what
## leaves it. The WB-4 Ironstave: data/weapons/ammo/ironstave_bow.tres.
##
## The limbs are rigid. The spring is a carbon torsion bundle in a drum at
## each limb's root, as in a Roman ballista, so drawing turns the whole limb
## about its drum, and folding it lets the limb go right round.

## Heads D-pad up steps through, the default first.
@export var heads: Array[ArrowData] = []

@export_group("Draw")
## Seconds to full draw for arms of `draw_strength`.
@export_range(0.1, 3.0) var draw_time: float = 0.62
@export_range(0.2, 4.0) var draw_strength: float = 1.0
## How much stronger or weaker arms change it (0: not at all, 1: in step).
@export_range(0.0, 1.0) var strength_share: float = 0.5
@export var draw_rate_limits: Vector2 = Vector2(0.75, 1.55)
## A tap still draws this long before it lets go: every press sends an arrow.
@export_range(0.02, 0.6) var tap_time: float = 0.13
## The draw slows as the weight stacks up: exponent (1 = even).
@export_range(1.0, 4.0) var stack: float = 1.7
## Power (share of full arrow speed) of the shortest draw.
@export_range(0.1, 1.0) var snap_power: float = 0.5
## Held at full longer than this, the arms begin to shake.
@export_range(0.2, 20.0) var steady_time: float = 2.6
@export_range(0.0, 3.0) var shake_deg: float = 0.55
## Hip spread × this at no draw, falling to 1 at full.
@export_range(1.0, 6.0) var slack_spread: float = 2.1
## Your pace while the string is back.
@export_range(0.1, 1.0) var draw_move_scale: float = 0.86
## A perfect quiver change ("Overwound"): draw rate and arrow speed for that quiver.
@export_range(1.0, 3.0) var overwound_draw: float = 1.4
@export_range(1.0, 1.5) var overwound_speed: float = 1.12

@export_group("Loose")
## Arrow speed at full draw, m/s (a head's speed_scale applies).
@export_range(20.0, 400.0) var full_speed: float = 138.0
## The launch is lifted so the arrow lands on the crosshair out to here, m; past it, it drops.
@export_range(0.0, 150.0) var zero_range: float = 45.0
## Ranges (m) of the amber and blue pins below the zero pin.
@export var pin_ranges: Vector2 = Vector2(75.0, 105.0)
## Recoil share of the lightest shot.
@export_range(0.0, 1.0) var snap_recoil: float = 0.45

@export_group("Fold")
@export_range(0.05, 2.0) var unfold_time: float = 0.55
## Out of the holster it comes up as a staff for this long first.
@export_range(0.0, 1.0) var staff_time: float = 0.2
@export_range(0.05, 2.0) var fold_time: float = 0.26

@export_group("Shape")
## Weapon space (+X the arrow's way, +Y up), the top limb; the bottom is its mirror.
@export var limb_hinge: Vector3 = Vector3(0.055, 0.262, 0.0)
@export var tip_hinge: Vector3 = Vector3(-0.087, 0.463, 0.0)
@export var string_tip: Vector3 = Vector3(-0.175, 0.62, 0.0)
@export_range(-360.0, 360.0) var limb_fold_deg: float = -215.24
@export_range(-360.0, 360.0) var tip_fold_deg: float = 180.0
## The string at rest and how far it's drawn back from there.
@export_range(-1.0, 0.0) var brace_x: float = -0.175
@export_range(0.05, 0.8) var draw_length: float = 0.42
## The arrow's tip in front of its nock.
@export_range(0.2, 1.2) var arrow_length: float = 0.72
@export_range(0.0005, 0.01) var string_radius: float = 0.0016
## The bow leans over at the hip and stands nearly upright at the eye, degrees.
@export_range(-90.0, 90.0) var hip_cant_deg: float = 38.0
@export_range(-90.0, 90.0) var aim_cant_deg: float = 9.0
## The hip hold comes back toward the eye as it's drawn (camera axes, m).
@export var draw_shift: Vector3 = Vector3(-0.015, 0.012, 0.03)

@export_group("Terror")
## A man nailed up in front of his friends: how far they take it in from, m.
@export_range(0.0, 60.0) var dread_range: float = 26.0
## Morale it costs one standing next to him (falls off with distance).
@export_range(0.0, 1.0) var dread: float = 0.42
## Seconds a witness forgets to shoot.
@export_range(0.0, 3.0) var stare_time: float = 0.75
## Walking up on one later costs this much, once each.
@export_range(0.0, 1.0) var corpse_dread: float = 0.14
@export_range(0.0, 20.0) var corpse_range: float = 6.0

@export_group("Nailed alive")
## A limb shot nails a living man to whatever is this close behind it, m.
@export_range(0.0, 4.0) var nail_reach: float = 1.15
@export_range(0.0, 20.0) var nail_time: float = 5.0
## Tearing himself off it costs him.
@export_range(0.0, 100.0) var nail_free_damage: float = 14.0
## A foot nailed to the ground: seconds he can't take a step.
@export_range(0.0, 20.0) var root_time: float = 3.5
## Each arrow in him slows him this much.
@export_range(0.0, 0.5) var arrow_drag: float = 0.13

@export_group("The Call")
@export_range(5.0, 200.0) var call_range: float = 70.0
## Seconds between one arrow answering and the next.
@export_range(0.0, 0.5) var call_stagger: float = 0.045
## They come home at this speed, reached after `call_accel` seconds.
@export_range(5.0, 200.0) var call_speed: float = 62.0
@export_range(0.01, 1.0) var call_accel: float = 0.22
## The hand is busy calling: no draw for this long.
@export_range(0.0, 2.0) var call_hand_time: float = 0.34

@export_group("Feedback")
## Weak and strong motor at full draw while the weight stacks.
@export var rumble_draw: Vector2 = Vector2(0.32, 0.2)
@export var rumble_set: Vector3 = Vector3(0.5, 0.28, 0.05)
@export var rumble_pin: Vector3 = Vector3(0.7, 1.0, 0.16)
@export_range(0.0, 0.3) var hitstop_pin: float = 0.07
@export_range(0.0, 3.0) var shake_pin: float = 0.55


func draw_rate(strength: float) -> float:
	var k: float = pow(maxf(strength, 0.05) / draw_strength, strength_share)
	return clampf(k, draw_rate_limits.x, draw_rate_limits.y)


## 0..1 how far the string is back after `t` seconds of drawing (at rate 1).
func draw_at(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t / maxf(draw_time, 0.01), 0.0, 1.0), stack)


func power(draw: float) -> float:
	return lerpf(snap_power, 1.0, clampf(draw, 0.0, 1.0))


## How far the limbs have turned about their drums with the nock at `x`
## (radians, as the top one turns): the string can't stretch.
func limb_turn(x: float) -> float:
	var arm: Vector2 = Vector2(string_tip.x - limb_hinge.x, string_tip.y - limb_hinge.y)
	var half: float = Vector2(string_tip.x - brace_x, string_tip.y).length()
	var to_nock: Vector2 = Vector2(x - limb_hinge.x, -limb_hinge.y)
	var r: float = arm.length()
	var d: float = to_nock.length()
	var c: float = clampf((r * r + d * d - half * half) / maxf(2.0 * r * d, 0.0001), -1.0, 1.0)
	var nock_angle: float = fposmod(to_nock.angle(), TAU)
	return maxf(nock_angle - acos(c) - arm.angle(), 0.0)
