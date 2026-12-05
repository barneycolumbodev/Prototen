class_name BoltData
extends Resource
## A .75 mass-reactive bolt (the bolter, docs/design.md §4.15): how it flies,
## when its fuse fires and what it does inside a man. Guns with a BoltData
## (WeaponData.bolt) launch these through BoltRounds instead of firing a
## Ballistics round.
##
## The round as the lore has it, made physical: a case of propellant throws
## the bolt out of the barrel; a solid-fuel rocket motor in its base lights a
## moment later and drives it on; a dense, hard-tipped penetrator gets it
## inside whatever it hits; the mass-reactive fuse senses it has gone into
## something dense and fires the warhead a few centimetres in. The target
## comes apart from the inside.

@export var display_name: String = ".75 mass-reactive bolt"

@export_group("Flight")
## The bolt alone (the case stays in the gun), kg.
@export_range(0.01, 0.3) var mass_kg: float = 0.062
## Off the propellant charge, m/s. Low: the motor does the rest.
@export_range(30.0, 800.0) var launch_speed: float = 240.0
## Seconds after launch the motor lights (about a metre out of the muzzle).
@export_range(0.0, 0.1) var ignition_delay: float = 0.004
## Seconds the motor burns, and the push while it does (m/s²).
@export_range(0.0, 1.0) var burn_time: float = 0.16
@export_range(0.0, 20000.0) var boost_accel: float = 4300.0
@export_range(100.0, 3000.0) var max_speed: float = 960.0
## Air drag once the motor is out: dv/dt = -k v² (k per metre).
@export_range(0.0, 0.01) var drag_per_m: float = 0.0006
@export_range(0.0, 2.0) var gravity_scale: float = 1.0
## Seconds a bolt that hit nothing flies before it self-destructs in the air.
@export_range(0.2, 10.0) var max_flight_time: float = 2.4
## Metres before the fuse is armed (0: armed at the muzzle). Inside it a bolt
## that strikes something is a dud slug: it hits, it doesn't burst.
@export_range(0.0, 20.0) var arming_distance: float = 0.0

@export_group("Fuse")
## Material at least this dense (SurfaceMaterial.resistance_j_per_cm; flesh is
## 11) sets the fuse off: flesh, wood, drywall, glass, metal, concrete.
## Lighter things (cardboard, crates, cloth) don't: it tears through them.
@export_range(0.0, 5000.0) var fuse_resistance: float = 10.0
## How far past the contact the warhead goes off, m: inside a man, just
## behind a sheet of cover it punched through, or in the face of a wall too
## thick to cross in that distance.
@export_range(0.0, 0.5) var fuse_delay_m: float = 0.12

@export_group("Inside a body")
## Damage of the warhead going off inside a man (× the zone's multiplier):
## the trunk of anyone ordinary is gone; a limb comes off, and its owner may live.
@export_range(0.0, 2000.0) var body_damage: float = 320.0
## A boss takes this share of it (no gore until he's executed).
@export_range(0.0, 1.0) var boss_scale: float = 0.5
## Maximum gore: a trunk hit bursts the body this often; otherwise he's thrown
## with the trunk blown open.
@export_range(0.0, 1.0) var torso_burst_chance: float = 0.8
## A limb hit at Maximum gore: the chance the limb is turned to pieces rather
## than torn off whole (hands and feet always go to pieces).
@export_range(0.0, 1.0) var limb_pulp_chance: float = 0.55
## How hard the burst throws what's left, m/s.
@export_range(0.0, 20.0) var push: float = 7.5

@export_group("Warhead")
## The blast and the casing's fragments round the burst (only blast and
## fragment values are read; the man it went off inside takes body_damage
## instead of the blast).
@export var warhead: GrenadeData

@export_group("Look")
## The motor's flare and exhaust, the smoke trail it lays.
@export var flare_color: Color = Color(1.0, 0.62, 0.28)
@export_range(0.0, 1.0) var flare_size: float = 0.16
@export var exhaust_color: Color = Color(1.0, 0.55, 0.2)
@export var smoke_color: Color = Color(0.62, 0.6, 0.57, 0.5)
## Seconds the smoke trail hangs, and its width (m) when laid and when gone.
@export_range(0.0, 3.0) var trail_time: float = 0.55
@export var trail_width: Vector2 = Vector2(0.018, 0.11)
## Light the burning motor casts (one shared light, the newest bolt).
@export_range(0.0, 20.0) var light_energy: float = 3.0


## Kinetic energy at `speed` m/s, J.
func energy(speed: float) -> float:
	return 0.5 * mass_kg * speed * speed


## Speed after `t` seconds of flight on a level line (no drag before burnout;
## the motor's push from `ignition_delay` for `burn_time`).
func speed_at(t: float) -> float:
	var burning: float = clampf(t - ignition_delay, 0.0, burn_time)
	return minf(launch_speed + boost_accel * burning, max_speed)


## Whether the motor is burning `t` seconds after launch.
func burning(t: float) -> bool:
	return t >= ignition_delay and t < ignition_delay + burn_time


## One physics step of the bolt's velocity: the motor's push while it burns,
## drag after, gravity always. `age`: seconds since launch at the start of the step.
func step_velocity(v: Vector3, age: float, delta: float, gravity: float) -> Vector3:
	var speed: float = v.length()
	var dir: Vector3 = v / maxf(speed, 0.001)
	if burning(age):
		speed = minf(speed + boost_accel * delta, max_speed)
	elif age >= ignition_delay:
		speed = speed / (1.0 + drag_per_m * speed * delta)
	var out: Vector3 = dir * speed
	out.y -= gravity * gravity_scale * delta
	return out
