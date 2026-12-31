class_name BodySlam
extends RefCounted
## A body hitting something hard (docs/design.md §5.7f): the sound of it in
## that material, dust and crumbs, blood, and the mark it leaves. The mark is
## where he hit, as hard as he hit, and only in what gives (SurfaceMaterial.dent):
## masonry keeps its shape and he doesn't.

enum Mark { NONE, SMEAR, DENT_BODY, DENT_HEAD }

const TRUNK: Array[StringName] = [&"hips", &"spine", &"chest"]
const QUIET: float = 3.4
const FULL: float = 10.0


static func land(body: EnemyBody, h: RagdollImpacts.Hit, surface: SurfaceMaterial, all: Array[RagdollImpacts.Hit], allow_dent: bool = true) -> Mark:
	if h.speed < QUIET:
		return Mark.NONE
	var hard: float = clampf((h.speed - QUIET) / (FULL - QUIET), 0.0, 1.0)
	var limb: bool = h.bone != &"head" and h.bone not in TRUNK
	var db: float = lerpf(-11.0, 1.5, hard) - (5.0 if limb else 0.0)
	if h.is_floor():
		Sfx.play_at(&"body_fall", h.at, db - 1.0, 0.1)
		if hard > 0.25:
			Fx.puff(&"dust", h.at, Vector3.UP, surface.particle_color, 4 + int(8.0 * hard), 0.35)
			if hard > 0.6 and not limb:
				Sfx.play_at(&"slam_brick", h.at, db - 5.0, 0.1)
		if h.bone == &"head" and hard > 0.45:
			Gore.splat(h.at, h.normal, lerpf(0.12, 0.34, hard))
		return Mark.NONE
	var kind: StringName = _kind(surface)
	Sfx.play_at(StringName("slam_" + kind), h.at, db, 0.08)
	_dust(kind, h, surface, hard, limb)
	var mark: Mark = Mark.NONE
	var wall: DestructibleWall = _shoots_apart(h.collider)
	if wall and not limb and h.speed > surface.dent_min_speed + 1.0:
		wall.stove_in(h.at, 0.17 + 0.16 * hard, h.velocity)
		return Mark.DENT_BODY
	if allow_dent and surface.dent != &"" and _still(h.collider):
		mark = _dent(body, surface, all)
	var head: RagdollImpacts.Hit = _of(all, &"head")
	if head and head.speed > 4.6:
		_blood(head, clampf((head.speed - 4.6) / 5.0, 0.0, 1.0))
		if mark == Mark.NONE:
			mark = Mark.SMEAR
	return mark


## Dead already, but still flying: the wall doesn't know that.
static func corpse(body: EnemyBody, hits: Array[RagdollImpacts.Hit]) -> void:
	var lead: RagdollImpacts.Hit = null
	for h: RagdollImpacts.Hit in hits:
		if not h.collider is PhysicalBone3D and h.speed > 4.2:
			lead = h
			break
	if lead == null:
		return
	if body.crater_from > 0.0:
		var hole: RagdollImpacts.Hit = WallEmbed.worth(body, hits, lead.velocity)
		if hole and WallEmbed.take(body, hole, hole.velocity):
			return
	if not body.slam_ready():
		return
	var mark: Mark = land(body, lead, SurfaceLibrary.shared().for_body(lead.collider, lead.at, lead.normal), hits)
	if mark == Mark.DENT_HEAD:
		var cfg: TumbleConfig = TumbleConfig.shared()
		body.stick_head(_of(hits, &"head").normal, cfg.stick_time * 1.6, cfg.stick_depth)


static func _of(all: Array[RagdollImpacts.Hit], bone: StringName) -> RagdollImpacts.Hit:
	for h: RagdollImpacts.Hit in all:
		if h.bone == bone and not h.is_floor() and not h.collider is PhysicalBone3D:
			return h
	return null


