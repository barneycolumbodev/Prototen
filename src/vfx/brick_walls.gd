class_name BrickWalls
extends Resource
## Which walls of a map are brick, so a hole in one is red inside and not
## concrete (WallCraters, docs/design.md §8.8l). Made from the maps' meshes by
## tools/levels/brick_walls.gd; run it again after rebuilding a map with brick.

const FILE := "res://data/levels/brick_walls.tres"
const NEAR := 0.12

## Six numbers a wall: its lower corner, its upper corner. By the map's folder.
@export var walls: Dictionary[String, PackedFloat32Array] = {}

static var _shared: BrickWalls


static func at(p: Vector3, map: String) -> bool:
	if _shared == null:
		_shared = load(FILE) as BrickWalls
	var all: PackedFloat32Array = _shared.walls.get(map, PackedFloat32Array())
	for i: int in range(0, all.size() - 5, 6):
		if p.x > all[i] - NEAR and p.y > all[i + 1] - NEAR and p.z > all[i + 2] - NEAR \
				and p.x < all[i + 3] + NEAR and p.y < all[i + 4] + NEAR and p.z < all[i + 5] + NEAR:
			return true
	return false


## Under this node's map.
static func under(node: Node, p: Vector3) -> bool:
	var scene: Node = node.get_tree().current_scene if node.is_inside_tree() else null
	return scene != null and at(p, scene.scene_file_path.get_base_dir().get_file())
