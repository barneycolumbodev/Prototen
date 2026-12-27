class_name BodySlam
extends RefCounted
## A body hitting something hard (docs/design.md §5.7f): the sound, the dust,
## the blood and what it leaves on the surface.

enum Mark { NONE, SMEAR, DENT_BODY, DENT_HEAD }


static func land(_body: EnemyBody, _h: RagdollImpacts.Hit, _surface: SurfaceMaterial, _all: Array[RagdollImpacts.Hit]) -> Mark:
	return Mark.NONE


static func corpse(_body: EnemyBody, _hits: Array[RagdollImpacts.Hit]) -> void:
	pass
