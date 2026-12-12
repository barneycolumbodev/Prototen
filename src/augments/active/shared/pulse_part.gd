class_name PulsePart
extends ActivePart
## One pip pays for the whole deployment, including any flight time.
## The last pip must work even with charge at zero after launch.

func hud_pips() -> int:
	return roundi(charge_capacity())


func _drain(_real: float) -> void:
	pass


func _on_start() -> void:
	charge = maxf(charge - 1.0, 0.0)


func _on_active(_delta: float) -> void:
	stop()


func _on_denied() -> void:
	Sfx.play_ui(&"kr5_denied", -6.0, 0.02)
