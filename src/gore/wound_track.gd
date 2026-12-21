class_name WoundTrack
extends RefCounted
## Internal volumes are in HitboxPart space (metres on the unscaled rig).
## One inverse per contact. The physics hit already selected the moving bone.
## Keep every intersection, e.g. an oblique round can cross both lungs.

enum Tissue {
	HEART = 1, LEFT_LUNG = 2, RIGHT_LUNG = 4, SPINE = 8,
	LIVER = 16, SPLEEN = 32, BOWEL = 64, ARTERY = 128, KNEE = 256,
}
const LUNGS := Tissue.LEFT_LUNG | Tissue.RIGHT_LUNG
const ABDOMEN := Tissue.LIVER | Tissue.SPLEEN | Tissue.BOWEL
const VASCULAR := Tissue.HEART | Tissue.ARTERY


static func trace(part: HitboxPart, zone: StringName, hit: BallisticHit) -> int:
	if hit.damage.type != DamageInfo.Type.BALLISTIC or hit.result == BallisticHit.Result.RICOCHET:
		return 0
	var end := hit.exit_point
	if hit.result != BallisticHit.Result.PENETRATED:
		# A stopped round can still reach something. Limit its track by the
		# same resistance as Ballistics, never invent a visible exit.
		if not hit.weapon or not hit.surface or not hit.surface.is_flesh:
			return 0
		var cost := hit.weapon.penetration_cost(hit.surface, 1.0, hit.speed_in)
		if cost <= 0.0:
			return 0
		end = hit.point + hit.direction * minf(hit.deposited() / cost, 0.45)
	if hit.point.distance_squared_to(end) < 0.000001:
		return 0
	var inv := part.global_transform.affine_inverse()
	return intersect(zone, inv * hit.point, inv * end)


static func intersect(zone: StringName, a: Vector3, b: Vector3) -> int:
	var mask := 0
	# Torso +X is his left, +Z anterior. On the arms and legs +Y runs
	# down the limb, and local +X is medial on the left side.
	match zone:
		&"chest":
			if _crosses(a, b, Vector3(0.032, -0.039, 0.035), Vector3(0.046, 0.062, 0.048)):
				mask |= Tissue.HEART
			if _crosses(a, b, Vector3(0.093, 0.012, -0.012), Vector3(0.059, 0.097, 0.077)):
				mask |= Tissue.LEFT_LUNG
			if _crosses(a, b, Vector3(-0.085, 0.009, -0.01), Vector3(0.068, 0.098, 0.079)):
				mask |= Tissue.RIGHT_LUNG
		&"stomach":
			if _crosses(a, b, Vector3(-0.053, 0.04, 0.022), Vector3(0.091, 0.044, 0.068)):
				mask |= Tissue.LIVER
			if _crosses(a, b, Vector3(0.103, 0.04, -0.025), Vector3(0.032, 0.047, 0.044)):
				mask |= Tissue.SPLEEN
			if _crosses(a, b, Vector3(0, -0.04, 0.025), Vector3(0.115, 0.06, 0.063)):
				mask |= Tissue.BOWEL
		&"pelvis":
			if _crosses(a, b, Vector3(0, 0.04, 0.022), Vector3(0.104, 0.056, 0.064)):
				mask |= Tissue.BOWEL
		&"neck":
			if _crosses(a, b, Vector3(0.026, 0, 0.012), Vector3(0.012, 0.06, 0.014)) \
					or _crosses(a, b, Vector3(-0.026, 0, 0.012), Vector3(0.012, 0.06, 0.014)):
				mask |= Tissue.ARTERY
		&"l_upper_arm", &"r_upper_arm":
			var medial := 0.029 if zone == &"l_upper_arm" else -0.029
			if _crosses(a, b, Vector3(medial, 0, 0.008), Vector3(0.012, 0.146, 0.016)):
				mask |= Tissue.ARTERY
		&"l_thigh", &"r_thigh":
			var medial := 0.039 if zone == &"l_thigh" else -0.039
			if _crosses(a, b, Vector3(medial, -0.04, 0.021), Vector3(0.017, 0.175, 0.021)):
				mask |= Tissue.ARTERY
			if _crosses(a, b, Vector3(0, 0.21, 0.012), Vector3(0.057, 0.063, 0.056)):
				mask |= Tissue.KNEE
		&"l_shin", &"r_shin":
			if _crosses(a, b, Vector3(0, -0.21, 0.012), Vector3(0.057, 0.063, 0.056)):
				mask |= Tissue.KNEE
	if zone == &"chest" or zone == &"stomach":
		if _crosses(a, b, Vector3(0, 0, -0.078), Vector3(0.019, 0.14, 0.021)):
			mask |= Tissue.SPINE
	return mask


## Scale to a unit sphere, then test the closest point on the finite segment.
static func _crosses(a: Vector3, b: Vector3, centre: Vector3, radii: Vector3) -> bool:
	var p := (a - centre) / radii
	var d := (b - a) / radii
	var t := clampf(-p.dot(d) / maxf(d.length_squared(), 1e-9), 0.0, 1.0)
	return (p + d * t).length_squared() <= 1.0


## The strongest injury sets a floor. A later graze cannot undo an arterial bleed.
static func bleed_rate(mask: int, cfg: GoreConfig) -> float:
	if mask & Tissue.HEART:
		return cfg.heart_bleed
	if mask & Tissue.ARTERY:
		return cfg.artery_bleed
	if mask & (Tissue.LIVER | Tissue.SPLEEN) or (mask & LUNGS) == LUNGS:
		return cfg.organ_bleed
	if mask & (LUNGS | Tissue.BOWEL):
		return cfg.lung_bleed
	return 0.0
