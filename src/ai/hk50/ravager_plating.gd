class_name RavagerPlating
extends HunterPlating
## The Mk 50's ablator and its laid wire on ravager.gdshader. Every machine has
## its own copies: the wire heats when it rages and dies when the link burns out.

const WIRE := "HK-50 wire"
const TILE: Shader = preload("res://src/ai/hk50/ravager.gdshader")


func _skin(src: StandardMaterial3D) -> ShaderMaterial:
	var m := super(src)
	m.shader = TILE
	m.set_shader_parameter(&"glow", src.emission_energy_multiplier if src.emission_enabled else 0.0)
	m.set_shader_parameter(&"strands", 1.0 if "wire" in src.resource_name else 0.0)
	# The armour's own is "ablator and wire": it shines like wire, but stays cold.
	m.set_shader_parameter(&"heats", 1.0 if src.resource_name == WIRE else 0.0)
	m.set_meta(&"glow", src.emission_energy_multiplier if src.emission_enabled else 0.0)
	return m


## `lamps`: the brow and the reactor (1 = as built). `rage`: how hot the wire runs.
func power(lamps: float, rage: float) -> void:
	for m: ShaderMaterial in skins:
		var full: float = m.get_meta(&"glow", 0.0)
		m.set_shader_parameter(&"glow", full * lamps)
		m.set_shader_parameter(&"rage", rage)
