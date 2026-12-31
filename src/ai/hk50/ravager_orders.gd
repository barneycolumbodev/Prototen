class_name RavagerOrders
extends RefCounted
## What the Ravager is told to do, by whoever has it: the pad under a pilot's
## hands, or its own mind pressing the same buttons (RavagerBrain). A press
## waits a moment for the machine to be able to act on it.

## In the world, 0..1.
var move := Vector3.ZERO
## Where the head points, and what's under the crosshair.
var yaw := 0.0
var pitch := 0.0
var aim := Vector3.INF

var _waiting: Dictionary[StringName, float] = {}
var _held: Dictionary[StringName, float] = {}
var _freed: Dictionary[StringName, bool] = {}


func pass_time(delta: float, patience: float) -> void:
	for button: StringName in _waiting.keys():
		_waiting[button] += delta
		if _waiting[button] > patience:
			_waiting.erase(button)
	for button: StringName in _held:
		_held[button] += delta
	_freed.clear()


func press(button: StringName) -> void:
	_waiting[button] = 0.0
	_held[button] = 0.0


func let_go(button: StringName) -> void:
	if _held.erase(button):
		_freed[button] = true


func tap(button: StringName) -> void:
	press(button)
	let_go(button)


## A press nobody has used yet. Using it takes it.
func take(button: StringName) -> bool:
	return _waiting.erase(button)


func wants(button: StringName) -> bool:
	return _waiting.has(button)


## Seconds it's been down, or -1.
func held(button: StringName) -> float:
	return _held.get(button, -1.0)


func freed(button: StringName) -> bool:
	return _freed.has(button)


func heading() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD


func line() -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3.FORWARD


func clear() -> void:
	move = Vector3.ZERO
	_waiting.clear()
	_held.clear()
	_freed.clear()
