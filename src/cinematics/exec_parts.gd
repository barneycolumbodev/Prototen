class_name ExecParts
extends RefCounted
## Executions with the actives installed in the operative (docs/design.md §5.10).

static func moves() -> Array[ExecMove]:
	return [
		ExecMove.combo(&"shotgun_mesh_skeet", &"nt5_mesh_arm", _mesh_skeet, ExecSkeet.mesh, 2.0),
		ExecMove.combo(&"shotgun_switchback", &"xs4_switchback", _switch_skeet, ExecSkeet.switchback, 2.0),
		ExecMove.combo(&"pistol_gauss", &"gx4_gauss_arm", ExecGuns._sidearm, ExecSidearms.gauss),
		ExecMove.combo(&"pistol_bulwark", &"bw6_fan_shield", _bulwark, ExecSidearms.shield),
		ExecMove.combo(&"pistol_piledriver", &"pd6_piledriver", ExecGuns._sidearm, ExecSidearms.driver),
	]


static func _mesh_skeet(c: ExecContext) -> bool:
	return ExecGuns._shotgun(c) and c.room(-1.86, 2.2, 3.85)


static func _switch_skeet(c: ExecContext) -> bool:
	return ExecGuns._shotgun(c) and c.room(-2.76, 0.77, 3.42)


static func _bulwark(c: ExecContext) -> bool:
	return ExecGuns._sidearm(c) and c.room(-1.85, 1.55, 2.1, 3.45)
