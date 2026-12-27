extends RollingSpawnConfig
## One Red Pole at the head of the first pack. Everyone after him comes
## from the ordinary mix, so there is only one broker per Sandbox life.


func opening_role(_roll: float) -> String:
	return "red_pole"


func men() -> Array[String]:
	var roles := super.men()
	if "red_pole" not in roles:
		roles.append("red_pole")
	return roles
