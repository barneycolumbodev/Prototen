class_name RavagerFrame
extends HK09Armament
## The other hunters carry their weapons here. This one has hands.


func _fit() -> void:
	pass


func update(_delta: float, _aim: Vector3, _charge: float, _blade: Vector3) -> void:
	pass


func power_off() -> void:
	motor.stop()


func recoil() -> void:
	pass
