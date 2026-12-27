extends Node
## Caps simulating ragdolls (CLAUDE.md §8: ≤ 3, frozen after about 2.5 s).
## Autoloaded as RagdollBudget. When a fourth starts, the oldest that has come
## to rest freezes. A body still flying is never the one that stops (it would
## hang in the air), so for a moment there can be two more.
## Living men off their feet have a cap of their own (TumbleConfig.max_living).

const MAX_ACTIVE: int = 3
const MAX_FLYING: int = 5
const RESTING: float = 1.2
const FREEZE_AFTER: float = 2.5

var _active: Array[Node] = []


func _ready() -> void:
	get_tree().scene_changed.connect(func() -> void: _active.clear())


func started(body: Node) -> void:
	_prune()
	_active.erase(body)
	if _is_alive(body):
		return
	_active.append(body)
	while _active.size() > MAX_ACTIVE:
		var stop: Node = null
		for b: Node in _active:
			if b != body and _speed(b) < RESTING:
				stop = b
				break
		if stop == null:
			if _active.size() <= MAX_FLYING:
				return
			stop = _active[0]
		_active.erase(stop)
		if stop.has_method(&"freeze"):
			stop.call(&"freeze")


## Alive and off his feet: he gets up again, he isn't frozen.
func _is_alive(body: Node) -> bool:
	var b: EnemyBody = body as EnemyBody
	return b != null and b.tumbling


func _speed(body: Node) -> float:
	var b: EnemyBody = body as EnemyBody
	return b.chest_velocity().length() if b else 0.0


func stopped(body: Node) -> void:
	_prune()
	_active.erase(body)


func active_count() -> int:
	_prune()
	return _active.size()


func _prune() -> void:
	var keep: Array[Node] = []
	for x: Variant in _active:
		if is_instance_valid(x):
			var n: Node = x
			keep.append(n)
	_active = keep
