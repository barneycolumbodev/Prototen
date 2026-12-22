class_name CineTool
extends RefCounted
## How the thing in a right hand points (docs/design.md §5.9). A gun's
## `forward` is its muzzle and `up` its sights. A blade's `forward` is its
## edge and `up` runs from the fist to the head of it.

enum Mode {
	AIM,  ## The hand is where the pose puts it; the bore points at `target`.
	POINT,  ## The hand is where the pose puts it; the bore runs along `forward`.
	PRESS,  ## The muzzle sits `gap` short of `target`, along `forward`; the hand follows.
}

var mode: Mode = Mode.POINT
var target: CineRef
## Both in the holder's own axes (x = left, y = up, z = ahead).
var forward: Vector3 = Vector3.BACK
var up: Vector3 = Vector3.UP
var gap: float = 0.02


static func aim(p_target: CineRef, p_up: Vector3 = Vector3.UP) -> CineTool:
	var t: CineTool = CineTool.new()
	t.mode = Mode.AIM
	t.target = p_target
	t.up = p_up
	return t


static func point(p_forward: Vector3, p_up: Vector3 = Vector3.UP) -> CineTool:
	var t: CineTool = CineTool.new()
	t.forward = p_forward
	t.up = p_up
	return t


static func press(p_target: CineRef, p_forward: Vector3, p_gap: float = 0.02, p_up: Vector3 = Vector3.UP) -> CineTool:
	var t: CineTool = CineTool.new()
	t.mode = Mode.PRESS
	t.target = p_target
	t.forward = p_forward
	t.gap = p_gap
	t.up = p_up
	return t
