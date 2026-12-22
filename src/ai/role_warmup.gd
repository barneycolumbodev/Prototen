class_name RoleWarmup
extends RefCounted
## What a role costs the main thread once, paid before the fight (polish plan
## C3): reading his bodies' vertices back from the GPU for TriadMeshBaker, and
## flattening his gun (GunFlatten, LODs included), and his voice if the
## background reader (VoiceBank) hasn't got to it. Left to his first spawn it
## held up the middle of a wave. Textures aren't touched: they load on a
## thread when a look is picked, and only for men who come.
##
## A loading screen can run `steps()` one a frame; whatever it skipped, the
## spawner runs when it starts.

static var _done: Dictionary[String, bool] = {}


## Small jobs still to do for these roles. Any order, main thread.
static func steps(configs: Array[EnemyConfig]) -> Array[Callable]:
	var out: Array[Callable] = []
	var seen: Dictionary[String, bool] = {}
	for cfg: EnemyConfig in configs:
		if cfg == null:
			continue
		for voice: StringName in cfg.voice_pool:
			if _new("voice " + voice, seen):
				out.append(_voice.bind(voice))
		for outfit: Outfit in cfg.outfits:
			for g: Garment in outfit.bodies:
				if _new("body " + g.mesh, seen):
					out.append(_body.bind(g))
		for scene: PackedScene in [cfg.gun_scene] + cfg.melee_scenes:
			if scene and _new("gun " + scene.resource_path, seen):
				out.append(_gun.bind(scene))
	return out


static func run(configs: Array[EnemyConfig]) -> void:
	for step: Callable in steps(configs):
		step.call()


static func _new(key: String, seen: Dictionary[String, bool]) -> bool:
	if _done.has(key) or seen.has(key):
		return false
	seen[key] = true
	return true


static func _voice(voice: StringName) -> void:
	_done["voice " + voice] = true
	VoiceBank.preload_voice(voice)


static func _body(g: Garment) -> void:
	_done["body " + g.mesh] = true
	var look: TriadLook = TriadLook.new()
	look.garments.append(g)
	TriadMeshBaker.read_sources(look, EnemyBody.source_meshes())


static func _gun(scene: PackedScene) -> void:
	_done["gun " + scene.resource_path] = true
	var gun: Node = scene.instantiate()
	GunFlatten.apply(gun)
	gun.free()
