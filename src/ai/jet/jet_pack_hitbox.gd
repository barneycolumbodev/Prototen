class_name JetPackHitbox
extends StaticBody3D
## A piece of a jet trooper's pack that rounds can hit (docs/design.md §8.8f):
## an engine or the fuel bottle. It stops the round (it's steel and fuel in
## the way, not him) and the damage goes to that piece of the pack (JetBrain).

var brain: JetBrain
## &"tank", &"engine_l", &"engine_r" or &"control".
var piece: StringName = &"tank"


func on_ballistic_hit(hit: BallisticHit) -> void:
	if brain:
		brain.on_pack_hit(self, hit)
