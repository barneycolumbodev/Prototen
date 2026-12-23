class_name LightGrid
extends Resource
## The map's own light in the air, at chest height, baked with its walls
## (raw_assets/levels/_lib/light_grid.py; docs/design.md §6.3). A grid of
## points `step` metres apart over everything people walk on, up to two
## storeys. Each point keeps the light as a mean and three slopes per colour:
## what falls on a surface facing n is mean + slope_x n.x + slope_y n.y +
## slope_z n.z, in the same units as the lightmap.

const LEVELS: int = 2
## A point whose floor is farther than this from his feet is another storey.
const STOREY: float = 2.4

@export var nx: int = 0
@export var ny: int = 0
@export var step: float = 2.0
## The first point (x, z): the south-west corner. Rows run north (-z).
@export var origin: Vector2 = Vector2.ZERO
## Height of the floor under each point (-1000: none).
@export var floors: PackedFloat32Array
## Four per point: mean, slope along x, y and z (Godot axes).
@export var light: PackedVector3Array

## The last sample (read these after `sample` returned true).
var mean: Vector3
var slope_x: Vector3
var slope_y: Vector3
var slope_z: Vector3


## The light where someone's feet are at `p`. False: nothing baked near here.
func sample(p: Vector3) -> bool:
	if nx < 2 or ny < 2:
		return false
	var fx: float = clampf((p.x - origin.x) / step, 0.0, nx - 1.001)
	var fy: float = clampf((origin.y - p.z) / step, 0.0, ny - 1.001)
	var ix: int = int(fx)
	var iy: int = int(fy)
	fx -= ix
	fy -= iy
	var total: float = 0.0
	var m: Vector3 = Vector3.ZERO
	var sx: Vector3 = Vector3.ZERO
	var sy: Vector3 = Vector3.ZERO
	var sz: Vector3 = Vector3.ZERO
	for k: int in 4:
		var cx: int = k & 1
		var cy: int = k >> 1
		# Never quite zero: beside a wall the one good corner may be the far one.
		var w: float = (fx if cx == 1 else 1.0 - fx) * (fy if cy == 1 else 1.0 - fy) + 0.001
		var i: int = ((iy + cy) * nx + ix + cx) * LEVELS
		if absf(floors[i + 1] - p.y) < absf(floors[i] - p.y):
			i += 1
		if absf(floors[i] - p.y) > STOREY:
			continue
		total += w
		i *= 4
		m += light[i] * w
		sx += light[i + 1] * w
		sy += light[i + 2] * w
		sz += light[i + 3] * w
	if total <= 0.0:
		return false
	mean = m / total
	slope_x = sx / total
	slope_y = sy / total
	slope_z = sz / total
	return true
