class_name ThermalPurge
extends PulsePart

var cfg: ThermalPurgeData
var last_radius: float
var last_damage: float


func _ready() -> void:
	super._ready()
	cfg = data as ThermalPurgeData


func _on_start() -> void:
	super._on_start()
	# Measure the current buffer (including phase cells) before opening it.
	var fraction: float = body.heat_fraction()
	body.heat_j = 0.0
	last_radius = cfg.base_radius + cfg.bonus_radius * fraction
	last_damage = lerpf(cfg.base_damage, cfg.max_damage, fraction)
	var at: Vector3 = player.global_position
	var steam: SteamCloud = SteamCloud.new()
	steam.radius = last_radius * 0.72
	steam.lifetime = cfg.steam_s
	world().add_child(steam)
	steam.global_position = at + Vector3.UP
	Sfx.play_ui(&"tv6_vent", 0.0, 0.03)
	rumble(0.5, 0.3 + fraction * 0.6, 0.28)
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var target: Node3D = n as Node3D
		if not target:
			continue
		var to: Vector3 = target.global_position - at
		if to.length_squared() > last_radius * last_radius:
			continue
		var push: Vector3 = (to.normalized() + Vector3.UP * 0.28) * lerpf(5.0, 12.0, fraction)
		if target is Enemy:
			(target as Enemy).scald(player, push, last_damage, fraction > 0.75)
		elif target is AttackDog:
			var dog: AttackDog = target as AttackDog
			dog.strike(last_damage, push, player, DamageInfo.Type.FIRE)
			dog.disorient(0.8)
