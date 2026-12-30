class_name KillReport
extends RefCounted
## What killed the operative and from where, for the results screen
## (docs/polish-plan.md F5). It follows any death: `Player.last_hurt` when the
## player keeps one, otherwise whoever stands where the last damage came from.

## Words for a hit that isn't a gunshot.
const HOW: Dictionary[StringName, String] = {
	&"melee": "By hand", &"fire": "Fire", &"blast": "Explosion", &"dog": "Bite", &"saw": "Saw", &"ram": "Rammed",
}
## Within this cone of the damage's direction a man counts as the one who did it.
const CONE_COS: float = 0.94

## "Bruiser"; empty when nobody can be named.
var killer: String = ""
## "Ithaca 37", "Fire", "Bite".
var how: String = ""
## Metres to him, -1 when unknown.
var distance: float = -1.0
## Where he was, clockwise from the way you faced (radians). NAN when unknown.
var bearing: float = NAN
## Metres above you.
var height: float = 0.0


## `from_dir`: towards whatever did the last damage (EventBus.player_damaged).
static func read(player: Player, from_dir: Vector3) -> KillReport:
	var r := KillReport.new()
	var hurt: Object = player.get(&"last_hurt")
	var by: Node3D = null
	var kind: StringName = &"shot"
	var gun: WeaponData = null
	if hurt:
		var source: Variant = hurt.get(&"source")
		if is_instance_valid(source):
			var was: Object = source
			by = was as Node3D
		kind = hurt.get(&"kind")
		gun = hurt.get(&"weapon")
		var along: Vector3 = hurt.get(&"direction")
		from_dir = -along
	else:
		by = _whoever(player, from_dir)
	if by:
		var config: Object = by.get(&"config")
		var named: Variant = config.get(&"display_name") if config else null
		r.killer = named if named is String else ("Attack dog" if by is AttackDog else "")
		if gun == null and kind == &"shot" and config:
			gun = config.get(&"weapon")
		if by is AttackDog:
			kind = &"dog"
		var to: Vector3 = by.global_position - player.global_position
		r.distance = to.length()
		r.height = to.y
		if Vector2(to.x, to.z).length() > 0.3:
			from_dir = to
	r.how = HOW.get(kind, gun.display_name if gun else "")
	if Vector2(from_dir.x, from_dir.z).length() > 0.01:
		var facing: Vector3 = -player.global_basis.z
		r.bearing = wrapf(atan2(from_dir.x, -from_dir.z) - atan2(facing.x, -facing.z), -PI, PI)
	return r


static func _whoever(player: Player, from_dir: Vector3) -> Node3D:
	var best: Node3D = null
	var nearest: float = INF
	for n: Node in player.get_tree().get_nodes_in_group(&"enemies"):
		var body: Node3D = n as Node3D
		if body == null or body.get(&"alive") == false:
			continue
		var to: Vector3 = body.global_position - player.global_position
		if to.normalized().dot(from_dir.normalized()) > CONE_COS and to.length() < nearest:
			nearest = to.length()
			best = body
	return best


## "14 m away, behind you on the left" (empty when nothing is known).
func place() -> String:
	var words := PackedStringArray()
	if distance >= 1.5:
		words.append("%d m away" % roundi(distance))
	if not is_nan(bearing):
		words.append(side(bearing))
	if height > 2.5:
		words.append("above you")
	elif height < -2.5:
		words.append("below you")
	return ", ".join(words)


static func side(angle: float) -> String:
	var a: float = rad_to_deg(angle)
	if absf(a) <= 25.0:
		return "in front of you"
	var hand: String = "right" if a > 0.0 else "left"
	if absf(a) < 65.0:
		return "in front of you on the " + hand
	if absf(a) <= 115.0:
		return "on your " + hand
	if absf(a) < 155.0:
		return "behind you on the " + hand
	return "behind you"
