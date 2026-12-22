class_name CinePose
extends RefCounted
## Whole-body starting points for a scene's keys (docs/design.md §5.9). Each
## returns a fresh pose; `more` overrides or adds channels.

static func _with(pose: Dictionary, more: Dictionary) -> Dictionary:
	pose.merge(more, true)
	return pose


## Feet apart, weight down, hands loose at the hips.
static func stand(more: Dictionary = {}) -> Dictionary:
	return _with({
		&"hips": Vector3(0.0, 0.965, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(3.0, 0.0, 0.0),
		&"hand_l": Vector3(0.3, 0.86, 0.1), &"hand_r": Vector3(-0.3, 0.86, 0.1),
		&"foot_l": Vector3(0.15, 0.0, 0.06), &"foot_r": Vector3(-0.15, 0.0, -0.06),
	}, more)


## Left foot forward, knees bent, leaning in: ready to hit something.
static func fight(more: Dictionary = {}) -> Dictionary:
	return _with({
		&"hips": Vector3(0.0, 0.9, 0.0), &"hips_r": Vector3(6.0, -14.0, 0.0), &"bend": Vector3(12.0, -6.0, 0.0),
		&"hand_l": Vector3(0.2, 1.22, 0.36), &"hand_r": Vector3(-0.22, 1.12, 0.2),
		&"foot_l": Vector3(0.14, 0.0, 0.26), &"foot_r": Vector3(-0.16, 0.0, -0.26),
		&"toe_r": Vector3(0.0, -34.0, 0.0), &"knee_r": -18.0,
	}, more)


## A gun in both hands across the body, muzzle low.
static func low_ready(more: Dictionary = {}) -> Dictionary:
	return _with({
		&"hips": Vector3(0.0, 0.95, 0.0), &"hips_r": Vector3(2.0, -8.0, 0.0), &"bend": Vector3(7.0, 0.0, 0.0),
		&"hand_r": Vector3(-0.16, 1.1, 0.2), &"tool": CineTool.point(Vector3(0.35, -0.6, 0.8)), &"support": 1.0,
		&"foot_l": Vector3(0.14, 0.0, 0.16), &"foot_r": Vector3(-0.15, 0.0, -0.16),
	}, more)


## Down on both knees, upright, his hands behind his head.
static func kneel(more: Dictionary = {}) -> Dictionary:
	return _with({
		&"hips": Vector3(0.0, 0.52, 0.0), &"hips_r": Vector3(0.0, 0.0, 0.0), &"bend": Vector3(4.0, 0.0, 0.0),
		&"head_r": Vector3(8.0, 0.0, 0.0),
		&"hand_l": Vector3(0.12, 1.12, -0.08), &"hand_r": Vector3(-0.12, 1.12, -0.08),
		&"elbow_l": Vector3(1.0, 0.1, 0.25), &"elbow_r": Vector3(-1.0, 0.1, 0.25),
		&"foot_l": Vector3(0.12, -0.05, -0.62), &"foot_r": Vector3(-0.12, -0.05, -0.62),
		&"toe_l": Vector3(80.0, 0.0, 0.0), &"toe_r": Vector3(80.0, 0.0, 0.0),
		&"knee_l": 8.0, &"knee_r": -8.0,
	}, more)


## On his knees with nothing left: sat back on his heels, arms hanging.
static func slump(more: Dictionary = {}) -> Dictionary:
	return _with(kneel({
		&"hips": Vector3(0.0, 0.38, -0.16), &"bend": Vector3(24.0, 0.0, 6.0), &"head_r": Vector3(26.0, 0.0, 8.0),
		&"hand_l": Vector3(0.26, 0.3, 0.06), &"hand_r": Vector3(-0.26, 0.3, 0.06),
		&"elbow_l": null, &"elbow_r": null,
	}), more)
