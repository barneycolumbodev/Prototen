class_name PeopleLight
extends Node
## Gives everyone on the map the light of the place he stands in (LightGrid,
## docs/design.md §6.3), one or two of them a frame in turn. A man standing
## still costs nothing after the first time.

## Asked again once he has moved this far (m).
const MOVED: float = 0.45
## New men are looked for this often (s).
const LOOK_FOR: float = 0.4

var grid: LightGrid
var _who: Array[Node3D] = []
var _at: PackedVector3Array = PackedVector3Array()
var _next: int = 0
var _look: float = 0.0


func _enter_tree() -> void:
	add_to_group(&"people_light")


## What falls on a face turned `n` at `p`, or black if the map doesn't say.
func on_face(p: Vector3, n: Vector3) -> Color:
	if not grid.sample(p):
		return Color.BLACK
	var l: Vector3 = grid.mean + grid.slope_x * n.x + grid.slope_y * n.y + grid.slope_z * n.z
	return Color(maxf(l.x, 0.0), maxf(l.y, 0.0), maxf(l.z, 0.0))


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_FOR
		_find()
	for k: int in mini(2, _who.size()):
		_next = (_next + 1) % _who.size()
		# A dead man's node goes before the next look round.
		if not is_instance_valid(_who[_next]):
			continue
		var p: Vector3 = _feet(_who[_next])
		if p.distance_squared_to(_at[_next]) > MOVED * MOVED and grid.sample(p):
			_at[_next] = p
			_give(_who[_next])


## Everyone new gets his light at once, or he'd appear in the last man's.
func _find() -> void:
	for i: int in range(_who.size() - 1, -1, -1):
		if not is_instance_valid(_who[i]) or not _who[i].is_inside_tree():
			_who.remove_at(i)
			_at.remove_at(i)
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		add(n as Node3D)
	for n: Node in get_tree().get_nodes_in_group(&"hunters"):
		add(n as Node3D)  # yours too, once hacked


func add(who: Node3D) -> void:
	if who == null or who in _who:
		return
	var p: Vector3 = _feet(who)
	if grid.sample(p):
		_give(who)
	_who.append(who)
	_at.append(p)


func _feet(who: Node3D) -> Vector3:
	var man: Enemy = who as Enemy
	if man and man.dead and man.body:
		return man.body.bone_position(&"hips")  # where the body has slid to
	return who.global_position


func _give(who: Node3D) -> void:
	var man: Enemy = who as Enemy
	if man:
		_light(man.body.material)
		var jet: JetHardware = man.get_node_or_null(^"JetHardware") as JetHardware
		if jet:
			_light(jet.material)
		return
	var dog: AttackDog = who as AttackDog
	if dog:
		_light(dog.coat)
		return
	var robot: HunterKiller = who as HunterKiller
	if robot and robot.rig:
		for m: ShaderMaterial in robot.rig.plating.skins:
			_light(m)


func _light(m: ShaderMaterial) -> void:
	if m:
		m.set_shader_parameter(&"place_mean", grid.mean)
		m.set_shader_parameter(&"place_x", grid.slope_x)
		m.set_shader_parameter(&"place_y", grid.slope_y)
		m.set_shader_parameter(&"place_z", grid.slope_z)