static func _kind(s: SurfaceMaterial) -> StringName:
	match s.dent:
		&"plaster", &"wood", &"metal":
			return s.dent
	return &"brick"


static func _still(collider: Object) -> bool:
	if collider is AnimatableBody3D or collider is RigidBody3D:
		return false
	return collider is Node and not (collider as Node).has_meta(&"dynamic_holes")


static func _shoots_apart(collider: Object) -> DestructibleWall:
	return (collider as Node).get_parent() as DestructibleWall if collider is Node else null


## Head first, a hollow the shape of his head; flat on, head and shoulders;
## only a shoulder or his back, a shallower one.
static func _dent(body: EnemyBody, s: SurfaceMaterial, all: Array[RagdollImpacts.Hit]) -> Mark:
	var up: Vector3 = body.head_position() - body.bone_position(&"hips")
	var head: RagdollImpacts.Hit = _of(all, &"head")
	if head and head.speed >= s.dent_min_speed:
		var n: Vector3 = head.normal
		var deep: float = clampf(remap(head.speed, s.dent_min_speed, 9.5, 0.55, 1.0), 0.55, 1.0)
		# Into the wall by the skull's own size: where the middle of his head met it.
		var skull: Vector3 = body.head_position()
		var at: Vector3 = skull - n * (skull - head.at).dot(n)
		var chest: Vector3 = body.bone_position(&"chest")
		var flat: bool = (chest - head.at).dot(n) < 0.36 and absf(up.normalized().dot(n)) < 0.42
		if Fx.dents().stamp(s.dent, at, n, up, flat, deep, Gore.lamp_light(at + n * 0.1)):
			return Mark.DENT_HEAD
	for h: RagdollImpacts.Hit in all:
		if h.bone in TRUNK and h.speed >= s.dent_min_speed + 0.4 and not h.is_floor() and not h.collider is PhysicalBone3D:
			var k: float = clampf(remap(h.speed, s.dent_min_speed, 10.5, 0.4, 0.8), 0.4, 0.8)
			if Fx.dents().stamp(s.dent, h.at, h.normal, up, false, k, Gore.lamp_light(h.at + h.normal * 0.1)):
				return Mark.DENT_BODY
	return Mark.NONE


static func _dust(kind: StringName, h: RagdollImpacts.Hit, s: SurfaceMaterial, hard: float, limb: bool) -> void:
	var n: int = 5 + int(16.0 * hard)
	if limb:
		n /= 2
	match kind:
		&"plaster":
			Fx.puff(&"chalk", h.at, h.normal, Color(0.86, 0.84, 0.79), n + 6, 0.5 + 0.3 * hard)
			if not limb:
				Fx.debris(h.at + h.normal * 0.06, h.normal * (0.8 + 1.4 * hard), Color(0.83, 0.81, 0.76), 0.024, 4 + int(6.0 * hard), 3.0, &"drywall")
		&"wood":
			Fx.puff(&"splinters", h.at, h.normal, s.particle_color, n, 0.7)
		&"metal":
			Fx.puff(&"dust", h.at, h.normal, Color(0.42, 0.40, 0.38), n / 2, 0.4)
		_:
			Fx.puff(&"dust", h.at, h.normal, s.particle_color, n, 0.45)


## His scalp opens: a print where it hit, dragged the way his head was going
## and down, and drops off to the sides.
static func _blood(h: RagdollImpacts.Hit, much: float) -> void:
	Gore.splat(h.at, h.normal, lerpf(0.16, 0.42, much), h.velocity)
	var along: Vector3 = h.velocity - h.normal * h.velocity.dot(h.normal)
	Gore.smear(h.at, h.normal, along.limit_length(2.0) + Vector3.DOWN * 3.0, lerpf(0.18, 0.5, much), lerpf(0.09, 0.17, much))
	Gore.spray(h.at + h.normal * 0.04, h.normal + Vector3.UP * 0.3, 0.45 + 0.5 * much, 3 + int(5.0 * much))
