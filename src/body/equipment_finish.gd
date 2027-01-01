extends RefCounted
## Shared by the held guns, baked prosthetics and deploying hardware.
## Only the material instance changes. The atlas, mesh and draw count stay
## with the original model and moving parts still share one weapon material.

const TILE: Texture2D = preload("res://assets/weapons/service_finish.png")
const SHADER: Shader = preload("res://src/body/equipment_finish.gdshader")
# Centres (x, y) and clear radius of the rear glass faces in the glTFs,
# from raw_assets/weapons/{aug,saiga12k,kestrel}/build.py. All sit at z=0.
const OCULARS: Dictionary[String, Vector3] = {
	"aug": Vector3(-0.1494, 0.0766, 0.0168),
	"saiga12k": Vector3(-0.1281, 0.074, 0.0148),
	"kestrel": Vector3(-0.186, 0.103, 0.025),
}
# How much of the sky the shooter and nearby surfaces obscure on polished steel.
const STEEL_CONTRAST: Dictionary[String, float] = {
	"magnum44": 0.9,
	"mp40": 0.63,
	"mg42": 0.36,
	"splinter": 0.62,
}
# Guns whose atlas is painted all over: the brushed scoring would read as wood grain.
const PAINTED: Dictionary[String, float] = {
	"magnum44": 0.06,
	"mp40": 0.018,
	"mg42": 0.115,
	"bolter": 0.045,
	"pistol_57": 0.052,
	"m32": 0.09,
	"rail_carbine": 0.082,
	"splinter": 0.05,
	"mp5": 0.063,
	"governor": 0.061,
	"flamethrower": 0.16,
	"ironstave": 0.2,
	"hati": 0.12,
	"smg_fp": 0.12,
	"type56_fp": 0.12,
	"mossberg500": 0.12,
	"slagger": 0.12,
	"saiga12k": 0.12,
}
# Only opaque, stationary finishes. The rig still owns all lamps, loaded
# rounds, LEDs, reticles, glass, and the separate blood passes on blades.
const HARDWARE: Array[String] = [
	"gunmetal", "graft", "hand_shell", "weave", "polymer", "grip_pad",
	"steel", "rail", "copper", "shell", "enamel", "ceramic", "winding", "tungsten",
]


static func apply_weapon(gun: Node) -> void:
	var shared: Dictionary[BaseMaterial3D, ShaderMaterial] = {}
	for n: Node in gun.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or mi.material_override:
			continue
		for i: int in mi.mesh.get_surface_count():
			var src: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if not src or not src.albedo_texture or not src.normal_texture or not src.roughness_texture:
				continue
			if not src.albedo_texture.resource_path.begins_with("res://assets/weapons/"):
				continue
			if not shared.has(src):
				var m: ShaderMaterial = _surface(src, null)
				m.set_shader_parameter(&"baked", true)
				m.set_shader_parameter(&"tex_albedo", src.albedo_texture)
				m.set_shader_parameter(&"tex_normal", src.normal_texture)
				m.set_shader_parameter(&"tex_orm", src.roughness_texture)
				if OCULARS.has(src.resource_name):
					m.set_shader_parameter(&"ocular", OCULARS[src.resource_name])
				if PAINTED.has(src.resource_name):
					m.set_shader_parameter(&"service_wear", PAINTED[src.resource_name])
				if STEEL_CONTRAST.has(src.resource_name):
					m.set_shader_parameter(&"steel_contrast", STEEL_CONTRAST[src.resource_name])
				if src.emission_enabled and src.emission_texture:
					m.set_shader_parameter(&"tex_emission", src.emission_texture)
					var c: Color = src.emission.srgb_to_linear()
					m.set_shader_parameter(&"lamp", Vector3(c.r, c.g, c.b) * src.emission_energy_multiplier)
				shared[src] = m
			mi.set_surface_override_material(i, shared[src])


static func is_hardware(src: BaseMaterial3D) -> bool:
	return src != null and src.albedo_texture == null and src.resource_name in HARDWARE


static func hardware(src: BaseMaterial3D, previous: ShaderMaterial) -> ShaderMaterial:
	var m: ShaderMaterial = _surface(src, previous)
	var fabric: float = 0.0
	match src.resource_name:
		"weave", "grip_pad":
			fabric = 1.0
		"graft", "shell", "hand_shell":
			fabric = 0.68
	m.set_shader_parameter(&"fabric", fabric)
	return m


static func _surface(src: BaseMaterial3D, previous: ShaderMaterial) -> ShaderMaterial:
	var m: ShaderMaterial = previous
	if not m or m.shader != SHADER:
		m = ShaderMaterial.new()
		m.shader = SHADER
		m.resource_name = src.resource_name
		m.set_shader_parameter(&"service_tile", TILE)
	m.set_shader_parameter(&"base", src.albedo_color)
	m.set_shader_parameter(&"roughness", src.roughness)
	m.set_shader_parameter(&"metallic", src.metallic)
	return m
