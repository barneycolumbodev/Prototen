class_name HunterPlating
extends RefCounted
## Puts the Hunter-Killers' armour on plating.gdshader (docs/design.md §6.3),
## keeping the maps and the finish of the imported materials.

const SHADER: Shader = preload("res://src/ai/hk09/plating.gdshader")

## The armour of one robot: PeopleLight feeds these.
var skins: Array[ShaderMaterial] = []
var _weapons: ShaderMaterial


## Every metal surface under `root`. Lenses and power cores keep their own.
func dress(root: Node) -> void:
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i: int in mi.mesh.get_surface_count():
			var src: StandardMaterial3D = mi.get_active_material(i) as StandardMaterial3D
			if src == null or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			if src.albedo_texture:
				mi.set_surface_override_material(i, _skin(src))
			elif not src.emission_enabled:
				mi.set_surface_override_material(i, _bare(src))


func _skin(src: StandardMaterial3D) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = EnemyBody.RENDER_PRIORITY
	m.set_shader_parameter(&"base_tex", src.albedo_texture)
	m.set_shader_parameter(&"orm_tex", src.roughness_texture)
	m.set_shader_parameter(&"normal_tex", src.normal_texture)
	m.set_shader_parameter(&"emit_tex", src.emission_texture)
	m.set_shader_parameter(&"glow", src.emission_energy_multiplier)
	skins.append(m)
	return m


## The weapons share one: their finish is in the vertex colours.
func _bare(src: StandardMaterial3D) -> ShaderMaterial:
	if _weapons == null:
		_weapons = ShaderMaterial.new()
		_weapons.shader = SHADER
		_weapons.render_priority = EnemyBody.RENDER_PRIORITY
		_weapons.set_shader_parameter(&"vertex_paint", 1.0)
		_weapons.set_shader_parameter(&"metal_factor", src.metallic)
		_weapons.set_shader_parameter(&"rough_factor", src.roughness)
		skins.append(_weapons)
	return _weapons


## The same armour with its lamps out.
func dark(skin: ShaderMaterial) -> ShaderMaterial:
	var m: ShaderMaterial = skin.duplicate() as ShaderMaterial
	m.set_shader_parameter(&"glow", 0.0)
	skins.append(m)
	return m
