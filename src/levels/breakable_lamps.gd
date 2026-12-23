class_name BreakableLamps
extends Node
## Your rounds put lamps out: the glass goes dark, its halo goes, sparks and
## glass fall (docs/design.md §6.4). Only the look changes. The light on the
## walls is baked and the map's few real lights stay on, so what the enemies
## see, and how well you see them, is the same as before.

const REACH: float = 60.0
const MAX_OUT: int = 24

var map: ChinatownMap
var halos: MultiMesh
var _at: PackedVector3Array = PackedVector3Array()
## How close a round has to pass, and how far from the middle the glass goes (m).
var _hit: PackedFloat32Array = PackedFloat32Array()
var _size: PackedFloat32Array = PackedFloat32Array()
var _color: PackedColorArray = PackedColorArray()
var _halo: PackedInt32Array = PackedInt32Array()
var _whole: PackedByteArray = PackedByteArray()
var _out: PackedVector4Array = PackedVector4Array()


## `halo`: its place in `halos`.
func add(at: Vector3, radius: float, color: Color, halo: int) -> void:
	_at.append(at)
	_hit.append(maxf(radius * 1.05, 0.11))
	_size.append(maxf(radius * 2.1, 0.2))
	_color.append(color)
	_whole.append(1)
	_halo.append(halo)


func _ready() -> void:
	EventBus.shot_fired.connect(_on_shot)
	_out.resize(MAX_OUT)


func out() -> int:
	return _whole.count(0)


func _on_shot(shooter: Node, from: Vector3, dir: Vector3) -> void:
	if shooter == null or shooter != map.player or out() >= MAX_OUT:
		return
	var best: int = -1
	var nearest: float = REACH
	for i: int in _at.size():
		var to: Vector3 = _at[i] - from
		var along: float = to.dot(dir)
		if along < 0.3 or along > nearest or _whole[i] == 0:
			continue
		if to.length_squared() - along * along < _hit[i] * _hit[i]:
			best = i
			nearest = along
	if best < 0:
		return
	# Something solid in front of it takes the round.
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
			from + dir * maxf(nearest - _hit[best], 0.1), Ballistics.BULLET_MASK)
	var body: CollisionObject3D = shooter as CollisionObject3D
	q.exclude = [body.get_rid()]
	if body.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		put_out(best, dir)


func put_out(i: int, dir: Vector3) -> void:
	_whole[i] = 0
	var k: int = out() - 1
	_out[k] = Vector4(_at[i].x, _at[i].y, _at[i].z, _size[i] * _size[i])
	map.set_world_param(&"lamps_out", _out)
	map.set_world_param(&"lamps_out_count", k + 1)
	halos.set_instance_custom_data(_halo[i], Color(0, 0, 0, 0))
	Fx.lamp_burst(_at[i], dir, _color[i])
	Sfx.play_at(&"glass_shatter", _at[i], -7.0, 0.16)
