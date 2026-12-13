class_name WhipSimulation
extends RefCounted
## Fixed player-time Verlet steps. Reuse the older position buffer for the
## next frame, so the contact pass has both ends of every swept segment.
const STEP: float = 1.0 / 60.0
const MAX_STEPS: int = 3
const SOLID: int = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS

var cfg: WhipData
var points := PackedVector3Array()
var previous := PackedVector3Array()
var speed: float
var extension: float
var scrape: Vector3
var normal: Vector3
var scrape_speed: float
var _ray := PhysicsRayQueryParameters3D.new()
var _surface := PackedVector3Array()


func _init(data: WhipData) -> void:
	cfg = data
	_ray.collision_mask = SOLID
	_ray.hit_from_inside = true
	points.resize(cfg.segments + 1)
	previous.resize(points.size())
	_surface.resize(points.size())


func reset(r: Vector3, direction: Vector3) -> void:
	for i: int in points.size():
		points[i] = r + direction * (cfg.length * 0.15 * i / cfg.segments)
		previous[i] = points[i]
		_surface[i] = Vector3.ZERO
	speed = 0.0
	extension = 0.15


func step(space: PhysicsDirectSpaceState3D, r: Vector3, direction: Vector3, correction: Vector3, reversing: bool, plane: Vector3) -> void:
	var old: PackedVector3Array = previous
	previous = points
	points = old
	# Release the alias before writing into the packed array.
	old = PackedVector3Array()
	points[0] = r
	scrape_speed = 0.0
	var seg: float = cfg.length / cfg.segments
	var pull: float = cfg.root_follow * (cfg.reversal_root_follow_scale if reversing else 1.0)
	for i: int in range(1, points.size()):
		var t: float = float(i) / cfg.segments
		var v: Vector3 = (previous[i] - points[i]) * cfg.damping
		if _surface[i] != Vector3.ZERO and v.dot(_surface[i]) < 0.0:
			v = v.slide(_surface[i])
		_surface[i] = Vector3.ZERO
		var at: Vector3 = previous[i] + v + Vector3.DOWN * cfg.gravity * STEP * STEP
		# Blend out the offset between the wrist and the centre sightline.
		var target: Vector3 = r + direction * (seg * i) + correction * smoothstep(0.0, 0.75, seg * i)
		var follow: float = lerpf(pull, cfg.tip_follow * lerpf(1.0, 1.18, extension), t)
		at = at.lerp(target, minf(1.0, follow * STEP))
		# The reel damps only motion out of the requested lash plane. Leave
		# in-plane lag, and all motion after a manual takeover, untouched.
		if not plane.is_zero_approx():
			at -= plane * (at - target).dot(plane) * cfg.plane_damping
		var last: Vector3 = points[i - 1]
		at = last + (at - last).limit_length(seg)
		# Check both motion and connectivity. A link cannot emerge beyond
		# thin cover even when it was bunched up against the wrist.
		for pass_index: int in 2:
			var start: Vector3 = previous[i] if pass_index == 0 else last
			if start.distance_squared_to(at) < 0.000001:
				continue
			_ray.from = start
			_ray.to = at
			var res: Dictionary = space.intersect_ray(_ray)
			if res.is_empty():
				continue
			var n: Vector3 = res.normal
			if n.is_zero_approx():
				if pass_index == 1:
					at = last
				continue
			var velocity: Vector3 = (at - previous[i]) / STEP
			if velocity.length() > scrape_speed:
				scrape_speed = velocity.length()
				scrape = res.position
				normal = n
			_surface[i] = n
			var hit: Vector3 = res.position
			var slide: Vector3 = (at - hit).slide(n) if pass_index == 0 else Vector3.ZERO
			at = last + (hit + n * 0.012 + slide - last).limit_length(seg)
		points[i] = at
	speed = points[-1].distance_to(previous[-1]) / STEP
	extension = clampf(points[-1].distance_to(r) / cfg.length, 0.0, 1.0)
