class_name ArrowData
extends Resource
## One head the Ironstave can put on a shaft (docs/design.md §4.19): how the
## arrow flies, what it does going in, whether it stays, and what the Call
## (X) does with it. One .tres per head in data/weapons/ammo/arrow_*.tres;
## the bow lists them in BowData.heads. ArrowFlight flies them.
##
## Damage and penetration follow the arrow's own speed when it arrives, so a
## half draw, a long shot and a wall in the way all cost what they should.

enum Kind { RAZOR, RHINO, BREAKER, WINCH }

@export var kind: Kind = Kind.RAZOR
@export var display_name: String = "Razor broadhead"
## HUD label.
@export var short_name: String = "RAZOR"
@export var color: Color = Color(0.92, 0.94, 0.96)
## Node in assets/weapons/arrows/arrows.gltf.
@export var mesh_node: StringName = &"arrow_razor"
## Shafts it takes out of the quiver.
@export_range(1, 4) var cost: int = 1
## The Call brings it home (false: it does something else, or nothing).
@export var recallable: bool = true

@export_group("Flight")
@export_range(10.0, 400.0) var mass_g: float = 52.0
## Share of the bow's arrow speed it leaves at (a heavier arrow is slower).
@export_range(0.2, 1.5) var speed_scale: float = 1.0
## Air drag: dv/dt = -k v² (k per metre).
@export_range(0.0, 0.02) var drag_per_m: float = 0.0011
@export_range(0.0, 2.0) var gravity_scale: float = 1.0
@export_range(0.5, 10.0) var max_flight_time: float = 4.0

@export_group("Penetration")
## Joules a centimetre of a man costs it.
@export_range(0.5, 60.0) var flesh_j_per_cm: float = 7.0
## Other materials: `hard_coeff` × resistance^0.35 joules a centimetre
## (SurfaceMaterial.resistance_j_per_cm; an edge cuts, so it isn't linear as
## it is for a bullet).
@export_range(0.5, 40.0) var hard_coeff: float = 6.0
## Steel plate, armour and machines.
@export_range(5.0, 2000.0) var steel_j_per_cm: float = 700.0
## Men one arrow can go through and still fly on.
@export_range(0, 6) var pierce_men: int = 0

@export_group("Wounds")
## Damage at a snap shot's speed and at full draw (× the zone's multiplier).
@export_range(0.0, 1000.0) var damage_snap: float = 62.0
@export_range(0.0, 1000.0) var damage_full: float = 128.0
## Bleeding while it's in him (and after), damage per second at full draw.
@export_range(0.0, 60.0) var bleed_dps: float = 9.0
## Bosses take this share.
@export_range(0.0, 2.0) var boss_scale: float = 0.9
## Hunter-Killers (their armour stops most heads).
@export_range(0.0, 2000.0) var machine_damage: float = 70.0
## Momentum into him (feeds flinches and ragdolls like a bullet's).
@export_range(0.0, 80.0) var impulse: float = 22.0

@export_group("Pinning")
## The shot has to be at least this hard (0..1 of full draw) to carry a man off his feet.
@export_range(0.0, 1.0) var pin_power: float = 0.62
## How far a killing shot carries him to reach a wall, m at full draw.
@export_range(0.0, 20.0) var carry_range: float = 7.5
## Speed of the ride, m/s.
@export_range(2.0, 40.0) var carry_speed: float = 19.0
## No wall in reach: how hard he's thrown, m/s at full draw.
@export_range(0.0, 20.0) var throw_speed: float = 6.5

@export_group("The Call")
## Torn out of a living man: damage, and how hard it drags him toward you.
@export_range(0.0, 500.0) var rip_damage: float = 60.0
@export_range(0.0, 15.0) var rip_pull: float = 5.0
## What it does to anyone in its way home (× the zone's multiplier).
@export_range(0.0, 500.0) var return_damage: float = 70.0
## A hand or forearm comes off when it's ripped out (Maximum gore).
@export_range(0.0, 1.0) var rip_sever_chance: float = 0.35

@export_group("Charge")
## Breaker: the blast, and seconds it waits before it goes off by itself.
@export var grenade: GrenadeData
@export_range(0.2, 10.0) var fuse_time: float = 2.4

@export_group("Winch")
## How far the second hook reaches for something to pull to, and how fast it reels.
@export_range(0.0, 30.0) var winch_range: float = 0.0
@export_range(1.0, 40.0) var winch_speed: float = 13.0


func mass_kg() -> float:
	return mass_g * 0.001


func energy(speed: float) -> float:
	return 0.5 * mass_kg() * speed * speed


func speed_for(joules: float) -> float:
	return sqrt(2.0 * maxf(joules, 0.0) / mass_kg())


## Joules per metre of `surface`.
func cost_per_m(surface: SurfaceMaterial) -> float:
	if surface == null:
		return hard_coeff * 13.0 * 100.0
	if surface.is_flesh:
		return flesh_j_per_cm * 100.0
	if surface.id in [&"armor_plate", &"steel_target", &"steel_post"]:
		return steel_j_per_cm * 100.0
	return hard_coeff * pow(maxf(surface.resistance_j_per_cm, 0.1), 0.35) * 100.0


## Damage at `power` (0..1, its speed now against full draw's).
func damage(power: float, snap_power: float) -> float:
	var k: float = (power - snap_power) / maxf(1.0 - snap_power, 0.01)
	if k < 0.0:
		return damage_snap * maxf(power / maxf(snap_power, 0.01), 0.15)
	return lerpf(damage_snap, damage_full, minf(k, 1.25))


func step_velocity(v: Vector3, delta: float, g: float) -> Vector3:
	var s: float = v.length()
	var out: Vector3 = v / (1.0 + drag_per_m * s * delta)
	out.y -= g * gravity_scale * delta
	return out
