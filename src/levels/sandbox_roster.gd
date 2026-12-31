class_name SandboxRoster
extends RefCounted
## An explicit Sandbox selection. A null roster keeps the map's original rules.
## The MG42 crew is one choice because the gunner always brings a loader.

const GROUPS: Dictionary[String, Array] = {
	"Infantry": ["gunman", "blue_lantern", "enforcer", "bruiser", "red_pole", "hatchet_man", "flamer", "grenadier"],
	"Specialists": ["marksman", "shield_man", "emp_specialist", "mg42_gunner", "kite", "hornet", "attack_dog"],
	"Bosses": ["incense_master", "straw_sandal", "white_paper_fan", "vanguard"],
	"Robots": ["hk09", "hk09f", "hk12", "hk50"],
}

var roles: Array[String] = []
var regular: Array[String] = []
var bosses: Array[String] = []
var robots: Array[String] = []


func _init(selected: Array[String]) -> void:
	# Keep a stable order and discard duplicate or obsolete IDs from a save.
	for group: String in GROUPS:
		for role: String in GROUPS[group]:
			if role not in selected:
				continue
			roles.append(role)
			match group:
				"Bosses": bosses.append(role)
				"Robots": robots.append(role)
				_: regular.append(role)


## Range waves have one slot each for a boss and a robot. Rotate the selected
## types and fill the remaining places with the selected regular enemies.
func wave(number: int, count: int, rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	for group: Array in [bosses, robots]:
		if not group.is_empty():
			out.append(group[(number - 1) % group.size()])
	var left := count - out.size()
	while left > 0 and not regular.is_empty():
		var role := regular[rng.randi_range(0, regular.size() - 1)]
		if left == 1 and role == "mg42_gunner":
			# Keep the pair intact without going over the wave's head count.
			if regular.size() == 1:
				break
			role = regular[0] if regular[0] != role else regular[1]
		out.append(role)
		left -= 2 if role == "mg42_gunner" else 1
	return out
