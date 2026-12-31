class_name Harbour
extends Node
## The sea off the docks' quay takes whoever is thrown in it (docs/design.md
## §8.8l, Over the Edge). Nothing on the docks lies this low but the water.

signal took(e: Enemy)

var level := -2.1


func _physics_process(_delta: float) -> void:
	for node: Node in get_tree().get_nodes_in_group(&"triad"):
		var e := node as Enemy
		if e == null or e.is_queued_for_deletion() or e.held or e.clinched or e.body.gibbed:
			continue
		var at := e.body.chest_position() if e.body.ragdolling else e.global_position
		if at.y > level:
			continue
		WaterSplash.at(self, Vector3(at.x, level, at.z))
		took.emit(e)
		if e.alive:
			e.die(null, &"chest", &"impact", get_tree().get_first_node_in_group(&"player"))
		if e.mouth:
			Sfx.cut_voice(e.mouth)
		e.queue_free()
