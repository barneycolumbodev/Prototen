class_name FuelData
extends Resource
## The burning fuel of a flamethrower (the Type 1-1, docs/design.md §4.18).
## The gun pours gobs of thickened fuel (one a "round"); they fly, hit, stick,
## pool and burn (FuelFire). With the igniter off the same fuel lands wet and
## waits for a flame. data/weapons/ammo/thickened_fuel.tres.

@export_group("Stream")
## Muzzle speed of the fuel rod, m/s, and its pull to the ground.
@export_range(5.0, 80.0) var speed: float = 32.0
@export_range(0.0, 20.0) var gravity: float = 9.0
@export_range(0.0, 2.0) var drag: float = 0.12
@export_range(0.2, 5.0) var lifetime: float = 2.4
## Braced (LT) the rod leaves this much faster; a perfect reload (Overpressure) as well.
@export_range(1.0, 2.0) var braced_speed: float = 1.12
@export_range(1.0, 2.0) var overpressure_speed: float = 1.35
## A gob touches anyone whose trunk it passes this close to.
@export_range(0.05, 1.5) var reach: float = 0.5
## A glancing gob (angle to the surface under this) skids on along the wall
## with this much of its speed: fuel can be banked round a corner.
@export_range(0.0, 80.0) var skid_angle_deg: float = 34.0
@export_range(0.0, 1.0) var skid_keep: float = 0.62

@export_group("On a man")
## Lit fuel hurts on contact (a gob), and shoves (m/s a gob).
@export_range(0.0, 50.0) var contact_damage: float = 3.0
@export_range(0.0, 3.0) var push: float = 0.3
## How much of a full soaking one gob is, and how much runs off a second.
@export_range(0.0, 1.0) var soak_per_gob: float = 0.13
@export_range(0.0, 1.0) var soak_drain: float = 0.05
## Fire on him, from a splash to soaked through: seconds, damage a second, seconds of agony.
@export var burn_time: Vector2 = Vector2(3.5, 9.0)
@export var burn_dps: Vector2 = Vector2(13.0, 46.0)
@export var agony_time: Vector2 = Vector2(1.6, 7.0)
## A soaked man who is lit all at once takes this on the spot (× soak).
@export_range(0.0, 200.0) var flash_damage: float = 45.0
## A soaked man's own muzzle flash lights him (chance a shot at full soak).
@export_range(0.0, 1.0) var self_ignite: float = 0.4
## The boss, and machines (damage a gob, before their armour).
@export_range(0.0, 1.0) var boss_scale: float = 0.4
@export_range(0.0, 100.0) var machine_damage: float = 40.0
@export_range(0.0, 50.0) var dog_damage: float = 9.0

@export_group("On the ground")
## Burning seconds a gob adds to a pool, and the most one can hold.
@export_range(0.0, 5.0) var pool_per_gob: float = 2.4
@export_range(1.0, 40.0) var pool_max: float = 11.0
## A fresh splash's radius and a full pool's; gobs this close feed the same pool.
@export var pool_radius: Vector2 = Vector2(0.5, 1.15)
@export_range(0.1, 3.0) var pool_merge: float = 0.8
## On a wall it runs off: this share of the time.
@export_range(0.0, 1.0) var wall_share: float = 0.35
## Damage a second in the fire: men (it also coats them), and you.
@export_range(0.0, 100.0) var pool_dps: float = 16.0
@export_range(0.0, 100.0) var pool_player_dps: float = 13.0
@export_range(0.0, 5.0) var player_burn_time: float = 0.9
@export_range(0.0, 50.0) var player_burn_dps: float = 6.0
## Fire runs through unlit fuel at this speed, m/s; wet fuel dries out after this long.
@export_range(0.5, 40.0) var front_speed: float = 7.0
@export_range(1.0, 120.0) var wet_time: float = 30.0
## Men who aren't burning keep this far from the edge of the flames.
@export_range(0.0, 3.0) var fear: float = 0.9

@export_group("Look")
@export var light_color: Color = Color(1.0, 0.5, 0.18)
@export_range(0.0, 20.0) var stream_light: float = 5.0
@export_range(0.0, 20.0) var pool_light: float = 4.0
@export_range(1.0, 30.0) var light_range: float = 11.0
