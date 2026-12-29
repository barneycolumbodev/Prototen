class_name KnifeStrike
extends Resource
## One first-person knife move (KnifeViewmodel): the stab on R3
## (data/player/knife_stab.tres) and the one into the neck of a man in the
## Clinch (data/player/knife_neck.tres). Camera space: −Z ahead, +X right,
## +Y up.

@export_group("Keys")
## Seconds at melee_speed 1. One key sits at `contact` and one at `pull`.
@export var times: PackedFloat32Array = PackedFloat32Array()
## Where the fist is, the way the forearm runs back to the elbow, and the way the blade points.
@export var pos: PackedVector3Array = PackedVector3Array()
@export var forearm: PackedVector3Array = PackedVector3Array()
@export var blade: PackedVector3Array = PackedVector3Array()

@export_group("In him")
## The blade goes in here, and is torn out again from here (s). Between the
## two it stays in him; a miss is through that part in `miss_share` of it.
@export var contact: float = 0.15
@export var pull: float = 0.27
@export_range(0.0, 1.0) var miss_share: float = 0.3
## Share of the blade inside him at contact.
@export_range(0.0, 1.0) var depth: float = 0.7
## The whole arm turns toward what it stabs, this far at most (deg, right/left and up/down).
@export var aim_max_deg: Vector2 = Vector2(12.0, 12.0)
## The jar through the arm as it goes in and as it comes out (m, camera space).
@export var hit_jolt: Vector3 = Vector3(0.0, -0.006, 0.02)
@export var pull_jolt: Vector3 = Vector3(0.01, 0.012, 0.02)

@export_group("The gun")
## Fully out of the way after this long (s), and on its way back from here to the end.
@export var gun_away_in: float = 0.06
@export var gun_return_at: float = 0.5


func length() -> float:
	return times[times.size() - 1] if not times.is_empty() else 0.0


## What's wrong with the keys, or "" (tests, and the game says so out loud).
func problem() -> String:
	if times.size() < 4:
		return "no keys"
	if pos.size() != times.size() or forearm.size() != times.size() or blade.size() != times.size():
		return "%d times but %d/%d/%d poses" % [times.size(), pos.size(), forearm.size(), blade.size()]
	if key_at(contact) < 1 or key_at(pull) < 2:
		return "no key at contact or pull"
	return ""


func key_at(at: float) -> int:
	for i: int in times.size():
		if absf(times[i] - at) < 0.0005:
			return i
	return -1
